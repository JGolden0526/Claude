import SwiftUI

// MARK: - EventDetailView

struct EventDetailView: View {
    @EnvironmentObject var viewModel: CalendarViewModel
    @Environment(\.dismiss) private var dismiss
    let event: CalendarEvent
    @State private var showDeleteConfirm = false
    @State private var showEditSheet = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Header color band
                    Rectangle()
                        .fill(event.color)
                        .frame(height: 6)

                    VStack(alignment: .leading, spacing: 20) {
                        // Title & source
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(event.title)
                                    .font(.title2)
                                    .fontWeight(.bold)
                                Spacer()
                                Image(systemName: event.source.icon)
                                    .foregroundColor(event.source.color)
                            }

                            HStack(spacing: 4) {
                                Image(systemName: "calendar")
                                    .font(.caption)
                                Text(event.source.rawValue)
                                    .font(.caption)
                            }
                            .foregroundColor(.secondary)
                        }

                        Divider()

                        // Date & Time
                        DetailRow(icon: "clock", iconColor: .appPrimary) {
                            VStack(alignment: .leading, spacing: 4) {
                                if event.isAllDay {
                                    Text(event.startDate.dateString)
                                        .font(.subheadline)
                                    Text("All day")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                } else {
                                    Text("\(event.startDate.dateString)")
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                    Text("\(event.startDate.timeString) - \(event.endDate.timeString)")
                                        .font(.subheadline)
                                    Text(event.formattedDuration)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }

                        // Location
                        if let location = event.location, !location.isEmpty {
                            Divider()
                            DetailRow(icon: "location.fill", iconColor: .red) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(location)
                                        .font(.subheadline)
                                    Button("Open in Maps") {
                                        let encoded = location.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
                                        if let url = URL(string: "maps://?q=\(encoded)") {
                                            UIApplication.shared.open(url)
                                        }
                                    }
                                    .font(.caption)
                                }
                            }
                        }

                        // Attendees
                        if !event.attendees.isEmpty {
                            Divider()
                            DetailRow(icon: "person.2.fill", iconColor: .purple) {
                                VStack(alignment: .leading, spacing: 8) {
                                    ForEach(event.attendees) { attendee in
                                        AttendeeRow(attendee: attendee)
                                    }
                                }
                            }
                        }

                        // Notes
                        if let notes = event.notes, !notes.isEmpty {
                            Divider()
                            DetailRow(icon: "note.text", iconColor: .orange) {
                                Text(notes)
                                    .font(.subheadline)
                                    .foregroundColor(.primary)
                            }
                        }

                        // URL
                        if let url = event.url {
                            Divider()
                            DetailRow(icon: "link", iconColor: .blue) {
                                Link(url.absoluteString, destination: url)
                                    .font(.subheadline)
                                    .lineLimit(1)
                            }
                        }

                        // Recurrence
                        if let recurrence = event.recurrenceRule {
                            Divider()
                            DetailRow(icon: "repeat", iconColor: .green) {
                                Text("Repeats \(recurrence.frequency.rawValue)")
                                    .font(.subheadline)
                            }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("Event Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            showEditSheet = true
                        } label: {
                            Label("Edit", systemImage: "pencil")
                        }

                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .confirmationDialog("Delete Event?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                Button("Delete Event", role: .destructive) {
                    Task {
                        await viewModel.deleteEvent(event)
                        dismiss()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will permanently delete \"\(event.title)\".")
            }
            .sheet(isPresented: $showEditSheet) {
                AddEventView(isPresented: $showEditSheet, editingEvent: event)
                    .environmentObject(viewModel)
            }
        }
    }
}

// MARK: - DetailRow

private struct DetailRow<Content: View>: View {
    let icon: String
    let iconColor: Color
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(iconColor.opacity(0.15))
                    .frame(width: 36, height: 36)
                Image(systemName: icon)
                    .foregroundColor(iconColor)
                    .font(.system(size: 16))
            }

            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - AttendeeRow

private struct AttendeeRow: View {
    let attendee: Attendee

