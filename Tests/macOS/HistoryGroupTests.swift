import XCTest
@testable import AscentMac

@MainActor final class HistoryGroupTests: XCTestCase {
    private func thread(_ title: String, daysAgo: Int, from now: Date) -> SavedThread {
        SavedThread(id: UUID(), title: title,
                    savedAt: Calendar.current.date(byAdding: .day, value: -daysAgo, to: now)!,
                    turns: [])
    }

    func test_sections_group_by_day_with_human_labels() {
        let now = Date(timeIntervalSince1970: 1_752_900_000) // fixed reference
        let threads = [
            thread("today-1", daysAgo: 0, from: now),
            thread("yesterday-1", daysAgo: 1, from: now),
            thread("older-1", daysAgo: 3, from: now),
        ]
        let sections = HistoryGroup.sections(threads: threads, now: now)
        XCTAssertEqual(sections.map(\.label).prefix(2), ["Today", "Yesterday"])
        XCTAssertEqual(sections[0].items.map(\.title), ["today-1"])
        XCTAssertEqual(sections[1].items.map(\.title), ["yesterday-1"])
        XCTAssertEqual(sections[2].items.map(\.title), ["older-1"])
    }

    func test_sections_sort_newest_first_within_a_day() {
        let now = Date()
        let early = SavedThread(id: UUID(), title: "early",
                                savedAt: now.addingTimeInterval(-3_600), turns: [])
        let late = SavedThread(id: UUID(), title: "late", savedAt: now, turns: [])
        let sections = HistoryGroup.sections(threads: [early, late], now: now)
        XCTAssertEqual(sections.first?.items.map(\.title), ["late", "early"])
    }
}
