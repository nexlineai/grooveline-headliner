import SwiftUI
import StoreKit
import HeadlinerCore

// The career is told in chapters. A chapter is a list of steps (story scenes, lessons, nights);
// the player's best stars and the scenes already seen are saved on the phone, so the game goes
// on where it was left.

struct ChapterStep: Identifiable {
    enum Kind { case story, lesson, night }
    var id: String
    var kind: Kind
    var title: String
    var detail: String
    /// What is played for this step, one screen after the other.
    var screens: [Game.Screen]
    /// An icon other than the kind's (THE BAG is a story step with a bag on it).
    var icon: String? = nil
}

struct Chapter {
    var number: Int
    var title: String
    var line: String
    var steps: [ChapterStep]
}

enum Chapters {
    /// A new player goes through the career in order: every step after the first one not done
    /// is locked, and every chapter after the first one not finished. Zé's hidden unlock (hold the
    /// Grooveline logo on the title for three seconds) opens everything; the screenshot run passes
    /// `-unlockAll 1`.
    static var locked: Bool { !UserDefaults.standard.bool(forKey: "unlockAll") }

    /// Every step of the chapter done (a story seen, a lesson or night with a star).
    static func finished(_ chapter: Chapter, _ progress: CareerProgress) -> Bool {
        chapter.steps.allSatisfy { progress.done($0) }
    }

    /// The chapter the player is up to: the first one not finished (the last one when all are).
    static func current(_ progress: CareerProgress) -> Int {
        all.first { !finished($0, progress) }?.number ?? all[all.count - 1].number
    }

    /// Can this chapter be opened yet?
    static func reached(_ number: Int, _ progress: CareerProgress) -> Bool {
        !locked || number <= current(progress)
    }

    static let all: [Chapter] = [bedroom, houseParties, shop, pubs, radio, door, resident, studio, road, festivals, backToBack, headliner]

    /// Chapter 12: headliner. MERIDIAN calls; the needle will skip again, so this time you are
    /// ready. (The night itself, the white label and the credits come last, with Zé.)
    static let headliner = Chapter(number: 12, title: "HEADLINER",
                                   line: "MERIDIAN's main stage, sixty thousand people, and a record bag you packed yourself.",
                                   steps: [
        ChapterStep(id: "carla-meridian", kind: .story, title: "CARLA", detail: "MERIDIAN called.",
                    screens: [.story("carla-meridian")]),
        ChapterStep(id: "skip", kind: .lesson, title: "THE SKIP", detail: "It skipped once. This time you know what to do.",
                    screens: [.lesson("skip")]),
        ChapterStep(id: "the-bag", kind: .story, title: "THE BAG", detail: "Six records. Your closing set.",
                    screens: [.bag], icon: "bag.fill"),
        ChapterStep(id: Nights.nightBefore.id, kind: .night, title: Nights.nightBefore.title, detail: "Your old room. Your closing set, once.",
                    screens: [.story("night-before"), .night(Nights.nightBefore.id)]),
        // Back where the game began: the cold open again (Nuno, the bag), then the closing set.
        ChapterStep(id: Nights.meridian.id, kind: .night, title: Nights.meridian.title, detail: "The closing set. Sixty thousand people.",
                    screens: [.story("back-to-meridian"), .story("cold-open"), .night(Nights.meridian.id),
                              .story("meridian-end"), .credits]),
    ])

    /// Chapter 11: back to back. Helena first: one booth, two DJs, her deck is hers.
    static let backToBack = Chapter(number: 11, title: "BACK TO BACK",
                                    line: "Legend nights, a boat on the river, and someone else's hands on the same mixer.",
                                    steps: [
        ChapterStep(id: "helena-b2b", kind: .story, title: "HELENA", detail: "One booth, two DJs.",
                    screens: [.story("helena-b2b")]),
        ChapterStep(id: "b2b", kind: .lesson, title: "BACK TO BACK", detail: "Answer her record. Never touch her deck.",
                    screens: [.lesson("b2b")]),
        ChapterStep(id: Nights.boatParty.id, kind: .night, title: Nights.boatParty.title, detail: "Sunset on the river. You answer her, she answers you.",
                    screens: [.story("boat-party"), .night(Nights.boatParty.id)]),
        ChapterStep(id: "vex-poster", kind: .story, title: "VEX", detail: "His name on top. Yours underneath.",
                    screens: [.story("vex-poster")]),
        ChapterStep(id: Nights.vexB2B.id, kind: .night, title: Nights.vexB2B.title, detail: "His set, his timing. Keep the room. Keep your cool.",
                    screens: [.night(Nights.vexB2B.id), .story("chapter-11-end")]),
    ])

