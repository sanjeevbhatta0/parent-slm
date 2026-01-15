//
//  BabyLog.swift
//  NurtureLocal
//
//  Unified log entry model for tracking all baby activities
//

import Foundation
import SwiftData

@Model
final class BabyLog {
    @Attribute(.unique) var id: UUID
    var type: LogType
    var timestamp: Date
    var notes: String?
    var createdAt: Date

    // Feeding specific
    var feedingType: FeedingType?
    var feedingAmountML: Double?
    var feedingDurationMinutes: Int?
    var breastSide: BreastSide?

    // Sleep specific
    var sleepDurationMinutes: Int?
    var sleepQuality: SleepQuality?

    // Diaper specific
    var diaperType: DiaperType?
    var diaperColor: String?

    init(
        id: UUID = UUID(),
        type: LogType,
        timestamp: Date = Date(),
        notes: String? = nil
    ) {
        self.id = id
        self.type = type
        self.timestamp = timestamp
        self.notes = notes
        self.createdAt = Date()
    }

    // MARK: - Factory Methods
    static func feeding(
        type: FeedingType,
        amount: Double? = nil,
        duration: Int? = nil,
        side: BreastSide? = nil,
        notes: String? = nil
    ) -> BabyLog {
        let log = BabyLog(type: .feeding, notes: notes)
        log.feedingType = type
        log.feedingAmountML = amount
        log.feedingDurationMinutes = duration
        log.breastSide = side
        return log
    }

    static func sleep(
        duration: Int,
        quality: SleepQuality? = nil,
        notes: String? = nil
    ) -> BabyLog {
        let log = BabyLog(type: .sleep, notes: notes)
        log.sleepDurationMinutes = duration
        log.sleepQuality = quality
        return log
    }

    static func diaper(
        type: DiaperType,
        color: String? = nil,
        notes: String? = nil
    ) -> BabyLog {
        let log = BabyLog(type: .diaper, notes: notes)
        log.diaperType = type
        log.diaperColor = color
        return log
    }
}

// MARK: - Log Types
enum LogType: String, Codable, CaseIterable {
    case feeding = "Feeding"
    case sleep = "Sleep"
    case diaper = "Diaper"
    case milestone = "Milestone"
    case health = "Health"
    case note = "Note"

    var icon: String {
        switch self {
        case .feeding: return "drop.fill"
        case .sleep: return "moon.zzz.fill"
        case .diaper: return "leaf.fill"
        case .milestone: return "star.fill"
        case .health: return "heart.text.square.fill"
        case .note: return "note.text"
        }
    }

    var color: String {
        switch self {
        case .feeding: return "feedingBlue"
        case .sleep: return "sleepPurple"
        case .diaper: return "diaperGreen"
        case .milestone: return "milestoneGold"
        case .health: return "healthRed"
        case .note: return "noteGray"
        }
    }
}

enum FeedingType: String, Codable, CaseIterable {
    case breast = "Breast"
    case bottle = "Bottle"
    case formula = "Formula"
    case solid = "Solid Food"
    case pumped = "Pumped Milk"

    var icon: String {
        switch self {
        case .breast: return "figure.wave"
        case .bottle, .pumped: return "waterbottle.fill"
        case .formula: return "cup.and.saucer.fill"
        case .solid: return "fork.knife"
        }
    }
}

enum BreastSide: String, Codable, CaseIterable {
    case left = "Left"
    case right = "Right"
    case both = "Both"
}

enum SleepQuality: String, Codable, CaseIterable {
    case excellent = "Excellent"
    case good = "Good"
    case fair = "Fair"
    case poor = "Poor"
    case restless = "Restless"

    var emoji: String {
        switch self {
        case .excellent: return "stars"
        case .good: return "hand.thumbsup.fill"
        case .fair: return "minus.circle.fill"
        case .poor: return "hand.thumbsdown.fill"
        case .restless: return "exclamationmark.triangle.fill"
        }
    }
}

enum DiaperType: String, Codable, CaseIterable {
    case wet = "Wet"
    case dirty = "Dirty"
    case both = "Both"
    case dry = "Dry"

    var icon: String {
        switch self {
        case .wet: return "drop.fill"
        case .dirty: return "circle.fill"
        case .both: return "drop.circle.fill"
        case .dry: return "checkmark.circle.fill"
        }
    }
}
