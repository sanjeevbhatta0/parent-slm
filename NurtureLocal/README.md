# NurtureLocal

A privacy-first AI parenting assistant iOS app. Your "Expert in Your Pocket" that runs 100% offline using a local LLM to ensure baby data never leaves your device.

## Features

### Interactive Dashboard ("Command Center")
- **Daily Pulse View** with Liquid Glass cards showing:
  - Last Feed: Timer and amount
  - Sleep Status: Total hours today vs average
  - Milestone Progress: Developmental leap tracking
- **Quick Action Buttons**: Feed, Sleep, Diaper logging with instant SwiftData updates

### "The 2 AM Expert" (Local AI Chat)
- Chat interface powered by on-device Llama 3.2 1B
- **RAG Context Injection**: Automatically pulls last 24 hours of logs for personalized responses
- AI persona: Calm, evidence-based Pediatric Nurse
- Works completely offline - no internet required

### Smart Analytics & "Pattern Whisperer"
- Beautiful Swift Charts visualizations
- AI-generated pattern analysis
- Sleep, feeding, and diaper trend tracking
- Insights like "fussiness increases if afternoon nap < 40 mins"

### Monetization
- **Free Tier**: Basic logging + 5 AI questions/day
- **Pro Tier ($9.99/mo)**: Unlimited AI, Pattern Whisperer, Cloud Sync
- Stripe PaymentSheet integration

## Tech Stack

- **Language**: Swift 6 / SwiftUI
- **Database**: SwiftData (local-first, privacy-focused)
- **On-Device AI**: Llama 3.2 1B via ExecuTorch (4-bit quantization)
- **Architecture**: MVVM + Clean Architecture
- **Payments**: Stripe iOS SDK
- **UI**: "Liquid Glass" aesthetic with Dark Mode support

## Project Structure

```
NurtureLocal/
├── App/
│   ├── NurtureLocalApp.swift      # App entry point
│   └── ContentView.swift          # Root navigation
├── Models/
│   ├── Baby.swift                 # Baby profile model
│   ├── BabyLog.swift             # Unified log model
│   ├── FeedingLog.swift          # Feeding tracking
│   ├── SleepLog.swift            # Sleep tracking
│   ├── DiaperLog.swift           # Diaper tracking
│   ├── MilestoneRecord.swift     # Developmental milestones
│   ├── UserProfile.swift         # User & subscription state
│   └── ChatMessage.swift         # AI chat messages
├── Views/
│   ├── Dashboard/
│   │   ├── MainDashboardView.swift
│   │   └── DashboardCards.swift
│   ├── Chat/
│   │   └── ChatView.swift
│   ├── Analytics/
│   │   └── AnalyticsView.swift
│   ├── Settings/
│   │   └── SettingsView.swift
│   ├── Paywall/
│   │   └── PaywallView.swift
│   └── Components/
│       ├── LoggingSheets.swift
│       └── OnboardingView.swift
├── ViewModels/
│   └── ChatViewModel.swift
├── Services/
│   ├── AI/
│   │   ├── MLManager.swift       # ExecuTorch integration
│   │   └── AIService.swift       # High-level AI with RAG
│   └── Payments/
│       ├── StripeService.swift
│       └── SubscriptionManager.swift
├── Extensions/
│   └── DesignSystem.swift        # Liquid Glass UI components
└── Resources/
    └── Assets.xcassets/
```

## Requirements

- iOS 17.0+
- Xcode 15.0+
- Swift 6

## Setup

1. Clone the repository
2. Open `NurtureLocal.xcodeproj` in Xcode
3. Add Stripe publishable key in `StripeService.swift`
4. Download the Llama 3.2 1B model (4-bit quantized .pte file)
5. Add model to the app bundle or Documents directory
6. Build and run

## Model Setup

The app uses Llama 3.2 1B with 4-bit quantization for on-device inference:

1. Download the model from Meta/HuggingFace
2. Convert to ExecuTorch PTE format using the ExecuTorch tools
3. Place `llama-3.2-1b-instruct-q4.pte` in app bundle or Documents/Models/

## Privacy

NurtureLocal is designed with privacy as a core principle:

- **All data stays on device** - No cloud uploads ever
- **100% offline AI** - No API calls for AI features
- **No analytics tracking** - We don't collect usage data
- **Optional cloud sync** - Only for Pro users who want co-parent sharing

## UI Design

The app features a "Liquid Glass" aesthetic:

- **Color Palette**: Soft Sage (#8FB098), Warm Cream (#FAF5EB), Midnight Navy (#1C243B)
- **Typography**: SF Pro Rounded for friendly, approachable feel
- **Animations**: Spring animations with parallax card effects
- **Dark Mode**: Full support with adaptive colors

## License

Copyright 2024. All rights reserved.
