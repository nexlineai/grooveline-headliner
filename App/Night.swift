import AVFoundation
import SwiftUI
import HeadlinerCore

// A night: you play for a room and the room answers. No coach, no steps. The crowd's energy
// rises with a fresh record and a clean blend, sags when a record has been on too long, and
// drops fast on a train wreck or dead air. The friends in the room change with it, and Tó says
// what is happening (voice-over, `App/Lessons/night-*.m4a`; he is the one voice that never
// appears on camera). The night ends on the clock; the stars are for the whole night.

/// The nights there are.
struct NightInfo {
    var id: String
    var title: String
    /// Seconds of play.
    var length: Double
    /// The room above the gear, and the records on the decks at the start (nil: the first two).
    var room = "bedroom"
    var records: [String]? = nil
    /// The crate holds the records of this chapter and the ones before.
    var chapter = 1
    /// Mixes needed for three stars.
    var mixesFor3Stars = 1
    /// What the room asks for, and when (share of the night): the record, Tó's line.
    var requests: [NightRequest] = []
    /// When something goes wrong (share of the night), if it does, and what.
    var mishapAt: Double? = nil
    var mishap = Mishap.cable
    /// False on vinyl nights: no SYNC.
    var syncAllowed = true
    /// The most the room can get going: 3 = going nuts; a pub with six people stops at 2.
    var maxMood = 3
    /// When the owner asks to turn it down (share of the night): the on-air fader must come down.
    var turnDownAt: Double? = nil
    /// Things the coach just says at a moment of the night (share, moment of `lines`).
    var remarks: [(at: Double, moment: String)] = []
    /// A room, or radio listeners (the meter shows their number).
    var audience = Audience.room
    /// Who comments, and lines of this night that replace the general ones (by moment).
    var coach = "TÓ"
    var lines: [String: [(voice: String, text: String)]] = [:]
    /// The records you brought (ids): the crate shows only these. nil = the whole chapter.
    var bag: [String]? = nil
    /// Records too big for this slot: one of them on air costs the third star (a warm-up).
    var hot: [String] = []
    /// Where the clock starts (minutes after midnight of the evening before); the night shows 90 minutes.
    var clockStart = 23 * 60
    /// Blends in keys that fight (or pitched apart) drain the room (`Harmony.clash`).
    var judgeKeys = false
    /// An afterhours: the tempo on air must end at or below this, and must not drop more than
    /// 2 BPM within 2 seconds (the room feels the brakes).
    var endBPM: Double? = nil
    /// Your dubplate on a big system: a few seconds after it goes on air its bass booms, and its
    /// low knob has to come down within eight seconds.
    var mixdownCheck = false
    /// A channel fader that is broken in this booth (stuck where the night starts it).
    var deadFader: Int? = nil
    /// The night that is stopped (the burnout): at this share Tó says "home", and a few seconds
    /// later it is over with one star, whatever happened.
    var stopsAt: Double? = nil
    /// A festival field: the room also hears the far speakers this many seconds late.
    var echo: Double = 0
    /// A set that has to climb: the tempo on air must end at or above this for three stars.
    var climbTo: Double? = nil
    /// The encore: three stars need one of these records on air when the night ends.
    var encoreWith: [String] = []
    /// Back to back: the deck the partner plays herself (her record is on air from the start),
    /// and her records for answering yours. A hand on her deck costs energy and the third star.
    var partner: Int? = nil
    var partnerBag: [String] = []
    var partnerStyle = PartnerStyle.helena
    /// The bag is the one packed in THE BAG (chapter 12): its records are the crate, and the
    /// first two are on the decks. Without a packed bag, `records` and `bag` as written.
    var closingSet = false
    /// A record that is always in this night's crate after the bag (MERIDIAN: the white label).
    var lastRecord: String? = nil
    /// After the bag, every other record of the career, newest first (MERIDIAN: your whole collection).
    var wholeCollection = false
    /// The night only counts if it ends on an `encoreWith` record (MERIDIAN: the white label);
    /// otherwise no stars, nothing saved, and the card offers TRY AGAIN (Zé, 18 Nov).
    var mustEnd = false
}

/// What goes wrong in a night: the cable is kicked (the record stops), the needle jumps a groove,
/// the stream drops, a scratched record sticks in one groove until the needle is moved on, or the
/// power goes (both decks stop; a few seconds of silence are nobody's fault).
enum Mishap { case cable, needleSkip, streamDrop, stuckGroove, powerCut, pitchWander, rainRush, partnerCrash }

/// How the DJ on the other deck plays (back to back). Helena: on the phrase, in key, never
/// touches your deck. VEX: his planned set in its own order, in whenever he likes, and he pulls
/// your fader down when he is in.
enum PartnerStyle { case helena, vex }

/// Who the night is for: a room of people, or listeners on the stream.
enum Audience { case room, listeners, field }

struct NightRequest {
    var at: Double
    var record: String
    var voice: String
    var text: String
}

/// Lia's record with no name (chapter 2), played last at MERIDIAN: a dubplate zdB produced in 2007.
/// Kept out of THE BAG and out of free play until MERIDIAN has a star.
enum WhiteLabel {
    static let id = "white-label"
}

