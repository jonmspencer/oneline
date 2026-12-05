import Foundation
import SwiftData

/// Rich fake past days for QA. Only runs with the `-seedPastDays` launch argument, and
/// only adds days that don't already exist. Seeded days get fixed IDs so
/// `-removeSeededDays` can find them without leaving any mark in the text.
enum QASeed {
    static func seedID(_ index: Int) -> UUID {
        UUID(uuidString: String(format: "0A000000-0000-4000-8000-%012d", index))!
    }

    struct Block { let hoursAfter: Double; let prompt: String?; let text: String }
    struct Sample {
        let daysAgo: Int; let hour: Int; let minute: Int
        let prompt: String?; let text: String
        let blocks: [Block]; let journaledMinutes: Double; let views: Int
    }

    // MARK: - Hand-written days

    static let handwritten: [Sample] = [
        Sample(daysAgo: 1, hour: 21, minute: 40,
               prompt: "Who did you talk to today?",
               text: "Long call with Dad about the boat he will never buy. We both know it. It was the best hour of the week. He has the brochure open on the kitchen table, he told me, the same one from April, and he has started referring to it as \"the Contessa\" as if it were already moored somewhere and waiting for him. I asked what he would do with it and he said sit in it, mostly, and then after a while he said sit in it with your mother, and then after a longer while he said sit in it and think about your grandad, who had one for exactly one summer in 1971 and sold it to pay for the roof. That is the whole story of the boat, really. It is a roof that became a story that became a brochure. I did not say any of that. I said it sounded like a good boat. He said it is a very good boat. Then we talked about the football for twenty minutes, which is what we do instead of saying the other things, and it worked, the way it always works, and I hung up feeling like I had been somewhere.",
               blocks: [
                Block(hoursAfter: 2, prompt: nil, text: "Forgot: the neighbor's cat sat on the warm hood of the car for an hour and nobody had the heart to move it."),
                Block(hoursAfter: 14, prompt: nil, text: "Next morning. Still thinking about the boat. Maybe I'll rent one for his birthday."),
               ], journaledMinutes: 6, views: 2),
        Sample(daysAgo: 2, hour: 22, minute: 5,
               prompt: nil,
               text: "Rain from the moment I woke up until well after dark, the kind that makes the whole street sound like a radio between stations. I made soup that took three hours and tasted like it took twenty minutes, walked to the corner and back for milk I did not need, and answered exactly zero emails, which felt less like avoidance and more like a small act of self-respect.",
               blocks: [
                Block(hoursAfter: 0.5, prompt: "What did today taste like?", text: "Cardamom, mostly. And the paper cup from the corner shop."),
                Block(hoursAfter: 1.2, prompt: "What made you slow down?", text: "The rain. Also the soup. Also not wanting to."),
               ], journaledMinutes: 14, views: 5),
        Sample(daysAgo: 3, hour: 7, minute: 55,
               prompt: nil,
               text: "Ran before the heat. Four miles, no headphones. The first mile is always a negotiation and the second is always an argument, and then somewhere around the bridge the arguing stops and I am just a body moving through a morning that does not care whether I am in it. Two herons on the weir today, standing so still I thought they were sculptures until one of them turned its head to look at me with what I can only describe as contempt. Fair enough. Came back the long way past the bakery, did not go in, felt saintly about it for the entire walk home and then ate three slices of toast.",
               blocks: [], journaledMinutes: 1, views: 0),
        Sample(daysAgo: 4, hour: 23, minute: 48,
               prompt: "What are you carrying into tomorrow?",
               text: "The conversation with Priya. Not the words, the pause after them. I said the thing I have been not saying for a year and she did not flinch, she just waited, and the waiting was worse than any answer would have been. Then she said okay. Just okay. I do not know yet whether that was the beginning of something or the end of it, and I am trying to be a person who can hold not knowing for more than a night. Tomorrow I will not text first. That is the whole plan. That is the entire plan.",
               blocks: [
                Block(hoursAfter: 9, prompt: nil, text: "Did not text first. She did. Coffee Thursday."),
                Block(hoursAfter: 9.1, prompt: nil, text: "Trying not to read anything into 'coffee'."),
               ], journaledMinutes: 22, views: 9),
        Sample(daysAgo: 5, hour: 12, minute: 30,
               prompt: "What took longer than you expected today?",
               text: "Renewing the passport. Two forms, one photo that makes me look like a man who has never smiled and is not about to start. The booth in the chemist has a little curtain that does not close and a stool that goes either too high or too low, so the whole thing is done in a kind of crouch, staring at a dot, trying to arrange your face into something the Home Office will accept as neutral. I do not have a neutral face. I have a face that is either about to say something or has just decided not to. The photo caught the second one. Then the form, which asks for my mother's maiden name and my father's town of birth and the number of the passport I am replacing, which is in the drawer, which is upstairs, which meant two more trips than a reasonable process should require. Posted it at four. Some official somewhere will look at that photograph and decide whether I am allowed to leave the country. I would not let me.",
               blocks: [
                Block(hoursAfter: 7.5, prompt: nil, text: "Evening: found the old passport in the drawer with a ticket stub from Lisbon inside. 2019. Different person."),
               ], journaledMinutes: 4, views: 1),
        Sample(daysAgo: 6, hour: 20, minute: 12,
               prompt: nil,
               text: "Nothing happened today and I want to write that down before I forget how good it was. No meetings, no calls, no deliveries, no one at the door. I read for two hours in the chair by the window and did not check the time once, and when I finally did check it was somehow only half past eleven, which felt like a gift. Made eggs. Ate them standing up. Watched a pigeon try and fail to land on the washing line for what must have been ten minutes, with a persistence I found genuinely moving. Napped. Woke up not knowing what day it was and did not mind. I keep waiting for the guilt about days like this and it keeps not arriving, which I am choosing to interpret as growth.",
               blocks: [], journaledMinutes: 1, views: 3),
        Sample(daysAgo: 7, hour: 22, minute: 30,
               prompt: "Where did the light land today?",
               text: "On the kitchen floor at about five, in a long stripe that the dog followed across the room for twenty minutes like it was a job.",
               blocks: [
                Block(hoursAfter: 0.3, prompt: nil, text: "He fell asleep in it eventually. I took a photo. I will never look at the photo. That is fine."),
               ], journaledMinutes: 5, views: 2),
        Sample(daysAgo: 9, hour: 23, minute: 15,
               prompt: "When you woke up today, what was the first thing on your mind?",
               text: "That I had not called Mum back. Then that it was Sunday and she would be at the allotment anyway. Called at four. She was.",
               blocks: [], journaledMinutes: 3, views: 1),
        Sample(daysAgo: 10, hour: 18, minute: 44,
               prompt: nil,
               text: "The deck finally went to the board today. Eleven slides, forty minutes, and the only question anyone asked was about the font. I said it was Nikkei. Someone wrote it down. I think we are funded, or at least not un-funded, which at this stage is the same thing. Walked home the long way along the canal because I could not sit still, bought a single very expensive pastry, ate it on a bench in the rain and felt, for about nine minutes, exactly like the person I pretend to be in the deck.",
               blocks: [
                Block(hoursAfter: 1, prompt: "What would you tell yourself this morning?", text: "Eat before the meeting. You forgot again."),
                Block(hoursAfter: 26, prompt: nil, text: "Term sheet came through. Font is fine, apparently."),
               ], journaledMinutes: 18, views: 12),
        Sample(daysAgo: 12, hour: 8, minute: 20,
               prompt: nil,
               text: "Woke at five for no reason and lay there listening to the boiler think about it.",
               blocks: [
                Block(hoursAfter: 12, prompt: nil, text: "Boiler is now definitely broken. It was not thinking, it was dying."),
                Block(hoursAfter: 13, prompt: nil, text: "Plumber Thursday. Cold showers until then. Character-building, allegedly."),
               ], journaledMinutes: 4, views: 4),
        Sample(daysAgo: 14, hour: 18, minute: 10,
               prompt: nil,
               text: "Signed the lease. Twelve months in a flat with a window that faces the wrong way. It is ours, though. The agent, who was called Dominic and who had the air of a man who has shown four hundred flats and remembered none of them, said the previous tenants had been very happy here, which is the kind of thing that means nothing and which I chose to believe anyway. There is a mark on the ceiling in the bedroom that could be water or could be a shadow that has decided to stay. The kitchen tap has a personality. The hallway is exactly one bicycle wide, which we tested, and the cupboard under the stairs has a light in it that comes on when you open the door, which for some reason is the detail that made me want to live here. We stood in the empty living room after Dominic left and did not say anything for a while and then S. said we should get a rug, and that was the moment it became real, the rug, not the lease.",
               blocks: [
                Block(hoursAfter: 72, prompt: nil, text: "Three days later: the window faces the sunset, not the sunrise. I had the compass upside down. It is perfect."),
               ], journaledMinutes: 2, views: 3),
        Sample(daysAgo: 17, hour: 21, minute: 0,
               prompt: "What did you say no to today?",
               text: "A second project. A third coffee. Checking the thing at 11pm. Two out of three. The project was the hard one. It was a good project with good people and a budget that would have made the spring easier, and I could feel myself reaching for it the way you reach for a second helping before you have finished the first, and I said I would think about it, and then I went for a walk and thought about it, and then I sent a short email that said no with the word thank you in it twice. The coffee was easy by comparison. The thing at 11pm I checked, obviously, and it was fine, and I was not fine for an hour afterwards, and that is the whole lesson, again, delivered again, for what I assume will not be the last time.",
               blocks: [], journaledMinutes: 2, views: 0),
        Sample(daysAgo: 21, hour: 23, minute: 59,
               prompt: nil,
               text: "Grandad would have been ninety today. We did the thing he did, which is drive to the sea and not get out of the car. Mum brought the flask. The flask is older than me. The tea in it tasted exactly as bad as it always did and everyone said so, in order, the way you are supposed to. Then we drove home. I keep trying to write something bigger than that here and it keeps being just that, so I am going to let it be just that.",
               blocks: [
                Block(hoursAfter: 0.4, prompt: nil, text: "One more thing. He would have hated this app. He would have used it every day."),
               ], journaledMinutes: 31, views: 15),
        Sample(daysAgo: 25, hour: 13, minute: 5,
               prompt: "What did you notice that nobody else seemed to?",
               text: "The barista has started writing tiny drawings on the cups instead of names. Mine was a boat. I do not know what that means. The woman in front of me got a cat, which she clearly was, and the man behind me got what I think was a lightning bolt, which he clearly was not, so either the system is random or it is a form of commentary too subtle for me to decode. I have been coming to this place for three years and I have never once said my name to her, so the boat cannot be about me. Unless it is. I sat in the window with the boat and watched the street for a while and thought about Dad and the Contessa and whether things like this are signs or just things, and decided, as I always decide, that they are just things, and then kept the cup.",
               blocks: [], journaledMinutes: 3, views: 2),
        Sample(daysAgo: 30, hour: 19, minute: 30,
               prompt: nil,
               text: "One month of this. Thirty lines. Some of them are bad and that turns out to be the point.",
               blocks: [
                Block(hoursAfter: 0.1, prompt: "One line is plenty, what else?", text: "The bad ones are the ones I reread."),
               ], journaledMinutes: 7, views: 6),
    ]

