import SwiftUI

// MARK: - NLInputBar
/// The persistent natural language input bar displayed at the bottom of all tabs.
/// Parses text like "Meeting with Sarah tomorrow at 3pm" into structured entries.

struct NLInputBar: View {
    @EnvironmentObject var nlViewModel: NLViewModel
    @FocusState private var isTextFieldFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            // Success message banner
            if let message = nlViewModel.successMessage {
                SuccessBanner(message: message)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            // Suggestions row
            if !nlViewModel.suggestions.isEmpty && isTextFieldFocused {
                SuggestionsRow(isTextFieldFocused: $isTextFieldFocused)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // Input bar
            HStack(spacing: 10) {
                // Magic wand icon
                Image(systemName: "wand.and.stars")
                    .font(.system(size: 18))
                    .foregroundColor(.appPrimary)
                    .frame(width: 24)

                // Text field
                TextField("Add event, task, or reminder...", text: $nlViewModel.inputText)
                    .focused($isTextFieldFocused)
                    .submitLabel(.done)
                    .onSubmit {
                        nlViewModel.processInput()
                    }
                    .onChange(of: nlViewModel.inputText) { _, _ in
                        nlViewModel.updateSuggestions()
                    }

                // Processing indicator or clear button
                if nlViewModel.isProcessing {
                    ProgressView()
                        .scaleEffect(0.8)
                        .frame(width: 24)
                } else if !nlViewModel.inputText.isEmpty {
                    Button {
                        nlViewModel.clearInput()
                        isTextFieldFocused = false
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                }

                // Send button
                Button {
                    nlViewModel.processInput()
                    isTextFieldFocused = false
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 28))
                        .foregroundColor(nlViewModel.inputText.isEmpty ? .secondary : .appPrimary)
                }
                .disabled(nlViewModel.inputText.isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.regularMaterial)
            .overlay(
                Divider(),
                alignment: .top
            )
        }
        .animation(.easeInOut(duration: 0.2), value: nlViewModel.suggestions.isEmpty)
        .animation(.easeInOut(duration: 0.2), value: nlViewModel.successMessage)
        .sheet(isPresented: $nlViewModel.showResult) {
            NLResultView()
                .environmentObject(nlViewModel)
        }
    }
}

// MARK: - SuggestionsRow

private struct SuggestionsRow: View {
    @EnvironmentObject var nlViewModel: NLViewModel
    @Binding var isTextFieldFocused: Bool

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // Recent inputs
                if nlViewModel.inputText.count < 3 {
                    ForEach(nlViewModel.recentInputs.prefix(3), id: \.self) { recent in
                        SuggestionChip(text: recent, icon: "clock.arrow.circlepath") {
                            nlViewModel.selectSuggestion(recent)
                            isTextFieldFocused = false
                        }
                    }
                }

                // Auto-suggestions
                ForEach(nlViewModel.suggestions, id: \.self) { suggestion in
                    SuggestionChip(text: suggestion, icon: "sparkles") {
                        nlViewModel.selectSuggestion(suggestion)
                        isTextFieldFocused = false
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(.regularMaterial)
    }
}

private struct SuggestionChip: View {
    let text: String
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption2)
                    .foregroundColor(.appPrimary)
                Text(text)
                    .font(.caption)
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.appSecondaryBackground)
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - SuccessBanner

private struct SuccessBanner: View {
    let message: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.appSuccess)
            Text(message)
                .font(.subheadline)
                .fontWeight(.medium)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.appSuccess.opacity(0.15))
    }
}

// MARK: - NLResultView
/// Sheet shown after parsing, lets user confirm/adjust the parsed result before saving.

