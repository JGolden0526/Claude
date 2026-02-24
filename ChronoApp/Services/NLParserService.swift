import Foundation
import NaturalLanguage

// MARK: - NLParserService

/// Parses natural language input into structured calendar entries.
/// Uses NSDataDetector for robust date/time detection and NaturalLanguage
/// framework for entity extraction and intent classification.
final class NLParserService {

    // MARK: - Detectors

    private let dateDetector: NSDataDetector? = {
        try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue)
    }()

    private let addressDetector: NSDataDetector? = {
        try? NSDataDetector(types: NSTextCheckingResult.CheckingType.address.rawValue)
    }()

    private let phoneDetector: NSDataDetector? = {
        try? NSDataDetector(types: NSTextCheckingResult.CheckingType.phoneNumber.rawValue)
    }()

    // MARK: - Public Parse

    func parse(_ input: String) -> NLParseResult {
        var result = NLParseResult(originalText: input)
        guard !input.trimmingCharacters(in: .whitespaces).isEmpty else { return result }

        let cleanInput = input.trimmingCharacters(in: .whitespaces)

        // 1. Determine entry type
        result.type = determineType(from: cleanInput)

        // 2. Extract dates
        let (dateRanges, dates) = extractDates(from: cleanInput)
        result.date = dates.first
        if dates.count > 1 { result.endDate = dates[1] }

        // 3. Extract duration if mentioned
        if let (duration, endDate) = extractDuration(from: cleanInput, startDate: result.date) {
            result.duration = duration
            if result.endDate == nil { result.endDate = endDate }
        }

        // 4. Extract location
        result.location = extractLocation(from: cleanInput)

        // 5. Extract people
        result.people = extractPeople(from: cleanInput)

        // 6. Extract priority
        result.priority = extractPriority(from: cleanInput)

        // 7. Extract recurrence
        result.recurrence = ParsedRecurrence.from(cleanInput)

        // 8. Generate clean title (remove time/date/location references)
        result.title = generateTitle(from: cleanInput, removingRanges: dateRanges)

        // 9. Calculate confidence
        result.confidence = calculateConfidence(result: result)

        return result
    }

    // MARK: - Type Detection

    private func determineType(from text: String) -> EntryType {
        let lower = text.lowercased()

        let reminderKeywords = ["remind", "reminder", "don't forget", "dont forget",
                                 "alert", "notify", "notification", "alarm"]
        let taskKeywords = ["task", "todo", "to do", "to-do", "buy", "pick up",
                            "get ", "finish", "complete", "submit", "send", "call ",
                            "email ", "write ", "read "]
        let eventKeywords = ["meeting", "appointment", "lunch", "dinner", "breakfast",
                              "call with", "interview", "conference", "session", "class",
                              "event", "party", "birthday", "anniversary"]

        for keyword in reminderKeywords where lower.contains(keyword) {
            return .reminder
        }
        for keyword in taskKeywords where lower.contains(keyword) {
            return .task
        }
        for keyword in eventKeywords where lower.contains(keyword) {
            return .event
        }

        // If it has a time reference, lean toward event; if no time, lean toward task
        return lower.contains("at ") || lower.contains("tomorrow") ||
               lower.contains("tonight") || lower.contains("this ") ? .event : .task
    }

    // MARK: - Date Extraction

    private func extractDates(from text: String) -> ([NSRange], [Date]) {
        guard let detector = dateDetector else { return ([], []) }
        let range = NSRange(text.startIndex..., in: text)
        let matches = detector.matches(in: text, options: [], range: range)

        var ranges: [NSRange] = []
        var dates: [Date] = []

        for match in matches {
            if let date = match.date {
                ranges.append(match.range)
                dates.append(date)
            } else if let timezone = match.timeZone, let duration = match.duration, duration > 0 {
                // Date range
                let startDate = match.date ?? Date()
                ranges.append(match.range)
                dates.append(startDate)
                dates.append(startDate.addingTimeInterval(duration))
                _ = timezone // suppress warning
            }
        }

        // Handle relative day expressions
        let relativeDates = parseRelativeDates(from: text)
        if dates.isEmpty {
            return (ranges, relativeDates)
        }

        return (ranges, dates)
    }

    private func parseRelativeDates(from text: String) -> [Date] {
        let lower = text.lowercased()
        let calendar = Calendar.current
        let now = Date()

        if lower.contains("tonight") {
            var comps = calendar.dateComponents([.year, .month, .day], from: now)
            comps.hour = 20; comps.minute = 0
            return [calendar.date(from: comps) ?? now]
        }
        if lower.contains("this morning") {
            var comps = calendar.dateComponents([.year, .month, .day], from: now)
            comps.hour = 9; comps.minute = 0
            return [calendar.date(from: comps) ?? now]
        }
        if lower.contains("this afternoon") {
            var comps = calendar.dateComponents([.year, .month, .day], from: now)
            comps.hour = 14; comps.minute = 0
            return [calendar.date(from: comps) ?? now]
        }
        if lower.contains("this evening") {
            var comps = calendar.dateComponents([.year, .month, .day], from: now)
            comps.hour = 18; comps.minute = 0
            return [calendar.date(from: comps) ?? now]
        }
        if lower.contains("end of day") || lower.contains("eod") {
            var comps = calendar.dateComponents([.year, .month, .day], from: now)
            comps.hour = 17; comps.minute = 0
            return [calendar.date(from: comps) ?? now]
        }
        if lower.contains("end of week") || lower.contains("eow") {
            let friday = now.startOfWeek.adding(.day, value: 5)
            return [friday]
        }
        if lower.contains("next week") {
            return [now.adding(.weekOfYear, value: 1)]
        }
        if lower.contains("next month") {
            return [now.adding(.month, value: 1)]
        }

        // Named weekdays
        let weekdays = ["sunday": 1, "monday": 2, "tuesday": 3, "wednesday": 4,
                        "thursday": 5, "friday": 6, "saturday": 7]
        for (name, weekdayNum) in weekdays {
            if lower.contains(name) {
                let currentWeekday = calendar.component(.weekday, from: now)
                var daysAhead = weekdayNum - currentWeekday
                if daysAhead <= 0 { daysAhead += 7 }
                return [now.adding(.day, value: daysAhead).startOfDay]
            }
        }

        return []
    }

    // MARK: - Duration Extraction

    private func extractDuration(from text: String, startDate: Date?) -> (TimeInterval, Date?)? {
        let patterns: [(pattern: String, duration: TimeInterval)] = [
            ("for (\\d+) hours?", 3600),
            ("for (\\d+\\.?\\d*) hours?", 3600),
            ("for (\\d+) minutes?", 60),
            ("for (\\d+) mins?", 60),
            ("for half an hour", 1800),
            ("for an hour", 3600),
            ("for a day", 86400)
        ]

        let lower = text.lowercased()

        if lower.contains("for half an hour") {
            let dur: TimeInterval = 1800
            return (dur, startDate?.addingTimeInterval(dur))
        }
        if lower.contains("for an hour") {
            let dur: TimeInterval = 3600
            return (dur, startDate?.addingTimeInterval(dur))
        }
        if lower.contains("all day") {
            return (86400, nil)
        }

        for (pattern, multiplier) in patterns where !pattern.contains("half") && !pattern.contains("an hour") {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)),
               match.numberOfRanges > 1,
               let range = Range(match.range(at: 1), in: lower),
               let value = Double(lower[range]) {
                let duration = value * multiplier
                return (duration, startDate?.addingTimeInterval(duration))
            }
        }
        return nil
    }

    // MARK: - Location Extraction

    private func extractLocation(from text: String) -> String? {
        let lower = text.lowercased()
        let locationPrepositions = ["at ", "in ", "@ "]

        for prep in locationPrepositions {
            if let range = lower.range(of: prep) {
                let afterPrep = String(text[range.upperBound...])
                // Take the first meaningful phrase (until comma, date reference, or end)
                let stopWords = [",", " on ", " at ", " from ", " until ", " to ", " with "]
                var location = afterPrep
                for stop in stopWords {
                    if let stopRange = location.lowercased().range(of: stop) {
                        location = String(location[..<stopRange.lowerBound])
                    }
                }
                location = location.trimmingCharacters(in: .whitespacesAndNewlines)

                // Filter out time expressions
                if !location.isEmpty && !isTimeExpression(location) && location.count > 2 {
                    return location
                }
            }
        }

        // Try named location patterns
        let locationPatterns = [
            "(?:at|in|@) ([A-Z][a-zA-Z ]+(?:Street|St|Avenue|Ave|Road|Rd|Boulevard|Blvd|Drive|Dr|Plaza|Square|Park|Center|Centre|Hall|Office|Building|Cafe|Restaurant|Hotel|Airport|Station|University|School|Hospital))",
            "(?:at|in|@) ([A-Z][a-zA-Z ]+)"
        ]

        for pattern in locationPatterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               match.numberOfRanges > 1,
               let range = Range(match.range(at: 1), in: text) {
                return String(text[range])
            }
        }

        return nil
    }

    private func isTimeExpression(_ text: String) -> Bool {
        let lower = text.lowercased()
        let timeWords = ["noon", "midnight", "morning", "afternoon", "evening", "night",
                         "am", "pm", "o'clock", "oclock", "tomorrow", "today", "monday",
                         "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]
        return timeWords.contains(where: lower.contains)
    }

    // MARK: - People Extraction

    private func extractPeople(from text: String) -> [String] {
        var people: [String] = []

        // Extract names after "with"
        let withPattern = "with ([A-Z][a-z]+ ?[A-Z]?[a-z]*)"
        if let regex = try? NSRegularExpression(pattern: withPattern) {
            let matches = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
            for match in matches {
                if match.numberOfRanges > 1, let range = Range(match.range(at: 1), in: text) {
                    people.append(String(text[range]))
                }
            }
        }

        // Use NLTagger for named entity recognition
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = text
        tagger.enumerateTags(in: text.startIndex..<text.endIndex,
                             unit: .word,
                             scheme: .nameType,
                             options: [.omitWhitespace, .joinNames]) { tag, range in
            if tag == .personalName {
                let name = String(text[range])
                if !people.contains(name) {
                    people.append(name)
                }
            }
            return true
        }

        return people
    }

    // MARK: - Priority Extraction

    private func extractPriority(from text: String) -> ParsedPriority {
        let lower = text.lowercased()
        if lower.contains("urgent") || lower.contains("asap") || lower.contains("critical") ||
           lower.contains("high priority") || lower.contains("immediately") {
            return .high
        }
        if lower.contains("important") || lower.contains("medium priority") {
            return .medium
        }
        if lower.contains("low priority") || lower.contains("when possible") || lower.contains("eventually") {
            return .low
        }
        return .none
    }

    // MARK: - Title Generation

    private func generateTitle(from text: String, removingRanges: [NSRange]) -> String {
        let actionPrefixes = ["remind me to ", "remind me ", "remember to ", "add ", "schedule ",
                               "create event ", "create task ", "create reminder ", "set reminder for ",
                               "set a reminder to ", "set a reminder for ", "new task: ", "new event: "]

        var title = text

        // Remove action prefixes (case-insensitive)
        for prefix in actionPrefixes {
            if title.lowercased().hasPrefix(prefix) {
                title = String(title.dropFirst(prefix.count))
                break
            }
        }

        // Remove date/time portions
        for nsRange in removingRanges.sorted(by: { $0.location > $1.location }) {
            if let range = Range(nsRange, in: title) {
                title = title.replacingCharacters(in: range, with: "")
            }
        }

        // Remove trailing prepositions and conjunctions
        let trailingPhrases = [" at", " on", " by", " from", " until", " tomorrow",
                                " today", " tonight", " this week", " this month",
                                " for ", " with", " every day", " every week"]
        for phrase in trailingPhrases {
            if let range = title.lowercased().range(of: phrase) {
                // Only trim if it's near the end
                let distanceFromEnd = title.distance(from: range.upperBound, to: title.endIndex)
                if distanceFromEnd < 20 {
                    title = String(title[..<range.lowerBound])
                }
            }
        }

        title = title
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "  ", with: " ")

        // Capitalize first letter
        return title.prefix(1).uppercased() + title.dropFirst()
    }

    // MARK: - Confidence Score

    private func calculateConfidence(result: NLParseResult) -> Double {
        var score = 0.5
        if result.date != nil { score += 0.25 }
        if !result.title.isEmpty && result.title != result.originalText { score += 0.15 }
        if result.location != nil { score += 0.05 }
        if !result.people.isEmpty { score += 0.05 }
        return min(1.0, score)
    }

    // MARK: - Smart Suggestions

    func suggestions(for partial: String) -> [String] {
        guard partial.count >= 2 else { return [] }
        let lower = partial.lowercased()
        var suggestions: [String] = []

        let templates = [
            "Meeting with [person] tomorrow at [time]",
            "Call [person] at [time]",
            "Lunch at [location] on [day]",
            "Remind me to [action] at [time]",
            "Doctor appointment on [date] at [time]",
            "Submit [project] by [date]",
            "Buy [item] by [date]",
            "Team standup every day at 9am",
            "Weekly review every Friday at 5pm",
            "Birthday dinner for [person] on [date]"
        ]

        suggestions = templates.filter { $0.lowercased().hasPrefix(lower) ||
            $0.lowercased().contains(lower) }

        return Array(suggestions.prefix(5))
    }
}
