import SwiftUI

// MARK: - RemindersView

struct RemindersView: View {
    @EnvironmentObject var viewModel: RemindersViewModel

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Summary strip
                ReminderSummaryStrip()
                    .padding(.horizontal)
                    .padding(.top, 8)

                // Filter chips
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(ReminderFilterMode.allCases, id: \.self) { mode in
                            FilterPill(
                                label: mode.rawValue,
                                icon: mode.icon,
                                isSelected: viewModel.filterMode == mode
                            )
                            .onTapGesture { viewModel.filterMode = mode }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                }

                // Search
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("Search reminders...", text: $viewModel.searchText)
                }
                .padding(10)
                .background(Color.appSecondaryBackground)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .padding(.horizontal)
                .padding(.bottom, 8)

                // Reminders list
                if viewModel.isLoading {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if viewModel.filteredReminders.isEmpty {
                    EmptyRemindersView()
                } else {
                    List {
                        ForEach(viewModel.filteredReminders) { reminder in
                            ReminderRowView(reminder: reminder)
                                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                                .listRowSeparator(.hidden)
                                .onTapGesture {
                                    viewModel.selectedReminder = reminder
                                }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Reminders")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        viewModel.showAddReminder = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $viewModel.showAddReminder) {
                AddReminderView(isPresented: $viewModel.showAddReminder)
                    .environmentObject(viewModel)
            }
            .sheet(item: $viewModel.selectedReminder) { reminder in
                ReminderDetailView(reminder: reminder)
                    .environmentObject(viewModel)
            }
            .refreshable {
                await viewModel.loadReminders()
            }
        }
    }
}

// MARK: - ReminderSummaryStrip

private struct ReminderSummaryStrip: View {
    @EnvironmentObject var viewModel: RemindersViewModel

    var body: some View {
        HStack(spacing: 12) {
            MiniSummary(count: viewModel.todayCount, label: "Today", color: .orange)
            MiniSummary(count: viewModel.dueSoonCount, label: "Due Soon", color: .yellow)
            MiniSummary(count: viewModel.overdueCount, label: "Overdue", color: .red)
        }
    }
}

private struct MiniSummary: View {
    let count: Int
    let label: String
    let color: Color

    var body: some View {
        VStack(spacing: 2) {
            Text("\(count)")
                .font(.title3)
                .fontWeight(.bold)
                .foregroundColor(count > 0 ? color : .secondary)
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(8)
        .background(count > 0 ? color.opacity(0.1) : Color.appSecondaryBackground)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - FilterPill

private struct FilterPill: View {
    let label: String
    let icon: String
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.caption)
            Text(label).font(.subheadline)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(isSelected ? Color.purple : Color.appSecondaryBackground)
        .foregroundColor(isSelected ? .white : .primary)
        .clipShape(Capsule())
    }
}

// MARK: - ReminderRowView

struct ReminderRowView: View {
    @EnvironmentObject var viewModel: RemindersViewModel
    let reminder: AppReminder

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                // Complete button
                Button {
                    Task {
                        await viewModel.toggleCompletion(reminder)
                    }
                } label: {
                    ZStack {
                        Circle()
                            .stroke(Color.purple, lineWidth: 2)
                            .frame(width: 24, height: 24)
                        if reminder.isCompleted {
                            Circle()
                                .fill(Color.purple)
                                .frame(width: 24, height: 24)
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 4) {
                    Text(reminder.title)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .strikethrough(reminder.isCompleted)
                        .foregroundColor(reminder.isCompleted ? .secondary : .primary)
                        .lineLimit(2)

                    if let dueDate = reminder.dueDate {
                        HStack(spacing: 4) {
                            Image(systemName: "clock.fill")
                                .font(.caption2)
                            Text(dueDate.relativeDateString + (dueDate.hour != 0 ? ", \(dueDate.timeString)" : ""))
                                .font(.caption)
                        }
                        .foregroundColor(reminder.isOverdue ? .red : reminder.isDueSoon ? .orange : .secondary)
                    }

                    if let notes = reminder.notes, !notes.isEmpty {
                        Text(notes)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    if reminder.priority != .none {
                        Circle()
                            .fill(reminder.priority.color)
                            .frame(width: 8, height: 8)
                    }

                    if reminder.isOverdue {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.caption)
                            .foregroundColor(.red)
                    } else if reminder.isDueSoon {
                        Image(systemName: "clock.badge.exclamationmark")
                            .font(.caption)
                            .foregroundColor(.orange)
                    }
                }
            }
            .padding(.vertical, 12)

            Divider()
                .padding(.leading, 36)
        }
    }
}