    /// Chapter 10: festivals. Carla, a big stage whose far speakers come back late, the sunset slot.
    static let festivals = Chapter(number: 10, title: "FESTIVALS",
                                   line: "A tent, a forest, a sunset slot: big systems, big fields, and a manager with a phone.",
                                   steps: [
        ChapterStep(id: "carla", kind: .story, title: "CARLA", detail: "Three festivals. Don't be late.",
                    screens: [.story("carla")]),
        ChapterStep(id: "delay", kind: .lesson, title: "THE DELAY", detail: "The field is late. Mix to your monitors.",
                    screens: [.lesson("delay")]),
        ChapterStep(id: Nights.sunsetSlot.id, kind: .night, title: Nights.sunsetSlot.title, detail: "Start slow, end at 126. The generator.",
                    screens: [.night(Nights.sunsetSlot.id)]),
        ChapterStep(id: Nights.threePM.id, kind: .night, title: Nights.threePM.title, detail: "Two hundred people on a field for twenty thousand.",
                    screens: [.story("three-pm"), .night(Nights.threePM.id)]),
        ChapterStep(id: Nights.tentRain.id, kind: .night, title: Nights.tentRain.title, detail: "The sky turns black. Everyone runs in.",
                    screens: [.night(Nights.tentRain.id)]),
        ChapterStep(id: Nights.forestStage.id, kind: .night, title: Nights.forestStage.title, detail: "Lasers in the trees. They will want an encore.",
                    screens: [.night(Nights.forestStage.id), .story("chapter-10-end")]),
    ])

    /// Chapter 9: on the road. Other people's booths, other cities; Berlin first.
    static let road = Chapter(number: 9, title: "ON THE ROAD",
                              line: "Berlin, Amsterdam, Ibiza, Detroit: strange booths, other people's records, and too many airports.",
                              steps: [
        ChapterStep(id: "joli", kind: .story, title: "JOLI", detail: "My booth is tired. Show me.",
                    screens: [.story("joli")]),
        ChapterStep(id: "borrowed-booth", kind: .lesson, title: "BORROWED BOOTH", detail: "The left fader is dead. Mix with the crossfader.",
                    screens: [.lesson("borrowed-booth")]),
        ChapterStep(id: Nights.berlinNight.id, kind: .night, title: Nights.berlinNight.title, detail: "Vinyl, a dead fader, a belt that slips.",
                    screens: [.night(Nights.berlinNight.id)]),
        ChapterStep(id: "lost-bag", kind: .story, title: "LOST BAG", detail: "Your records went to Málaga.",
                    screens: [.story("lost-bag")]),
        ChapterStep(id: "genre-switch", kind: .lesson, title: "GENRE SWITCH", detail: "Records that don't fit: thin, then cut on the phrase.",
                    screens: [.lesson("genre-switch")]),
        ChapterStep(id: Nights.ibizaNight.id, kind: .night, title: Nights.ibizaNight.title, detail: "Joli's records. Read the sleeves.",
                    screens: [.night(Nights.ibizaNight.id)]),
        ChapterStep(id: "detroit", kind: .story, title: "DETROIT", detail: "A test pressing from 1991.",
                    screens: [.story("detroit")]),
        ChapterStep(id: Nights.burnout.id, kind: .night, title: Nights.burnout.title, detail: "Forty nights in forty days.",
                    screens: [.night(Nights.burnout.id), .story("chapter-9-end")]),
    ])

    /// Chapter 8: the studio. A drum machine first; bass and chords, the arrangement and your own
    /// record in the crate follow.
    static let studio = Chapter(number: 8, title: "THE STUDIO",
                                line: "A drum machine on the desk, your own record in your own crate, and a label that might say no.",
                                steps: [
        ChapterStep(id: "drums", kind: .lesson, title: "DRUMS", detail: "Sixteen steps. Four on the floor.",
                    screens: [.lesson("drums")]),
        ChapterStep(id: "synth", kind: .lesson, title: "BASS AND CHORDS", detail: "The bass goes where the kick isn't.",
                    screens: [.lesson("synth")]),
        ChapterStep(id: "dubplate", kind: .lesson, title: "DUBPLATE", detail: "Your loop becomes a record. One copy.",
                    screens: [.lesson("dubplate")]),
        ChapterStep(id: Nights.dubplateNight.id, kind: .night, title: Nights.dubplateNight.title, detail: "Your record, at CAVE, on a big system.",
                    screens: [.night(Nights.dubplateNight.id), .story("chapter-8-end")]),
    ])