enum Nights {
    static let firstParty = NightInfo(id: "first-party", title: "FIRST PARTY", length: 270)
    /// Chapter 2: Rita's garage. Two requests, and the cable.
    static let garageParty = NightInfo(id: "garage-party", title: "RITA'S GARAGE", length: 330, room: "garage",
                                       records: ["telhado", "neon-pluck"], chapter: 2, mixesFor3Stars: 2,
                                       requests: [NightRequest(at: 0.2, record: "maos-no-ar", voice: "garage-req-1", text: "Request! Somebody wants the one with the piano."),
                                                  NightRequest(at: 0.55, record: "squelch", voice: "garage-req-2", text: "Rita wants the acid one. Squelch. It's her garage, play it.")],
                                       mishapAt: 0.75,
                                       // The bedroom friends are not here.
                                       lines: ["clean": [("night-clean-1", "Oh, that was smooth."), ("night-clean-3", "Nobody even noticed the change. That's the idea.")],
                                               "nuts": [("night-nuts-1", "Look at them go!")]])
    /// Chapter 3: a Saturday shift in Lia's shop. Vinyl, no sync, Baptista listening, the needle skips.
    static let saturdayShift = NightInfo(id: "saturday-shift", title: "SATURDAY SHIFT", length: 300, room: "shop",
                                         records: ["varanda", "dubplate"], chapter: 3, mixesFor3Stars: 1,
                                         mishapAt: 0.6, mishap: .needleSkip, syncAllowed: false, coach: "LIA",
                                         lines: ["wait": [("shop-wait", "The shop is yours, kid. Play something.")],
                                                 "start": [("shop-start", "There it is. Keep it going.")],
                                                 "clean": [("shop-clean-1", "Smooth. Nobody heard the join."), ("shop-clean-2", "Baptista nodded. He never nods.")],
                                                 "rough": [("shop-rough", "Bumpy. Listen first, then move.")],
                                                 "dead": [("shop-dead", "Silence in a record shop. The worst sound there is.")],
                                                 "stale": [("shop-stale", "This one's been on long enough. Next.")],
                                                 "slip": [("shop-slip", "It's drifting. Ride the pitch.")],
                                                 "wreck": [("shop-wreck", "Ouch. Horses again.")],
                                                 "clash": [("shop-wreck", "Ouch. Horses again.")],
                                                 "nuts": [("shop-nuts", "Look at them. Dancing between the bins."), ("shop-dance-1", "Even Baptista's foot is tapping.")],
                                                 "cable": [("shop-skip", "The needle jumped! Nudge it back in line.")]])
    /// Chapter 4: a Tuesday in Rui's pub. Six people, vinyl, long blends, "turn it down".
    static let emptyTuesday = NightInfo(id: "empty-tuesday", title: "EMPTY TUESDAY", length: 300, room: "pub",
                                        records: ["flauta", "praia"], chapter: 4, mixesFor3Stars: 2,
                                        syncAllowed: false,
                                        maxMood: 2, turnDownAt: 0.45, remarks: [(at: 0.25, moment: "drunk")],
                                        lines: ["wait": [("pub-wait", "Six people and a barman. Play something.")],
                                                "start": [("pub-start", "Easy start. Good.")],
                                                "clean": [("pub-clean-1", "Smooth. The barman nodded."), ("pub-clean-2", "Two people clapped. In here that's a standing ovation.")],
                                                "rough": [("pub-rough", "Too fast. They noticed.")],
                                                "dead": [("pub-dead", "Silence in a pub. The barman's looking at you.")],
                                                "stale": [("pub-stale", "Same record for a while now. Next.")],
                                                "slip": [("pub-slip", "It's slipping. Nudge it.")],
                                                "wreck": [("pub-wreck", "Ouch. Even the old men heard that.")],
                                                "clash": [("pub-wreck", "Ouch. Even the old men heard that.")],
                                                "nuts": [("pub-nuts", "Six people dancing. It counts.")],
                                                "loud": [("pub-loud", "Rui says turn it down. His pub. Bring your fader down a bit.")],
                                                "loudOk": [("pub-loud-ok", "Thank you. Rui's happy. Rui is never happy.")],
                                                "loudNo": [("pub-loud-no", "He asked twice. Now he's angry. Fader down!")],
                                                "drunk": [("pub-drunk", "That man wants a song we don't have. Smile and nod.")]])
    /// Chapter 5: Thursday on Grooveline Radio. Listeners, not dancers; a request from the chat;
    /// the stream drops once; the jingle helps if it lands on a phrase.
    static let thursdayShow = NightInfo(id: "thursday-show", title: "THURSDAY SHOW", length: 300, room: "studio",
                                        records: ["onda-media", "antena"], chapter: 5, mixesFor3Stars: 2,
                                        requests: [NightRequest(at: 0.3, record: "frequencia", voice: "radio-req-1", text: "The chat wants Frequência. Play it.")],
                                        mishapAt: 0.65, mishap: .streamDrop, audience: .listeners,
                                        lines: ["wait": [("radio-wait", "We're live. Play something!")],
                                                "start": [("radio-start", "And we're on air.")],
                                                "clean": [("radio-clean-1", "Smooth. The chat loves it."), ("radio-clean-2", "Clean mix. Listeners going up.")],
                                                "rough": [("radio-rough", "Bumpy. Two hundred people heard that.")],
                                                "dead": [("radio-dead", "Dead air! On the radio! Play something!")],
                                                "stale": [("radio-stale", "Long one. The chat's getting bored.")],
                                                "slip": [("radio-slip", "It's drifting. Nudge it.")],
                                                "wreck": [("radio-wreck", "Train wreck, live on air. Ouch.")],
                                                "clash": [("radio-wreck", "Train wreck, live on air. Ouch.")],
                                                "nuts": [("radio-nuts", "The chat is going crazy!")],
                                                "requestDone": [("radio-req-done", "Request played. The chat says thank you.")],
                                                "cable": [("radio-drop", "The stream dropped! It's back. Keep going, don't panic.")],
                                                "jingle": [("radio-jingle", "Nice jingle.")]])
    /// Chapter 6: the warm-up at club CAVE, half past midnight. Warm records and two o'clock
    /// records in the bag; the room may dance but should not go nuts yet; a scratched record
    /// sticks; the headliner is late.
    static let caveWarmUp = NightInfo(id: "cave-warm-up", title: "MIDNIGHT AT CAVE", length: 360, room: "cave",
                                      records: ["porta", "fila"], chapter: 6, mixesFor3Stars: 2,
                                      mishapAt: 0.4, mishap: .stuckGroove, syncAllowed: false,
                                      maxMood: 2, remarks: [(at: 0.62, moment: "late")],
                                      lines: ["wait": [("cave-wait", "Thirty people and a smoke machine. Play something.")],
                                              "start": [("cave-start", "Here we go. Easy does it.")],
                                              "clean": [("cave-clean-1", "Smooth. They're staying."), ("cave-clean-2", "Nobody heard the join. Lia's nodding.")],
                                              "rough": [("cave-rough", "Bumpy. Thirty people heard that.")],
                                              "dead": [("cave-dead", "Silence. In a club. Play something!")],
                                              "stale": [("cave-stale", "This one's been on a while. Next.")],
                                              "slip": [("cave-slip", "It's drifting. Nudge it.")],
                                              "wreck": [("cave-wreck", "Ouch. Two kick drums, fighting.")],
                                              "clash": [("cave-clash", "Two basslines. Kill a low.")],
                                              "cable": [("cave-stuck", "The record's stuck! Pick up the needle and move it on!")],
                                              "stuck": [("cave-stuck-2", "Lift the needle! Carry it a little further in.")],
                                              "hot": [("cave-hot", "Whoa. That's a two o'clock record. Leave something for Helena.")],
                                              "late": [("cave-late", "Nuno says Helena's stuck on the bridge. Another half hour. Keep them warm.")]],
                                      bag: ["porta", "estatica", "antena", "onda-media", "fila", "seguranca", "luz-vermelha", "sem-lista", "cave"],
                                      hot: ["seguranca", "luz-vermelha", "sem-lista", "cave"],
                                      clockStart: 30)
    /// Chapter 7: Friday at CAVE, peak time, now the resident. Club players (sync is back), nine
    /// hundred people, records that have to agree in key (and in pitch: the decks have no key
    /// lock), and a power cut.
    static let fridayCave = NightInfo(id: "friday-cave", title: "FRIDAY AT CAVE", length: 360, room: "cavepeak",
                                      records: ["residente", "portao"], chapter: 7, mixesFor3Stars: 3,
                                      mishapAt: 0.55, mishap: .powerCut,
                                      lines: ["wait": [("fri-wait", "Friday. Nine hundred people. Play something!")],
                                              "start": [("fri-start", "Here we go. Peak time.")],
                                              "clean": [("fri-clean-1", "Smooth. The whole cellar felt that."), ("fri-clean-2", "Nobody even blinked. Perfect.")],
                                              "rough": [("fri-rough", "Bumpy. Nine hundred people heard that.")],
                                              "dead": [("fri-dead", "Silence! At peak time! Play!")],
                                              "stale": [("fri-stale", "This one's done. Next.")],
                                              "slip": [("fri-slip", "It's drifting. Nudge it.")],
                                              "wreck": [("fri-wreck", "Ouch. Two kicks fighting.")],
                                              "clash": [("fri-clash", "Two basslines. Kill a low.")],
                                              "nuts": [("fri-nuts", "Look at them! The whole cellar's jumping!")],
                                              "keys": [("fri-keys", "Sour! Those keys fight. Get out of it, or change it.")],
                                              "cable": [("fri-power", "Power cut! It's back, it's back! Restart, quick!")]],
                                      bag: ["residente", "portao", "sinal", "sem-lista", "seguranca", "coro", "cave", "oito-oito"],
                                      clockStart: 2 * 60, judgeKeys: true)
    /// Chapter 7: the afterhours after VEX's guest set, 05:00-06:30. Coro (132) is where he left
    /// it; bring the room down to 122 or below without anyone feeling the brakes.
    static let afterhours = NightInfo(id: "afterhours", title: "AFTERHOURS", length: 360, room: "cave",
                                      records: ["coro", "oito-oito"], chapter: 7, mixesFor3Stars: 2,
                                      maxMood: 2, remarks: [(at: 0.1, moment: "slow")],
                                      lines: ["wait": [("after-wait", "Six a.m. VEX's laptop is off. Play something.")],
                                              "start": [("after-start", "And we're back. Easy now.")],
                                              "clean": [("after-clean-1", "Smooth. They're floating."), ("after-clean-2", "Lovely. Nobody's leaving.")],
                                              "rough": [("after-rough", "Bumpy. Even at six a.m. they heard that.")],
                                              "dead": [("after-dead", "Silence! Don't lose them now!")],
                                              "stale": [("fri-stale", "This one's done. Next.")],
                                              "slip": [("fri-slip", "It's drifting. Nudge it.")],
                                              "wreck": [("fri-wreck", "Ouch. Two kicks fighting.")],
                                              "clash": [("fri-clash", "Two basslines. Kill a low.")],
                                              "brakes": [("after-brakes", "Whoa, the brakes! Slower. A little every bar.")],
                                              "slow": [("after-slow", "It's six in the morning. Bring them down. Slowly.")]],
                                      bag: ["coro", "oito-oito", "manha", "fumo", "residente", "portao"],
                                      clockStart: 5 * 60, endBPM: 122)
    /// Chapter 8: your dubplate at CAVE, one in the morning. The room asks for it; on the big
    /// system its bass booms until its low comes down.
    static let dubplateNight = NightInfo(id: "dubplate-night", title: "DUBPLATE", length: 360, room: "cavepeak",
                                         records: ["sala-de-mistura", "sintetizador"], chapter: 8, mixesFor3Stars: 2,
                                         requests: [NightRequest(at: 0.2, record: "your-dubplate", voice: "dub-req", text: "Now. Play your record. It's in the crate.")],
                                         lines: ["wait": [("dub-wait", "Saturday at CAVE. Your record's in the bag. Play something.")],
                                                 "start": [("fri-start", "Here we go. Peak time.")],
                                                 "clean": [("fri-clean-1", "Smooth. The whole cellar felt that."), ("fri-clean-2", "Nobody even blinked. Perfect.")],
                                                 "rough": [("fri-rough", "Bumpy. Nine hundred people heard that.")],
                                                 "dead": [("fri-dead", "Silence! At peak time! Play!")],
                                                 "stale": [("fri-stale", "This one's done. Next.")],
                                                 "slip": [("fri-slip", "It's drifting. Nudge it.")],
                                                 "wreck": [("fri-wreck", "Ouch. Two kicks fighting.")],
                                                 "clash": [("fri-clash", "Two basslines. Kill a low.")],
                                                 "nuts": [("fri-nuts", "Look at them! The whole cellar's jumping!")],
                                                 "requestDone": [("dub-req-done", "That's your record! They're dancing to your record!")],
                                                 "boom": [("dub-boom", "Your bass is huge on this system. Bring its low down a bit.")],
                                                 "boomOk": [("dub-boom-ok", "Better. Now it sounds like a club record.")],
                                                 "boomNo": [("dub-boom-no", "It's booming. The sound guy is waving at you.")]],
                                         bag: ["sala-de-mistura", "sintetizador", "your-dubplate", "corte", "rejeitado", "primeira-demo"],
                                         clockStart: 60, mixdownCheck: true)
    /// Chapter 9: Joli's club in Berlin, three in the morning. Vinyl, the left fader is dead, and
    /// a turntable's belt starts slipping: its pitch wanders for the rest of the night.
    static let berlinNight = NightInfo(id: "berlin-night", title: "BERLIN", length: 360, room: "berlin",
                                       records: ["berlim", "canal"], chapter: 9, mixesFor3Stars: 2,
                                       mishapAt: 0.35, mishap: .pitchWander, syncAllowed: false,
                                       remarks: [(at: 0.6, moment: "joli")],
                                       lines: ["wait": [("ber-wait", "Berlin, three in the morning. Two hundred people in the dark. Play something.")],
                                               "start": [("cave-start", "Here we go. Easy does it.")],
                                               "clean": [("ber-clean-1", "Smooth. Berlin approves."), ("ber-clean-2", "Nobody heard the join. Joli's nodding.")],
                                               "rough": [("ber-rough", "Bumpy. They heard that.")],
                                               "dead": [("ber-dead", "Silence! In Berlin! Play!")],
                                               "stale": [("fri-stale", "This one's done. Next.")],
                                               "slip": [("ber-slip", "It's drifting again. Ride the pitch.")],
                                               "wreck": [("fri-wreck", "Ouch. Two kicks fighting.")],
                                               "clash": [("fri-clash", "Two basslines. Kill a low.")],
                                               "nuts": [("ber-nuts", "Berlin's going off!")],
                                               "cable": [("ber-wander", "This turntable's belt is slipping. It'll wander all night. Ride the pitch.")],
                                               "joli": [("ber-joli", "Joli's dancing. Joli never dances.")]],
                                       bag: ["berlim", "canal", "oito-milhas", "corte", "residente", "portao", "seguranca", "luz-vermelha"],
                                       clockStart: 3 * 60, deadFader: 0)
    /// Chapter 9: a sunset terrace in Ibiza with Joli's records (the airline lost yours). Keys are
    /// judged; the chains that fit are Praia - Sal - Regresso and Tambor - Fita Gasta - Flauta.
    static let ibizaNight = NightInfo(id: "ibiza-night", title: "IBIZA SUNSET", length: 360, room: "ibiza",
                                      records: ["sal", "regresso"], chapter: 9, mixesFor3Stars: 2,
                                      remarks: [(at: 0.15, moment: "bag")],
                                      lines: ["wait": [("ibz-wait", "Ibiza, sunset. A hundred and fifty people and the sea. Play something.")],
                                              "start": [("cave-start", "Here we go. Easy does it.")],
                                              "clean": [("ibz-clean-1", "Smooth. The sun's going down right on time."), ("fri-clean-2", "Nobody even blinked. Perfect.")],
                                              "rough": [("ibz-rough", "Bumpy. The terrace heard that.")],
                                              "dead": [("ibz-dead", "Silence! At sunset! Play!")],
                                              "stale": [("fri-stale", "This one's done. Next.")],
                                              "slip": [("fri-slip", "It's drifting. Nudge it.")],
                                              "wreck": [("fri-wreck", "Ouch. Two kicks fighting.")],
                                              "clash": [("fri-clash", "Two basslines. Kill a low.")],
                                              "nuts": [("ibz-nuts", "The whole terrace is jumping!")],
                                              "keys": [("ibz-keys", "Sour! Those two don't fit. Cut on the phrase.")],
                                              "bag": [("ibz-bag", "Joli's records. Read the sleeves: the keys are on them.")]],
                                      bag: ["sal", "regresso", "corte", "sintetizador", "sala-de-mistura", "rejeitado", "primeira-demo", "fita-gasta"],
                                      clockStart: 20 * 60, judgeKeys: true)
    /// Chapter 9: the burnout. The fortieth night in forty days, vinyl, a belt that wanders, and
    /// Tó stops it halfway (one star, whatever happens: the night the career has to pause).
    static let burnout = NightInfo(id: "burnout", title: "BURNOUT", length: 360, room: "berlin",
                                   records: ["oito-milhas", "berlim"], chapter: 9, mixesFor3Stars: 2,
                                   mishapAt: 0.2, mishap: .pitchWander, syncAllowed: false, maxMood: 2,
                                   remarks: [(at: 0.1, moment: "tired"), (at: 0.32, moment: "tired2")],
                                   lines: ["wait": [("burn-wait", "Another night, another city. Do you even remember which one?")],
                                           "start": [("cave-start", "Here we go. Easy does it.")],
                                           "clean": [("fri-clean-2", "Nobody even blinked. Perfect.")],
                                           "rough": [("burn-rough", "Your hands are shaking.")],
                                           "dead": [("burn-dead", "Hey. Hey! You stopped.")],
                                           "stale": [("fri-stale", "This one's done. Next.")],
                                           "slip": [("burn-slip", "It's drifting, and you're not catching it.")],
                                           "wreck": [("fri-wreck", "Ouch. Two kicks fighting.")],
                                           "clash": [("fri-clash", "Two basslines. Kill a low.")],
                                           "cable": [("burn-wander", "Even the turntables are tired tonight.")],
                                           "tired": [("burn-tired", "You look terrible. When did you last sleep?")],
                                           "tired2": [("burn-tired-2", "Forty nights in a row. The crowd can tell.")],
                                           "home": [("burn-home", "That's it. We're stopping. I'm taking you home.")]],
                                   bag: ["oito-milhas", "berlim", "cansaco", "canal", "residente", "coro"],
                                   clockStart: 4 * 60 + 30, stopsAt: 0.5)
    /// Chapter 10: the sunset slot on a festival main stage. The far speakers come back late
    /// (an echo in the room, not in the headphones), the set has to climb from 118 to 126 by the
    /// end, and the generator fails once.
    static let sunsetSlot = NightInfo(id: "sunset-slot", title: "SUNSET SLOT", length: 360, room: "festival",
                                      records: ["por-do-sol", "chuva"], chapter: 10, mixesFor3Stars: 3,
                                      mishapAt: 0.55, mishap: .powerCut,
                                      remarks: [(at: 0.1, moment: "climb")],
                                      lines: ["wait": [("fest-wait", "Thousands of people and the sun going down. Play something.")],
                                              "start": [("cave-start", "Here we go. Easy does it.")],
                                              "clean": [("fest-clean-1", "Smooth. The whole field felt that."), ("fri-clean-2", "Nobody even blinked. Perfect.")],
                                              "rough": [("fest-rough", "Bumpy. Ten thousand people heard that.")],
                                              "dead": [("fest-dead", "Silence! On a main stage! Play!")],
                                              "stale": [("fri-stale", "This one's done. Next.")],
                                              "slip": [("fest-slip", "It's drifting. Listen to the monitors, not the echo.")],
                                              "wreck": [("fri-wreck", "Ouch. Two kicks fighting.")],
                                              "clash": [("fri-clash", "Two basslines. Kill a low.")],
                                              "nuts": [("fest-nuts", "Look at them! Hands in the air, all the way to the back!")],
                                              "cable": [("fest-generator", "The generator! Hold on... it's back! Go, go!")],
                                              "climb": [("fest-climb", "Sunset slot. Start slow, end at a hundred and twenty six. Take them up.")]],
                                      bag: ["por-do-sol", "chuva", "floresta", "tenda", "encore", "palco-principal", "canal", "regresso"],
                                      clockStart: 19 * 60, echo: 0.12, climbTo: 126)
    /// Chapter 10: a 3 pm slot, two hundred people on a field made for twenty thousand. The meter
    /// counts people: good mixing brings them over from the other stages.
    static let threePM = NightInfo(id: "three-pm", title: "3 PM", length: 360, room: "field",
                                   records: ["floresta", "tenda"], chapter: 10, mixesFor3Stars: 2, audience: .field,
                                   lines: ["wait": [("pm-wait", "Three in the afternoon. Two hundred people and a lot of grass. Play something.")],
                                           "start": [("cave-start", "Here we go. Easy does it.")],
                                           "clean": [("pm-clean", "Smooth. People are walking over from the other stage."), ("fri-clean-2", "Nobody even blinked. Perfect.")],
                                           "rough": [("pm-rough", "Bumpy. The few who are here heard that.")],
                                           "dead": [("pm-dead", "Silence on a festival stage. They'll go to the food trucks.")],
                                           "stale": [("fri-stale", "This one's done. Next.")],
                                           "slip": [("fri-slip", "It's drifting. Nudge it.")],
                                           "wreck": [("fri-wreck", "Ouch. Two kicks fighting.")],
                                           "clash": [("fri-clash", "Two basslines. Kill a low.")],
                                           "nuts": [("pm-nuts", "Look! The whole field is coming over!")]],
                                   bag: ["floresta", "tenda", "por-do-sol", "chuva", "encore", "palco-principal", "sal", "regresso"],
                                   clockStart: 15 * 60)
    /// Chapter 10: a tent at night; at a third of the set the sky opens and everyone outside
    /// runs in (the room gets a big lift).
    static let tentRain = NightInfo(id: "tent-rain", title: "THE TENT", length: 360, room: "tent",
                                    records: ["tenda", "chuva"], chapter: 10, mixesFor3Stars: 2,
                                    mishapAt: 0.35, mishap: .rainRush,
                                    lines: ["wait": [("tent-wait", "A tent, a festival, and the sky is turning black. Play something.")],
                                            "start": [("cave-start", "Here we go. Easy does it.")],
                                            "clean": [("tent-clean", "Smooth. Even the wet ones are dancing."), ("fri-clean-2", "Nobody even blinked. Perfect.")],
                                            "rough": [("fri-rough", "Bumpy. Nine hundred people heard that.")],
                                            "dead": [("fri-dead", "Silence! At peak time! Play!")],
                                            "stale": [("fri-stale", "This one's done. Next.")],
                                            "slip": [("fri-slip", "It's drifting. Nudge it.")],
                                            "wreck": [("fri-wreck", "Ouch. Two kicks fighting.")],
                                            "clash": [("fri-clash", "Two basslines. Kill a low.")],
                                            "nuts": [("tent-nuts", "The tent is shaking!")],
                                            "cable": [("tent-rain", "It's pouring! Everyone's running into the tent!")]],
                                    bag: ["chuva", "por-do-sol", "floresta", "tenda", "encore", "palco-principal", "oito-milhas", "berlim"],
                                    clockStart: 22 * 60)
    /// Chapter 10's last night: the forest stage. Late in the set the crowd calls for an encore,
    /// and the night has to end on a big record (Encore or Palco Principal) for three stars.
    static let forestStage = NightInfo(id: "forest-stage", title: "FOREST STAGE", length: 360, room: "forest",
                                       records: ["floresta", "palco-principal"], chapter: 10, mixesFor3Stars: 3,
                                       remarks: [(at: 0.85, moment: "encore")],
                                       lines: ["wait": [("forest-wait", "The forest stage. Lasers in the trees. Play something.")],
                                               "start": [("cave-start", "Here we go. Easy does it.")],
                                               "clean": [("forest-clean", "Smooth. Even the trees are dancing."), ("fri-clean-2", "Nobody even blinked. Perfect.")],
                                               "rough": [("fri-rough", "Bumpy. Nine hundred people heard that.")],
                                               "dead": [("fri-dead", "Silence! At peak time! Play!")],
                                               "stale": [("fri-stale", "This one's done. Next.")],
                                               "slip": [("fest-slip", "It's drifting. Listen to the monitors, not the echo.")],
                                               "wreck": [("fri-wreck", "Ouch. Two kicks fighting.")],
                                               "clash": [("fri-clash", "Two basslines. Kill a low.")],
                                               "nuts": [("fest-nuts", "Look at them! Hands in the air, all the way to the back!")],
                                               "encore": [("forest-encore", "Listen to them! They want an encore. Finish on your biggest record.")]],
                                       bag: ["floresta", "por-do-sol", "tenda", "chuva", "encore", "palco-principal", "berlim", "canal"],
                                       clockStart: 23 * 60, echo: 0.1, encoreWith: ["encore", "palco-principal"])
    /// Chapter 11: back to back with Helena on a party boat on the river at sunset. The left deck
    /// is hers and she plays it herself: answer her record (keys count), bring yours in, and when
    /// she answers yours, take yours out. A hand on her deck costs energy and the third star.
    /// Both bags sit around 2B at ~122 BPM so every record has an answer in the other bag
    /// (yours: Tambor 3B, Garage Door 2A, Terraço 1B, Chuva 3A, Primeira Demo 5B, Dubplate 12B;
    /// traps Saturday Job 8A, Tabla 7A at 126).
    static let boatParty = NightInfo(id: "boat-party", title: "BOAT PARTY", length: 360, room: "boat",
                                     records: ["barco", "tambor"], chapter: 11, mixesFor3Stars: 3,
                                     lines: ["start": [("boat-start", "Helena's on. Listen to her record, then answer it.")],
                                             "answer": [("boat-answer", "Helena's answering you. When her bass comes in, take yours out.")],
                                             "clean": [("boat-clean", "Smooth. Even the captain is dancing."), ("fri-clean-2", "Nobody even blinked. Perfect.")],
                                             "rough": [("boat-rough", "Bumpy. The whole boat felt that.")],
                                             "dead": [("boat-dead", "Silence on the river! Play something!")],
                                             "stale": [("fri-stale", "This one's done. Next.")],
                                             "slip": [("fri-slip", "It's drifting. Nudge it.")],
                                             "wreck": [("fri-wreck", "Ouch. Two kicks fighting.")],
                                             "clash": [("fri-clash", "Two basslines. Kill a low.")],
                                             "keys": [("fri-keys", "Sour! Those keys fight. Get out of it, or change it.")],
                                             "nuts": [("boat-nuts", "The whole boat is jumping! Hold on to something!")]],
                                     bag: ["tambor", "canal", "por-do-sol", "vibrafone", "tabla", "acordeao", "floresta", "tenda"],
                                     clockStart: 19 * 60 + 30, judgeKeys: true,
                                     partner: 0, partnerBag: ["barco", "fita-gasta", "telhado", "neon-pluck", "manha", "regresso", "saturday-job", "estatica", "primeira-demo"])
    /// Chapter 11's last night: VEX B2B at CAVE. Dani has the left deck and his planned set: his
    /// records in their own order (out of your key), in whenever he likes, half a phrase off, and
    /// he pulls your fader down when he is in. Pushing it back up is a fight the room sees (no
    /// third star). At 60 % his laptop dies, he walks off, and both decks are yours.
    static let vexB2B = NightInfo(id: "vex-b2b", title: "VEX B2B", length: 360, room: "cavepeak",
                                  records: ["palco-principal", "tabla"], chapter: 11, mixesFor3Stars: 3,
                                  mishapAt: 0.6, mishap: .partnerCrash,
                                  lines: ["start": [("vex-start", "Your name's on the poster, under his. Whatever he does, keep the room.")],
                                          "answer": [("vex-answer", "Here he comes.")],
                                          "stolen": [("vex-stolen", "He pulled your fader down! Don't fight him. Not in front of them.")],
                                          "fight": [("vex-fight", "Two DJs fighting over a fader. The whole room saw that.")],
                                          "hands": [("vex-hands", "Leave his deck alone. Don't sink to his level.")],
                                          "cable": [("vex-crash", "His laptop just died! He's walking off. It's all yours. Play!")],
                                          "clean": [("vex-clean", "That's how it's done. Show him."), ("fri-clean-2", "Nobody even blinked. Perfect.")],
                                          "rough": [("fri-rough", "Bumpy. Nine hundred people heard that.")],
                                          "dead": [("fri-dead", "Silence! At peak time! Play!")],
                                          "stale": [("fri-stale", "This one's done. Next.")],
                                          "slip": [("fri-slip", "It's drifting. Nudge it.")],
                                          "wreck": [("fri-wreck", "Ouch. Two kicks fighting.")],
                                          "clash": [("fri-clash", "Two basslines. Kill a low.")],
                                          "keys": [("vex-keys", "Sour! His set doesn't care about your key. Keep it short, cut on the phrase.")],
                                          "nuts": [("vex-nuts", "Listen to them! They're chanting your name, not his!")]],
                                  bag: ["tabla", "acordeao", "vibrafone", "cravo", "sala-de-mistura", "canal", "floresta", "tenda"],
                                  clockStart: 2 * 60, judgeKeys: true,
                                  partner: 0, partnerBag: ["palco-principal", "coro", "residente", "oito-milhas", "encore", "portao"],
                                  partnerStyle: .vex)
    /// Chapter 12: the night before MERIDIAN, in the old bedroom, everyone there. The closing set
    /// once, on vinyl, from the bag you packed; halfway through the needle skips.
    static let nightBefore = NightInfo(id: "night-before", title: "THE NIGHT BEFORE", length: 360, room: "bedroom",
                                       records: ["bastidores", "holofote"], chapter: 12, mixesFor3Stars: 3,
                                       mishapAt: 0.5, mishap: .needleSkip, syncAllowed: false,
                                       lines: ["start": [("before-start", "Your closing set, in your old room. Play it like it's sixty thousand.")],
                                               "clean": [("before-clean", "Sara's dancing on the bed again!"), ("night-clean-3", "Nobody even noticed the change. That's the idea.")],
                                               "nuts": [("before-nuts", "Mira switched on the old lamp! Look at them!")],
                                               "dead": [("before-dead", "Hey! Silence! Even in here!")],
                                               "cable": [("before-skip", "It skipped! Like Lia said: nudge it.")],
                                               "keys": [("fri-keys", "Sour! Those keys fight. Get out of it, or change it.")]],
                                       bag: ["bastidores", "holofote", "meridiano", "ponte", "especiaria", "nove-anos"],
                                       clockStart: 22 * 60, judgeKeys: true, closingSet: true)
    /// Chapter 12, the finale: MERIDIAN's main stage, the closing set. The bag you packed, on
    /// vinyl, sixty thousand people; the needle skips, and this time you know what to do.
    /// After the closer, the white label (zdB's 2007 dubplate): three stars need it on air at the end.
    static let meridian = NightInfo(id: "meridian", title: "MERIDIAN", length: 540, room: "meridian",
                                    records: ["bastidores", "holofote"], chapter: 12, mixesFor3Stars: 5,
                                    mishapAt: 0.4, mishap: .needleSkip, syncAllowed: false,
                                    remarks: [(at: 0.8, moment: "closer")],
                                    lines: ["wait": [("meridian-wait", "Sixty thousand people. The lights just went down. It's yours.")],
                                            "start": [("meridian-start", "Here we go. Nine years for this. Easy does it.")],
                                            "clean": [("meridian-clean", "Smooth. Sixty thousand people, and nobody heard the join."), ("fri-clean-2", "Nobody even blinked. Perfect.")],
                                            "rough": [("meridian-rough", "Bumpy. Sixty thousand people heard that.")],
                                            "dead": [("fest-dead", "Silence! On a main stage! Play!")],
                                            "stale": [("fri-stale", "This one's done. Next.")],
                                            "wreck": [("fri-wreck", "Ouch. Two kicks fighting.")],
                                            "clash": [("fri-clash", "Two basslines. Kill a low.")],
                                            "nuts": [("meridian-nuts", "Look at Mira's lights! All the way to the bridge!")],
                                            "cable": [("meridian-skip", "It skipped! Up here, in front of everyone. Nudge it. You know how.")],
                                            "keys": [("fri-keys", "Sour! Those keys fight. Get out of it, or change it.")],
                                            "closer": [("meridian-closer", "Now the one with no name. Lia's record. You know why.")]],
                                    bag: ["bastidores", "holofote", "meridiano", "ponte", "especiaria", "nove-anos"],
                                    clockStart: 23 * 60 + 30, judgeKeys: true, encoreWith: [WhiteLabel.id], closingSet: true,
                                    lastRecord: WhiteLabel.id, wholeCollection: true, mustEnd: true)
    static let all = [firstParty, garageParty, saturdayShift, emptyTuesday, thursdayShow, caveWarmUp, fridayCave, afterhours, dubplateNight, berlinNight, ibizaNight, burnout, sunsetSlot, threePM, tentRain, forestStage, boatParty, vexB2B, nightBefore, meridian]
    static func find(_ id: String) -> NightInfo? { all.first { $0.id == id } }
}