struct NLResultView: View {
    @EnvironmentObject var nlViewModel: NLViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Parsed input card
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Understood as:")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Text("\"\(nlViewModel.inputText)\"")
                            .font(.title3)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.appSecondaryBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .padding(.horizontal)

                    // Entry type selector
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Create as:")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .padding(.horizontal)

                        HStack(spacing: 12) {
                            ForEach(EntryType.allCases, id: \.self) { type in
                                TypeCard(
                                    type: type,
                                    isSelected: nlViewModel.selectedType == type
                                )
                                .onTapGesture {
                                    nlViewModel.selectedType = type
                                }
                            }
                        }
                        .padding(.horizontal)
                    }

                    // Parsed details
                    if let result = nlViewModel.parseResult {
                        ParsedDetailsCard(result: result)
                            .padding(.horizontal)
                    }

                    // Quick actions - create as different types
                    VStack(spacing: 12) {
                        // Primary action
                        Button {
                            Task {
                                await nlViewModel.createEntry()
                                dismiss()
                            }
                        } label: {
                            HStack {
                                Image(systemName: nlViewModel.selectedType.icon)
                                Text(nlViewModel.selectedType.description)
                                    .fontWeight(.semibold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(nlViewModel.typeColor)
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }

                        // Secondary actions
                        HStack(spacing: 12) {
                            ForEach(EntryType.allCases.filter { $0 != nlViewModel.selectedType }, id: \.self) { type in
                                Button {
                                    Task {
                                        await nlViewModel.createAs(type: type)
                                        dismiss()
                                    }
                                } label: {
                                    VStack(spacing: 4) {
                                        Image(systemName: type.icon)
                                        Text(type.rawValue)
                                            .font(.caption)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(Color.appSecondaryBackground)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.horizontal)
                }
                .padding(.vertical, 20)
            }
            .navigationTitle("Confirm Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        nlViewModel.clearInput()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Edit Manually") {
                        // TODO: Open manual editor with pre-filled data
                        dismiss()
                    }
                    .foregroundColor(.appPrimary)
                }
            }
        }
    }
}

// MARK: - TypeCard

private struct TypeCard: View {
    let type: EntryType
    let isSelected: Bool

    var color: Color {
        switch type {
        case .event: return .blue
        case .task: return .orange
        case .reminder: return .purple
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(isSelected ? color : color.opacity(0.15))
                    .frame(width: 48, height: 48)
                Image(systemName: type.icon)
                    .font(.title3)
                    .foregroundColor(isSelected ? .white : color)
            }

            Text(type.rawValue)
                .font(.caption)
                .fontWeight(isSelected ? .semibold : .regular)
                .foregroundColor(isSelected ? color : .secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isSelected ? color : Color.clear, lineWidth: 2)
        )
    }
}

// MARK: - ParsedDetailsCard

private struct ParsedDetailsCard: View {
    @EnvironmentObject var nlViewModel: NLViewModel
    let result: NLParseResult

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Parsed Details")
                .font(.caption)
                .foregroundColor(.secondary)

            VStack(spacing: 0) {
                if !result.title.isEmpty {
                    ParsedDetailRow(
                        icon: "text.alignleft",
                        label: "Title",
                        value: result.title,
                        color: .primary
                    )
                    Divider().padding(.leading, 36)
                }

                if let dateStr = nlViewModel.parsedDateDisplay {
                    ParsedDetailRow(
                        icon: "clock",
                        label: "When",
                        value: dateStr + (nlViewModel.parsedEndDateDisplay.map { " - \($0)" } ?? ""),
                        color: .blue
                    )
                    Divider().padding(.leading, 36)
                }

                if let location = result.location {
                    ParsedDetailRow(
                        icon: "location",
                        label: "Where",
                        value: location,
                        color: .red
                    )
                    Divider().padding(.leading, 36)
                }

                if !result.people.isEmpty {
                    ParsedDetailRow(
                        icon: "person.2",
                        label: "With",
                        value: result.people.joined(separator: ", "),
                        color: .purple
                    )
                    Divider().padding(.leading, 36)
                }

                if result.priority != .none {
                    ParsedDetailRow(
                        icon: "flag",
                        label: "Priority",
                        value: result.priority.rawValue.capitalized,
                        color: .orange
                    )
                }

                if let recurrence = result.recurrence {
                    Divider().padding(.leading, 36)
                    ParsedDetailRow(
                        icon: "repeat",
                        label: "Repeats",
                        value: recurrence.frequency.rawValue.capitalized,
                        color: .green
                    )
                }
            }
            .background(Color.appSecondaryBackground)
            .clipShape(RoundedRectangle(cornerRadius: 12))

            // Confidence indicator
            HStack {
                Text("Parse confidence:")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                ProgressView(value: result.confidence)
                    .frame(width: 80)
                    .tint(result.confidence > 0.7 ? .green : result.confidence > 0.4 ? .orange : .red)
                Text(String(format: "%.0f%%", result.confidence * 100))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }
}

private struct ParsedDetailRow: View {
    let icon: String
    let label: String
    let value: String
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(color)
                .frame(width: 24)

            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(width: 55, alignment: .leading)

            Text(value)
                .font(.subheadline)
                .foregroundColor(.primary)
                .lineLimit(2)

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}
