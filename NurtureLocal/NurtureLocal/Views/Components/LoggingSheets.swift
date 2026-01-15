//
//  LoggingSheets.swift
//  NurtureLocal
//
//  Quick action sheets for logging feeding, sleep, and diapers
//

import SwiftUI
import SwiftData

// MARK: - Log Feeding Sheet
struct LogFeedingSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) var dismiss

    @State private var feedingType: FeedingType = .bottle
    @State private var amount: Double = 120
    @State private var duration: Int = 15
    @State private var breastSide: BreastSide = .left
    @State private var notes: String = ""
    @State private var timestamp = Date()

    var body: some View {
        NavigationStack {
            ZStack {
                AnimatedGradientBackground()

                ScrollView {
                    VStack(spacing: 24) {
                        // Header Icon
                        ZStack {
                            Circle()
                                .fill(NurtureColors.feedingBlue.opacity(0.2))
                                .frame(width: 80, height: 80)

                            Image(systemName: "drop.fill")
                                .font(.system(size: 32))
                                .foregroundColor(NurtureColors.feedingBlue)
                        }
                        .padding(.top, 20)

                        // Feeding Type
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Feeding Type")
                                .font(NurtureTypography.headline)
                                .foregroundColor(NurtureColors.text(for: colorScheme))

                            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 12) {
                                ForEach(FeedingType.allCases, id: \.self) { type in
                                    FeedingTypeButton(type: type, isSelected: feedingType == type) {
                                        feedingType = type
                                    }
                                }
                            }
                        }
                        .padding(.horizontal)

                        // Breast Side (if applicable)
                        if feedingType == .breast {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Side")
                                    .font(NurtureTypography.headline)
                                    .foregroundColor(NurtureColors.text(for: colorScheme))

                                HStack(spacing: 12) {
                                    ForEach(BreastSide.allCases, id: \.self) { side in
                                        Button {
                                            breastSide = side
                                        } label: {
                                            Text(side.rawValue)
                                                .font(NurtureTypography.subheadline)
                                                .frame(maxWidth: .infinity)
                                                .padding(.vertical, 12)
                                                .background(
                                                    breastSide == side
                                                        ? NurtureColors.sageFallback.opacity(0.2)
                                                        : NurtureColors.cardBackground(for: colorScheme)
                                                )
                                                .foregroundColor(NurtureColors.text(for: colorScheme))
                                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                                .overlay {
                                                    if breastSide == side {
                                                        RoundedRectangle(cornerRadius: 12)
                                                            .stroke(NurtureColors.sageFallback, lineWidth: 2)
                                                    }
                                                }
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal)
                        }

                        // Amount (if applicable)
                        if feedingType != .breast {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Text("Amount")
                                        .font(NurtureTypography.headline)
                                        .foregroundColor(NurtureColors.text(for: colorScheme))

                                    Spacer()

                                    Text("\(Int(amount)) ml")
                                        .font(NurtureTypography.title2)
                                        .foregroundColor(NurtureColors.feedingBlue)
                                }

                                Slider(value: $amount, in: 0...300, step: 10)
                                    .tint(NurtureColors.feedingBlue)
                            }
                            .padding(.horizontal)
                        }

                        // Duration
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("Duration")
                                    .font(NurtureTypography.headline)
                                    .foregroundColor(NurtureColors.text(for: colorScheme))

                                Spacer()

                                Text("\(duration) min")
                                    .font(NurtureTypography.title2)
                                    .foregroundColor(NurtureColors.feedingBlue)
                            }

                            Slider(value: Binding(
                                get: { Double(duration) },
                                set: { duration = Int($0) }
                            ), in: 1...60, step: 1)
                            .tint(NurtureColors.feedingBlue)
                        }
                        .padding(.horizontal)

                        // Time
                        DatePicker("Time", selection: $timestamp, displayedComponents: [.date, .hourAndMinute])
                            .padding(.horizontal)

                        // Notes
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Notes (optional)")
                                .font(NurtureTypography.headline)
                                .foregroundColor(NurtureColors.text(for: colorScheme))

                            TextField("Add any notes...", text: $notes, axis: .vertical)
                                .lineLimit(3)
                                .padding(12)
                                .background(NurtureColors.cardBackground(for: colorScheme))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .padding(.horizontal)

                        // Save Button
                        Button {
                            saveFeeding()
                        } label: {
                            Text("Save Feeding")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.horizontal)
                        .padding(.top, 8)

                        Spacer(minLength: 40)
                    }
                }
            }
            .navigationTitle("Log Feeding")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func saveFeeding() {
        guard let baby = appState.currentBaby else { return }

        let log = FeedingLog(
            baby: baby,
            timestamp: timestamp,
            feedingType: feedingType,
            amountML: feedingType != .breast ? amount : nil,
            durationMinutes: duration,
            breastSide: feedingType == .breast ? breastSide : nil,
            notes: notes.isEmpty ? nil : notes
        )

        modelContext.insert(log)
        dismiss()
    }
}