    var statusColor: Color {
        switch attendee.status {
        case .accepted: return .green
        case .declined: return .red
        case .tentative: return .orange
        case .pending: return .gray
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(Color.secondary.opacity(0.2))
                .frame(width: 32, height: 32)
                .overlay(
                    Text(attendee.name.prefix(1).uppercased())
                        .font(.caption)
                        .fontWeight(.semibold)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(attendee.name.isEmpty ? attendee.email : attendee.name)
                    .font(.subheadline)
                    .lineLimit(1)
                if !attendee.email.isEmpty {
                    Text(attendee.email)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
        }
    }
}

// MARK: - AddEventView

struct AddEventView: View {
    @Binding var isPresented: Bool
    var editingEvent: CalendarEvent? = nil
    @EnvironmentObject var viewModel: CalendarViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var startDate = Date()
    @State private var endDate = Date().addingTimeInterval(3600)
    @State private var isAllDay = false
    @State private var location = ""
    @State private var notes = ""
    @State private var selectedColorHex = "#4A90E2"
    @State private var selectedSource: EventSource = .local
    @State private var recurrenceFrequency: RecurrenceRule.RecurrenceFrequency?
    @State private var isSaving = false

    var isEditing: Bool { editingEvent != nil }

    var body: some View {
        NavigationStack {
            Form {
                // Title
                Section {
                    TextField("Event title", text: $title)
                        .font(.title3)
                        .fontWeight(.medium)
                } header: {
                    Text("Title")
                }

                // Date & Time
                Section {
                    Toggle("All Day", isOn: $isAllDay)

                    DatePicker(
                        "Start",
                        selection: $startDate,
                        displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute]
                    )

                    DatePicker(
                        "End",
                        selection: $endDate,
                        in: startDate...,
                        displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute]
                    )
                } header: {
                    Text("Date & Time")
                }

                // Location
                Section {
                    HStack {
                        Image(systemName: "location")
                            .foregroundColor(.secondary)
                        TextField("Add location", text: $location)
                    }
                } header: {
                    Text("Location")
                }

                // Notes
                Section {
                    TextEditor(text: $notes)
                        .frame(minHeight: 80)
                } header: {
                    Text("Notes")
                }

                // Color
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(EventColorPreset.presets) { preset in
                                Circle()
                                    .fill(preset.color)
                                    .frame(width: 28, height: 28)
                                    .overlay(
                                        Circle()
                                            .stroke(Color.primary, lineWidth: selectedColorHex == preset.hex ? 2 : 0)
                                    )
                                    .onTapGesture { selectedColorHex = preset.hex }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                } header: {
                    Text("Color")
                }

                // Calendar Source
                Section {
                    Picker("Calendar", selection: $selectedSource) {
                        ForEach(EventSource.allCases, id: \.self) { source in
                            Label(source.rawValue, systemImage: source.icon)
                                .tag(source)
                        }
                    }
                } header: {
                    Text("Calendar")
                }

                // Recurrence
                Section {
                    Picker("Repeat", selection: $recurrenceFrequency) {
                        Text("Never").tag(Optional<RecurrenceRule.RecurrenceFrequency>.none)
                        ForEach([RecurrenceRule.RecurrenceFrequency.daily, .weekly, .biweekly, .monthly, .yearly], id: \.self) { freq in
                            Text(freq.rawValue.capitalized).tag(Optional(freq))
                        }
                    }
                } header: {
                    Text("Recurrence")
                }
            }
            .navigationTitle(isEditing ? "Edit Event" : "New Event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { isPresented = false }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isSaving ? "Saving..." : "Save") {
                        saveEvent()
                    }
                    .fontWeight(.semibold)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || isSaving)
                }
            }
            .onAppear {
                if let event = editingEvent {
                    title = event.title
                    startDate = event.startDate
                    endDate = event.endDate
                    isAllDay = event.isAllDay
                    location = event.location ?? ""
                    notes = event.notes ?? ""
                    selectedColorHex = event.colorHex
                    selectedSource = event.source
                    recurrenceFrequency = event.recurrenceRule?.frequency
                }
            }
        }
    }

    private func saveEvent() {
        isSaving = true
        let event = CalendarEvent(
            id: editingEvent?.id ?? UUID(),
            title: title.trimmingCharacters(in: .whitespaces),
            startDate: startDate,
            endDate: endDate,
            location: location.isEmpty ? nil : location,
            notes: notes.isEmpty ? nil : notes,
            isAllDay: isAllDay,
            colorHex: selectedColorHex,
            source: selectedSource,
            recurrenceRule: recurrenceFrequency.map { RecurrenceRule(frequency: $0, interval: 1) },
            ekEventIdentifier: editingEvent?.ekEventIdentifier
        )

        Task {
            await viewModel.saveEvent(event)
            isSaving = false
            isPresented = false
        }
    }
}
