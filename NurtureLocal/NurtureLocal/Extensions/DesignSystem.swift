//
//  DesignSystem.swift
//  NurtureLocal
//
//  Design system with "Liquid Glass" aesthetic
//  Color palette: Soft Sage, Warm Cream, Midnight Navy
//

import SwiftUI

// MARK: - Color Palette
struct NurtureColors {
    // Primary Colors
    static let sage = Color("Sage", bundle: nil)
    static let sageFallback = Color(red: 0.56, green: 0.69, blue: 0.60) // #8FB098

    static let cream = Color("Cream", bundle: nil)
    static let creamFallback = Color(red: 0.98, green: 0.96, blue: 0.92) // #FAF5EB

    static let navy = Color("Navy", bundle: nil)
    static let navyFallback = Color(red: 0.11, green: 0.14, blue: 0.23) // #1C243B

    // Semantic Colors
    static let feedingBlue = Color(red: 0.53, green: 0.73, blue: 0.87) // #87BADD
    static let sleepPurple = Color(red: 0.67, green: 0.60, blue: 0.82) // #AB99D1
    static let diaperGreen = Color(red: 0.60, green: 0.78, blue: 0.64) // #99C7A4
    static let milestoneGold = Color(red: 0.93, green: 0.78, blue: 0.47) // #EDC778
    static let healthRed = Color(red: 0.89, green: 0.52, blue: 0.52) // #E38585

    // Glass Colors
    static let glassLight = Color.white.opacity(0.7)
    static let glassDark = Color.black.opacity(0.3)

    // Adaptive colors
    static func glass(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? glassDark : glassLight
    }

    static func background(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? navyFallback : creamFallback
    }

    static func cardBackground(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.white.opacity(0.08)
            : Color.white.opacity(0.85)
    }

    static func text(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? .white : navyFallback
    }

    static func secondaryText(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.white.opacity(0.7)
            : navyFallback.opacity(0.6)
    }
}

// MARK: - Typography
struct NurtureTypography {
    // Using SF Pro Rounded for friendly feel
    static let largeTitle = Font.system(size: 34, weight: .bold, design: .rounded)
    static let title = Font.system(size: 28, weight: .bold, design: .rounded)
    static let title2 = Font.system(size: 22, weight: .semibold, design: .rounded)
    static let title3 = Font.system(size: 20, weight: .semibold, design: .rounded)
    static let headline = Font.system(size: 17, weight: .semibold, design: .rounded)
    static let body = Font.system(size: 17, weight: .regular, design: .rounded)
    static let callout = Font.system(size: 16, weight: .regular, design: .rounded)
    static let subheadline = Font.system(size: 15, weight: .regular, design: .rounded)
    static let footnote = Font.system(size: 13, weight: .regular, design: .rounded)
    static let caption = Font.system(size: 12, weight: .regular, design: .rounded)
    static let caption2 = Font.system(size: 11, weight: .regular, design: .rounded)

    // Special styles
    static let statNumber = Font.system(size: 42, weight: .bold, design: .rounded)
    static let cardTitle = Font.system(size: 14, weight: .semibold, design: .rounded)
    static let buttonText = Font.system(size: 16, weight: .semibold, design: .rounded)
}

// MARK: - Liquid Glass Effect
struct LiquidGlassBackground: ViewModifier {
    @Environment(\.colorScheme) var colorScheme

    var cornerRadius: CGFloat = 24
    var intensity: Double = 0.85

    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    // Base blur
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(.ultraThinMaterial)

                    // Glass overlay
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .fill(
                            colorScheme == .dark
                                ? Color.white.opacity(0.05 * intensity)
                                : Color.white.opacity(0.6 * intensity)
                        )

                    // Inner glow
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(colorScheme == .dark ? 0.2 : 0.8),
                                    Color.white.opacity(colorScheme == .dark ? 0.05 : 0.2)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
            }
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.3 : 0.08),
                radius: 20,
                x: 0,
                y: 10
            )
    }
}

extension View {
    func liquidGlass(cornerRadius: CGFloat = 24, intensity: Double = 0.85) -> some View {
        modifier(LiquidGlassBackground(cornerRadius: cornerRadius, intensity: intensity))
    }
}

// MARK: - Parallax Card Effect
struct ParallaxModifier: ViewModifier {
    @State private var offset: CGSize = .zero
    var intensity: CGFloat = 10

