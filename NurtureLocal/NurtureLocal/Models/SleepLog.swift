//
//  SleepLog.swift
//  NurtureLocal
//
//  Sleep tracking model
//

import Foundation
import SwiftData

@Model
final class SleepLog {
    @Attribute(.unique) var id: UUID
    var baby: Baby?
    var startTime: Date
    var endTime: Date?
    var quality: SleepQuality?
    var location: SleepLocation?
    var notes: String?
    var createdAt: Date

    // Computed
    var isInProgress: Bool {
        endTime == nil
    }

    var durationMinutes: Int? {
        guard let end = endTime else { return nil }
        return Int(end.timeIntervalSince(startTime) / 60)
    }

    var currentDurationMinutes: Int {
        let end = endTime ?? Date()
        return Int(end.timeIntervalSince(startTime) / 60)
    }

    var formattedDuration: String {
        let duration = currentDurationMinutes
        if duration >= 60 {
            let hours = duration / 60
            let mins = duration % 60
            return "\(hours)h \(mins)m"
        }
        return "\(duration) min"
    }

    var sleepType: SleepType {
        let duration = durationMinutes ?? currentDurationMinutes
        if duration >= 300 { // 5+ hours
            return .nightSleep
        } else if duration >= 60 { // 1-5 hours
            return .longNap
        } else {
            return .shortNap
        }
    }

    init(
        id: UUID = UUID(),
        baby: Baby? = nil,
        startTime: Date = Date(),
        endTime: Date? = nil,
        quality: SleepQuality? = nil,
        location: SleepLocation? = nil,
        notes: String? = nil
    ) {
        self.id = id
        self.baby = baby
        self.startTime = startTime
        self.endTime = endTime
        self.quality = quality
        self.location = location
        self.notes = notes
        self.createdAt = Date()
    }

    func wakeUp(quality: SleepQuality? = nil) {
        self.endTime = Date()
        if let quality = quality {
            self.quality = quality
        }
    }
}

// MARK: - Supporting Enums
enum SleepLocation: String, Codable, CaseIterable {
    case crib = "Crib"
    case bassinet = "Bassinet"
    case parentsBed = "Parents' Bed"
    case swing = "Swing"
    case carrier = "Carrier"
    case car = "Car"
    case stroller = "Stroller"
    case arms = "In Arms"
    case other = "Other"
}

enum SleepType: String, Codable {
    case shortNap = "Short Nap"
    case longNap = "Long Nap"
    case nightSleep = "Night Sleep"

    var icon: String {
        switch self {
        case .shortNap: return "powersleep"
        case .longNap: return "moon.fill"
        case .nightSleep: return "moon.stars.fill"
        }
    }
}

// MARK: - Sleep Statistics
extension Array where Element == SleepLog {
    var totalSleepToday: Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return self
            .filter { calendar.isDate($0.startTime, inSameDayAs: today) }
            .reduce(0) { $0 + ($1.durationMinutes ?? $1.currentDurationMinutes) }
    }

    var totalSleepTodayFormatted: String {
        let total = totalSleepToday
        let hours = total / 60
        let mins = total % 60
        return "\(hours)h \(mins)m"
    }

    var lastSleep: SleepLog? {
        self.sorted { $0.startTime > $1.startTime }.first
    }

    var activeSleep: SleepLog? {
        self.first { $0.isInProgress }
    }

    var averageSleepDuration: Int? {
        let completedLogs = self.filter { !$0.isInProgress }
        guard !completedLogs.isEmpty else { return nil }
        let total = completedLogs.compactMap { $0.durationMinutes }.reduce(0, +)
        return total / completedLogs.count
    }

    var napCountToday: Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return self
            .filter { calendar.isDate($0.startTime, inSameDayAs: today) }
            .filter { $0.sleepType != .nightSleep }
            .count
    }

    func sleepForLast(days: Int) -> [Date: Int] {
        let calendar = Calendar.current
        var result: [Date: Int] = [:]

        for day in 0..<days {
            guard let date = calendar.date(byAdding: .day, value: -day, to: Date()) else { continue }
            let dayStart = calendar.startOfDay(for: date)

            let dayTotal = self
                .filter { calendar.isDate($0.startTime, inSameDayAs: dayStart) }
                .reduce(0) { $0 + ($1.durationMinutes ?? 0) }

            result[dayStart] = dayTotal
        }

        return result
    }
}
