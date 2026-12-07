import Foundation

enum SessionListDateFormatting {
    static func activityDay(
        _ date: Date,
        now: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = AppLanguageStore.shared.resolvedLocale
    ) -> String {
        if calendar.isDate(date, inSameDayAs: now) {
            return L10n.string("dates.today")
        }
        if let yesterday = calendar.date(
            byAdding: .day,
            value: -1,
            to: now
        ),
            calendar.isDate(date, inSameDayAs: yesterday) {
            return L10n.string("dates.yesterday")
        }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate("d MMM")
        return formatter.string(from: date)
    }
}
