import SwiftUI
import UIKit

enum PlannerStyle {
    private static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 255) / 255,
                green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255,
                alpha: 1
            )
        })
    }

    static let background = adaptive(light: 0xF6F2E9, dark: 0x252522)
    static let surface = adaptive(light: 0xFFFDFA, dark: 0x32332F)
    static let text = adaptive(light: 0x292D29, dark: 0xF1EFE8)
    static let secondaryText = adaptive(light: 0x555D56, dark: 0xC0C5BB)
    static let sage = adaptive(light: 0x476751, dark: 0xA5C9AB)
    static let onSage = adaptive(light: 0xFFFFFF, dark: 0x202B22)
    static let sageSurface = adaptive(light: 0xE0EADF, dark: 0x394A3D)
    static let blue = adaptive(light: 0x506A7B, dark: 0xAAC4D5)
    static let lavender = adaptive(light: 0x6F6183, dark: 0xC7B7DE)
    static let separator = adaptive(light: 0xD4D9CF, dark: 0x50534C)

    static func heading(_ size: CGFloat) -> Font {
        .system(size: size, weight: .regular, design: .serif)
    }
}

private struct PlannerReducedMotion: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.transaction { transaction in
            if reduceMotion {
                transaction.animation = nil
                transaction.disablesAnimations = true
            }
        }
    }
}

extension View {
    func respectPlannerReducedMotion() -> some View {
        modifier(PlannerReducedMotion())
    }
}

struct PlanningDayMarker: View {
    let outcome: DayOutcome?

    var body: some View {
        ZStack {
            switch outcome {
            case .active:
                Circle().fill(PlannerStyle.sageSurface)
                Circle().strokeBorder(PlannerStyle.sage, lineWidth: 1)
            case .recovery:
                Circle().strokeBorder(PlannerStyle.lavender, lineWidth: 1.5)
            case .missed:
                Circle().strokeBorder(PlannerStyle.secondaryText, style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
            case nil:
                Color.clear
            }
        }
        .accessibilityHidden(true)
    }
}

struct PlannerCard<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(dynamicTypeSize.isAccessibilitySize ? 12 : 18)
            .background(PlannerStyle.surface, in: RoundedRectangle(cornerRadius: 20))
    }
}

struct PlannerPage<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) { content }
                .frame(maxWidth: 640, alignment: .leading)
                .padding(dynamicTypeSize.isAccessibilitySize ? 12 : 20)
                .frame(maxWidth: .infinity)
        }
        .foregroundStyle(PlannerStyle.text)
        .background(PlannerStyle.background.ignoresSafeArea())
    }
}
