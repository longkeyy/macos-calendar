import Foundation

@main struct DateParserChecks {
    static func main() {
        let zone = TimeZone(secondsFromGMT: 8 * 3600)!
        let now = ISO8601DateFormatter().date(from: "2026-11-24T04:00:00Z")!
        func check(_ text: String, _ expected: String) {
            let actual = parseDate(text, now: now, timeZone: zone)
            precondition(actual == ISO8601DateFormatter().date(from: expected), "Failed: \(text)")
        }
        for input in ["2026-11-24", "2026/11/24", "today", "今天"] { check(input, "2026-11-23T16:00:00Z") }
        for input in ["2026-11-24 10:30", "2026/11/24 10:30:00", "2026-11-24T10:30", "10:30", "today 10:30", "今天 10:30", "2026-11-24T10:30:00+08:00"] { check(input, "2026-11-24T02:30:00Z") }
        check("tomorrow 10:30", "2026-11-25T02:30:00Z")
        check("yesterday", "2026-11-22T16:00:00Z")
        check("now", "2026-11-24T04:00:00Z")
        for input in ["2026-02-30", "2026-11-24 25:00", "31/12/2026", "garbage", "today 10:30 extra"] {
            precondition(parseDate(input, now: now, timeZone: zone) == nil, "Accepted invalid input: \(input)")
        }
        let la = TimeZone(identifier: "America/Los_Angeles")!
        precondition(parseDate("2026-03-08 02:30", timeZone: la) == nil, "Accepted DST gap")
        print("Date parser checks passed")
    }
}
