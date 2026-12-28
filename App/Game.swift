import Foundation
import SwiftUI
import os
import AVFoundation
import HeadlinerCore
import HeadlinerAudio

let gameLog = Logger(subsystem: "org.grooveline.headliner", category: "game")

/// App-wide state: which screen is up, what comes after it, the deck engine, the crate and the story.
final class Game: ObservableObject {
    enum Screen: Equatable { case title, chapter(Int), story(String), booth, lesson(String), night(String), bag, credits, offer }

    @Published var screen: Screen = .title { didSet { updateMenuMusic() } }
    /// The radio station's ID, fired with the JINGLE button in the studio.
    private var jinglePlayer: AVAudioPlayer?
    private(set) var jingleCount = 0
    var jinglePlaying: Bool { jinglePlayer?.isPlaying ?? false }

    func playJingle() {
        guard !jinglePlaying, let url = Bundle.main.url(forResource: "jingle", withExtension: "m4a"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        jinglePlayer = player
        player.play()
        jingleCount += 1
    }

    /// Music under the title and chapter screens: sixteen bars of Saturday Job, looping.
    private var menuMusic: AVAudioPlayer?
    private var menuMusicStop: DispatchWorkItem?
    let engine = DeckEngine()
    private(set) var tracks: [TrackInfo] = []
    private(set) var scenes: [StoryScene] = []
    /// Screens still to come; when one ends the next is shown, and after the last `home`.
    private var queue: [Screen] = []
    /// Where the player lands when the queue is done or they leave: the title, or a chapter.
    private var home: Screen = .title
    /// Best stars and scenes seen, saved on the phone.
    @Published private(set) var progress = CareerProgress.load()
    /// Zé's hidden unlock: every chapter and step open (`Chapters.locked` reads the same default).
    @Published var unlockAll = UserDefaults.standard.bool(forKey: "unlockAll")

    /// The one purchase (chapters 3 to 12); injected into the views too.
    let store = Store()
    /// On-demand career media pack (chapters 3 to 12 on Cloudflare R2); bundled no-op in `BUNDLE_ALL_CONTENT` builds.
    let pack = CareerPack()

    func toggleUnlock() {
        // The App Store build ignores the hidden hold (TestFlight and Zé's own builds keep it).
        guard store.devUnlockAllowed else { return }
        unlockAll.toggle()
        UserDefaults.standard.set(unlockAll, forKey: "unlockAll")
    }

    /// The screenshot run starts the app with `-demo 1`: the decks start by themselves.
    let demo: Bool
    /// The studio's drum pattern (chapter 8), kept with the progress as you edit it.
    @Published var pattern = DrumPattern()
    /// Which page of the step grid shows: 0 drums, 1 synth.
    @Published var studioPage = 0
    /// Dubplates cut so far in this session (a lesson counts new ones).
    @Published private(set) var cuts = 0
    /// Bumped when a night is played again straight away, so its booth is built fresh.
    @Published private(set) var attempt = 0
    /// Set after a milestone night so the chapter screen can offer the native App Store review prompt.
    @Published private(set) var pendingReview = false
    /// Peak-joy career nights eligible for the native rating sheet (spaced >= 24h apart, max 3/version;
    /// iOS automatically suppresses the sheet if the player already rated).
    private static let reviewMilestones: Set<String> = [
        Nights.firstParty.id,
        Nights.garageParty.id,
        Nights.saturdayShift.id,
        Nights.caveWarmUp.id,
        Nights.meridian.id,
    ]
    private static let reviewCooldownSeconds: TimeInterval = 24 * 3600
    private static let reviewMaxPromptsPerVersion = 3
    private var pendingReviewMilestone: String?

    /// The studio cut a dubplate: its pattern is kept with the progress.
    func cut(_ pattern: DrumPattern) {
        progress.track = pattern
        progress.studioPattern = pattern
        progress.save()
        cuts += 1
    }

    /// Saves the studio's working drum pattern between launches.
    func saveStudioPattern() {
        guard !demo, UserDefaults.standard.string(forKey: "screen") == nil else { return }
        if progress.studioPattern != pattern {
            progress.studioPattern = pattern
            progress.save()
        }
    }
    /// Headphones: 0 off (the room on both sides), 1 split (room left, headphones right),
    /// 2 a four-output sound card (room on 1-2, headphones on 3-4).
    @Published var phonesMode: Int {
        didSet {
            engine.phones = PhonesMode(rawValue: phonesMode) ?? .off
            UserDefaults.standard.set(phonesMode, forKey: "phonesMode")
        }
    }
    private var routeObserver: NSObjectProtocol?
    /// What the headphones hear: 0 = only the cued records, 1 = only the room.
    @Published var cueMix: Double {
        didSet {
            engine.cueMix = cueMix
            UserDefaults.standard.set(cueMix, forKey: "cueMix")
        }
    }

    init() {
        let defaults = UserDefaults.standard
        demo = defaults.bool(forKey: "demo")
        studioPage = defaults.integer(forKey: "studioPage")
        phonesMode = defaults.integer(forKey: "phonesMode")
        cueMix = defaults.double(forKey: "cueMix")
        if defaults.bool(forKey: "demoPattern") {
            pattern = .house
        } else if let saved = progress.studioPattern {
            pattern = saved
        }
        engine.phones = PhonesMode(rawValue: phonesMode) ?? .off
        engine.cueMix = cueMix
        // Something was plugged in or pulled out: let the screens that show the outputs redraw.
        routeObserver = NotificationCenter.default.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                self?.engine.routeChanged()
                self?.objectWillChange.send()
            }
        }
        if let url = Bundle.main.url(forResource: "tracks", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let list = try? JSONDecoder().decode([TrackInfo].self, from: data) {
            tracks = list
        }
        if let url = Bundle.main.url(forResource: "scenes", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let list = try? JSONDecoder().decode([StoryScene].self, from: data) {
            scenes = list
        }
        // Voices and music must sound with the ring switch on silent, like any game with headphones on.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [])
        gameLog.info("crate: \(self.tracks.count, privacy: .public) records, story: \(self.scenes.count, privacy: .public) scenes")
        // The screenshot run can bring a packed bag (never saved): ids, comma separated.
        if let packed = defaults.string(forKey: "demoClosingSet") {
            progress.closingSet = packed.split(separator: ",").map(String.init)
        }
        switch defaults.string(forKey: "screen") ?? "" {
        case "booth": openBooth()
        case "lesson": openBooth(lesson: defaults.string(forKey: "lesson") ?? "first-mix")
        case "night": openBooth(night: defaults.string(forKey: "night") ?? Nights.firstParty.id)
        case "story": screen = .story(defaults.string(forKey: "scene") ?? "cold-open")
        case "credits": screen = .credits
        case "offer": screen = .offer
        case "bag":
            // The screenshot run shows a bag part-way packed (not saved).
            if defaults.bool(forKey: "demoBag") { progress.closingSet = nil; demoBag = ["bastidores", "holofote", "meridiano", "ponte", "tabla"] }
            screen = .bag
        case "chapter":
            // The screenshot run shows a chapter part-way through (not saved).
            if defaults.bool(forKey: "demoProgress") {
                progress.stars = ["first-mix": 3, "on-the-phrase": 2]
                progress.seen = ["cold-open"]
            }
            screen = .chapter(max(1, defaults.integer(forKey: "chapter")))
        default: break
        }
        #if DEBUG
        // The screenshot run plays what a new player gets from PLAY: `-playNow 1` with `-unlockAll 0`, no `-screen`
        // (with `-demo 1` the opening's crossfader moves by itself). `-chapterOneDone 1`: as if the first party was
        // just played, so PLAY brings the offer, once.
        if defaults.bool(forKey: "playNow") {
            if defaults.bool(forKey: "chapterOneDone") {
                for step in Chapters.bedroom.steps {
                    if step.kind == .story { progress.seen.insert(step.id) } else { progress.stars[step.id] = 3 }
                }
            }
            play()
            return
        }
        // The screenshot run proves the rating sheet (TestFlight never shows it): `-reviewTest <night id>`
        // with `-unlockAll 0` and no `-screen` records a 3-star night through the real gate in `record`,
        // then opens that night's chapter screen, which asks. Debug builds only.
        if let night = defaults.string(forKey: "reviewTest") {
            record(3, for: night)
            gameLog.info("reviewTest \(night, privacy: .public): pending \(self.pendingReview, privacy: .public)")
            screen = .chapter(Nights.find(night)?.chapter ?? 1)
        }
        #endif
        updateMenuMusic()
    }

    var build: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "?"
    }