    // MARK: - Generated filler, deterministic so IDs stay stable between runs

    private static let openers = [
        "Slow morning, fast afternoon.", "Cold enough for the big coat.", "Worked from the library.",
        "Missed the bus, walked, glad.", "Sam came over with the good bread.", "Deadline moved. Again.",
        "Sun for the first time in a week.", "Fixed the bike chain in the hallway.", "Long meeting, short walk.",
        "Made the lentil thing.", "Market day. Too many tomatoes.", "Called the bank. Held for an hour.",
        "Read on the step until it got dark.", "Wrote nothing all day, then this.", "Dentist. Fine. Flossing, apparently.",
        "The heating clicked on by itself at four.", "Someone left a piano on the pavement.", "Early night. Meant it this time.",
        "Argued about a film with people who had not seen it.", "Trains all cancelled, worked from the platform café.",
    ]
    private static let middles = [
        "Walked the long loop by the reservoir and the water was that flat grey that makes you lower your voice without meaning to.",
        "Found a receipt in a coat pocket from a café in a town I do not remember visiting, dated a Tuesday, two coffees, which raises questions.",
        "The man at the hardware shop explained washers to me for eleven minutes and I now understand washers and also, somehow, him.",
        "Started a letter to J. and got as far as the date and the word 'anyway' before giving up, which is at least honest.",
        "The tree outside has begun dropping those little helicopter seeds and the pavement is covered in them and the kids next door are collecting them in a bucket for reasons that were not explained.",
        "Cooked the thing with the fennel and it was fine, and then reheated it at ten and it was excellent, so I have learned something about fennel or about ten o'clock.",
        "Sat on the bench by the library for the length of one podcast and did not go into the library, which was the whole point.",
        "Someone on the train was reading the book I abandoned in March and seemed to be enjoying it, and I felt a strange flash of jealousy, as if they were seeing a friend who no longer calls me.",
        "The heating man came and said 'ah' in a tone I will be thinking about for weeks.",
        "Wrote a list of things to do, did none of them, felt fine, wrote a shorter list, did one.",
        "Kept thinking about the thing Ana said about routines being a kind of kindness.",
        "The dog found a tennis ball in the hedge and has not put it down since.",
        "Wrote three emails and sent one, which is progress.",
        "Noticed the leaves have started going at the edges.",
        "Spent an hour on a bug that was a missing comma. Felt nothing.",
        "Mum sent a photo of the allotment. The beans are winning.",
        "The neighbours are learning the trumpet. One of them, anyway.",
        "Bought a plant I will almost certainly kill.",
        "Listened to the same song eleven times and it was still not enough.",
        "Ran into Theo outside the chemist and we stood there for forty minutes.",
    ]
    private static let closers = [
        "Good day, on balance.", "Tired in the good way.", "Tomorrow: fewer tabs.", "That is enough.",
        "Nothing else to report.", "Bed.", "Grateful for the small ones.", "Same again tomorrow, please.",
    ]
    private static let laterNotes = [
        "Later: forgot to say the pasta was excellent.", "Could not sleep. Reading this back. Still true.",
        "PS the plant is fine. So far.", "Update: the trumpet has stopped.", "Morning after. Still tired. Still good.",
    ]

