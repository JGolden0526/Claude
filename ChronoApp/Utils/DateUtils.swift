import Foundation

// MARK: - Date Utilities

extension Date {
    var startOfDay: Date { Calendar.current.startOfDay(for: self) }
    var endOfDay: Date { Calendar.current.date(bySettingHour: 23, minute: 59, second: 59, of: self) ?? self }
    var startOfWeek: Date {
        let comps = Calendar.current.dateComponents([.yearForWeekOfYear, .weekOfYear], from: self)
        return Calendar.current.date(from: comps) ?? self
    }
    var endOfWeek: Date { startOfWeek.addingTimeInterval(7 * 24 * 3600 - 1) }
    var startOfMonth: Date {
        let comps = Calendar.current.dateComponents([.year, .month], from: self)
        return Calendar.current.date(from: comps) ?? self
    }
    var endOfMonth: Date {
        Calendar.current.date(byAdding: DateComponents(month: 1, day: -1), to: startOfMonth) ?? self
    }

    var isToday: Bool { Calendar.current.isDateInToday(self) }
    var isYesterday: Bool { Calendar.current.isDateInYesterday(self) }
    var isTomorrow: Bool { Calendar.current.isDateInTomorrow(self) }
    var isThisWeek: Bool { Calendar.current.isDate(self, equalTo: Date(), toGranularity: .weekOfYear) }
    var isThisMonth: Bool { Calendar.current.isDate(self, equalTo: Date(), toGranularity: .month) }
    var isPast: Bool { self < Date() }
    var isFuture: Bool { self > Date() }

    var dayOfMonth: Int { Calendar.current.component(.day, from: self) }
    var month: Int { Calendar.current.component(.month, from: self) }
    var year: Int { Calendar.current.component(.year, from: self) }
    var weekday: Int { Calendar.current.component(.weekday, from: self) }
    var hour: Int { Calendar.current.component(.hour, from: self) }
    var minute: Int { Calendar.current.component(.minute, from: self) }

    func isSameDay(as other: Date) -> Bool {
        Calendar.current.isDate(self, inSameDayAs: other)
    }

    func adding(_ component: Calendar.Component, value: Int) -> Date {
        Calendar.current.date(byAdding: component, value: value, to: self) ?? self
    }

    func days(in month: Int, year: Int) -> Int {
        let comps = DateComponents(year: year, month: month)
        guard let date = Calendar.current.date(from: comps) else { return 30 }
        return Calendar.current.range(of: .day, in: .month, for: date)?.count ?? 30
    }

    static func datesInMonth(month: Int, year: Int) -> [Date] {
        var dates: [Date] = []
        let comps = DateComponents(year: year, month: month, day: 1)
        guard let firstDay = Calendar.current.date(from: comps) else { return [] }
        let daysInMonth = Calendar.current.range(of: .day, in: .month, for: firstDay)?.count ?? 30
        for day in 1...daysInMonth {
            if let date = Calendar.current.date(byAdding: .day, value: day - 1, to: firstDay) {
                dates.append(date)
            }
        }
        return dates
    }

    func calendarGridDates() -> [Date?] {
        let startOfMonth = self.startOfMonth
        let firstWeekday = Calendar.current.component(.weekday, from: startOfMonth)
        let leadingEmpties = (firstWeekday - Calendar.current.firstWeekday + 7) % 7
        let daysInMonth = Calendar.current.range(of: .day, in: .month, for: startOfMonth)?.count ?? 30
        let totalCells = ((leadingEmpties + daysInMonth + 6) / 7) * 7

        var grid: [Date?] = Array(repeating: nil, count: leadingEmpties)
        for day in 1...daysInMonth {
            if let date = Calendar.current.date(byAdding: .day, value: day - 1, to: startOfMonth) {
                grid.append(date)
            }
        }
        while grid.count < totalCells {
            grid.append(nil)
        }
        return grid
    }

    // MARK: - Formatting

    var timeString: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: self)
    }

    var dateString: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: self)
    }

    var relativeDateString: String {
        if isToday { return "Today" }
        if isTomorrow { return "Tomorrow" }
        if isYesterday { return "Yesterday" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: self)
    }

    var shortMonthYear: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: self)
    }

    var dayAbbreviation: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: self)
    }

    var monthAbbreviation: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM"
        return formatter.string(from: self)
    }

    func formatted(as format: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = format
        return formatter.string(from: self)
    }
}

// MARK: - Date Range Helpers

struct DateRange {
    var start: Date
    var end: Date

    var days: [Date] {
        var dates: [Date] = []
        var current = start.startOfDay
        while current <= end.startOfDay {
            dates.append(current)
            current = current.adding(.day, value: 1)
        }
        return dates
    }
}

// MARK: - Time Slot

struct TimeSlot: Identifiable {
    let id = UUID()
    let hour: Int
    let minute: Int

    var date: Date {
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = hour
        comps.minute = minute
        return Calendar.current.date(from: comps) ?? Date()
    }

    var label: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
    }

    static var allHours: [TimeSlot] {
        (0...23).flatMap { hour in
            [TimeSlot(hour: hour, minute: 0), TimeSlot(hour: hour, minute: 30)]
        }
    }
}
