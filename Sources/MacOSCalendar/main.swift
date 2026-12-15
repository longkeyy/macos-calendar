import EventKit
import Foundation

struct EventSummary: Codable {
    let id: String; let calendar: String; let calendarId: String; let title: String
    let start: String; let end: String; let location: String?; let notes: String?

    let alarmOffsets: [Double]

    enum CodingKeys: String, CodingKey { case id, calendar, calendarId, title, start, end, location, notes, alarmOffsets }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(calendar, forKey: .calendar)
        try c.encode(calendarId, forKey: .calendarId)
        try c.encode(title, forKey: .title)
        try c.encode(start, forKey: .start)
        try c.encode(end, forKey: .end)
        try c.encode(location, forKey: .location)
        try c.encode(notes, forKey: .notes)
        try c.encode(alarmOffsets, forKey: .alarmOffsets)
    }
}

func fail(_ message: String) -> Never {
    fputs("macos-calendar: \(message)\n", stderr); exit(1)
}
func value(_ name: String) -> String? {
    guard let i = CommandLine.arguments.firstIndex(of: name), i + 1 < CommandLine.arguments.count else { return nil }
    return CommandLine.arguments[i + 1]
}
func require(_ name: String) -> String { guard let result = value(name) else { fail("missing \(name)") }; return result }
func accessState() -> String {
    let status = EKEventStore.authorizationStatus(for: .event)
    if #available(macOS 14, *) {
        if status == .fullAccess { return "fullAccess" }
        if status == .writeOnly { return "writeOnly" }
    } else if status == .authorized { return "fullAccess" }
    switch status {
    case .notDetermined: return "notDetermined"
    case .restricted: return "restricted"
    case .denied: return "denied"
    default: return "unknown"
    }
}

@MainActor func authorize(_ store: EKEventStore) async {
    let state = accessState()
    if state == "fullAccess" { return }
    if state == "notDetermined" || state == "writeOnly" {
        do {
            if #available(macOS 14, *) {
                if try await store.requestFullAccessToEvents() { return }
            } else if try await store.requestAccess(to: .event) { return }
        } catch { fail("Calendar request failed: \(error.localizedDescription)") }
    }
    fail("Calendar access: \(accessState()). 请在系统设置 → 隐私与安全性 → 日历中检查日历助手或启动它的应用的完全访问权限。")
}
@MainActor func summary(_ event: EKEvent) -> EventSummary {
    EventSummary(id: event.eventIdentifier, calendar: event.calendar.title, calendarId: event.calendar.calendarIdentifier, title: event.title,
                 start: Main.iso.string(from: event.startDate), end: Main.iso.string(from: event.endDate),
                 location: event.location, notes: event.notes, alarmOffsets: (event.alarms ?? []).map { $0.absoluteDate?.timeIntervalSince(event.startDate) ?? $0.relativeOffset })
}
func emit<T: Encodable>(_ object: T) { let data = try! JSONEncoder().encode(object); print(String(data: data, encoding: .utf8)!) }
func date(_ text: String) -> Date {
    guard let result = parseDate(text) else {
        usageError("invalid date: \(text). Use YYYY-MM-DD, 'YYYY-MM-DD HH:mm', 'tomorrow 10:30', or ISO-8601.", command: CommandLine.arguments.dropFirst().first)
    }
    return result
}