    /// Small deterministic generator (xorshift) so the same days come back every seed.
    private struct Rand {
        var state: UInt64
        mutating func next() -> UInt64 { state ^= state << 13; state ^= state >> 7; state ^= state << 17; return state }
        mutating func pick<T>(_ a: [T]) -> T { a[Int(next() % UInt64(a.count))] }
        mutating func chance(_ p: Int) -> Bool { Int(next() % 100) < p }
    }

    static let generated: [Sample] = {
        var r = Rand(state: 0x0A11_CE5E_ED00_0001)
        let taken = Set(handwritten.map(\.daysAgo))
        var out: [Sample] = []
        for daysAgo in 8...120 where !taken.contains(daysAgo) {
            if r.chance(35) { continue }                      // some days have no line
            var text = r.pick(openers)
            let sentences = r.chance(35) ? 1 : (r.chance(40) ? 3 : (r.chance(50) ? 6 : 11))
            for _ in 0..<sentences { text += " " + r.pick(middles) }
            if r.chance(70) { text += " " + r.pick(closers) }
            var blocks: [Block] = []
            if r.chance(30) { blocks.append(Block(hoursAfter: Double(1 + Int(r.next() % 4)), prompt: nil, text: r.pick(laterNotes))) }
            if r.chance(15) { blocks.append(Block(hoursAfter: Double(8 + Int(r.next() % 6)), prompt: nil, text: r.pick(laterNotes))) }
            if r.chance(10) { blocks.append(Block(hoursAfter: Double(24 + Int(r.next() % 48)), prompt: nil, text: r.pick(laterNotes))) }
            let hour = r.chance(60) ? 20 + Int(r.next() % 4) : 7 + Int(r.next() % 12)
            out.append(Sample(daysAgo: daysAgo, hour: hour, minute: Int(r.next() % 60),
                              prompt: r.chance(25) ? PromptPool.prompts[Int(r.next() % UInt64(PromptPool.prompts.count))] : nil,
                              text: text, blocks: blocks,
                              journaledMinutes: Double(1 + Int(r.next() % 9)), views: Int(r.next() % 5)))
        }
        return out
    }()