final class NightRunner: ObservableObject {
    let title: String
    /// Seconds of play, from the first record to the end of the night.
    let length: Double
    private let info: NightInfo
    private var nextRequest = 0
    private var pending: NightRequest?
    private var requestsMet = 0
    private var mishapDue = false
    private var mishapDone = false
    private var nextRemark = 0
    private var turnDownAsked = false
    private var turnDownBy: Double?
    private var jinglesSeen: Int?
    private var lastJingleBonus = -100.0
    /// The record last on air, and whether a record too big for the slot was played.
    private var lastOnAirRecord: String?
    private var hotPlayed = false
    /// Seconds the room has been hearing a stuck groove.
    private var stuckRun = 0.0
    /// Seconds of a blend in keys that fight, now and in all; after a power cut, until when the
    /// silence does not count.
    private var keyClashRun = 0.0
    private var sourTime = 0.0
    private var graceUntil = -1.0
    /// Afterhours: the tempo on air two seconds ago, and the last tempo heard.
    private var bpmAnchor: (time: Double, bpm: Double)?
    private var lastBPM = 0.0
    /// The burnout: when the night is stopped (clock), once Tó has said so.
    private var stopAt: Double?
    /// Your dubplate: when it went on air, whether the boom was called, and by when to fix it.
    private var plateOnAirAt: Double?
    private var boomAsked = false
    private var boomBy: Double?
    /// Back to back: hands put on her deck, and her answers, seen so far.
    private var stepOnsSeen = 0
    private var answersSeen = 0
    private var stealsSeen = 0
    private var fightsSeen = 0