    func body(content: Content) -> some View {
        content
            .offset(x: offset.width / intensity, y: offset.height / intensity)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        withAnimation(.interactiveSpring()) {
                            offset = value.translation
                        }
                    }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) {
                            offset = .zero
                        }
                    }
            )
    }
}

extension View {
    func parallaxEffect(intensity: CGFloat = 10) -> some View {
        modifier(ParallaxModifier(intensity: intensity))
    }
}

// MARK: - Animated Gradient Background
struct AnimatedGradientBackground: View {
    @Environment(\.colorScheme) var colorScheme
    @State private var animateGradient = false

    var body: some View {
        LinearGradient(
            colors: colorScheme == .dark
                ? [
                    NurtureColors.navyFallback,
                    NurtureColors.navyFallback.opacity(0.8),
                    Color(red: 0.15, green: 0.18, blue: 0.32)
                ]
                : [
                    NurtureColors.creamFallback,
                    NurtureColors.sageFallback.opacity(0.2),
                    NurtureColors.creamFallback
                ],
            startPoint: animateGradient ? .topLeading : .bottomLeading,
            endPoint: animateGradient ? .bottomTrailing : .topTrailing
        )
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 8).repeatForever(autoreverses: true)) {
                animateGradient.toggle()
            }
        }
    }
}

// MARK: - Custom Button Styles
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.isEnabled) var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(NurtureTypography.buttonText)
            .foregroundColor(.white)
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
            .background {
                RoundedRectangle(cornerRadius: 16)
                    .fill(
                        LinearGradient(
                            colors: [
                                NurtureColors.sageFallback,
                                NurtureColors.sageFallback.opacity(0.8)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
            .opacity(isEnabled ? 1 : 0.6)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(NurtureTypography.buttonText)
            .foregroundColor(NurtureColors.sageFallback)
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
            .background {
                RoundedRectangle(cornerRadius: 16)
                    .stroke(NurtureColors.sageFallback, lineWidth: 2)
            }
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct QuickActionButtonStyle: ButtonStyle {
    let color: Color
    @Environment(\.colorScheme) var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(NurtureTypography.caption)
            .foregroundColor(colorScheme == .dark ? .white : NurtureColors.navyFallback)
            .frame(width: 72, height: 72)
            .background {
                Circle()
                    .fill(color.opacity(colorScheme == .dark ? 0.3 : 0.15))
            }
            .overlay {
                Circle()
                    .stroke(color.opacity(0.3), lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

// MARK: - Progress Ring
struct ProgressRing: View {
    let progress: Double
    let lineWidth: CGFloat
    let color: Color

    @State private var animatedProgress: Double = 0

    var body: some View {
        ZStack {
            // Background ring
            Circle()
                .stroke(
                    color.opacity(0.2),
                    lineWidth: lineWidth
                )

            // Progress ring
            Circle()
                .trim(from: 0, to: animatedProgress)
                .stroke(
                    AngularGradient(
                        colors: [color, color.opacity(0.6), color],
                        center: .center
                    ),
                    style: StrokeStyle(
                        lineWidth: lineWidth,
                        lineCap: .round
                    )
                )
                .rotationEffect(.degrees(-90))
        }
        .onAppear {
            withAnimation(.spring(response: 1, dampingFraction: 0.8)) {
                animatedProgress = progress
            }
        }
        .onChange(of: progress) { _, newValue in
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                animatedProgress = newValue
            }
        }
    }
}

// MARK: - Shimmer Effect
struct ShimmerModifier: ViewModifier {
    @State private var phase: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .overlay {
                GeometryReader { geometry in
                    LinearGradient(
                        colors: [
                            .clear,
                            .white.opacity(0.3),
                            .clear
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geometry.size.width * 2)
                    .offset(x: -geometry.size.width + (geometry.size.width * 2 * phase))
                }
                .mask(content)
            }
            .onAppear {
                withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                    phase = 1
                }
            }
    }
}

extension View {
    func shimmer() -> some View {
        modifier(ShimmerModifier())
    }
}

// MARK: - Soft Shadow
extension View {
    func softShadow(color: Color = .black.opacity(0.1), radius: CGFloat = 10, y: CGFloat = 5) -> some View {
        self.shadow(color: color, radius: radius, x: 0, y: y)
    }
}
