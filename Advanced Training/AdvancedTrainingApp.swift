import SwiftUI

@main
struct AdvancedTrainingApp: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                PlanTab()
                    .tabItem { Label(AppStrings.Tab.plan, systemImage: AppSymbol.calendar) }

                ExerciseLibrary()
                    .tabItem { Label(AppStrings.Tab.library, systemImage: AppSymbol.rectangleStack) }

                BarbellTrackingTab()
                    .tabItem { Label(AppStrings.Tab.tracking, systemImage: AppSymbol.lineChart) }

                ProfileScreen()
                    .tabItem { Label(AppStrings.Tab.profile, systemImage: AppSymbol.personCropCircle) }
            }
            .tint(DemoTheme.accent)
            .preferredColorScheme(.dark)
        }
    }
}

enum DemoTheme {
    static let canvas = Color(white: 0.045)
    static let surface = Color(red: 0.095, green: 0.092, blue: 0.100)
    static let ink = Color(white: 0.96)
    static let muted = Color(white: 0.69)
    static let accent = Color(red: 1.0, green: 0.34, blue: 0.36)
    static let action = Color(red: 0.74, green: 0.08, blue: 0.17)
    static let ember = Color(red: 0.22, green: 0.078, blue: 0.103)
    static let line = Color(white: 0.22)
    static let warning = Color(red: 1.0, green: 0.70, blue: 0.38)
}

struct DemoPage<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                content
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .background(DemoTheme.canvas.ignoresSafeArea())
        .foregroundStyle(DemoTheme.ink)
    }
}

struct Panel<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DemoTheme.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(DemoTheme.line, lineWidth: 1)
        }
    }
}

struct DemoRow: View {
    let title: String
    var value: String? = nil
    var symbol: String? = nil
    var chevron = false

    var body: some View {
        HStack(spacing: 10) {
            if let symbol {
                Image(systemName: symbol)
                    .foregroundStyle(DemoTheme.accent)
                    .frame(width: 22)
            }
            Text(title)
                .foregroundStyle(DemoTheme.ink)
            Spacer(minLength: 10)
            if let value {
                Text(value)
                    .foregroundStyle(DemoTheme.muted)
                    .multilineTextAlignment(.trailing)
            }
            if chevron {
                Image(systemName: AppSymbol.chevronRight)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(DemoTheme.muted)
            }
        }
        .font(.subheadline)
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

struct PrimaryAction: View {
    var title: String
    var symbol: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol {
                    Image(systemName: symbol)
                }
                Text(title)
            }
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 46)
            .foregroundStyle(.white)
            .background(DemoTheme.action, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

struct SectionTitle: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(DemoTheme.ink)
            .accessibilityAddTraits(.isHeader)
    }
}

struct ChatBubble: View {
    let text: String
    var isUser = false

    var body: some View {
        Text(text)
            .font(.subheadline)
            .lineSpacing(5)
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(
                isUser ? DemoTheme.ember : DemoTheme.surface,
                in: RoundedRectangle(cornerRadius: 14)
            )
            .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
            .accessibilityLabel(isUser ? AppStrings.Common.userMessage(text) : AppStrings.Common.coachMessage(text))
    }
}

struct ChatComposer: View {
    let placeholder: String
    @Binding var text: String
    let onSend: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            TextField(placeholder, text: $text, axis: .vertical)
                .font(.subheadline)
                .lineLimit(1...3)
                .padding(.leading, 14)
                .padding(.vertical, 12)

            Button(action: onSend) {
                Image(systemName: AppSymbol.arrowUp)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(DemoTheme.action, in: Circle())
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(AppStrings.Common.send)
        }
        .padding(.trailing, 4)
        .background(DemoTheme.surface, in: RoundedRectangle(cornerRadius: 15))
        .overlay {
            RoundedRectangle(cornerRadius: 15)
                .strokeBorder(DemoTheme.line, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(DemoTheme.canvas)
    }
}