    /// Listeners on the stream, from the energy (radio nights).
    var listeners: Int { Int((40 + energyShown * 1260).rounded()) }
    /// People in front of a festival stage, from the energy (a 3 pm slot starts with two hundred).
    var people: Int { Int((200 + max(0, energyShown - 0.3) / 0.7 * 4800).rounded()) }
    var audience: Audience { info.audience }

    @Published private(set) var energyShown = 0.3
    /// 0 waiting, 1 nodding, 2 dancing, 3 going nuts.
    @Published private(set) var mood = 0
    @Published private(set) var clock = "23:00"
    @Published private(set) var comment = ""
    @Published private(set) var commentBy = ""
    /// Set when the night is over: 1 to 3.
    @Published private(set) var stars: Int?
    /// Set when a `mustEnd` night did not end on its record: why it does not count.
    @Published private(set) var missed: String?
    private(set) var summary = ""

    private var energy = 0.3
    private var began = false
    private var now = 0.0
    private var elapsed = 0.0
    private var energySum = 0.0
    private var onAir: Int?
    private var soloAge = 0.0
    private var toldStale = false
    private var blendTime = 0.0
    private var blendQuality = 0.0
    private var transitions = 0
    private var deadAir = 0.0
    private var deadAirRun = 0.0
    private var wreck = 0.0
    private var clashRun = 0.0
    private var driftRun = 0.0
    private var commentUntil = 0.0
    private var quietUntil = 0.0
    private var shownAt = -1.0

