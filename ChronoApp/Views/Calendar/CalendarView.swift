import SwiftUI

// MARK: - CalendarView

struct CalendarView: View {
    @EnvironmentObject var viewModel: CalendarViewModel
    @EnvironmentObject var nlViewModel: NLViewModel

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // View mode picker
                ViewModePicker(mode: $viewModel.calendarViewMode)
                    .padding(.horizontal)
                    .padding(.vertical, 8)

                Divider()

                // Calendar content
                switch viewModel.calendarViewMode {
                case .month:
                    MonthCalendarView()
                case .week:
                    WeekCalendarView()
                case .day:
                    DayCalendarView()
                }
            }
            .navigationTitle("Calendar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Today") {
                        viewModel.goToToday()
                    }
                    .fontWeight(.medium)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        viewModel.showAddEvent = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $viewModel.showAddEvent) {
                AddEventView(isPresented: $viewModel.showAddEvent)
                    .environmentObject(viewModel)
            }
            .sheet(item: $viewModel.selectedEvent) { event in
                EventDetailView(event: event)
                    .environmentObject(viewModel)
            }
            .task {
                await viewModel.loadEvents()
            }
        }
    }
}

// MARK: - ViewModePicker

private struct ViewModePicker: View {
    @Binding var mode: CalendarViewMode

    var body: some View {
        Picker("View", selection: $mode) {
            ForEach(CalendarViewMode.allCases, id: \.self) { m in
                Text(m.rawValue).tag(m)
            }
        }
        .pickerStyle(.segmented)
    }
}

// MARK: - MonthCalendarView

struct MonthCalendarView: View {
    @EnvironmentObject var viewModel: CalendarViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                MonthHeaderView()
                    .padding(.horizontal)

                MonthGridView()
                    .padding(.horizontal, 8)

                Divider()
                    .padding(.top, 8)

                DayEventsListView()
            }
        }
    }
}

// MARK: - MonthHeaderView

private struct MonthHeaderView: View {
    @EnvironmentObject var viewModel: CalendarViewModel

    var body: some View {
        HStack {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    viewModel.previousMonth()
                }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.title3)
                    .foregroundColor(.appPrimary)
            }

            Spacer()

            Text(viewModel.displayedMonth.shortMonthYear)
                .font(.title3)
                .fontWeight(.semibold)

            Spacer()

            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    viewModel.nextMonth()
                }
            } label: {
                Image(systemName: "chevron.right")
                    .font(.title3)
                    .foregroundColor(.appPrimary)
            }
        }
        .padding(.vertical, 12)
    }
}

// MARK: - MonthGridView

struct MonthGridView: View {
    @EnvironmentObject var viewModel: CalendarViewModel

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
    private let weekdayLabels = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

    var body: some View {
        VStack(spacing: 4) {
            // Weekday headers
            LazyVGrid(columns: columns, spacing: 0) {
                ForEach(weekdayLabels, id: \.self) { day in
                    Text(day)
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 4)
                }
            }

            // Day cells
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(Array(viewModel.displayedMonth.calendarGridDates().enumerated()), id: \.offset) { _, date in
                    if let date = date {
                        DayCell(date: date)
                    } else {
                        Color.clear
                            .frame(height: 44)
                    }
                }
            }
        }
    }
}

// MARK: - DayCell

private struct DayCell: View {
    @EnvironmentObject var viewModel: CalendarViewModel
    let date: Date

    private var isSelected: Bool { date.isSameDay(as: viewModel.selectedDate) }
    private var isToday: Bool { date.isToday }
    private var isCurrentMonth: Bool {
        Calendar.current.isDate(date, equalTo: viewModel.displayedMonth, toGranularity: .month)
    }
    private var dayEvents: [CalendarEvent] { viewModel.events(for: date) }