    /// Chapter 7: Fridays at CAVE. Helena gives you peak time; club players, keys, a power cut.
    static let resident = Chapter(number: 7, title: "RESIDENT",
                                  line: "Fridays at CAVE, peak time: club players, nine hundred people, and records that have to agree.",
                                  steps: [
        ChapterStep(id: "helena", kind: .story, title: "HELENA VOSS", detail: "Fridays, peak time. They're yours.",
                    screens: [.story("helena")]),
        ChapterStep(id: "keys", kind: .lesson, title: "KEYS", detail: "Same beat, wrong notes. Find a neighbour on the wheel.",
                    screens: [.lesson("keys")]),
        ChapterStep(id: "filter", kind: .lesson, title: "FILTER", detail: "Helena shows you the knob under the EQ.",
                    screens: [.lesson("filter")]),
        ChapterStep(id: Nights.fridayCave.id, kind: .night, title: Nights.fridayCave.title, detail: "Peak time, records in key, and the power goes.",
                    screens: [.night(Nights.fridayCave.id)]),
        ChapterStep(id: "vex", kind: .story, title: "VEX", detail: "Dani's guest night. Two hours, every second planned.",
                    screens: [.story("vex")]),
        ChapterStep(id: "tempo", kind: .lesson, title: "TEMPO", detail: "From 128 to 120, and nobody notices.",
                    screens: [.lesson("tempo")]),
        ChapterStep(id: Nights.afterhours.id, kind: .night, title: Nights.afterhours.title, detail: "Six a.m. Bring them down, slowly.",
                    screens: [.night(Nights.afterhours.id), .story("chapter-7-end")]),
    ])

    /// Chapter 6: club CAVE, the warm-up slot. Nuno at the door, a bag of records, the headliner late.
    static let door = Chapter(number: 6, title: "THE DOOR",
                              line: "Club CAVE at midnight: the warm-up slot, a bag of records, and a doorman who has never heard of you.",
                              steps: [
        ChapterStep(id: "nuno", kind: .story, title: "NUNO", detail: "Not on the list.",
                    screens: [.story("nuno")]),
        ChapterStep(id: "warm-up", kind: .lesson, title: "WARM-UP", detail: "Make them want the headliner. Don't be the headliner.",
                    screens: [.lesson("warm-up")]),
        ChapterStep(id: Nights.caveWarmUp.id, kind: .night, title: Nights.caveWarmUp.title, detail: "Vinyl, a stuck record, and the headliner is late.",
                    screens: [.night(Nights.caveWarmUp.id), .story("chapter-6-end")]),
    ])

    /// Chapter 5: Grooveline Radio. Vera's Thursday show, live; jingles, requests, the news.
    static let radio = Chapter(number: 5, title: "GROOVELINE RADIO",
                               line: "A Thursday slot on Grooveline Radio. Nobody sees you; everybody hears the gaps.",
                               steps: [
        ChapterStep(id: "vera", kind: .story, title: "VERA", detail: "Live. Dead air is a sin.",
                    screens: [.story("vera")]),
        ChapterStep(id: "on-air", kind: .lesson, title: "ON AIR", detail: "The jingle on a phrase. Out exactly on the news.",
                    screens: [.lesson("on-air")]),
        ChapterStep(id: Nights.thursdayShow.id, kind: .night, title: Nights.thursdayShow.title, detail: "Listeners, a request from the chat, a dropped stream.",
                    screens: [.night(Nights.thursdayShow.id), .story("chapter-5-end")]),
    ])

    /// Chapter 4: pubs and bars. Rui Prata pays "in exposure"; six people on a Tuesday; long blends.
    static let pubs = Chapter(number: 4, title: "PUBS AND BARS",
                              line: "Your own records in a bag, a pub with six people in it, and a promoter who pays in exposure.",
                              steps: [
        ChapterStep(id: "rui", kind: .story, title: "RUI PRATA", detail: "No money. But exposure. Lots of exposure.",
                    screens: [.story("rui")]),
        ChapterStep(id: "long-blend", kind: .lesson, title: "LONG BLEND", detail: "Sixteen bars of two records. Nobody notices. That's the job.",
                    screens: [.lesson("long-blend")]),
        ChapterStep(id: Nights.emptyTuesday.id, kind: .night, title: Nights.emptyTuesday.title, detail: "Six people. Vinyl. Rui wants it quieter.",
                    screens: [.night(Nights.emptyTuesday.id), .story("chapter-4-end")]),
    ])

    /// Chapter 2: other people's houses. A garage, borrowed speakers, requests, a kicked cable.
    static let houseParties = Chapter(number: 2, title: "HOUSE PARTIES",
                                      line: "Borrowed speakers, somebody's garage, a crate of new records and a room that asks for things.",
                                      steps: [
        ChapterStep(id: "garage", kind: .story, title: "SARA", detail: "Rita's garage. She'll be right there, in front.",
                    screens: [.story("garage")]),
        ChapterStep(id: "requests", kind: .lesson, title: "REQUESTS", detail: "Open the crate. Play what they ask for.",
                    screens: [.lesson("requests")]),
        ChapterStep(id: Nights.garageParty.id, kind: .night, title: Nights.garageParty.title, detail: "Two requests, two mixes, one kicked cable.",
                    screens: [.night(Nights.garageParty.id), .story("chapter-2-end")]),
    ])