    static let moods = ["WAITING", "NODDING", "DANCING", "GOING NUTS"]

    init(info: NightInfo, length: Double) {
        self.info = info
        self.title = info.title
        self.length = length
        clock = Self.clockText(info.clockStart)
    }

    private static func clockText(_ minutes: Int) -> String {
        String(format: "%02d:%02d", (minutes / 60) % 24, minutes % 60)
    }

    /// True once, when somebody has just kicked the cable: the record on air must stop.
    func takeMishap() -> Bool {
        guard mishapDue else { return false }
        mishapDue = false
        return true
    }

    /// What Tó can say, by moment; where there are several, they take turns.
    private static let lines: [String: [(voice: String, text: String)]] = [
        "wait": [("night-wait", "Whenever you're ready. Press play.")],
        "start": [("night-start", "Finally! Here we go.")],
        "clean": [("night-clean-1", "Oh, that was smooth."),
                  ("night-clean-2", "Sara loves this one!"),
                  ("night-clean-3", "Nobody even noticed the change. That's the idea.")],
        "rough": [("night-rough", "Rough landing. But we're in.")],
        "dead": [("night-dead-1", "Dead air! Play something, quick!"),
                 ("night-dead-2", "Hello? Is it broken?")],
        "stale": [("night-stale", "They know this one by heart now. Next record.")],
        "slip": [("night-slip", "It's slipping. Nudge it back.")],
        "wreck": [("night-wreck", "Ouch. Train wreck.")],
        "clash": [("night-clash", "Two basslines. Kill one of the lows.")],
        "nuts": [("night-nuts-1", "Look at them go!"),
                 ("night-nuts-2", "Mira is dancing on the bed. Mira never dances!")],
        "requestDone": [("garage-req-done", "Request played. They love you.")],
        "cable": [("garage-cable", "Somebody kicked the cable! Get it back, quick!")],
    ]
    private var turn: [String: Int] = [:]
    private var voice: AVAudioPlayer?

