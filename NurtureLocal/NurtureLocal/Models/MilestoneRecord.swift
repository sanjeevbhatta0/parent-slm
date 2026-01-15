//
//  MilestoneRecord.swift
//  NurtureLocal
//
//  Developmental milestone tracking
//

import Foundation
import SwiftData

@Model
final class MilestoneRecord {
    @Attribute(.unique) var id: UUID
    var baby: Baby?
    var milestone: MilestoneType
    var category: MilestoneCategory
    var achievedDate: Date?
    var notes: String?
    var photoData: Data?
    var createdAt: Date

    var isAchieved: Bool {
        achievedDate != nil
    }

    init(
        id: UUID = UUID(),
        baby: Baby? = nil,
        milestone: MilestoneType,
        category: MilestoneCategory,
        achievedDate: Date? = nil,
        notes: String? = nil,
        photoData: Data? = nil
    ) {
        self.id = id
        self.baby = baby
        self.milestone = milestone
        self.category = category
        self.achievedDate = achievedDate
        self.notes = notes
        self.photoData = photoData
        self.createdAt = Date()
    }

    func markAchieved(date: Date = Date(), notes: String? = nil) {
        self.achievedDate = date
        if let notes = notes {
            self.notes = notes
        }
    }
}

// MARK: - Milestone Categories
enum MilestoneCategory: String, Codable, CaseIterable {
    case motor = "Motor Skills"
    case cognitive = "Cognitive"
    case social = "Social & Emotional"
    case language = "Language"
    case selfCare = "Self-Care"

    var icon: String {
        switch self {
        case .motor: return "figure.walk"
        case .cognitive: return "brain.head.profile"
        case .social: return "heart.fill"
        case .language: return "bubble.left.fill"
        case .selfCare: return "hand.raised.fill"
        }
    }

    var color: String {
        switch self {
        case .motor: return "blue"
        case .cognitive: return "purple"
        case .social: return "pink"
        case .language: return "orange"
        case .selfCare: return "green"
        }
    }
}

// MARK: - Milestone Types
enum MilestoneType: String, Codable, CaseIterable {
    // Motor - 0-3 months
    case liftsHead = "Lifts head during tummy time"
    case followsObjects = "Follows objects with eyes"
    case bringsHandsToMouth = "Brings hands to mouth"

    // Motor - 4-6 months
    case rollsOver = "Rolls over"
    case sitsWithSupport = "Sits with support"
    case reachesForObjects = "Reaches for objects"

    // Motor - 7-9 months
    case sitsAlone = "Sits without support"
    case crawls = "Crawls"
    case pullsToStand = "Pulls to stand"

    // Motor - 10-12 months
    case stands = "Stands alone"
    case firstSteps = "First steps"
    case walksHoldingOn = "Walks holding furniture"

    // Cognitive
    case recognizesFaces = "Recognizes familiar faces"
    case respondsToName = "Responds to name"
    case findsHiddenObjects = "Finds hidden objects"
    case understandsNo = "Understands 'no'"

    // Social
    case socialSmile = "First social smile"
    case laughs = "Laughs out loud"
    case strangerAnxiety = "Shows stranger anxiety"
    case wavesGoodbye = "Waves goodbye"

    // Language
    case coos = "Coos and gurgles"
    case babbles = "Babbles"
    case firstWord = "First word"
    case saysMamaDada = "Says 'mama' or 'dada'"

    var category: MilestoneCategory {
        switch self {
        case .liftsHead, .followsObjects, .bringsHandsToMouth,
             .rollsOver, .sitsWithSupport, .reachesForObjects,
             .sitsAlone, .crawls, .pullsToStand,
             .stands, .firstSteps, .walksHoldingOn:
            return .motor
        case .recognizesFaces, .respondsToName, .findsHiddenObjects, .understandsNo:
            return .cognitive
        case .socialSmile, .laughs, .strangerAnxiety, .wavesGoodbye:
            return .social
        case .coos, .babbles, .firstWord, .saysMamaDada:
            return .language
        }
    }

    var typicalAgeWeeks: ClosedRange<Int> {
        switch self {
        case .liftsHead: return 4...8
        case .followsObjects: return 4...12
        case .bringsHandsToMouth: return 8...12
        case .rollsOver: return 12...24
        case .sitsWithSupport: return 16...24
        case .reachesForObjects: return 12...20
        case .sitsAlone: return 24...36
        case .crawls: return 28...44
        case .pullsToStand: return 32...44
        case .stands: return 40...52
        case .firstSteps: return 44...60
        case .walksHoldingOn: return 36...48
        case .recognizesFaces: return 4...12
        case .respondsToName: return 20...36
        case .findsHiddenObjects: return 28...40
        case .understandsNo: return 36...48
        case .socialSmile: return 4...8
        case .laughs: return 12...20
        case .strangerAnxiety: return 28...40
        case .wavesGoodbye: return 36...48
        case .coos: return 4...12
        case .babbles: return 16...28
        case .firstWord: return 40...60
        case .saysMamaDada: return 36...52
        }
    }
}

// MARK: - Milestone Statistics
extension Array where Element == MilestoneRecord {
    var achievedCount: Int {
        self.filter { $0.isAchieved }.count
    }

    var progressPercentage: Double {
        guard !isEmpty else { return 0 }
        return Double(achievedCount) / Double(count)
    }

    func milestones(for category: MilestoneCategory) -> [MilestoneRecord] {
        self.filter { $0.category == category }
    }

    var recentAchievements: [MilestoneRecord] {
        self.filter { $0.isAchieved }
            .sorted { ($0.achievedDate ?? Date()) > ($1.achievedDate ?? Date()) }
            .prefix(5)
            .map { $0 }
    }
}