@main @MainActor struct Main {
    static let store = EKEventStore()
    static let iso: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f }()
    static func main() async {
        let args = CommandLine.arguments
        guard args.count > 1 else { printHelp(); return }
        let command = args[1]
        if args.count == 2 && command == "--version" { print("macos-calendar 1.0.0"); return; }
        if command == "auth" {
            if args.count == 2 || args.dropFirst(2).elementsEqual(["--help"]) {
                print("Usage: macos-calendar auth <status|request>")
                return
            }
            guard args.count == 3, ["status", "request"].contains(args[2]) else {
                usageError("expected auth status or auth request", command: nil)
            }
            if args[2] == "request" { await authorize(store) }
            emit(["status": accessState()])
            return
        }
        guard let spec = commands[command] else {
            if command == "--help" { printHelp(); return }
            usageError("unknown command: \(command)", command: nil)
        }
        if (args.count == 2 && !spec.required.isEmpty) || args.contains("--help") { printHelp(command); return }
        var seen = Set<String>()
        var index = 2
        while index < args.count {
            let option = args[index]
            guard spec.allowed.contains(option) else { usageError("unknown option: \(option)", command: command) }
            guard !seen.contains(option) else { usageError("duplicate option: \(option)", command: command) }
            guard index + 1 < args.count, !args[index + 1].hasPrefix("--"), !args[index + 1].isEmpty || ["--notes", "--location"].contains(option) else {
                usageError("missing value for \(option)", command: command)
            }
            seen.insert(option)
            index += 2
        }
        let missing = spec.required.filter { !seen.contains($0) }
        if !missing.isEmpty { usageError("missing " + missing.joined(separator: ", "), command: command) }
        if command == "update" && seen.subtracting(["--id"]).isEmpty {
            usageError("provide at least one field to update", command: command)
        }
        var alarmOffsets: [Double]? = nil
        if let input = value("--alarm") {
            if input == "none" { alarmOffsets = [] }
            else {
                alarmOffsets = input.split(separator: ",", omittingEmptySubsequences: false).map { part in
                    let text = String(part)
                    guard text.range(of: #"^\d+(m|h|d)$"#, options: .regularExpression) != nil,
                          let amount = Double(text.dropLast()), amount.isFinite else {
                        usageError("invalid --alarm; use 5m, 1h, 1d, 5m,1h or none", command: command)
                    }
                    let multiplier: Double = text.last == "d" ? 86400 : (text.last == "h" ? 3600 : 60)
                    guard (amount * multiplier).isFinite else { usageError("alarm duration too large", command: command) }
                    return -amount * multiplier
                }
            }
        }
        await authorize(store)
        guard args.count > 1 else { fail("usage: macos-calendar <auth|calendars|list|get|create|update|delete> ...") }
        do {
            switch args[1] {
            case "calendars": emit(store.calendars(for: .event).map { ["id": $0.calendarIdentifier, "title": $0.title] })
            case "list":
                let start = date(value("--from") ?? Main.iso.string(from: Date()))
                let end = date(value("--to") ?? Main.iso.string(from: start.addingTimeInterval(30 * 86400)))
                guard end > start else { fail("--to must be after --from") }
                var calendars: [EKCalendar]? = nil
                if args.contains("--calendar") {
                    let id = require("--calendar")
                    guard let calendar = store.calendar(withIdentifier: id),
                          calendar.allowedEntityTypes.contains(.event) else { fail("event calendar not found") }
                    calendars = [calendar]
                }
                let events = store.events(matching: store.predicateForEvents(withStart: start, end: end, calendars: calendars)).sorted { $0.startDate < $1.startDate }
                emit(events.map(summary))
            case "get": guard let e = store.event(withIdentifier: require("--id")) else { fail("event not found") }; emit(summary(e))
            case "create":
                let e = EKEvent(eventStore: store); e.title = require("--title"); e.startDate = date(require("--start")); e.endDate = date(require("--end")); e.location = value("--location"); e.notes = value("--notes")
                if let id = value("--calendar") {
                    guard let calendar = store.calendar(withIdentifier: id) else { fail("calendar not found") }
                    e.calendar = calendar
                } else { e.calendar = store.defaultCalendarForNewEvents }
                if let alarmOffsets { e.alarms = alarmOffsets.map { EKAlarm(relativeOffset: $0) } }
                guard e.endDate > e.startDate else { fail("end must be after start") }; try store.save(e, span: .thisEvent); emit(summary(e))
            case "update":
                guard let e = store.event(withIdentifier: require("--id")) else { fail("event not found") }
                if let v = value("--title") { e.title = v }; if let v = value("--start") { e.startDate = date(v) }; if let v = value("--end") { e.endDate = date(v) }; if let v = value("--location") { e.location = v }; if let v = value("--notes") { e.notes = v }
                if let alarmOffsets { e.alarms = alarmOffsets.map { EKAlarm(relativeOffset: $0) } }
                guard e.endDate > e.startDate else { fail("end must be after start") }; try store.save(e, span: .thisEvent); emit(summary(e))
            case "delete":
                guard let e = store.event(withIdentifier: require("--id")) else { fail("event not found") }; let id = e.eventIdentifier; try store.remove(e, span: .thisEvent); emit(Deleted(deleted: true, id: id))
            default: fail("unknown command: \(args[1])")
            }
        } catch { fail(error.localizedDescription) }
    }
}

