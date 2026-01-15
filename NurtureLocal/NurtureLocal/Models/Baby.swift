//
//  Baby.swift
//  NurtureLocal
//
//  Core baby profile model for SwiftData
//

import Foundation
import SwiftData

@Model
final class Baby {
    @Attribute(.unique) var id: UUID
    var name: String
    var dateOfBirth: Date
    var gender: Gender?
    var photoData: Data?
    var createdAt: Date
    var updatedAt: Date

    // Relationships
    @Relationship(deleteRule: .cascade, inverse: \FeedingLog.baby)
    var feedingLogs: [FeedingLog] = []

    @Relationship(deleteRule: .cascade, inverse: \SleepLog.baby)
    var sleepLogs: [SleepLog] = []

    @Relationship(deleteRule: .cascade, inverse: \DiaperLog.baby)
    var diaperLogs: [DiaperLog] = []

    @Relationship(deleteRule: .cascade, inverse: \MilestoneRecord.baby)
    var milestones: [MilestoneRecord] = []

    @Relationship(deleteRule: .cascade, inverse: \ChatMessage.baby)
    var chatMessages: [ChatMessage] = []

    // Computed Properties
    var ageInDays: Int {
        Calendar.current.dateComponents([.day], from: dateOfBirth, to: Date()).day ?? 0
    }

    var ageInWeeks: Int {
        ageInDays / 7
    }

    var ageInMonths: Int {
        Calendar.current.dateComponents([.month], from: dateOfBirth, to: Date()).month ?? 0
    }

    var ageDescription: String {
        if ageInMonths < 1 {
            return "\(ageInWeeks) week\(ageInWeeks == 1 ? "" : "s") old"
        } else if ageInMonths < 24 {
            return "\(ageInMonths) month\(ageInMonths == 1 ? "" : "s") old"
        } else {
            let years = ageInMonths / 12
            return "\(years) year\(years == 1 ? "" : "s") old"
        }
    }

    var developmentalStage: DevelopmentalStage {
        switch ageInWeeks {
        case 0..<4: return .newborn
        case 4..<8: return .leap1
        case 8..<12: return .leap2
        case 12..<19: return .leap3
        case 19..<26: return .leap4
        case 26..<37: return .leap5
        case 37..<46: return .leap6
        case 46..<55: return .leap7
        case 55..<64: return .leap8
        case 64..<75: return .leap9
        default: return .leap10
        }
    }

    init(
        id: UUID = UUID(),
        name: String,
        dateOfBirth: Date,
        gender: Gender? = nil,
        photoData: Data? = nil
    ) {
        self.id = id
        self.name = name
        self.dateOfBirth = dateOfBirth
        self.gender = gender
        self.photoData = photoData
        self.createdAt = Date()
        self.updatedAt = Date()
    }
}

// MARK: - Supporting Enums
enum Gender: String, Codable, CaseIterable {
    case male = "Male"
    case female = "Female"
    case other = "Other"
    case preferNotToSay = "Prefer not to say"
}

enum DevelopmentalStage: String, Codable, CaseIterable {
    case newborn = "Newborn"
    case leap1 = "Wonder Week 5"
    case leap2 = "Wonder Week 8"
    case leap3 = "Wonder Week 12"
    case leap4 = "Wonder Week 19"
    case leap5 = "Wonder Week 26"
    case leap6 = "Wonder Week 37"
    case leap7 = "Wonder Week 46"
    case leap8 = "Wonder Week 55"
    case leap9 = "Wonder Week 64"
    case leap10 = "Wonder Week 75"

    var description: String {
        switch self {
        case .newborn: return "Adjusting to the world"
        case .leap1: return "Changing Sensations"
        case .leap2: return "Patterns"
        case .leap3: return "Smooth Transitions"
        case .leap4: return "Events"
        case .leap5: return "Relationships"
        case .leap6: return "Categories"
        case .leap7: return "Sequences"
        case .leap8: return "Programs"
        case .leap9: return "Principles"
        case .leap10: return "Systems"
        }
    }

    var progressPercentage: Double {
        switch self {
        case .newborn: return 0.05
        case .leap1: return 0.10
        case .leap2: return 0.20
        case .leap3: return 0.30
        case .leap4: return 0.40
        case .leap5: return 0.50
        case .leap6: return 0.60
        case .leap7: return 0.70
        case .leap8: return 0.80
        case .leap9: return 0.90
        case .leap10: return 1.0
        }
    }
}