// MARK: - EmptyRemindersView

private struct EmptyRemindersView: View {
    @EnvironmentObject var viewModel: RemindersViewModel

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "bell.slash.fill")
                .font(.system(size: 60))
                .foregroundColor(.secondary.opacity(0.4))

            VStack(spacing: 4) {
                Text("No reminders")
                    .font(.title3)
                    .fontWeight(.semibold)
                Text("Add reminders using the + button or try natural language like \"Remind me to call mom at 5pm\"")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }

            Button {
                viewModel.showAddReminder = true
            } label: {
                Label("Add Reminder", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
            .tint(.purple)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - AddReminderView

struct AddReminderView: View {
    @Binding var isPresented: Bool
    @EnvironmentObject var viewModel: RemindersViewModel
    @State private var title = ""
    @State private var notes = ""
    @State private var hasDate = false
    @State private var dueDate = Date().addingTimeInterval(3600)
    @State private var priority: ReminderPriority = .none
    @State private var listName = "Reminders"
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Reminder title", text: $title)
                        .font(.headline)
                } header: {
                    Text("Title")
                }

                Section {
                    Toggle("Date & Time", isOn: $hasDate)
                    if hasDate {
                        DatePicker("When", selection: $dueDate, in: Date()...,
                                   displayedComponents: [.date, .hourAndMinute])
                    }
                } header: {
                    Text("When")
                }

                Section {
                    Picker("Priority", selection: $priority) {
                        Text("None").tag(ReminderPriority.none)
                        Text("Low").tag(ReminderPriority.low)
                        Text("Medium").tag(ReminderPriority.medium)
                        Text("High").tag(ReminderPriority.high)
                    }
                    .pickerStyle(.menu)
                } header: {
                    Text("Priority")
                }

                Section {
                    TextField("Notes", text: $notes, axis: .vertical)
                        .lineLimit(3...5)
                } header: {
                    Text("Notes")
                }
            }
            .navigationTitle("New Reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { isPresented = false }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isSaving ? "Adding..." : "Add") {
                        addReminder()
                    }
                    .fontWeight(.semibold)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || isSaving)
                }
            }
        }
    }

    private func addReminder() {
        isSaving = true
        let reminder = AppReminder(
            title: title.trimmingCharacters(in: .whitespaces),
            notes: notes.isEmpty ? nil : notes,
            dueDate: hasDate ? dueDate : nil,
            priority: priority,
            alerts: hasDate ? [ReminderAlert(triggerDate: dueDate)] : [],
            listName: listName
        )
        Task {
            await viewModel.addReminder(reminder)
            isSaving = false
            isPresented = false
        }
    }
}

// MARK: - ReminderDetailView

struct ReminderDetailView: View {
    @EnvironmentObject var viewModel: RemindersViewModel
    @Environment(\.dismiss) private var dismiss
    let reminder: AppReminder
    @State private var showDeleteConfirm = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Button {
                            Task { await viewModel.toggleCompletion(reminder) }
                        } label: {
                            Image(systemName: reminder.isCompleted ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(reminder.isCompleted ? .purple : .secondary)
                                .font(.title3)
                        }
                        .buttonStyle(.plain)

                        Text(reminder.title)
                            .font(.headline)
                            .strikethrough(reminder.isCompleted)
                    }
                }

                if let dueDate = reminder.dueDate {
                    Section {
                        HStack {
                            Image(systemName: "clock")
                                .foregroundColor(.purple)
                            Text(dueDate.dateString + ", " + dueDate.timeString)
                        }
                    } header: {
                        Text("When")
                    }
                }

                if let notes = reminder.notes, !notes.isEmpty {
                    Section {
                        Text(notes)
                    } header: {
                        Text("Notes")
                    }
                }

                Section {
                    Button("Delete Reminder", role: .destructive) {
                        showDeleteConfirm = true
                    }
                }
            }
            .navigationTitle("Reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") { dismiss() }
                }
            }
            .confirmationDialog("Delete Reminder?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    Task {
                        await viewModel.deleteReminder(reminder)
                        dismiss()
                    }
                }
            }
        }
    }
}
