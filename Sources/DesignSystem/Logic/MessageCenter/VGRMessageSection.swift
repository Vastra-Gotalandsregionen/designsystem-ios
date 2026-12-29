import Foundation

/// The messages of one month in the message center, for example "Augusti (4)".
public struct VGRMessageSection: Identifiable, Hashable {
    /// Year and month, for example "2026-08"
    public let id: String
    /// Month name and count. The year is added when it is not the current year, for example "Augusti 2025 (1)"
    public let title: String
    /// Newest first
    public let messages: [VGRMessage]

    /// Groups `messages` by month, newest month first. Months without messages are left out.
    public static func sections(for messages: [VGRMessage], now: Date, calendar: Calendar) -> [VGRMessageSection] {
        let grouped = Dictionary(grouping: messages) { message in
            calendar.dateComponents([.year, .month], from: message.date)
        }
        let currentYear = calendar.component(.year, from: now)

        return grouped
            .compactMap { components, monthMessages -> (Date, VGRMessageSection)? in
                guard let year = components.year,
                      let month = components.month,
                      let monthStart = calendar.date(from: DateComponents(year: year, month: month)) else { return nil }

                let name = monthName(of: monthStart, calendar: calendar)
                let label = year == currentYear ? name : "\(name) \(year)"
                let section = VGRMessageSection(
                    id: String(format: "%04d-%02d", year, month),
                    title: "\(label) (\(monthMessages.count))",
                    messages: monthMessages.sorted { $0.date > $1.date }
                )
                return (monthStart, section)
            }
            .sorted { $0.0 > $1.0 }
            .map(\.1)
    }

    /// The stand-alone month name in the calendar's locale, capitalized, for example "Augusti"
    private static func monthName(of date: Date, calendar: Calendar) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = calendar.locale
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "LLLL"
        let name = formatter.string(from: date)
        return name.prefix(1).uppercased() + name.dropFirst()
    }
}