    /// Tó is talking (the music steps back a little).
    var speaking: Bool { voice?.isPlaying ?? false }

    func stop() {
        voice?.stop()
        voice = nil
    }

    private func say(_ moment: String, urgent: Bool = false) {
        guard urgent || now >= quietUntil, let options = info.lines[moment] ?? Self.lines[moment], !options.isEmpty else { return }
        let n = turn[moment, default: 0]
        turn[moment] = n + 1
        speak(options[n % options.count])
    }

    private func speak(_ line: (voice: String, text: String), by who: String? = nil) {
        commentBy = who ?? info.coach
        comment = line.text
        var seconds = 3.0
        if let url = Media.url(forResource: line.voice, withExtension: "m4a", subdirectory: "Lessons"),
           let player = try? AVAudioPlayer(contentsOf: url) {
            voice?.stop()
            voice = player
            player.play()
            seconds = max(seconds, player.duration + 0.8)
        }
        commentUntil = now + seconds
        quietUntil = now + seconds + 4
    }

    /// Called every frame with what the room hears: nothing, one record, or two, and for two,
    /// how well they sit together. `lead` is the louder deck. `stuck`: the room hears a record
    /// stuck in one groove.
    func update(dt: Double, state: MixReading.State, quality: Double, bassClash: Bool, lead: Int, onAirRecord: String?, channel: [Double],
                jingles: Int, beat: Double, stuck: Bool = false, keyClash: Bool = false, onAirBPM: Double = 0,
                lowOnAir: Double = 0.5, stepOns: Int = 0, partnerAnswers: Int = 0, partnerSteals: Int = 0,
                partnerFights: Int = 0) {
        guard stars == nil else { return }
        // Back to back: a hand on her deck (refused) costs a little, and she says so at once.
        if stepOns > stepOnsSeen {
            stepOnsSeen = stepOns
            energy = max(0, energy - 0.05)
            if info.partnerStyle == .vex {
                say("hands", urgent: true)
            } else {
                speak((Lessons.handsOff.voice, Lessons.handsOff.text), by: "HELENA")
            }
        }
        // She starts an answer to your record: Tó tells you what comes next.
        if partnerAnswers > answersSeen {
            answersSeen = partnerAnswers
            say("answer", urgent: true)
        }
        // VEX grabs your fader; pushing it back up in front of the room is a fight.
        if partnerSteals > stealsSeen {
            stealsSeen = partnerSteals
            say("stolen", urgent: true)
        }
        if partnerFights > fightsSeen {
            fightsSeen = partnerFights
            energy = max(0, energy - 0.08)
            say("fight", urgent: true)
        }
        // Requests and the cable come at their moment of the night, and cannot wait for silence.
        if began {
            let share = elapsed / length
            // A record too big for the slot (a warm-up playing the headliner's records).
            if let id = onAirRecord, id != lastOnAirRecord {
                lastOnAirRecord = id
                if info.hot.contains(id) && !hotPlayed {
                    hotPlayed = true
                    say("hot", urgent: true)
                }
            }
            if nextRequest < info.requests.count && share >= info.requests[nextRequest].at && pending == nil {
                let request = info.requests[nextRequest]
                nextRequest += 1
                if onAirRecord != request.record {
                    pending = request
                    speak((request.voice, request.text))
                } else {
                    requestsMet += 1 // already playing it
                }
            }
            if let request = pending, onAirRecord == request.record {
                pending = nil
                requestsMet += 1
                energy = min(1, energy + 0.12)
                say("requestDone", urgent: true)
            }
            // Your dubplate on a big system: the bass booms; its low knob must come down.
            if info.mixdownCheck {
                if onAirRecord == "your-dubplate" && plateOnAirAt == nil { plateOnAirAt = now }
                if let at = plateOnAirAt, !boomAsked, now - at > 5, onAirRecord == "your-dubplate" {
                    boomAsked = true
                    boomBy = now + 8
                    say("boom", urgent: true)
                }
                if let by = boomBy {
                    if onAirRecord == "your-dubplate" && lowOnAir <= 0.35 {
                        boomBy = nil
                        energy = min(1, energy + 0.05)
                        say("boomOk", urgent: true)
                    } else if now > by {
                        boomBy = nil
                        energy = max(0, energy - 0.12)
                        say("boomNo", urgent: true)
                    }
                }
            }
            if nextRemark < info.remarks.count && share >= info.remarks[nextRemark].at {
                say(info.remarks[nextRemark].moment, urgent: true)
                nextRemark += 1
            }
            // A jingle between two phrases sounds like a real station: a small lift, once a minute.
            let seen = jinglesSeen ?? jingles
            jinglesSeen = jingles
            if jingles > seen {
                var into = beat.truncatingRemainder(dividingBy: Lessons.phrase)
                if into < 0 { into += Lessons.phrase }
                if min(into, Lessons.phrase - into) <= 4 && now - lastJingleBonus > 60 && state != .silence {
                    lastJingleBonus = now
                    energy = min(1, energy + 0.04)
                    say("jingle")
                }
            }
            // The owner wants it quieter: the fader on air has to come down within eight seconds.
            if let at = info.turnDownAt, !turnDownAsked, share >= at, state != .silence {
                turnDownAsked = true
                turnDownBy = now + 8
                say("loud", urgent: true)
            }
            if let by = turnDownBy, lead < channel.count {
                if channel[lead] < 0.6 {
                    turnDownBy = nil
                    energy = min(1, energy + 0.05)
                    say("loudOk", urgent: true)
                } else if now > by {
                    turnDownBy = nil
                    energy = max(0, energy - 0.12)
                    say("loudNo", urgent: true)
                }
            }
            if let at = info.mishapAt, !mishapDone, share >= at, state != .silence {
                mishapDone = true
                mishapDue = true
                if info.mishap == .streamDrop { energy = max(0, energy - 0.1) } // listeners leave
                if info.mishap == .powerCut { graceUntil = now + 6 }
                if info.mishap == .rainRush { energy = min(1, energy + 0.15) } // everybody runs into the tent
                say("cable", urgent: true)
            }
        }
        now += dt
        if !comment.isEmpty && now > commentUntil { comment = "" }
        if !began {
            if state == .silence {
                if now > 5 { say("wait") }
                return
            }
            began = true
            say("start")
        }
        elapsed += dt

        var rate = 0.0
        switch state {
        case .silence where now < graceUntil:
            break // the power is coming back: nobody's fault
        case .silence:
            rate = -0.12
            deadAir += dt
            deadAirRun += dt
            blendTime = 0
            blendQuality = 0
            if deadAirRun > 1.5 { say("dead") }
        case .solo:
            deadAirRun = 0
            clashRun = 0
            driftRun = 0
            if let was = onAir, was != lead {
                // The other record has taken over.
                transitions += 1
                soloAge = 0
                toldStale = false
                let clean = blendTime >= 4 && blendQuality / max(0.01, blendTime) >= 0.6
                energy += clean ? 0.1 : 0.02
                say(clean ? "clean" : "rough")
            }
            blendTime = 0
            blendQuality = 0
            onAir = lead
            soloAge += dt
            if soloAge >= 80 {
                rate = -0.012 // they have heard this one
                if soloAge > 100 && !toldStale {
                    toldStale = true
                    say("stale")
                }
            } else {
                rate = energy < 0.6 ? 0.008 : -0.004 // one record gets a room dancing, not screaming
            }
        case .blend:
            deadAirRun = 0
            blendTime += dt
            blendQuality += quality * dt
            if quality > 0.85 {
                rate = 0.012
                driftRun = 0
            } else if quality > 0.6 {
                rate = 0.004
                driftRun = 0
            } else if quality > 0.3 {
                rate = -0.03
                driftRun += dt
                if driftRun > 3 { say("slip") }
            } else {
                rate = -0.09
                wreck += dt
                say("wreck")
            }
            if bassClash {
                clashRun += dt
                if clashRun > 6 { say("clash") }
            } else {
                clashRun = 0
            }
        }
        // The same groove over and over: the room notices fast.
        if stuck {
            rate = -0.1
            stuckRun += dt
            if stuckRun > 6 { say("stuck") }
        } else {
            stuckRun = 0
        }
        // Keys that fight: a few seconds pass for a quick cut, then the room winces.
        if keyClash && state == .blend {
            keyClashRun += dt
            if keyClashRun > 3 {
                rate -= 0.03
                sourTime += dt
                say("keys")
            }
        } else {
            keyClashRun = 0
        }
        // Afterhours: the tempo may only come down gently.
        if info.endBPM != nil, state != .silence {
            if let a = bpmAnchor, now - a.time < 2 {
                if a.bpm - onAirBPM > 2 {
                    energy = max(0, energy - 0.06)
                    say("brakes", urgent: true)
                    bpmAnchor = (now, onAirBPM)
                }
            } else {
                bpmAnchor = (now, onAirBPM)
            }
        }
        if state != .silence { lastBPM = onAirBPM }
        // A small room only gets so wild.
        let cap = [0.24, 0.48, 0.75, 1.0][min(3, max(0, info.maxMood))]
        energy = min(cap, max(0, energy + rate * dt))
        // Store screenshots only: `-shotEnergy 0.68` holds the crowd at that level (CI has nobody mixing).
        // Store clips: with `-shotLiftAt 9` the room dances (0.7) until that second of the night and goes
        // nuts after it, so Tó's own "nuts" line comes on camera (the start line's quiet is over by then).
        let shotEnergy = UserDefaults.standard.double(forKey: "shotEnergy")
        let shotLiftAt = UserDefaults.standard.double(forKey: "shotLiftAt")
        if shotEnergy > 0 { energy = min(cap, shotLiftAt > 0 && elapsed < shotLiftAt ? min(shotEnergy, 0.7) : shotEnergy) }
        energySum += energy * dt

        // The mood follows the energy, with a little slack so it does not flicker at an edge.
        let edges = [0.22, 0.5, 0.78]
        var level = mood
        while level < 3 && energy > edges[level] + 0.03 { level += 1 }
        while level > 0 && energy < edges[level - 1] - 0.03 { level -= 1 }
        if level != mood {
            if level == 3 { say("nuts") }
            mood = level
        }

        if elapsed - shownAt >= 0.25 {
            shownAt = elapsed
            energyShown = energy
            // The night shows ninety minutes (from eleven to half past midnight, unless it starts later).
            let text = Self.clockText(info.clockStart + Int(min(1, elapsed / length) * 90))
            if text != clock { clock = text }
        }
        // The burnout: Tó stops the night halfway.
        if let at = info.stopsAt, stopAt == nil, elapsed >= length * at {
            stopAt = now + 5
            say("home", urgent: true)
        }
        if let at = stopAt, now >= at {
            finish(stopped: true)
            return
        }
        if elapsed >= length { finish() }
    }