    static var samples: [Sample] { handwritten + generated }

    // MARK: - Insert / remove

    @MainActor
    static func insertIfNeeded(into context: ModelContext) {
        let calendar = Calendar.current
        let existing = (try? context.fetch(FetchDescriptor<Day>())) ?? []
        for (index, sample) in samples.enumerated() {
            let dayStart = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -sample.daysAgo, to: .now)!)
            guard !existing.contains(where: { $0.date == dayStart }) else { continue }
            let start = calendar.date(bySettingHour: sample.hour, minute: sample.minute, second: 0, of: dayStart)!
            let day = Day(date: start)
            day.id = seedID(index)
            day.text = sample.text
            day.prompt = sample.prompt
            day.updatedAt = start
            day.viewCount = sample.views
            day.journaledSeconds = sample.journaledMinutes * 60
            context.insert(day)
            for b in sample.blocks {
                let block = DayBlock(text: b.text, prompt: b.prompt)
                block.createdAt = start.addingTimeInterval(b.hoursAfter * 3600)
                block.day = day
                context.insert(block)
                day.updatedAt = max(day.updatedAt, block.createdAt)
            }
        }
    }

    /// Removes every seeded day (and, by cascade, its blocks).
    @MainActor
    static func remove(from context: ModelContext) {
        let ids = Set((0..<max(samples.count, 200)).map(seedID))
        let days = (try? context.fetch(FetchDescriptor<Day>())) ?? []
        for day in days where ids.contains(day.id) {
            context.delete(day)
        }
    }

    #if DEBUG
    /// Screenshot hook (`-seedPhotosFrom <folder>`): attaches the folder's JPEGs to days by
    /// file name, `d0-…` for today and `d4-…` for four days ago, creating a day that is
    /// missing. Simulator only, since it reads the Mac's disk. A day that already has photos is left alone.
    @MainActor
    static func seedPhotos(from folder: String, into context: ModelContext) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []).filter { $0.hasSuffix(".jpg") }.sorted()
        var days: [Date: Day] = [:]
        for day in (try? context.fetch(FetchDescriptor<Day>())) ?? [] { days[day.date] = day }
        let hadPhotos = Set(days.filter { !$0.value.sortedPhotos.isEmpty }.keys)
        var next: [Date: Int] = [:]
        for name in names {
            guard name.hasPrefix("d"), let ago = Int(name.dropFirst().prefix { $0.isNumber }),
                  let date = calendar.date(byAdding: .day, value: -ago, to: today), !hadPhotos.contains(date),
                  let raw = FileManager.default.contents(atPath: folder + "/" + name),
                  let copies = DayPhotos.reduce(raw) else { continue }
            let day: Day
            if let existing = days[date] {
                day = existing
            } else {
                day = Day(date: date)
                day.text = ago == 0
                    ? "Walked to the café before the rain and worked there until it stopped."
                    : "Today I worked on this app idea called one line. I have a tendency to start things, and not finish them, but this one I want to finish, at least for myself."
                context.insert(day)
                days[date] = day
            }
            DayPhotos.insert(copies, into: day, order: next[date, default: 0], in: context)
            next[date, default: 0] += 1
        }
    }
    #endif
}
