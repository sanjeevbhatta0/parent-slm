//
//  FeedingLog.swift
//  NurtureLocal
//
//  Detailed feeding log model
//

import Foundation
import SwiftData

@Model
final class FeedingLog {
    @Attribute(.unique) var id: UUID
    var baby: Baby?
    var timestamp: Date
    var endTime: Date?
    var feedingType: FeedingType
    var amountML: Double?
    var durationMinutes: Int?
    var breastSide: BreastSide?
    var notes: String?
    var createdAt: Date

    // Computed
    var isInProgress: Bool {
        endTime == nil && feedingType == .breast
    }

    var formattedAmount: String {
        guard let amount = amountML else { return "—" }
        if amount >= 1000 {
            return String(format: "%.1fL", amount / 1000)
        }
        return "\(Int(amount))ml"
    }

    var formattedDuration: String {
        guard let duration = durationMinutes else { return "—" }
        if duration >= 60 {
            let hours = duration / 60
            let mins = duration % 60
            return "\(hours)h \(mins)m"
        }
        return "\(duration) min"
    }

    init(
        id: UUID = UUID(),
        baby: Baby? = nil,
        timestamp: Date = Date(),
        feedingType: FeedingType,
        amountML: Double? = nil,
        durationMinutes: Int? = nil,
        breastSide: BreastSide? = nil,
        notes: String? = nil
    ) {
        self.id = id
        self.baby = baby
        self.timestamp = timestamp
        self.feedingType = feedingType
        self.amountML = amountML
        self.durationMinutes = durationMinutes
        self.breastSide = breastSide
        self.notes = notes
        self.createdAt = Date()
    }

    func complete(endTime: Date = Date()) {
        self.endTime = endTime
        if let start = Optional(timestamp) {
            self.durationMinutes = Int(endTime.timeIntervalSince(start) / 60)
        }
    }
}

// MARK: - Feeding Statistics
extension Array where Element == FeedingLog {
    var totalAmountToday: Double {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return self
            .filter { calendar.isDate($0.timestamp, inSameDayAs: today) }
            .compactMap { $0.amountML }
            .reduce(0, +)
    }

    var totalFeedingsToday: Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return self
            .filter { calendar.isDate($0.timestamp, inSameDayAs: today) }
            .count
    }

    var lastFeeding: FeedingLog? {
        self.sorted { $0.timestamp > $1.timestamp }.first
    }

    var timeSinceLastFeeding: TimeInterval? {
        guard let last = lastFeeding else { return nil }
        return Date().timeIntervalSince(last.timestamp)
    }

    var averageTimeBetweenFeedings: TimeInterval? {
        let sorted = self.sorted { $0.timestamp < $1.timestamp }
        guard sorted.count >= 2 else { return nil }

        var intervals: [TimeInterval] = []
        for i in 1..<sorted.count {
            intervals.append(sorted[i].timestamp.timeIntervalSince(sorted[i-1].timestamp))
        }

        return intervals.reduce(0, +) / Double(intervals.count)
    }
}
