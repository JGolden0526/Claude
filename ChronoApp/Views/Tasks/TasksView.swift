import SwiftUI

// MARK: - TasksView

struct TasksView: View {
    @EnvironmentObject var viewModel: TasksViewModel

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Summary cards
                TaskSummaryBar()
                    .padding()

                // Filter chips
                FilterChipRow()
                    .padding(.horizontal)

                // Search bar
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("Search tasks...", text: $viewModel.searchText)
                }
                .padding(10)
                .background(Color.appSecondaryBackground)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .padding(.horizontal)
                .padding(.top, 8)

                // Task list
                if viewModel.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if viewModel.filteredTasks.isEmpty {
                    EmptyTasksView()
                } else {
                    List {
                        ForEach(viewModel.filteredTasks) { task in
                            TaskRowView(task: task)
                                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                                .listRowSeparator(.hidden)
                        }
                        .onDelete { offsets in
                            viewModel.deleteTasks(at: offsets, from: viewModel.filteredTasks)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Tasks")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack {
                        Menu {
                            ForEach(TaskSortMode.allCases, id: \.self) { mode in
                                Button {
                                    viewModel.sortMode = mode
                                } label: {
                                    HStack {
                                        Text(mode.rawValue)
                                        if viewModel.sortMode == mode {
                                            Image(systemName: "checkmark")
                                        }
                                    }
                                }
                            }
                        } label: {
                            Image(systemName: "arrow.up.arrow.down")
                        }

                        Button {
                            viewModel.showAddTask = true
                        } label: {
                            Image(systemName: "plus")
                        }
                    }
                }
            }
            .sheet(isPresented: $viewModel.showAddTask) {
                AddTaskView(isPresented: $viewModel.showAddTask)
                    .environmentObject(viewModel)
            }
            .sheet(item: $viewModel.selectedTask) { task in
                TaskDetailView(task: task)
                    .environmentObject(viewModel)
            }
            .refreshable {
                await viewModel.loadRemoteTasks()
            }
        }
    }
}

// MARK: - TaskSummaryBar

private struct TaskSummaryBar: View {
    @EnvironmentObject var viewModel: TasksViewModel

    var body: some View {
        HStack(spacing: 12) {
            SummaryCard(
                count: viewModel.todayCount,
                label: "Today",
                icon: "sun.max.fill",
                color: .orange
            )
            SummaryCard(
                count: viewModel.overdueCount,
                label: "Overdue",
                icon: "exclamationmark.triangle.fill",
                color: .red
            )
            SummaryCard(
                count: viewModel.upcomingCount,
                label: "Upcoming",
                icon: "calendar",
                color: .blue
            )
        }
    }
}

private struct SummaryCard: View {
    let count: Int
    let label: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption)
                    .foregroundColor(color)
                Text("\(count)")
                    .font(.title3)
                    .fontWeight(.bold)
            }
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(10)
        .background(color.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

// MARK: - FilterChipRow

private struct FilterChipRow: View {
    @EnvironmentObject var viewModel: TasksViewModel

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(TaskFilterMode.allCases, id: \.self) { mode in
                    FilterChip(
                        label: mode.rawValue,
                        icon: mode.icon,
                        isSelected: viewModel.filterMode == mode
                    )
                    .onTapGesture { viewModel.filterMode = mode }
                }
            }
            .padding(.vertical, 4)
        }
    }
}

private struct FilterChip: View {
    let label: String
    let icon: String
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption)
            Text(label)
                .font(.subheadline)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(isSelected ? Color.appPrimary : Color.appSecondaryBackground)
        .foregroundColor(isSelected ? .white : .primary)
        .clipShape(Capsule())
    }
}

// MARK: - TaskRowView