    var shortVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0"
    }

    /// Consumes a queued App Store review request and records the milestone + cooldown timestamp.
    func consumeReviewRequest() -> Bool {
        guard pendingReview else { return false }
        pendingReview = false
        let defaults = UserDefaults.standard
        if let milestone = pendingReviewMilestone {
            var asked = Set(defaults.stringArray(forKey: "reviewedMilestones") ?? [])
            asked.insert(milestone)
            defaults.set(Array(asked), forKey: "reviewedMilestones")
            pendingReviewMilestone = nil
        }
        defaults.set(Date().timeIntervalSince1970, forKey: "lastReviewPromptAt")
        let countKey = "reviewPromptCount.\(shortVersion)"
        defaults.set(defaults.integer(forKey: countKey) + 1, forKey: countKey)
        defaults.set(shortVersion, forKey: "lastReviewedVersion")
        return true
    }

    /// PLAY on the title: a new player starts on the decks (`Opening`), everybody else in the
    /// chapter they are up to. The opening counts as seen when it starts, so it never comes twice.
    func play() {
        if Opening.due(progress) {
            progress.seen.insert(Opening.id)
            progress.save()
            run(Opening.screens, home: .chapter(1))
        } else {
            open(chapter: Chapters.current(progress))
        }
    }

    /// The opening was played to its end: the MERIDIAN row of chapter 1 is done with it.
    func openingPlayed() {
        if UserDefaults.standard.string(forKey: "screen") == nil {
            progress.seen.insert("cold-open")
            progress.save()
        }
        closeBooth()
    }

    /// Goes on to a chapter. On the way into chapter 2 (the first party is done) the offer comes
    /// first, once; not when the career is open, and not without a price to show (offline).
    func open(chapter number: Int) {
        let defaults = UserDefaults.standard
        if number == 2, !store.careerOpen, store.priceText != nil, !defaults.bool(forKey: "offerSeen") {
            defaults.set(true, forKey: "offerSeen")
            screen = .offer
        } else {
            screen = .chapter(number)
        }
    }

    /// Opens the booth: free play, or a lesson when one is named.
    func openBooth(lesson: String? = nil, night: String? = nil) {
        engine.start()
        if let error = engine.lastError {
            gameLog.error("audio engine did not start: \(error, privacy: .public)")
        } else {
            gameLog.info("audio engine running at \(self.engine.sampleRate, privacy: .public) Hz, buffer \(self.engine.bufferSeconds * 1000, privacy: .public) ms")
        }
        let playable = tracks.filter { Media.url(forResource: $0.id, withExtension: "m4a", subdirectory: "Tracks") != nil }
        for (deck, track) in zip(engine.decks, playable) where !deck.isLoaded {
            load(track, on: deck)
        }
        if let night {
            screen = .night(night)
        } else if let lesson {
            screen = .lesson(lesson)
        } else {
            screen = .booth
        }
    }

    /// The booth is done with: the next screen in line, or with `leaving` straight home.
    func closeBooth(leaving: Bool = false) {
        for deck in engine.decks { deck.motorOn = false }
        engine.masterVolume = 1
        engine.echoSeconds = 0
        if leaving { leave() } else { next() }
    }

    /// The same night again from the start (MERIDIAN without the white label); what was lined up
    /// after it (the ending) stays lined up.
    func retry(night id: String) {
        for deck in engine.decks { deck.motorOn = false }
        engine.masterVolume = 1
        engine.echoSeconds = 0
        attempt += 1
        openBooth(night: id)
    }

    /// Stops whatever was lined up and goes home (the chapter, or the title).
    func leave() {
        queue = []
        screen = home
    }

    /// The game is over (after the credits): back to the title, nothing lined up.
    func finish() {
        queue = []
        home = .title
        screen = .title
    }

    /// Keeps the best stars of a lesson or a night.
    func record(_ stars: Int, for id: String) {
        guard !demo || UserDefaults.standard.string(forKey: "screen") == nil else { return }
        if stars > (progress.stars[id] ?? 0) {
            progress.stars[id] = stars
            progress.save()
        }
        // Offer the native App Store rating sheet at career milestone nights (2+ stars), spaced >= 24h apart
        // and capped at 3 prompts per version so players who tapped "Not Now" in Ch 1 get asked again at later
        // peaks (Ch 2, Ch 3 after unlocking, Ch 6, Ch 12). Apple suppresses it automatically if already rated.
        if stars >= 2, Self.reviewMilestones.contains(id),
           !demo, !unlockAll, UserDefaults.standard.string(forKey: "screen") == nil {
            let defaults = UserDefaults.standard
            let asked = Set(defaults.stringArray(forKey: "reviewedMilestones") ?? [])
            let lastAt = defaults.double(forKey: "lastReviewPromptAt")
            let count = defaults.integer(forKey: "reviewPromptCount.\(shortVersion)")
            let cooledDown = lastAt == 0 || (Date().timeIntervalSince1970 - lastAt) >= Self.reviewCooldownSeconds
            if !asked.contains(id), cooledDown, count < Self.reviewMaxPromptsPerVersion {
                pendingReviewMilestone = id
                pendingReview = true
            }
        }
    }

    /// THE BAG was packed: the closing set is kept with the progress, and the step counts as done.
    func packBag(_ ids: [String]) {
        if UserDefaults.standard.string(forKey: "screen") == nil {
            progress.closingSet = ids
            progress.seen.insert("the-bag")
            progress.save()
        }
        next()
    }

    /// The screenshot run's half-packed bag (never saved).
    var demoBag: [String]?

    /// A story scene was watched to the end.
    func sceneEnded(_ id: String) {
        if !progress.seen.contains(id) {
            progress.seen.insert(id)
            progress.save()
        }
        next()
    }

    func scene(_ id: String) -> StoryScene? { scenes.first { $0.id == id } }

    /// Shows these screens one after the other, then `home`.
    func run(_ screens: [Screen], home: Screen = .title) {
        // Paid chapters never start without the purchase (the chapter screen shows the offer).
        if !store.careerOpen, screens.contains(where: { Chapters.chapter(of: $0).map(Store.isPaid(chapter:)) ?? false }) {
            screen = home
            return
        }
        // Paid chapters cannot start until their media pack has downloaded.
        if let missing = screens.compactMap({ Chapters.chapter(of: $0) }).first(where: { Store.isPaid(chapter: $0) && !pack.isChapterReady($0) }) {
            screen = .chapter(missing)
            return
        }
        self.home = home
        queue = screens
        // THE NIGHT BEFORE and MERIDIAN play the bag you packed: with none packed yet, THE BAG
        // comes first (before the night's own scenes), instead of a set of records not yours.
        if progress.closingSet?.count != 6, !queue.contains(.bag),
           let at = queue.firstIndex(where: { if case .night(let id) = $0 { return Nights.find(id)?.closingSet == true }; return false }) {
            // Before the scenes that lead into it (MERIDIAN: the card and Nuno with the bag).
            var before = at
            while before > 0, case .story = queue[before - 1] { before -= 1 }
            queue.insert(.bag, at: before)
        }
        next()
    }

    /// The current screen is over.
    func next() {
        guard !queue.isEmpty else {
            screen = home
            return
        }
        switch queue.removeFirst() {
        case .booth: openBooth()
        case .lesson(let id): openBooth(lesson: id)
        case .night(let id): openBooth(night: id)
        case let other: screen = other
        }
    }

    /// The menu music plays on the title and chapter screens and fades out everywhere else.
    private func updateMenuMusic() {
        var wanted = screen == .title || screen == .offer
        if case .chapter = screen { wanted = true }
        if wanted {
            menuMusicStop?.cancel()
            menuMusicStop = nil
            if menuMusic == nil, let url = Bundle.main.url(forResource: "menu-loop", withExtension: "m4a"),
               let player = try? AVAudioPlayer(contentsOf: url) {
                player.numberOfLoops = -1
                player.volume = 0
                menuMusic = player
            }
            guard let player = menuMusic else { return }
            if !player.isPlaying {
                try? AVAudioSession.sharedInstance().setActive(true)
                player.play()
            }
            player.setVolume(0.55, fadeDuration: 1.2)
        } else if let player = menuMusic, player.isPlaying, menuMusicStop == nil {
            player.setVolume(0, fadeDuration: 0.5)
            let pause = DispatchWorkItem { [weak self] in
                self?.menuMusic?.pause()
                self?.menuMusicStop = nil
            }
            menuMusicStop = pause
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55, execute: pause)
        }
    }

    func load(_ track: TrackInfo, on deck: Deck) {
        guard let url = Media.url(forResource: track.id, withExtension: "m4a", subdirectory: "Tracks") else {
            gameLog.error("no audio file for \(track.id, privacy: .public)")
            return
        }
        do {
            try deck.load(track, from: url)
            gameLog.info("loaded \(track.id, privacy: .public): \(deck.duration, privacy: .public) s, first beat at \(deck.grid.firstBeat * 1000, privacy: .public) ms")
        } catch {
            gameLog.error("could not load \(track.id, privacy: .public): \(String(describing: error), privacy: .public)")
        }
    }
}
