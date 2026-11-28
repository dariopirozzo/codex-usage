import Foundation

enum DateFormatting {
    static func reset(_ date: Date?) -> String {
        guard let date else { return "Reset no disponible" }
        let time = date.formatted(.dateTime.hour().minute())
        if Calendar.current.isDateInToday(date) { return "Reset: hoy, \(time)" }
        if Calendar.current.isDateInTomorrow(date) { return "Reset: mañana, \(time)" }
        return "Reset: " + date.formatted(.dateTime.weekday(.wide).hour().minute())
    }
    static func updated(_ date: Date) -> String { "Actualizado " + date.formatted(.dateTime.hour().minute()) }
}