    /// Chapter 3: Lia's shop, where the sync button comes off.
    static let shop = Chapter(number: 3, title: "GROOVELINE RECORDS",
                              line: "A record shop with two old turntables, a rare-groove wall, and Lia, who has heard it all.",
                              steps: [
        ChapterStep(id: "white-label", kind: .story, title: "THE WHITE LABEL", detail: "Lia closes in ten minutes. She gives you a record.",
                    screens: [.story("white-label")]),
        ChapterStep(id: "sync-off", kind: .lesson, title: "SYNC OFF", detail: "Hear the gallop. Pitch it, nudge it, lock it.",
                    screens: [.lesson("sync-off")]),
        ChapterStep(id: "by-ear", kind: .lesson, title: "BY EAR", detail: "No numbers. Which one is ahead?",
                    screens: [.lesson("by-ear")]),
        ChapterStep(id: "hold-it", kind: .lesson, title: "HOLD IT", detail: "Blends drift. Eight bars without a slip.",
                    screens: [.lesson("hold-it")]),
        ChapterStep(id: Nights.saturdayShift.id, kind: .night, title: Nights.saturdayShift.title, detail: "Vinyl only. Baptista is listening.",
                    screens: [.story("baptista"), .night(Nights.saturdayShift.id), .story("chapter-3-end")]),
    ])

    static func find(_ number: Int) -> Chapter? { all.first { $0.number == number } }

    /// The chapter a screen belongs to (the first one that lists it); nil for free play.
    static func chapter(of screen: Game.Screen) -> Int? {
        all.first { $0.steps.contains { $0.screens.contains(screen) } }?.number
    }

    /// Chapters whose records are in the free-play crate: the first from the start, the others
    /// once their night has been played (one star is enough); a chapter without a night yet,
    /// once one of its lessons has been done. Records belong to the chapter that brought them.
    static func recordsOpen(_ progress: CareerProgress) -> Set<Int> {
        var open: Set<Int> = [1]
        for chapter in all {
            let nights = chapter.steps.filter { $0.kind == .night }
            let counted = nights.isEmpty ? chapter.steps.filter { $0.kind == .lesson } : nights
            if counted.contains(where: { (progress.stars[$0.id] ?? 0) > 0 }) { open.insert(chapter.number) }
        }
        return open
    }

    static let bedroom = Chapter(number: 1, title: "THE BEDROOM",
                                 line: "Your room, a cheap controller with the sync button on, and the friends who will put up with anything.",
                                 steps: [
        ChapterStep(id: "cold-open", kind: .story, title: "MERIDIAN", detail: "Sixty thousand people. Nine years from now.",
                    screens: [.story("cold-open"), .story("nine-years")]),
        ChapterStep(id: "first-mix", kind: .lesson, title: "FIRST MIX", detail: "Play, count the bars, start on the one, crossfade.",
                    screens: [.lesson("first-mix")]),
        ChapterStep(id: "on-the-phrase", kind: .lesson, title: "ON THE PHRASE", detail: "Eight bars make a phrase. Mix where it changes.",
                    screens: [.lesson("on-the-phrase")]),
        ChapterStep(id: "bass-swap", kind: .lesson, title: "THE BASS SWAP", detail: "Two basslines are mud. Hand the low end over.",
                    screens: [.lesson("bass-swap")]),
        ChapterStep(id: "dani", kind: .story, title: "DANI", detail: "Your oldest friend has opinions.",
                    screens: [.story("dani")]),
        ChapterStep(id: "in-your-ears", kind: .lesson, title: "IN YOUR EARS", detail: "Hear the next record before the room does.",
                    screens: [.lesson("in-your-ears")]),
        // The finale: Mira's lights, the party, the end card.
        ChapterStep(id: Nights.firstParty.id, kind: .night, title: Nights.firstParty.title, detail: "Six friends, four and a half minutes, no help.",
                    screens: [.story("mira-lights"), .night(Nights.firstParty.id), .story("chapter-1-end")]),
    ])
}

/// What the player has done, kept on the phone.
struct CareerProgress: Codable, Equatable {
    /// Best stars per lesson or night id.
    var stars: [String: Int] = [:]
    /// Story steps seen to the end.
    var seen: Set<String> = []
    /// The pattern of the record cut in the studio (chapter 8). Optional, so saves from before it
    /// existed still load (a new non-optional field would make every old save fail to decode).
    var track: DrumPattern?
    /// THE BAG (chapter 12): the closing set, six record ids in order. Optional, like `track`.
    var closingSet: [String]?
    /// The studio's working drum pattern (chapter 8), kept across launches. Optional, like `track`.
    var studioPattern: DrumPattern?

    private static let key = "progress.v1"