    private func finish(stopped: Bool = false) {
        if stopped {
            stop()
            summary = "You stopped halfway.   ·   Tó took you home."
            comment = ""
            stars = 1
            return
        }
        let crowd = energySum / max(1, elapsed)
        let earned: Int
        let allRequests = requestsMet >= info.requests.count
        // A small room tops out lower, so it needs less for three stars.
        let need = info.maxMood >= 3 ? 0.6 : 0.5
        let broughtDown = info.endBPM.map { lastBPM <= $0 + 0.5 } ?? true
        let climbed = info.climbTo.map { lastBPM >= $0 - 0.5 } ?? true
        let encored = info.encoreWith.isEmpty || (lastOnAirRecord.map { info.encoreWith.contains($0) } ?? false)
        let handsOff = info.partner == nil || (stepOnsSeen == 0 && fightsSeen == 0)
        if crowd >= need && transitions >= info.mixesFor3Stars && deadAir < 3 && wreck < 4 && allRequests && !hotPlayed && broughtDown && climbed && encored && handsOff {
            earned = 3
        } else if crowd >= 0.42 && transitions >= 1 {
            earned = 2
        } else {
            earned = 1
        }
        let mixes = transitions == 1 ? "1 mix" : "\(transitions) mixes"
        stop()
        summary = "\(mixes)   ·   crowd \(Int((crowd * 100).rounded())) %   ·   dead air \(Int(deadAir.rounded())) s"
        if !info.requests.isEmpty { summary += "   ·   requests \(requestsMet) / \(info.requests.count)" }
        if !info.hot.isEmpty { summary += hotPlayed ? "   ·   too hot, too early" : "   ·   kept it warm" }
        if info.judgeKeys { summary += sourTime < 1 ? "   ·   in key" : "   ·   sour \(Int(sourTime.rounded())) s" }
        if info.endBPM != nil || info.climbTo != nil { summary += "   ·   ended at \(Int(lastBPM.rounded())) BPM" }
        if info.encoreWith == [WhiteLabel.id] {
            summary += encored ? "   ·   ended on the white label" : "   ·   no white label"
        } else if !info.encoreWith.isEmpty { summary += encored ? "   ·   encore!" : "   ·   no encore" }
        if info.partnerStyle == .vex {
            summary += fightsSeen == 0 ? "   ·   kept your cool" : "   ·   fought him \(fightsSeen)×"
        } else if info.partner != nil {
            summary += stepOnsSeen == 0 ? "   ·   hands off her deck" : "   ·   on her deck \(stepOnsSeen)×"
        }
        comment = ""
        if info.mustEnd && !encored {
            missed = info.encoreWith == [WhiteLabel.id]
                ? "The set has to end on the white label. Lia's record, last."
                : "The night has to end on the right record."
            stars = 0
            return
        }
        stars = earned
    }
}

