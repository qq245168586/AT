import SwiftUI

struct DiscomfortScreen: View {
    let finish: () -> Void
    @State private var note = ""
    @State private var submittedNote: String?

    var body: some View {
        DemoPage {
            Label(AppStrings.Discomfort.paused, systemImage: AppSymbol.pauseCircle)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DemoTheme.warning)
            ChatBubble(text: AppStrings.Discomfort.exampleReport, isUser: true)
            ChatBubble(text: AppStrings.Discomfort.exampleQuestion)
            ChatBubble(text: AppStrings.Discomfort.exampleReply, isUser: true)
            if let submittedNote {
                ChatBubble(text: submittedNote, isUser: true)
            }
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(AppStrings.Discomfort.exampleAssessment)
                Panel {
                    DemoRow(
                        title: AppStrings.Discomfort.current,
                        value: AppStrings.Discomfort.pauseLowerBody,
                        symbol: AppSymbol.pauseCircle
                    )
                    Divider().padding(.horizontal, 14)
                    DemoRow(
                        title: AppStrings.Discomfort.followUp,
                        value: AppStrings.Discomfort.awaitingReview,
                        symbol: AppSymbol.calendar
                    )
                }
                Text(AppStrings.Discomfort.demoNote)
                    .font(.caption)
                    .foregroundStyle(DemoTheme.muted)
            }
            PrimaryAction(title: AppStrings.Discomfort.returnToPlan, action: finish)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ChatComposer(placeholder: AppStrings.Discomfort.detailsPlaceholder, text: $note) {
                let text = note.trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    submittedNote = text
                    note = ""
                }
            }
        }
        .navigationTitle(AppStrings.Discomfort.title)
    }
}

struct SwapScreen: View {
    let exercise: Exercise
    let showExercise: () -> Void
    let apply: () -> Void
    @State private var scope = AppStrings.Replacement.once
    @State private var reason = ""
    @State private var submittedReason: String?

    var body: some View {
        DemoPage {
            Label(AppStrings.Exercise.lowerBody, systemImage: AppSymbol.calendar)
                .font(.subheadline)
                .foregroundStyle(DemoTheme.muted)
            ChatBubble(
                text: submittedReason ?? AppStrings.Replacement.request(exercise.title),
                isUser: true
            )
            if exercise == .splitSquat {
                Panel {
                    DemoRow(
                        title: AppStrings.Replacement.current,
                        value: exercise.title,
                        symbol: AppSymbol.checkmarkCircle
                    )
                }
                Button(AppStrings.Replacement.details, action: showExercise)
                    .frame(minHeight: 44)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    SectionTitle(AppStrings.Replacement.preview)
                    Panel {
                        Button(action: showExercise) {
                            DemoRow(title: AppStrings.Replacement.original, value: exercise.title, chevron: true)
                        }
                        .buttonStyle(.plain)
                        Divider().padding(.horizontal, 14)
                        DemoRow(title: AppStrings.Replacement.alternative, value: Exercise.splitSquat.title)
                        Divider().padding(.horizontal, 14)
                        DemoRow(title: AppStrings.Replacement.sets, value: AppStrings.Replacement.exampleSets)
                    }
                    Picker(AppStrings.Replacement.scope, selection: $scope) {
                        Text(AppStrings.Replacement.once).tag(AppStrings.Replacement.once)
                        Text(AppStrings.Replacement.future).tag(AppStrings.Replacement.future)
                    }
                    .pickerStyle(.segmented)
                }
                PrimaryAction(title: AppStrings.Replacement.confirm, action: apply)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ChatComposer(placeholder: AppStrings.Replacement.preferencePlaceholder, text: $reason) {
                let text = reason.trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty {
                    submittedReason = text
                    reason = ""
                }
            }
        }
        .navigationTitle(AppStrings.Replacement.title)
    }
}
