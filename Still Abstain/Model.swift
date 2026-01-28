import Foundation

struct Challenge: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var emoji: String
    var startDate: Date
    var resets: [Date] = []
    var goalDays: Int? = nil

    /// Start date of the current streak (after the latest reset, if any)
    var currentStreakStart: Date {
        resets.max() ?? startDate
    }

    func currentStreakDuration(from now: Date = Date()) -> TimeInterval {
        max(0, now.timeIntervalSince(currentStreakStart))
    }

    func bestStreakDuration(from now: Date = Date()) -> TimeInterval {
        // streak segments: start -> reset1, reset1 -> reset2, ... lastReset -> now
        let sortedResets = resets.sorted()
        var best: TimeInterval = 0

        var segmentStart = startDate
        for r in sortedResets {
            best = max(best, r.timeIntervalSince(segmentStart))
            segmentStart = r
        }
        best = max(best, now.timeIntervalSince(segmentStart))
        return max(0, best)
    }

    func resetCount() -> Int { resets.count }
}

import Foundation

final class ChallengeStore {
    private let key = "challenges.v1"

    func load() -> [Challenge] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        do {
            return try JSONDecoder().decode([Challenge].self, from: data)
        } catch {
            // If decoding fails, don't crash the app; just return empty.
            return []
        }
    }

    func save(_ challenges: [Challenge]) {
        do {
            let data = try JSONEncoder().encode(challenges)
            UserDefaults.standard.set(data, forKey: key)
        } catch {
            // Swallow error for MVP; in production you might log it.
        }
    }
}

import Foundation

@MainActor
final class ChallengesViewModel: ObservableObject {
    @Published private(set) var challenges: [Challenge] = []
    @Published var gentleWording: Bool = true // can be moved to Settings store later

    private let store: ChallengeStore

    init(store: ChallengeStore = ChallengeStore()) {
        self.store = store
        self.challenges = store.load()
        sortByLongestStreak()
    }

    func add(title: String, emoji: String, startDate: Date, goalDays: Int?) {
        let new = Challenge(title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            emoji: emoji,
                            startDate: startDate,
                            resets: [],
                            goalDays: goalDays)
        challenges.insert(new, at: 0)
        persist()
    }

    func update(_ challenge: Challenge) {
        guard let idx = challenges.firstIndex(where: { $0.id == challenge.id }) else { return }
        challenges[idx] = challenge
        persist()
    }

    func delete(at offsets: IndexSet) {
        challenges.remove(atOffsets: offsets)
        persist()
    }

    func reset(_ challengeID: UUID, at date: Date = Date()) {
        guard let idx = challenges.firstIndex(where: { $0.id == challengeID }) else { return }
        challenges[idx].resets.append(date)
        persist()
    }

    func persist() {
        store.save(challenges)
    }

    func sortByLongestStreak() {
        challenges.sort { a, b in
            a.currentStreakDuration() > b.currentStreakDuration()
        }
        persist()
    }

    func sortByMostRecentReset() {
        challenges.sort { a, b in
            let ar = a.resets.max() ?? a.startDate
            let br = b.resets.max() ?? b.startDate
            return ar > br
        }
        persist()
    }
}
