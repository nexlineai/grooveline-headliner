import Foundation
import HeadlinerCore

// The first thing a new player does (1.3.0): MERIDIAN, nine years from now, both records already
// turning, and one move to make. Slide the crossfader over and sixty thousand people go off; then
// black, NINE YEARS EARLIER, and the first lesson in the bedroom. Until 1.2.1 a new player got a
// chapter list, a film and a coached lesson before the first mix.
//
// It is a `Lesson` so the booth can run it, but not one of the career's twenty-two: it has no
// number, no stars and no result card, and it is not in `Lessons.all` (which the web version reads).

enum Opening {
    static let id = "opening"

    /// What PLAY runs for a new player. Nuno's whole scene stays on the MERIDIAN row of chapter 1.
    static let screens: [Game.Screen] = [.lesson(id), .story("nine-years"), .lesson("first-mix")]
    /// The MERIDIAN row: Nuno backstage with the bag, the closing mix, nine years earlier.
    static let wholeScene: [Game.Screen] = [.story("cold-open"), .lesson(id), .story("nine-years")]

    /// Only for a player who has done nothing yet.
    static func due(_ progress: CareerProgress) -> Bool { progress.seen.isEmpty && progress.stars.isEmpty }

    /// Nuno's first line of the cold open (his own voice, from `cold-open-01.mp4`) is heard over
    /// the records; after that the music and the crowd do the talking.
    static let lesson = Lesson(id: id, number: 0, title: "MERIDIAN", coach: "NUNO",
                               desk: LessonDesk(crossfader: 0, channel: [0.85, 0.85], sync: [false, true], room: "meridian",
                                                records: ["saturday-job", "low-tide"], cueBar: 24), steps: [
        LessonStep(voice: "opening-01", text: "Sixty thousand people out there. They have been waiting for you all day.",
                   task: "SLIDE THE CROSSFADER TO THE MIDDLE", goal: .crossfader(0.4...1), target: .crossfader),
        LessonStep(voice: "", text: "", task: "TWO RECORDS, ONE BEAT", goal: .bars(4), target: nil),
        LessonStep(voice: "", text: "", task: "NOW ALL THE WAY RIGHT", goal: .crossfader(0.96...1), target: .crossfader),
        LessonStep(voice: "", text: "", task: "LISTEN TO THEM", goal: .bars(4), target: nil),
    ])

    /// How the crowd is during each step (`NightRunner.moods`): nodding, dancing, going nuts.
    static let crowd = [1, 2, 2, 3]

    /// While the hand has not moved yet the records go round in the part where everything plays:
    /// from this beat, back by this many (whole phrases), so a slow start never meets the break.
    static let loopEnd = 44.0 * 4
    static let loopLength = 16.0 * 4
}