struct Deleted: Codable { let deleted: Bool; let id: String? }

struct CommandSpec: Sendable {
    let required: [String]
    let allowed: [String]
    let example: String
}
let commands: [String: CommandSpec] = [
    "calendars": .init(required: [], allowed: [], example: "calendars"),
    "list": .init(required: [], allowed: ["--calendar", "--from", "--to"], example: "list --calendar CALENDAR_ID --from 2026-11-24T00:00:00+08:00 --to 2026-11-25T00:00:00+08:00"),
    "get": .init(required: ["--id"], allowed: ["--id"], example: "get --id EVENT_ID"),
    "create": .init(required: ["--title", "--start", "--end"], allowed: ["--title", "--start", "--end", "--calendar", "--location", "--notes", "--alarm"], example: "create --title Interview --start 2026-11-24T10:00:00+08:00 --end 2026-11-24T10:30:00+08:00"),
    "update": .init(required: ["--id"], allowed: ["--id", "--title", "--start", "--end", "--location", "--notes", "--alarm"], example: "update --id EVENT_ID --location MeetingRoom"),
    "delete": .init(required: ["--id"], allowed: ["--id"], example: "delete --id EVENT_ID")
]
func printHelp(_ command: String? = nil, error: Bool = false) {
    let text: String
    if let command, let spec = commands[command] {
        let required = spec.required.map { "\($0) VALUE" }.joined(separator: " ")
        let optional = spec.allowed.filter { !spec.required.contains($0) }.map { "[\($0) VALUE]" }.joined(separator: " ")
        text = """
        Usage: macos-calendar \(command) \(required) \(optional) [--help]
        Required: \(spec.required.isEmpty ? "none" : spec.required.joined(separator: ", "))
        \(["create", "update"].contains(command) ? "--alarm: before event START, e.g. 5m, 1h, 1d, or 5m,1h; none clears alarms. On update replaces existing alarms; omitted leaves them unchanged.\nPhone numbers can be stored in --notes; native phone/attachment fields are not exposed by EventKit." : "")
        Dates: ISO-8601; YYYY-MM-DD; YYYY/MM/DD; 'YYYY-MM-DD HH:mm[:ss]';
               'YYYY/MM/DD HH:mm[:ss]'; HH:mm[:ss]; today/tomorrow/yesterday [HH:mm]; now.
        Chinese aliases: 今天 / 明天 / 昨天 / 现在. Quote values containing spaces.
        Without an offset, dates use the Mac system timezone. Date-only means midnight.
        --to is the end boundary: use the next day to include an entire day.
        IDs: use calendars for calendar IDs; list for event IDs.
        list defaults to all calendars, from now through the next 30 days.
        update requires --id and at least one field to change.
        Example: macos-calendar \(spec.example)
        """
    } else {
        text = "Usage: macos-calendar <auth|calendars|list|get|create|update|delete> [options]\nUse macos-calendar COMMAND --help for command help."
    }
    if error { FileHandle.standardError.write(Data((text + "\n").utf8)) } else { print(text) }
}
func usageError(_ message: String, command: String?) -> Never {
    FileHandle.standardError.write(Data(("macos-calendar: " + message + "\n\n").utf8))
    printHelp(command, error: true)
    exit(2)
}