/// What a night shows over the room: the clock and the crowd's energy on top, what a friend
/// just said above the gear, and the result at the end.
struct NightOverlay: View {
    @ObservedObject var runner: NightRunner
    let roomHeight: CGFloat
    /// A night that must end on its record and did not: play it again, or back to the chapter.
    var onRetry: () -> Void = {}
    var onLeave: () -> Void = {}
    let onContinue: () -> Void

    var body: some View {
        ZStack(alignment: .top) {
            if let stars = runner.stars {
                result(stars)
            } else {
                VStack(spacing: 0) {
                    // Top left, after the back button: the top right holds up to three buttons.
                    HStack { meter; Spacer(minLength: 0) }
                        .padding(.leading, pt(48) + Layout.edge)
                    Spacer(minLength: pt(4))
                    if !runner.comment.isEmpty { words }
                }
                .padding(.vertical, pt(8))
                .frame(maxWidth: .infinity)
                .frame(height: max(60, roomHeight))
                .allowsHitTesting(false)
                .animation(.easeOut(duration: 0.2), value: runner.comment)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var meter: some View {
        let tint = [Color.white.opacity(0.6), GroovelineLogo.teal, Color(Palette.orange), Color(Palette.magenta)][min(3, max(0, runner.mood))]
        return HStack(spacing: pt(10)) {
            Text(runner.clock)
                .font(.system(size: pt(12), weight: .heavy).monospacedDigit())
                .foregroundStyle(.white)
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.15))
                Capsule().fill(tint).frame(width: max(6, pt(150) * runner.energyShown))
            }
            .frame(width: pt(150), height: pt(7))
            .animation(.linear(duration: 0.25), value: runner.energyShown)
            Text(runner.audience == .listeners ? "\(runner.listeners) LISTENERS"
                 : runner.audience == .field ? "\(runner.people) PEOPLE" : NightRunner.moods[min(3, max(0, runner.mood))])
                .font(.system(size: pt(10), weight: .heavy))
                .tracking(pt(2))
                .foregroundStyle(tint)
                .fixedSize()
        }
        .padding(.horizontal, pt(14))
        .padding(.vertical, pt(7))
        .background(Capsule().fill(.black.opacity(0.72)))
    }

    private var words: some View {
        HStack(spacing: pt(8)) {
            Text(runner.commentBy)
                .font(.system(size: pt(10), weight: .heavy))
                .tracking(pt(3))
                .foregroundStyle(GroovelineLogo.teal)
            Text(runner.comment)
                .font(.system(size: pt(14), weight: .semibold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, pt(14))
        .padding(.vertical, pt(7))
        .background(Capsule().fill(.black.opacity(0.66)))
    }

    private func result(_ stars: Int) -> some View {
        VStack(spacing: pt(10)) {
            Text("THE NIGHT IS OVER")
                .font(.system(size: pt(12), weight: .heavy))
                .tracking(pt(5))
                .foregroundStyle(GroovelineLogo.teal)
            Text(runner.title)
                .font(.custom("Orbitron-Black", size: pt(38)))
                .tracking(pt(3))
                .foregroundStyle(.white)
            HStack(spacing: pt(10)) {
                ForEach(0..<3, id: \.self) { i in
                    Image(systemName: i < stars ? "star.fill" : "star")
                        .font(.system(size: pt(30), weight: .bold))
                        .foregroundStyle(i < stars ? Color(Palette.orange) : .white.opacity(0.3))
                }
            }
            Text(runner.summary)
                .font(.system(size: pt(14), weight: .medium))
                .foregroundStyle(.white.opacity(0.75))
            if let missed = runner.missed {
                Text(missed)
                    .font(.system(size: pt(15), weight: .bold))
                    .foregroundStyle(Color(Palette.orange))
                HStack(spacing: pt(14)) {
                    Button(action: onRetry) {
                        Text("TRY AGAIN")
                            .font(.system(size: pt(15), weight: .heavy))
                            .tracking(pt(5))
                            .foregroundStyle(.black)
                            .padding(.horizontal, pt(40))
                            .padding(.vertical, pt(12))
                            .background(Capsule().fill(GroovelineLogo.teal))
                    }
                    Button(action: onLeave) {
                        Text("BACK")
                            .font(.system(size: pt(13), weight: .heavy))
                            .tracking(pt(3))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, pt(22))
                            .padding(.vertical, pt(11))
                            .background(Capsule().stroke(.white.opacity(0.45), lineWidth: 1))
                    }
                }
                .padding(.top, pt(8))
            } else {
                Button(action: onContinue) {
                    Text("CONTINUE")
                        .font(.system(size: pt(15), weight: .heavy))
                        .tracking(pt(5))
                        .foregroundStyle(.black)
                        .padding(.horizontal, pt(40))
                        .padding(.vertical, pt(12))
                        .background(Capsule().fill(GroovelineLogo.teal))
                }
                .padding(.top, pt(8))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.72).ignoresSafeArea())
    }
}