// MARK: - Feeding Type Button
struct FeedingTypeButton: View {
    let type: FeedingType
    let isSelected: Bool
    let action: () -> Void

    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: type.icon)
                    .font(.system(size: 24))
                    .foregroundColor(isSelected ? NurtureColors.feedingBlue : NurtureColors.secondaryText(for: colorScheme))

                Text(type.rawValue)
                    .font(NurtureTypography.caption)
                    .foregroundColor(NurtureColors.text(for: colorScheme))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                isSelected
                    ? NurtureColors.feedingBlue.opacity(0.15)
                    : NurtureColors.cardBackground(for: colorScheme)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(NurtureColors.feedingBlue, lineWidth: 2)
                }
            }
        }
    }
}

// MARK: - Log Sleep Sheet
struct LogSleepSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) var dismiss

    @Query(sort: \SleepLog.startTime, order: .reverse) private var sleepLogs: [SleepLog]

    @State private var isStartingSleep = true
    @State private var startTime = Date()
    @State private var endTime = Date()
    @State private var quality: SleepQuality = .good
    @State private var location: SleepLocation = .crib
    @State private var notes: String = ""

    private var activeSleep: SleepLog? {
        sleepLogs.first { $0.isInProgress && $0.baby?.id == appState.currentBaby?.id }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AnimatedGradientBackground()

                ScrollView {
                    VStack(spacing: 24) {
                        // Header Icon
                        ZStack {
                            Circle()
                                .fill(NurtureColors.sleepPurple.opacity(0.2))
                                .frame(width: 80, height: 80)

                            Image(systemName: activeSleep != nil ? "moon.zzz.fill" : "moon.fill")
                                .font(.system(size: 32))
                                .foregroundColor(NurtureColors.sleepPurple)
                        }
                        .padding(.top, 20)

                        if let active = activeSleep {
                            // Currently sleeping - show wake up option
                            VStack(spacing: 16) {
                                Text("Currently Sleeping")
                                    .font(NurtureTypography.headline)
                                    .foregroundColor(NurtureColors.text(for: colorScheme))

                                Text(active.formattedDuration)
                                    .font(NurtureTypography.statNumber)
                                    .foregroundColor(NurtureColors.sleepPurple)

                                Text("Started at \(active.startTime.formatted(date: .omitted, time: .shortened))")
                                    .font(NurtureTypography.caption)
                                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))

                                // Quality picker
                                VStack(alignment: .leading, spacing: 12) {
                                    Text("How was the sleep?")
                                        .font(NurtureTypography.headline)
                                        .foregroundColor(NurtureColors.text(for: colorScheme))

                                    HStack(spacing: 8) {
                                        ForEach(SleepQuality.allCases, id: \.self) { q in
                                            Button {
                                                quality = q
                                            } label: {
                                                VStack(spacing: 4) {
                                                    Image(systemName: q.emoji)
                                                        .font(.system(size: 20))
                                                    Text(q.rawValue)
                                                        .font(NurtureTypography.caption2)
                                                }
                                                .foregroundColor(quality == q ? NurtureColors.sleepPurple : NurtureColors.secondaryText(for: colorScheme))
                                                .frame(maxWidth: .infinity)
                                                .padding(.vertical, 12)
                                                .background(
                                                    quality == q
                                                        ? NurtureColors.sleepPurple.opacity(0.15)
                                                        : Color.clear
                                                )
                                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                            }
                                        }
                                    }
                                }
                                .padding(.horizontal)

                                Button {
                                    wakeUp(sleepLog: active)
                                } label: {
                                    Text("Wake Up")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(PrimaryButtonStyle())
                                .padding(.horizontal)
                            }
                        } else {
                            // Start/Log sleep
                            Picker("Mode", selection: $isStartingSleep) {
                                Text("Start Sleep Now").tag(true)
                                Text("Log Past Sleep").tag(false)
                            }
                            .pickerStyle(.segmented)
                            .padding(.horizontal)

                            if !isStartingSleep {
                                // Time pickers for past sleep
                                VStack(alignment: .leading, spacing: 16) {
                                    DatePicker("Fell Asleep", selection: $startTime, displayedComponents: [.date, .hourAndMinute])

                                    DatePicker("Woke Up", selection: $endTime, in: startTime..., displayedComponents: [.date, .hourAndMinute])
                                }
                                .padding(.horizontal)

                                // Quality
                                VStack(alignment: .leading, spacing: 12) {
                                    Text("Sleep Quality")
                                        .font(NurtureTypography.headline)
                                        .foregroundColor(NurtureColors.text(for: colorScheme))

                                    HStack(spacing: 8) {
                                        ForEach(SleepQuality.allCases, id: \.self) { q in
                                            Button {
                                                quality = q
                                            } label: {
                                                VStack(spacing: 4) {
                                                    Image(systemName: q.emoji)
                                                        .font(.system(size: 18))
                                                    Text(q.rawValue)
                                                        .font(NurtureTypography.caption2)
                                                }
                                                .foregroundColor(quality == q ? NurtureColors.sleepPurple : NurtureColors.secondaryText(for: colorScheme))
                                                .frame(maxWidth: .infinity)
                                                .padding(.vertical, 10)
                                                .background(
                                                    quality == q
                                                        ? NurtureColors.sleepPurple.opacity(0.15)
                                                        : Color.clear
                                                )
                                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                            }
                                        }
                                    }
                                }
                                .padding(.horizontal)
                            }

                            // Location
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Location")
                                    .font(NurtureTypography.headline)
                                    .foregroundColor(NurtureColors.text(for: colorScheme))

                                FlowLayout(spacing: 8) {
                                    ForEach(SleepLocation.allCases, id: \.self) { loc in
                                        Button {
                                            location = loc
                                        } label: {
                                            Text(loc.rawValue)
                                                .font(NurtureTypography.caption)
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 8)
                                                .background(
                                                    location == loc
                                                        ? NurtureColors.sleepPurple.opacity(0.15)
                                                        : NurtureColors.cardBackground(for: colorScheme)
                                                )
                                                .foregroundColor(NurtureColors.text(for: colorScheme))
                                                .clipShape(Capsule())
                                                .overlay {
                                                    if location == loc {
                                                        Capsule()
                                                            .stroke(NurtureColors.sleepPurple, lineWidth: 1)
                                                    }
                                                }
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal)

                            // Notes
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Notes (optional)")
                                    .font(NurtureTypography.headline)
                                    .foregroundColor(NurtureColors.text(for: colorScheme))

                                TextField("Add any notes...", text: $notes, axis: .vertical)
                                    .lineLimit(3)
                                    .padding(12)
                                    .background(NurtureColors.cardBackground(for: colorScheme))
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .padding(.horizontal)

                            // Save Button
                            Button {
                                if isStartingSleep {
                                    startSleep()
                                } else {
                                    logPastSleep()
                                }
                            } label: {
                                Text(isStartingSleep ? "Start Sleep" : "Save Sleep")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(PrimaryButtonStyle())
                            .padding(.horizontal)
                        }

                        Spacer(minLength: 40)
                    }
                }
            }
            .navigationTitle("Log Sleep")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func startSleep() {
        guard let baby = appState.currentBaby else { return }

        let log = SleepLog(
            baby: baby,
            startTime: Date(),
            location: location,
            notes: notes.isEmpty ? nil : notes
        )

        modelContext.insert(log)
        dismiss()
    }

    private func logPastSleep() {
        guard let baby = appState.currentBaby else { return }

        let log = SleepLog(
            baby: baby,
            startTime: startTime,
            endTime: endTime,
            quality: quality,
            location: location,
            notes: notes.isEmpty ? nil : notes
        )

        modelContext.insert(log)
        dismiss()
    }

    private func wakeUp(sleepLog: SleepLog) {
        sleepLog.wakeUp(quality: quality)
        dismiss()
    }
}