    var body: some View {
        Button {
            viewModel.selectDate(date)
        } label: {
            VStack(spacing: 2) {
                ZStack {
                    if isSelected {
                        Circle()
                            .fill(Color.appPrimary)
                            .frame(width: 32, height: 32)
                    } else if isToday {
                        Circle()
                            .stroke(Color.appPrimary, lineWidth: 1.5)
                            .frame(width: 32, height: 32)
                    }

                    Text("\(date.dayOfMonth)")
                        .font(.system(size: 15, weight: isToday || isSelected ? .semibold : .regular))
                        .foregroundColor(
                            isSelected ? .white :
                            isToday ? .appPrimary :
                            isCurrentMonth ? .primary : .secondary.opacity(0.4)
                        )
                }
                .frame(width: 34, height: 34)

                // Event dots
                HStack(spacing: 2) {
                    ForEach(Array(dayEvents.prefix(3)), id: \.id) { event in
                        Circle()
                            .fill(event.color)
                            .frame(width: 4, height: 4)
                    }
                    if dayEvents.count > 3 {
                        Circle()
                            .fill(Color.secondary)
                            .frame(width: 4, height: 4)
                    }
                }
                .frame(height: 6)
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .frame(height: 52)
    }
}

// MARK: - DayEventsListView

private struct DayEventsListView: View {
    @EnvironmentObject var viewModel: CalendarViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(viewModel.selectedDate.relativeDateString)
                    .font(.headline)
                    .padding(.horizontal)
                    .padding(.top, 16)
                    .padding(.bottom, 8)
                Spacer()
            }

            if viewModel.eventsForSelectedDate.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "calendar.badge.clock")
                        .font(.system(size: 40))
                        .foregroundColor(.secondary.opacity(0.5))
                    Text("No events")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Button("Add Event") {
                        viewModel.showAddEvent = true
                    }
                    .buttonStyle(.bordered)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
            } else {
                ForEach(viewModel.eventsForSelectedDate) { event in
                    EventRowView(event: event)
                        .onTapGesture {
                            viewModel.selectedEvent = event
                        }
                }
            }
        }
    }
}

// MARK: - EventRowView

struct EventRowView: View {
    let event: CalendarEvent

    var body: some View {
        HStack(spacing: 12) {
            // Time column
            VStack(alignment: .trailing, spacing: 2) {
                if event.isAllDay {
                    Text("All day")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                } else {
                    Text(event.startDate.timeString)
                        .font(.caption)
                        .fontWeight(.medium)
                    Text(event.endDate.timeString)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            .frame(width: 55, alignment: .trailing)

            // Color bar
            RoundedRectangle(cornerRadius: 2)
                .fill(event.color)
                .frame(width: 4)
                .padding(.vertical, 4)

            // Event info
            VStack(alignment: .leading, spacing: 2) {
                Text(event.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(1)

                if let location = event.location {
                    HStack(spacing: 4) {
                        Image(systemName: "location.fill")
                            .font(.caption2)
                        Text(location)
                            .font(.caption)
                            .lineLimit(1)
                    }
                    .foregroundColor(.secondary)
                }

                if !event.attendees.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "person.2.fill")
                            .font(.caption2)
                        Text("\(event.attendees.count) attendee\(event.attendees.count == 1 ? "" : "s")")
                            .font(.caption)
                    }
                    .foregroundColor(.secondary)
                }
            }

            Spacer()

            // Source badge
            Image(systemName: event.source.icon)
                .font(.caption)
                .foregroundColor(event.source.color)
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(Color.appBackground)
        .contentShape(Rectangle())

        Divider()
            .padding(.leading, 76)
    }
}

// MARK: - WeekCalendarView

struct WeekCalendarView: View {
    @EnvironmentObject var viewModel: CalendarViewModel
    @State private var weekOffset = 0

    private var weekStart: Date {
        Date().startOfWeek.adding(.weekOfYear, value: weekOffset)
    }

