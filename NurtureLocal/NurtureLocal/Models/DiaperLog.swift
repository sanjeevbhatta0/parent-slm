//
//  DiaperLog.swift
//  NurtureLocal
//
//  Diaper change tracking model
//

import Foundation
import SwiftData

@Model
final class DiaperLog {
    @Attribute(.unique) var id: UUID
    var baby: Baby?
    var timestamp: Date
    var type: DiaperType
    var color: StoolColor?
    var consistency: StoolConsistency?
    var hasRash: Bool
    var notes: String?
    var createdAt: Date

    var formattedTime: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: timestamp)
    }

    init(
        id: UUID = UUID(),
        baby: Baby? = nil,
        timestamp: Date = Date(),
        type: DiaperType,
        color: StoolColor? = nil,
        consistency: StoolConsistency? = nil,
        hasRash: Bool = false,
        notes: String? = nil
    ) {
        self.id = id
        self.baby = baby
        self.timestamp = timestamp
        self.type = type
        self.color = color
        self.consistency = consistency
        self.hasRash = hasRash
        self.notes = notes
        self.createdAt = Date()
    }
}

// MARK: - Supporting Enums
enum StoolColor: String, Codable, CaseIterable {
    case yellow = "Yellow"
    case mustard = "Mustard"
    case green = "Green"
    case brown = "Brown"
    case black = "Black"
    case red = "Red"
    case white = "White/Pale"

    var isNormal: Bool {
        switch self {
        case .yellow, .mustard, .green, .brown:
            return true
        case .black, .red, .white:
            return false
        }
    }

    var healthNote: String? {
        switch self {
        case .black:
            return "Black stool after the first few days may indicate bleeding. Consult a doctor."
        case .red:
            return "Red stool may indicate blood. Consult a doctor promptly."
        case .white:
            return "White or pale stool may indicate a liver issue. Consult a doctor."
        default:
            return nil
        }
    }
}

enum StoolConsistency: String, Codable, CaseIterable {
    case watery = "Watery"
    case loose = "Loose"
    case soft = "Soft"
    case formed = "Formed"
    case hard = "Hard"
    case pellets = "Pellets"

    var isNormal: Bool {
        switch self {
        case .loose, .soft, .formed:
            return true
        case .watery, .hard, .pellets:
            return false
        }
    }
}

// MARK: - Diaper Statistics
extension Array where Element == DiaperLog {
    var wetDiapersToday: Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return self
            .filter { calendar.isDate($0.timestamp, inSameDayAs: today) }
            .filter { $0.type == .wet || $0.type == .both }
            .count
    }

    var dirtyDiapersToday: Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return self
            .filter { calendar.isDate($0.timestamp, inSameDayAs: today) }
            .filter { $0.type == .dirty || $0.type == .both }
            .count
    }

    var totalDiapersToday: Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return self
            .filter { calendar.isDate($0.timestamp, inSameDayAs: today) }
            .count
    }

    var lastDiaper: DiaperLog? {
        self.sorted { $0.timestamp > $1.timestamp }.first
    }

    var timeSinceLastDiaper: TimeInterval? {
        guard let last = lastDiaper else { return nil }
        return Date().timeIntervalSince(last.timestamp)
    }

    var hasAbnormalStool: Bool {
        let recent = self.prefix(5)
        return recent.contains { log in
            if let color = log.color, !color.isNormal { return true }
            if let consistency = log.consistency, !consistency.isNormal { return true }
            return false
        }
    }
}
