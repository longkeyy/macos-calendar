import Foundation

/// Local inputs are interpreted in the supplied timezone; explicit offsets win.
func parseDate(_ input: String, now: Date = Date(), timeZone: TimeZone = .current) -> Date? {
    let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
    for options: ISO8601DateFormatter.Options in [[.withInternetDateTime, .withFractionalSeconds], [.withInternetDateTime]] {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = options
        if let date = formatter.date(from: text) { return date }
    }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let parts = text.lowercased().split(separator: " ").map(String.init)
    let offsets = ["today": 0, "tomorrow": 1, "yesterday": -1, "今天": 0, "明天": 1, "昨天": -1]
    func local(_ value: String, format: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = timeZone
        formatter.dateFormat = format
        formatter.isLenient = false
        guard let date = formatter.date(from: value), formatter.string(from: date) == value else { return nil }
        return date
    }
    func clock(_ value: String, on day: Date) -> Date? {
        let format = value.count == 5 ? "HH:mm" : "HH:mm:ss"
        guard let time = local(value, format: format) else { return nil }
        let components = calendar.dateComponents([.hour, .minute, .second], from: time)
        guard let result = calendar.date(bySettingHour: components.hour!, minute: components.minute!, second: components.second!, of: day),
              calendar.isDate(result, inSameDayAs: day),
              calendar.component(.hour, from: result) == components.hour,
              calendar.component(.minute, from: result) == components.minute else { return nil }
        return result
    }
    if let first = parts.first, let offset = offsets[first], parts.count <= 2 {
        guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) else { return nil }
        return parts.count == 1 ? day : clock(parts[1], on: day)
    }
    if text == "now" || text == "现在" { return now }
    if text.range(of: #"^\d{2}:\d{2}(:\d{2})?$"#, options: .regularExpression) != nil { return clock(text, on: now) }
    for format in ["yyyy-MM-dd", "yyyy/MM/dd", "yyyy-MM-dd HH:mm", "yyyy-MM-dd HH:mm:ss", "yyyy/MM/dd HH:mm", "yyyy/MM/dd HH:mm:ss", "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd'T'HH:mm:ss"] {
        if let date = local(text, format: format) { return date }
    }
    return nil
}