    static func load() -> CareerProgress {
        guard let data = UserDefaults.standard.data(forKey: key),
              let saved = try? JSONDecoder().decode(CareerProgress.self, from: data) else { return CareerProgress() }
        return saved
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: Self.key) }
    }

    func done(_ step: ChapterStep) -> Bool {
        step.kind == .story ? seen.contains(step.id) : (stars[step.id] ?? 0) > 0
    }
}

struct ChapterView: View {
    @EnvironmentObject var game: Game
    @EnvironmentObject var store: Store
    @EnvironmentObject var pack: CareerPack
    @Environment(\.requestReview) private var requestReview
    @State private var showRedeemCode = false
    let chapter: Chapter

    /// A paid chapter without the purchase: its steps are shown but locked, with the offer.
    private var paywalled: Bool { Store.isPaid(chapter: chapter.number) && !store.careerOpen }
    /// A paid chapter the player owns whose media pack is not on the phone yet.
    private var needsPack: Bool { Store.isPaid(chapter: chapter.number) && store.careerOpen && !pack.isChapterReady(chapter.number) }
    /// Reached in story order (always true when Chapters.locked is off).
    private var reached: Bool { Chapters.reached(chapter.number, game.progress) }

    private var nextIndex: Int? { chapter.steps.firstIndex { !game.progress.done($0) } }
    private var earned: Int { chapter.steps.reduce(0) { $0 + (game.progress.stars[$1.id] ?? 0) } }
    private var possible: Int { chapter.steps.filter { $0.kind != .story }.count * 3 }
    /// The chapter after this one, once this one is finished (none after the last).
    private var nextChapter: Int? {
        guard nextIndex == nil, Chapters.find(chapter.number + 1) != nil else { return nil }
        return chapter.number + 1
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            HStack(alignment: .center, spacing: pt(22)) {
                VStack(alignment: .leading, spacing: pt(8)) {
                    Text("CHAPTER \(chapter.number)")
                        .font(.system(size: pt(12), weight: .heavy))
                        .tracking(pt(5))
                        .foregroundStyle(GroovelineLogo.teal)
                        .fixedSize()
                    // The other chapters on their own line, so twelve still fit; the ones not reached
                    // yet show a lock and do nothing.
                    HStack(spacing: pt(4)) {
                        ForEach(Chapters.all.filter { $0.number != chapter.number }, id: \.number) { other in
                            let reachedByOrder = Chapters.reached(other.number, game.progress)
                            // Reached but not bought: shows a lock, opens the chapter's offer.
                            let open = reachedByOrder && !(Store.isPaid(chapter: other.number) && !store.careerOpen)
                            Button {
                                game.screen = .chapter(other.number)
                            } label: {
                                Group {
                                    if open {
                                        Text("\(other.number)").font(.system(size: pt(10), weight: .heavy))
                                    } else {
                                        Image(systemName: "lock.fill").font(.system(size: pt(8), weight: .bold))
                                    }
                                }
                                .foregroundStyle(.white.opacity(open ? 0.8 : 0.3))
                                .frame(width: pt(21), height: pt(21))
                                .background(Circle().stroke(.white.opacity(open ? 0.35 : 0.12), lineWidth: 1))
                            }
                            // The offer can be opened from any chapter screen (App Review finds the
                            // purchase in two taps, players see what the rest costs).
                            .disabled(!reachedByOrder && !(Store.isPaid(chapter: other.number) && !store.careerOpen))
                        }
                    }
                    Text(chapter.title)
                        .font(.custom("Orbitron-Black", size: pt(34)))
                        .tracking(pt(2))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.5)
                        .lineLimit(2)
                    Text(chapter.line)
                        .font(.system(size: pt(14), weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: pt(6)) {
                        Image(systemName: "star.fill").foregroundStyle(Color(Palette.orange))
                        Text("\(earned) / \(possible)")
                            .font(.system(size: pt(14), weight: .heavy).monospacedDigit())
                            .foregroundStyle(.white)
                    }
                    .padding(.top, pt(2))
                    if paywalled {
                        unlockCard
                    } else if !reached {
                        ownedAheadCard
                    } else if needsPack {
                        downloadCard
                    } else if let next = nextChapter {
                        // Chapter finished: on to the next one (this one can still be played again).
                        Button { game.open(chapter: next) } label: {
                            Text("CHAPTER \(next)  →")
                                .font(.system(size: pt(16), weight: .heavy))
                                .tracking(pt(5))
                                .foregroundStyle(.black)
                                .padding(.horizontal, pt(36))
                                .padding(.vertical, pt(12))
                                .background(Capsule().fill(GroovelineLogo.teal))
                        }
                        .padding(.top, pt(8))
                        Button(action: playOn) {
                            Text("PLAY IT AGAIN")
                                .font(.system(size: pt(11), weight: .heavy))
                                .tracking(pt(2))
                                .foregroundStyle(.white.opacity(0.8))
                        }
                        .padding(.leading, pt(12))
                    } else {
                        Button(action: playOn) {
                            Text(nextIndex == nil ? "PLAY IT AGAIN" : (nextIndex == 0 ? "START" : "CONTINUE"))
                                .font(.system(size: pt(16), weight: .heavy))
                                .tracking(pt(5))
                                .foregroundStyle(.black)
                                .padding(.horizontal, pt(44))
                                .padding(.vertical, pt(12))
                                .background(Capsule().fill(GroovelineLogo.teal))
                        }
                        .padding(.top, pt(8))
                    }
                }
                .frame(maxWidth: pt(300), alignment: .leading)
                VStack(spacing: pt(4)) {
                    ForEach(Array(chapter.steps.enumerated()), id: \.element.id) { index, step in
                        row(step, index: index)
                    }
                }
                .frame(maxWidth: pt(420))
            }
            .padding(.horizontal, pt(30))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Button {
                game.screen = .title
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: pt(15), weight: .bold))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(width: pt(34), height: pt(34))
                    .background(Circle().fill(.black.opacity(0.45)))
            }
            .padding(.top, pt(8))
            .padding(.leading, Layout.edge)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // In the background, so the picture (wider than the screen) cannot make the screen wider.
        .background { backdrop }
        .task { if paywalled { await store.loadProduct() } }
        .onAppear { maybeAskReview() }
        .onChange(of: game.pendingReview) { _, _ in maybeAskReview() }
        .offerCodeRedemption(isPresented: $showRedeemCode) { result in
            if case .success = result {
                Task { await store.refreshEntitlements() }
            }
        }
    }

    private func maybeAskReview() {
        guard game.consumeReviewRequest() else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 800_000_000)
            requestReview()
        }
    }

    /// Shown if the player bought the full career while peeking ahead at a chapter not reached yet.
    private var ownedAheadCard: some View {
        let current = Chapters.current(game.progress)
        return VStack(alignment: .leading, spacing: pt(8)) {
            Text("FULL CAREER UNLOCKED")
                .font(.system(size: pt(11), weight: .heavy))
                .tracking(pt(3))
                .foregroundStyle(GroovelineLogo.teal)
            Text("Finish Chapter \(current) to reach this chapter.")
                .font(.system(size: pt(12), weight: .medium))
                .foregroundStyle(.white.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
            Button { game.screen = .chapter(current) } label: {
                Text("CHAPTER \(current)  →")
                    .font(.system(size: pt(15), weight: .heavy))
                    .tracking(pt(4))
                    .foregroundStyle(.black)
                    .padding(.horizontal, pt(28))
                    .padding(.vertical, pt(12))
                    .background(Capsule().fill(GroovelineLogo.teal))
            }
            if !CareerPack.isBundled && !pack.isReady && store.hasVerifiedTransaction {
                if pack.state == .downloading {
                    VStack(alignment: .leading, spacing: pt(4)) {
                        ProgressView(value: pack.progress).tint(GroovelineLogo.teal)
                        Text("Downloading Ch 3–12: \(pack.downloadedMB) / \(pack.totalMB) MB")
                            .font(.system(size: pt(11), weight: .medium).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .padding(.top, pt(4))
                } else {
                    Button { Task { @MainActor in pack.startDownload(store: store) } } label: {
                        Text("PRE-DOWNLOAD CH 3–12  ·  \(pack.remainingMB) MB")
                            .font(.system(size: pt(10), weight: .heavy))
                            .tracking(pt(1.5))
                            .foregroundStyle(GroovelineLogo.teal)
                    }
                    .padding(.top, pt(2))
                }
            }
        }
        .padding(.top, pt(8))
    }

    /// Shown for an owned paid chapter whose media pack still needs to be downloaded.
    private var downloadCard: some View {
        VStack(alignment: .leading, spacing: pt(8)) {
            Text("CHAPTERS 3–12 DOWNLOAD")
                .font(.system(size: pt(11), weight: .heavy))
                .tracking(pt(3))
                .foregroundStyle(GroovelineLogo.teal)
            if !store.hasVerifiedTransaction {
                Text("Tap UNLOCK (free in TestFlight) or Restore Purchase to verify your download.")
                    .font(.system(size: pt(12), weight: .medium))
                    .foregroundStyle(.white.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
                if let price = store.priceText {
                    Button { Task { await store.buy() } } label: {
                        Text("UNLOCK  ·  \(price)")
                            .font(.system(size: pt(14), weight: .heavy))
                            .tracking(pt(2))
                            .foregroundStyle(.black)
                            .padding(.horizontal, pt(24))
                            .padding(.vertical, pt(10))
                            .background(Capsule().fill(GroovelineLogo.teal))
                    }
                    .disabled(store.busy)
                }
                HStack(spacing: pt(14)) {
                    Button { Task { await store.restore() } } label: {
                        Text("RESTORE PURCHASE")
                            .font(.system(size: pt(11), weight: .heavy))
                            .tracking(pt(1.5))
                            .lineLimit(1)
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    .disabled(store.busy)
                    Text("·")
                        .font(.system(size: pt(11), weight: .bold))
                        .foregroundStyle(.white.opacity(0.35))
                    Button { showRedeemCode = true } label: {
                        Text("REDEEM CODE")
                            .font(.system(size: pt(11), weight: .heavy))
                            .tracking(pt(1.5))
                            .lineLimit(1)
                            .foregroundStyle(GroovelineLogo.teal.opacity(0.9))
                    }
                    .disabled(store.busy)
                }
            } else {
                switch pack.state {
                case .downloading:
                    ProgressView(value: pack.progress)
                        .tint(GroovelineLogo.teal)
                    Text("\(pack.downloadedMB) / \(pack.totalMB) MB  ·  \(pack.completedFiles)/\(pack.totalFiles) files")
                        .font(.system(size: pt(12), weight: .semibold).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.85))
                    Text("Chapter 3 unlocks as soon as its records arrive. Chapters 1–2 work offline.")
                        .font(.system(size: pt(11), weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                        .fixedSize(horizontal: false, vertical: true)
                    Button { Task { @MainActor in pack.pause() } } label: {
                        Text("PAUSE")
                            .font(.system(size: pt(11), weight: .heavy))
                            .tracking(pt(2))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                case .paused:
                    Text("Paused at \(pack.downloadedMB) / \(pack.totalMB) MB. Downloaded files are kept.")
                        .font(.system(size: pt(12), weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                    Button { Task { @MainActor in pack.startDownload(store: store) } } label: {
                        Text("RESUME  ·  \(pack.remainingMB) MB")
                            .font(.system(size: pt(14), weight: .heavy))
                            .tracking(pt(2))
                            .foregroundStyle(.black)
                            .padding(.horizontal, pt(24))
                            .padding(.vertical, pt(11))
                            .background(Capsule().fill(GroovelineLogo.teal))
                    }
                case .failed(let msg):
                    Text(msg)
                        .font(.system(size: pt(12), weight: .medium))
                        .foregroundStyle(Color(Palette.orange))
                        .fixedSize(horizontal: false, vertical: true)
                    Button { Task { @MainActor in pack.startDownload(store: store) } } label: {
                        Text("TRY AGAIN  ·  \(pack.remainingMB) MB")
                            .font(.system(size: pt(14), weight: .heavy))
                            .tracking(pt(2))
                            .foregroundStyle(.black)
                            .padding(.horizontal, pt(24))
                            .padding(.vertical, pt(11))
                            .background(Capsule().fill(GroovelineLogo.teal))
                    }
                case .needed, .ready:
                    Text("One-time ~\(pack.remainingMB) MB download (chapter 3 unlocks first). Chapters 1–2 work offline without it.")
                        .font(.system(size: pt(12), weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                        .fixedSize(horizontal: false, vertical: true)
                    Button { Task { @MainActor in pack.startDownload(store: store) } } label: {
                        Text("DOWNLOAD  ·  \(pack.remainingMB) MB")
                            .font(.system(size: pt(14), weight: .heavy))
                            .tracking(pt(2))
                            .foregroundStyle(.black)
                            .padding(.horizontal, pt(24))
                            .padding(.vertical, pt(11))
                            .background(Capsule().fill(GroovelineLogo.teal))
                    }
                }
            }
        }
        .padding(.top, pt(8))
    }

    /// The offer at the door of chapter 3: one purchase opens the rest of the career.
    private var unlockCard: some View {
        VStack(alignment: .leading, spacing: pt(8)) {
            Text("10 more chapters · 60+ original records · vinyl by ear, drum machine, B2B & 60,000-person festival. One purchase, no ads, no account.")
                .font(.system(size: pt(12), weight: .medium))
                .foregroundStyle(.white.opacity(0.82))
                .fixedSize(horizontal: false, vertical: true)
            if !CareerPack.isBundled {
                Text("Chapters 1–2 work offline. Chapters 3–12 require a one-time ~\(CareerPack.estimatedDownloadMB) MB download after unlocking.")
                    .font(.system(size: pt(11), weight: .medium))
                    .foregroundStyle(.white.opacity(0.58))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let price = store.priceText {
                Button { Task { await store.buy() } } label: {
                    Text("UNLOCK CAREER  ·  \(price)")
                        .font(.system(size: pt(14), weight: .heavy))
                        .tracking(pt(2))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(.black)
                        .padding(.horizontal, pt(24))
                        .padding(.vertical, pt(12))
                        .background(Capsule().fill(GroovelineLogo.teal))
                }
                .disabled(store.busy)
            } else if store.productFailed {
                Text("Can't reach the App Store right now.")
                    .font(.system(size: pt(12), weight: .medium))
                    .foregroundStyle(.white.opacity(0.6))
                Button { Task { await store.loadProduct() } } label: {
                    Text("TRY AGAIN")
                        .font(.system(size: pt(13), weight: .heavy))
                        .tracking(pt(3))
                        .foregroundStyle(.black)
                        .padding(.horizontal, pt(28))
                        .padding(.vertical, pt(10))
                        .background(Capsule().fill(GroovelineLogo.teal))
                }
            } else {
                ProgressView().tint(.white)
            }
            HStack(spacing: pt(14)) {
                Button { Task { await store.restore() } } label: {
                    Text("RESTORE PURCHASE")
                        .font(.system(size: pt(11), weight: .heavy))
                        .tracking(pt(1.5))
                        .lineLimit(1)
                        .foregroundStyle(.white.opacity(0.8))
                }
                .disabled(store.busy)
                Text("·")
                    .font(.system(size: pt(11), weight: .bold))
                    .foregroundStyle(.white.opacity(0.35))
                Button { showRedeemCode = true } label: {
                    Text("REDEEM CODE")
                        .font(.system(size: pt(11), weight: .heavy))
                        .tracking(pt(1.5))
                        .lineLimit(1)
                        .foregroundStyle(GroovelineLogo.teal.opacity(0.9))
                }
                .disabled(store.busy)
            }
            if let message = store.message {
                Text(message)
                    .font(.system(size: pt(11), weight: .medium))
                    .foregroundStyle(Color(Palette.orange))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, pt(8))
    }

    private var backdrop: some View {
        ZStack {
            Color(Palette.night)
            if let art = Art.image("room-bedroom") {
                Image(uiImage: art).resizable().scaledToFill().opacity(0.35)
            }
            LinearGradient(colors: [.black.opacity(0.3), .black.opacity(0.85)], startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
    }

    /// From the first step not done to the end of the chapter; with everything done, from the start.
    private func playOn() {
        let from = nextIndex ?? 0
        let screens = chapter.steps[from...].flatMap { played($0) }
        game.run(screens, home: .chapter(chapter.number))
    }

    /// What a step plays: its screens, and for the MERIDIAN row the opening on the decks too.
    private func played(_ step: ChapterStep) -> [Game.Screen] {
        step.id == "cold-open" ? Opening.wholeScene : step.screens
    }

    private func row(_ step: ChapterStep, index: Int) -> some View {
        let done = game.progress.done(step)
        let open = !paywalled && !needsPack && reached && (!Chapters.locked || index <= (nextIndex ?? chapter.steps.count))
        let isNext = !paywalled && !needsPack && reached && index == nextIndex
        let icon: String
        switch step.kind {
        case .story: icon = "film"
        case .lesson: icon = "slider.horizontal.3"
        case .night: icon = "party.popper.fill"
        }
        let symbol = step.icon ?? icon

        return Button {
            game.run(played(step), home: .chapter(chapter.number))
        } label: {
            HStack(spacing: pt(12)) {
                Image(systemName: open ? symbol : "lock.fill")
                    .font(.system(size: pt(14), weight: .bold))
                    .foregroundStyle(isNext ? Color.black : GroovelineLogo.teal)
                    .frame(width: pt(30), height: pt(30))
                    .background(Circle().fill(isNext ? GroovelineLogo.teal : Color.white.opacity(0.08)))
                VStack(alignment: .leading, spacing: pt(1)) {
                    Text(step.title)
                        .font(.system(size: pt(13), weight: .heavy))
                        .tracking(pt(1.5))
                        .foregroundStyle(.white)
                    Text(step.detail)
                        .font(.system(size: pt(11), weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                }
                Spacer(minLength: pt(6))
                if step.kind == .story {
                    Image(systemName: done ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: pt(15), weight: .bold))
                        .foregroundStyle(done ? GroovelineLogo.teal : Color.white.opacity(0.3))
                } else {
                    let got = game.progress.stars[step.id] ?? 0
                    HStack(spacing: pt(2)) {
                        ForEach(0..<3, id: \.self) { i in
                            Image(systemName: i < got ? "star.fill" : "star")
                                .font(.system(size: pt(12), weight: .bold))
                                .foregroundStyle(i < got ? Color(Palette.orange) : Color.white.opacity(0.25))
                        }
                    }
                }
            }
            .padding(.horizontal, pt(12))
            .padding(.vertical, pt(5))
            .background(RoundedRectangle(cornerRadius: pt(12)).fill(Color.black.opacity(isNext ? 0.7 : 0.5)))
            .overlay(RoundedRectangle(cornerRadius: pt(12)).stroke(isNext ? GroovelineLogo.teal.opacity(0.7) : Color.white.opacity(0.1), lineWidth: 1))
            .opacity(open ? 1 : 0.45)
        }
        .disabled(!open)
    }
}