struct TaskRowView: View {
    @EnvironmentObject var viewModel: TasksViewModel
    let task: AppTask
    @State private var isExpanded = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                // Completion button
                Button {
                    withAnimation(.spring(response: 0.3)) {
                        viewModel.toggleCompletion(task)
                    }
                } label: {
                    ZStack {
                        Circle()
                            .stroke(task.priority.color, lineWidth: 2)
                            .frame(width: 24, height: 24)
                        if task.isCompleted {
                            Circle()
                                .fill(task.priority.color)
                                .frame(width: 24, height: 24)
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                }
                .buttonStyle(.plain)

                // Task content
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(task.title)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .strikethrough(task.isCompleted)
                            .foregroundColor(task.isCompleted ? .secondary : .primary)
                            .lineLimit(2)

                        Spacer()

                        if task.priority != .none {
                            Image(systemName: task.priority.icon)
                                .font(.caption)
                                .foregroundColor(task.priority.color)
                        }
                    }

                    HStack(spacing: 8) {
                        if let dueDate = task.dueDate {
                            Label(dueDate.relativeDateString, systemImage: "calendar")
                                .font(.caption)
                                .foregroundColor(task.isOverdue ? .red : .secondary)
                        }

                        if !task.subtasks.isEmpty {
                            Label(
                                "\(task.subtasks.filter(\.isCompleted).count)/\(task.subtasks.count)",
                                systemImage: "checklist"
                            )
                            .font(.caption)
                            .foregroundColor(.secondary)
                        }

                        if !task.tags.isEmpty {
                            Label(task.tags.first!, systemImage: "tag")
                                .font(.caption)
                                .foregroundColor(.appAccent)
                        }
                    }

                    // Progress bar for subtasks
                    if !task.subtasks.isEmpty {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(Color.secondary.opacity(0.2))
                                    .frame(height: 3)
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(Color.appSuccess)
                                    .frame(width: geo.size.width * task.completionProgress, height: 3)
                            }
                        }
                        .frame(height: 3)
                    }
                }

                // Expand arrow (if has subtasks)
                if !task.subtasks.isEmpty {
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .onTapGesture {
                            withAnimation { isExpanded.toggle() }
                        }
                }
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
            .onTapGesture {
                viewModel.selectedTask = task
            }

            // Subtasks (expanded)
            if isExpanded {
                VStack(spacing: 0) {
                    ForEach(task.subtasks) { subtask in
                        HStack(spacing: 10) {
                            Button {
                                viewModel.toggleSubtask(taskID: task.id, subtaskID: subtask.id)
                            } label: {
                                Image(systemName: subtask.isCompleted ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(subtask.isCompleted ? .appSuccess : .secondary)
                            }
                            .buttonStyle(.plain)

                            Text(subtask.title)
                                .font(.subheadline)
                                .strikethrough(subtask.isCompleted)
                                .foregroundColor(subtask.isCompleted ? .secondary : .primary)
                            Spacer()
                        }
                        .padding(.leading, 36)
                        .padding(.vertical, 6)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Divider()
                .padding(.leading, 36)
        }
    }
}

// MARK: - EmptyTasksView

private struct EmptyTasksView: View {
    @EnvironmentObject var viewModel: TasksViewModel

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 60))
                .foregroundColor(.appSuccess.opacity(0.6))

            VStack(spacing: 4) {
                Text(viewModel.filterMode == .completed ? "No completed tasks" : "All caught up!")
                    .font(.title3)
                    .fontWeight(.semibold)

                Text(viewModel.filterMode == .completed ?
                     "Complete tasks to see them here." :
                     "Add tasks using the + button or natural language input.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
            }

            Button {
                viewModel.showAddTask = true
            } label: {
                Label("Add Task", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - TaskDetailView

struct TaskDetailView: View {
    @EnvironmentObject var viewModel: TasksViewModel
    @Environment(\.dismiss) private var dismiss
    let task: AppTask
    @State private var editedTask: AppTask
    @State private var newSubtaskTitle = ""
    @State private var isEditing = false

    init(task: AppTask) {
        self.task = task
        _editedTask = State(initialValue: task)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if isEditing {
                        TextField("Task title", text: $editedTask.title)
                            .font(.headline)
                    } else {
                        HStack {
                            Button {
                                var updated = task
                                updated.isCompleted.toggle()
                                updated.completedDate = updated.isCompleted ? Date() : nil
                                viewModel.updateTask(updated)
                            } label: {
                                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(task.isCompleted ? .appSuccess : .secondary)
                                    .font(.title3)
                            }
                            .buttonStyle(.plain)

                            Text(editedTask.title)
                                .font(.headline)
                                .strikethrough(task.isCompleted)
                        }
                    }
                }

                // Due Date
                Section {
                    Toggle("Has Due Date", isOn: Binding(
                        get: { editedTask.dueDate != nil },
                        set: { editedTask.dueDate = $0 ? Date() : nil }
                    ))
                    if editedTask.dueDate != nil {
                        DatePicker("Due Date", selection: Binding(
                            get: { editedTask.dueDate ?? Date() },
                            set: { editedTask.dueDate = $0 }
                        ), displayedComponents: [.date])
                    }
                } header: {
                    Text("Due Date")
                }

                // Priority
                Section {
                    Picker("Priority", selection: $editedTask.priority) {
                        ForEach(TaskPriority.allCases, id: \.self) { priority in
                            Label(priority.label, systemImage: priority.icon)
                                .foregroundColor(priority.color)
                                .tag(priority)
                        }
                    }
                    .pickerStyle(.menu)
                } header: {
                    Text("Priority")
                }

                // List
                Section {
                    Picker("List", selection: $editedTask.listName) {
                        ForEach(viewModel.taskLists) { list in
                            Text(list.name).tag(list.name)
                        }
                    }
                    .pickerStyle(.menu)
                } header: {
                    Text("List")
                }

                // Notes
                Section {
                    TextEditor(text: Binding(
                        get: { editedTask.notes ?? "" },
                        set: { editedTask.notes = $0.isEmpty ? nil : $0 }
                    ))
                    .frame(minHeight: 80)
                } header: {
                    Text("Notes")
                }

                // Subtasks
                Section {
                    ForEach(editedTask.subtasks) { subtask in
                        HStack {
                            Image(systemName: subtask.isCompleted ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(subtask.isCompleted ? .appSuccess : .secondary)
                            Text(subtask.title)
                                .strikethrough(subtask.isCompleted)
                                .foregroundColor(subtask.isCompleted ? .secondary : .primary)
                        }
                    }

                    HStack {
                        TextField("Add subtask...", text: $newSubtaskTitle)
                        Button("Add") {
                            guard !newSubtaskTitle.isEmpty else { return }
                            viewModel.addSubtask(to: task, title: newSubtaskTitle)
                            editedTask.subtasks.append(Subtask(title: newSubtaskTitle))
                            newSubtaskTitle = ""
                        }
                        .disabled(newSubtaskTitle.isEmpty)
                    }
                } header: {
                    Text("Subtasks (\(editedTask.subtasks.filter(\.isCompleted).count)/\(editedTask.subtasks.count))")
                }
            }
            .navigationTitle("Task Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isEditing ? "Save" : "Edit") {
                        if isEditing { viewModel.updateTask(editedTask) }
                        isEditing.toggle()
                    }
                    .fontWeight(isEditing ? .semibold : .regular)
                }
            }
        }
    }
}

