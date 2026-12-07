import Foundation

enum MessageTimestampFormatting {
    static func label(
        for date: Date,
        now: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = AppLanguageStore.shared.resolvedLocale
    ) -> String {
        let time = DateFormatter()
        time.locale = locale
        time.timeZone = calendar.timeZone
        time.dateFormat = "HH:mm"

        if calendar.isDate(date, inSameDayAs: now) {
            return time.string(from: date)
        }

        let day = DateFormatter()
        day.locale = locale
        day.timeZone = calendar.timeZone
        day.setLocalizedDateFormatFromTemplate("d MMM")
        return "\(day.string(from: date)), \(time.string(from: date))"
    }
}