// MARK: - Log Diaper Sheet
struct LogDiaperSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) var dismiss

    @State private var diaperType: DiaperType = .wet
    @State private var stoolColor: StoolColor?
    @State private var consistency: StoolConsistency?
    @State private var hasRash = false
    @State private var notes: String = ""
    @State private var timestamp = Date()

    var body: some View {
        NavigationStack {
            ZStack {
                AnimatedGradientBackground()

                ScrollView {
                    VStack(spacing: 24) {
                        // Header Icon
                        ZStack {
                            Circle()
                                .fill(NurtureColors.diaperGreen.opacity(0.2))
                                .frame(width: 80, height: 80)

                            Image(systemName: "leaf.fill")
                                .font(.system(size: 32))
                                .foregroundColor(NurtureColors.diaperGreen)
                        }
                        .padding(.top, 20)

                        // Diaper Type
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Diaper Type")
                                .font(NurtureTypography.headline)
                                .foregroundColor(NurtureColors.text(for: colorScheme))

                            HStack(spacing: 12) {
                                ForEach(DiaperType.allCases, id: \.self) { type in
                                    Button {
                                        diaperType = type
                                    } label: {
                                        VStack(spacing: 8) {
                                            Image(systemName: type.icon)
                                                .font(.system(size: 24))
                                                .foregroundColor(
                                                    diaperType == type
                                                        ? NurtureColors.diaperGreen
                                                        : NurtureColors.secondaryText(for: colorScheme)
                                                )

                                            Text(type.rawValue)
                                                .font(NurtureTypography.caption)
                                                .foregroundColor(NurtureColors.text(for: colorScheme))
                                        }
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 16)
                                        .background(
                                            diaperType == type
                                                ? NurtureColors.diaperGreen.opacity(0.15)
                                                : NurtureColors.cardBackground(for: colorScheme)
                                        )
                                        .clipShape(RoundedRectangle(cornerRadius: 12))
                                        .overlay {
                                            if diaperType == type {
                                                RoundedRectangle(cornerRadius: 12)
                                                    .stroke(NurtureColors.diaperGreen, lineWidth: 2)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal)

                        // Stool Details (if dirty)
                        if diaperType == .dirty || diaperType == .both {
                            // Color
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Stool Color")
                                    .font(NurtureTypography.headline)
                                    .foregroundColor(NurtureColors.text(for: colorScheme))

                                FlowLayout(spacing: 8) {
                                    ForEach(StoolColor.allCases, id: \.self) { color in
                                        Button {
                                            stoolColor = color
                                        } label: {
                                            HStack(spacing: 4) {
                                                Circle()
                                                    .fill(colorForStool(color))
                                                    .frame(width: 12, height: 12)
                                                Text(color.rawValue)
                                                    .font(NurtureTypography.caption)
                                            }
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(
                                                stoolColor == color
                                                    ? NurtureColors.diaperGreen.opacity(0.15)
                                                    : NurtureColors.cardBackground(for: colorScheme)
                                            )
                                            .foregroundColor(NurtureColors.text(for: colorScheme))
                                            .clipShape(Capsule())
                                        }
                                    }
                                }

                                if let color = stoolColor, let note = color.healthNote {
                                    HStack {
                                        Image(systemName: "exclamationmark.triangle.fill")
                                            .foregroundColor(NurtureColors.healthRed)
                                        Text(note)
                                            .font(NurtureTypography.caption)
                                            .foregroundColor(NurtureColors.healthRed)
                                    }
                                    .padding(12)
                                    .background(NurtureColors.healthRed.opacity(0.1))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                            }
                            .padding(.horizontal)

                            // Consistency
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Consistency")
                                    .font(NurtureTypography.headline)
                                    .foregroundColor(NurtureColors.text(for: colorScheme))

                                FlowLayout(spacing: 8) {
                                    ForEach(StoolConsistency.allCases, id: \.self) { c in
                                        Button {
                                            consistency = c
                                        } label: {
                                            Text(c.rawValue)
                                                .font(NurtureTypography.caption)
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 8)
                                                .background(
                                                    consistency == c
                                                        ? NurtureColors.diaperGreen.opacity(0.15)
                                                        : NurtureColors.cardBackground(for: colorScheme)
                                                )
                                                .foregroundColor(NurtureColors.text(for: colorScheme))
                                                .clipShape(Capsule())
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal)
                        }

                        // Rash
                        Toggle(isOn: $hasRash) {
                            HStack {
                                Image(systemName: "bandage.fill")
                                    .foregroundColor(hasRash ? NurtureColors.healthRed : NurtureColors.secondaryText(for: colorScheme))
                                Text("Diaper Rash Present")
                            }
                        }
                        .padding(.horizontal)
                        .tint(NurtureColors.healthRed)

                        // Time
                        DatePicker("Time", selection: $timestamp, displayedComponents: [.date, .hourAndMinute])
                            .padding(.horizontal)

                        // Notes
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Notes (optional)")
                                .font(NurtureTypography.headline)
                                .foregroundColor(NurtureColors.text(for: colorScheme))

                            TextField("Add any notes...", text: $notes, axis: .vertical)
                                .lineLimit(3)
                                .padding(12)
                                .background(NurtureColors.cardBackground(for: colorScheme))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .padding(.horizontal)

                        // Save Button
                        Button {
                            saveDiaper()
                        } label: {
                            Text("Save Diaper Change")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.horizontal)
                        .padding(.top, 8)

                        Spacer(minLength: 40)
                    }
                }
            }
            .navigationTitle("Log Diaper")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func colorForStool(_ stoolColor: StoolColor) -> Color {
        switch stoolColor {
        case .yellow: return .yellow
        case .mustard: return Color(red: 0.85, green: 0.65, blue: 0.13)
        case .green: return .green
        case .brown: return .brown
        case .black: return .black
        case .red: return .red
        case .white: return .gray.opacity(0.3)
        }
    }

    private func saveDiaper() {
        guard let baby = appState.currentBaby else { return }

        let log = DiaperLog(
            baby: baby,
            timestamp: timestamp,
            type: diaperType,
            color: (diaperType == .dirty || diaperType == .both) ? stoolColor : nil,
            consistency: (diaperType == .dirty || diaperType == .both) ? consistency : nil,
            hasRash: hasRash,
            notes: notes.isEmpty ? nil : notes
        )

        modelContext.insert(log)
        dismiss()
    }
}

#Preview("Feeding") {
    LogFeedingSheet()
        .environmentObject(AppState())
}

#Preview("Sleep") {
    LogSleepSheet()
        .environmentObject(AppState())
        .modelContainer(for: SleepLog.self, inMemory: true)
}

#Preview("Diaper") {
    LogDiaperSheet()
        .environmentObject(AppState())
}