    private var weekDays: [Date] {
        (0..<7).compactMap { weekStart.adding(.day, value: $0) }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Week header
            HStack {
                Button { weekOffset -= 1 } label: {
                    Image(systemName: "chevron.left")
                }
                Spacer()
                Text(weekStart.formatted(as: "MMM d") + " - " + weekDays.last!.formatted(as: "MMM d, yyyy"))
                    .font(.subheadline)
                    .fontWeight(.medium)
                Spacer()
                Button { weekOffset += 1 } label: {
                    Image(systemName: "chevron.right")
                }
            }
            .padding()

            // Day columns header
            HStack(spacing: 0) {
                ForEach(weekDays, id: \.self) { day in
                    VStack(spacing: 4) {
                        Text(day.dayAbbreviation)
                            .font(.caption2)
                            .foregroundColor(.secondary)

                        ZStack {
                            if day.isToday {
                                Circle().fill(Color.appPrimary)
                                    .frame(width: 28, height: 28)
                            }
                            Text("\(day.dayOfMonth)")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(day.isToday ? .white : .primary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .onTapGesture { viewModel.selectDate(day) }
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 8)

            Divider()

            // Scrollable time grid
            ScrollView {
                HStack(alignment: .top, spacing: 0) {
                    // Time labels
                    VStack(alignment: .trailing, spacing: 0) {
                        ForEach(0..<24, id: \.self) { hour in
                            Text(hour == 0 ? "" : "\(hour % 12 == 0 ? 12 : hour % 12)\(hour < 12 ? "am" : "pm")")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .frame(height: 60, alignment: .top)
                                .padding(.top, -6)
                        }
                    }
                    .frame(width: 40)
                    .padding(.trailing, 4)

                    // Day columns
                    ForEach(weekDays, id: \.self) { day in
                        WeekDayColumn(date: day)
                    }
                }
            }
        }
    }
}

// MARK: - WeekDayColumn

private struct WeekDayColumn: View {
    @EnvironmentObject var viewModel: CalendarViewModel
    let date: Date

    var body: some View {
        ZStack(alignment: .top) {
            // Hour lines
            VStack(spacing: 0) {
                ForEach(0..<24, id: \.self) { _ in
                    Divider()
                    Spacer()
                        .frame(height: 59)
                }
            }

            // Events
            ForEach(viewModel.events(for: date)) { event in
                WeekEventBlock(event: event)
                    .onTapGesture { viewModel.selectedEvent = event }
            }

            // Current time indicator
            if date.isToday {
                let hour = Calendar.current.component(.hour, from: Date())
                let minute = Calendar.current.component(.minute, from: Date())
                let offset = CGFloat(hour * 60 + minute)
                HStack(spacing: 0) {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 8, height: 8)
                    Rectangle()
                        .fill(Color.red)
                        .frame(height: 1)
                }
                .offset(y: offset)
            }
        }
        .frame(maxWidth: .infinity)
        .overlay(
            Rectangle()
                .fill(Color(.separator))
                .frame(width: 0.5),
            alignment: .trailing
        )
    }
}

// MARK: - WeekEventBlock

private struct WeekEventBlock: View {
    let event: CalendarEvent

    private var topOffset: CGFloat {
        let hour = Calendar.current.component(.hour, from: event.startDate)
        let minute = Calendar.current.component(.minute, from: event.startDate)
        return CGFloat(hour * 60 + minute)
    }

    private var height: CGFloat {
        max(20, CGFloat(event.duration / 60))
    }

    var body: some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(event.color.opacity(0.85))
            .overlay(
                Text(event.title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white)
                    .padding(2),
                alignment: .topLeading
            )
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .offset(y: topOffset)
            .padding(.horizontal, 1)
    }
}

// MARK: - DayCalendarView

struct DayCalendarView: View {
    @EnvironmentObject var viewModel: CalendarViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Date navigation
                HStack {
                    Button { viewModel.selectDate(viewModel.selectedDate.adding(.day, value: -1)) } label: {
                        Image(systemName: "chevron.left")
                    }
                    Spacer()
                    Text(viewModel.selectedDate.relativeDateString)
                        .font(.headline)
                    Spacer()
                    Button { viewModel.selectDate(viewModel.selectedDate.adding(.day, value: 1)) } label: {
                        Image(systemName: "chevron.right")
                    }
                }
                .padding()

                Divider()

                // Time slots with events
                ForEach(TimeSlot.allHours) { slot in
                    if slot.minute == 0 {
                        HStack(alignment: .top, spacing: 12) {
                            Text(slot.label)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .frame(width: 50, alignment: .trailing)

                            VStack(spacing: 2) {
                                // Events starting in this hour
                                ForEach(eventsAt(hour: slot.hour)) { event in
                                    EventRowCompact(event: event)
                                        .onTapGesture { viewModel.selectedEvent = event }
                                }

                                Divider()
                            }
                        }
                        .frame(minHeight: 60)
                        .padding(.horizontal)
                    }
                }
            }
        }
    }

    private func eventsAt(hour: Int) -> [CalendarEvent] {
        viewModel.eventsForSelectedDate.filter { event in
            Calendar.current.component(.hour, from: event.startDate) == hour
        }
    }
}

private struct EventRowCompact: View {
    let event: CalendarEvent

    var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 2)
                .fill(event.color)
                .frame(width: 4)

            VStack(alignment: .leading, spacing: 1) {
                Text(event.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(1)
                Text("\(event.startDate.timeString) - \(event.endDate.timeString)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()
        }
        .padding(8)
        .background(event.color.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