// MARK: - AddTaskView

struct AddTaskView: View {
    @Binding var isPresented: Bool
    @EnvironmentObject var viewModel: TasksViewModel
    @State private var title = ""
    @State private var notes = ""
    @State private var hasDueDate = false
    @State private var dueDate = Date()
    @State private var priority: TaskPriority = .none
    @State private var selectedList = "Tasks"
    @State private var tags = ""
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Task title", text: $title)
                        .font(.headline)
                } header: {
                    Text("Title")
                }

                Section {
                    Toggle("Due Date", isOn: $hasDueDate)
                    if hasDueDate {
                        DatePicker("Date", selection: $dueDate, displayedComponents: [.date])
                    }
                } header: {
                    Text("Due Date")
                }

                Section {
                    Picker("Priority", selection: $priority) {
                        ForEach(TaskPriority.allCases, id: \.self) { p in
                            Label(p.label, systemImage: p.icon).tag(p)
                        }
                    }
                    .pickerStyle(.menu)

                    Picker("List", selection: $selectedList) {
                        ForEach(viewModel.taskLists) { list in
                            Text(list.name).tag(list.name)
                        }
                    }
                    .pickerStyle(.menu)
                } header: {
                    Text("Details")
                }

                Section {
                    TextField("Notes", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                } header: {
                    Text("Notes")
                }

                Section {
                    TextField("Tags (comma separated)", text: $tags)
                } header: {
                    Text("Tags")
                }
            }
            .navigationTitle("New Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { isPresented = false }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isSaving ? "Adding..." : "Add") {
                        addTask()
                    }
                    .fontWeight(.semibold)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || isSaving)
                }
            }
        }
    }

    private func addTask() {
        isSaving = true
        let tagList = tags.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let task = AppTask(
            title: title.trimmingCharacters(in: .whitespaces),
            notes: notes.isEmpty ? nil : notes,
            dueDate: hasDueDate ? dueDate : nil,
            priority: priority,
            tags: tagList,
            listName: selectedList,
            source: .local
        )
        Task {
            await viewModel.addTask(task)
            isSaving = false
            isPresented = false
        }
    }
}
