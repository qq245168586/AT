import SwiftUI

struct PlanTab: View {
    private enum Route: Hashable {
        case chat(String)
        case draft
        case workout(Exercise)
        case discomfort
        case swap
        case exercise(Exercise)
    }

    @State private var path: [Route] = []
    @State private var hasPlan = false
    @State private var isRestDay = false
    @State private var rescheduled = false
    @State private var hasReplacement = false
    @State private var workoutPaused = false
    @State private var workoutCompleted = false
    @State private var showingSchedule = false
    @State private var week = 3
    @State private var goal = ""
    @State private var workouts: [Exercise: WorkoutProgress] = [:]

    private var mainExercise: Exercise {
        hasReplacement ? .splitSquat : .squat
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if hasPlan {
                    planOverview
                } else {
                    emptyPlan
                }
            }
            .navigationTitle(AppStrings.Tab.plan)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if hasPlan {
                    ToolbarItem(placement: .topBarTrailing) {
                        planMenu
                    }
                }
            }
            .navigationDestination(for: Route.self) { route in
                destination(route)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar(.hidden, for: .tabBar)
            }
            .sheet(isPresented: $showingSchedule) {
                ScheduleSheet(rescheduled: rescheduled) { newDate in
                    rescheduled = newDate
                }
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
            }
        }
    }

    private var emptyPlan: some View {
        VStack(spacing: 0) {
            Spacer()
            VStack(spacing: 12) {
                Image(systemName: AppSymbol.dumbbell)
                    .font(.system(size: 27, weight: .medium))
                    .foregroundStyle(DemoTheme.accent)
                    .frame(width: 62, height: 62)
                    .background(DemoTheme.ember, in: RoundedRectangle(cornerRadius: 19))
                    .accessibilityHidden(true)
                Text(AppStrings.Plan.prompt)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(DemoTheme.ink)
                Text(AppStrings.Plan.hint)
                    .font(.subheadline)
                    .foregroundStyle(DemoTheme.muted)
                Button(AppStrings.Plan.tryJump) {
                    path.append(.chat(AppStrings.Example.goal))
                }
                .font(.subheadline.weight(.medium))
                .padding(.top, 8)
                Button(AppStrings.Plan.tryRecording) {
                    path.append(.workout(.clean))
                }
                .font(.subheadline.weight(.medium))
            }
            .padding(.horizontal, 20)
            Spacer()
            ChatComposer(placeholder: AppStrings.Plan.goalPlaceholder, text: $goal) {
                let text = goal.trimmingCharacters(in: .whitespacesAndNewlines)
                path.append(.chat(text.isEmpty ? AppStrings.Example.goal : text))
                goal = ""
            }
        }
        .background(DemoTheme.canvas.ignoresSafeArea())
    }

    private var planMenu: some View {
        Menu {
            Button(AppStrings.Example.workout, systemImage: AppSymbol.dumbbell) {
                isRestDay = false
                rescheduled = false
                workoutCompleted = false
            }
            Button(AppStrings.Example.restDay, systemImage: AppSymbol.moon) {
                isRestDay = true
            }
            Button(AppStrings.Plan.preview, systemImage: AppSymbol.docText) {
                path.append(.draft)
            }
            Button(AppStrings.Example.clean, systemImage: AppSymbol.video) {
                path.append(.workout(.clean))
            }
            Button(AppStrings.Common.reportDiscomfort, systemImage: AppSymbol.exclamationmarkTriangle) {
                workoutPaused = true
                path.append(.discomfort)
            }
            Button(AppStrings.Example.reset, systemImage: AppSymbol.arrowCounterclockwise) {
                hasPlan = false
                isRestDay = false
                rescheduled = false
                hasReplacement = false
                workoutPaused = false
                workoutCompleted = false
                for workout in workouts.values {
                    workout.removeClips()
                }
                workouts.removeAll()
                week = 3
            }
        } label: {
            Image(systemName: AppSymbol.ellipsisCircle)
                .accessibilityLabel(AppStrings.Example.options)
        }
    }

    private var planOverview: some View {
        let todayHasSession = !isRestDay && !rescheduled
        let sessionHeading = workoutCompleted ? AppStrings.Plan.completed : AppStrings.Exercise.lowerBody
        let heading = todayHasSession ? sessionHeading : AppStrings.Plan.restDay
        let sessionIcon = workoutCompleted ? AppSymbol.checkmarkCircle : AppSymbol.dumbbell
        let sessionSummary = workoutPaused ? AppStrings.Plan.paused : AppStrings.Example.sessionSummary
        let nextSession = rescheduled ? AppStrings.Example.saturdaySession : AppStrings.Example.sundaySession

        return DemoPage {
            HStack {
                Label(AppStrings.Example.jumpGoal, systemImage: AppSymbol.scope)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DemoTheme.accent)
                Spacer()
                Text(AppStrings.Example.strengthStage)
                    .font(.caption)
                    .foregroundStyle(DemoTheme.muted)
            }

            Panel {
                VStack(alignment: .leading, spacing: 9) {
                    Text(AppStrings.Plan.todayLabel(isRestDay ? AppStrings.Day.friday : AppStrings.Day.thursday))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(DemoTheme.muted)
                    Label(
                        heading,
                        systemImage: todayHasSession ? sessionIcon : AppSymbol.moon
                    )
                    .font(.title3.weight(.semibold))
                    Text(!todayHasSession || workoutCompleted ? nextSession : sessionSummary)
                        .font(.subheadline)
                        .foregroundStyle(DemoTheme.muted)
                }
                .padding(14)

                if todayHasSession && !workoutCompleted {
                    Divider()
                    Button { path.append(.exercise(.ankle)) } label: {
                        DemoRow(title: Exercise.ankle.title, value: AppStrings.Example.warmupSets, chevron: true)
                    }
                    Divider().padding(.horizontal, 14)
                    Button { path.append(.swap) } label: {
                        DemoRow(title: mainExercise.title, value: AppStrings.Example.mainSets, chevron: true)
                    }
                    Divider().padding(.horizontal, 14)
                    Button { path.append(.exercise(.landing)) } label: {
                        DemoRow(title: Exercise.landing.title, value: AppStrings.Example.landingSets, chevron: true)
                    }

                    VStack(spacing: 4) {
                        PrimaryAction(
                            title: workoutPaused ? AppStrings.Plan.viewDiscomfort : AppStrings.Plan.start,
                            symbol: workoutPaused ? AppSymbol.textBubble : AppSymbol.playFill
                        ) {
                            path.append(workoutPaused ? .discomfort : .workout(mainExercise))
                        }
                        Button(AppStrings.Plan.reschedule) { showingSchedule = true }
                            .font(.subheadline.weight(.medium))
                            .frame(minHeight: 44)
                    }
                    .padding(14)
                } else if rescheduled {
                    Button(AppStrings.Plan.viewChanges) { showingSchedule = true }
                        .font(.subheadline.weight(.medium))
                        .frame(minHeight: 44)
                        .padding(.horizontal, 14)
                }
            }
            .buttonStyle(.plain)
            weekSchedule
        }
    }

    private var weekSchedule: some View {
        let sessionDay = rescheduled ? 5 : 3
        let today = isRestDay ? 4 : 3
        let sessions = [
            1: AppStrings.Exercise.takeoff,
            sessionDay: AppStrings.Exercise.lowerBody,
            6: AppStrings.Exercise.power
        ]

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                SectionTitle(AppStrings.Plan.calendar)
                Spacer()
                Button { week = 3 } label: {
                    Image(systemName: AppSymbol.chevronLeft).frame(width: 44, height: 44)
                }
                .accessibilityLabel(AppStrings.Plan.previousWeek)
                .disabled(week == 3)
                Text(AppStrings.Plan.week(week))
                    .font(.subheadline.monospacedDigit())
                Button { week = 4 } label: {
                    Image(systemName: AppSymbol.chevronRight).frame(width: 44, height: 44)
                }
                .accessibilityLabel(AppStrings.Plan.nextWeek)
                .disabled(week == 4)
            }

            Panel {
                ForEach(AppStrings.Day.weekdays.indices, id: \.self) { index in
                    if index > 0 {
                        Divider().padding(.horizontal, 14)
                    }
                    HStack(spacing: 12) {
                        Text(AppStrings.Day.weekdays[index])
                            .font(.subheadline.weight(.medium))
                        Text(sessions[index] ?? AppStrings.Plan.rest)
                            .font(.subheadline)
                            .foregroundStyle(sessions[index] == nil ? DemoTheme.muted : DemoTheme.ink)
                        Spacer()
                        if index == today && week == 3 {
                            Text(AppStrings.Plan.today)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(DemoTheme.accent)
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background(index == today && week == 3 ? DemoTheme.ember : .clear)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    @ViewBuilder
    private func destination(_ route: Route) -> some View {
        switch route {
        case let .chat(message):
            PlanningChat(initialMessage: message) { path.append(.draft) }
        case .draft:
            PlanDraft(
                discuss: {
                    if path.count > 1 {
                        path.removeLast()
                    } else {
                        path = [.chat(AppStrings.Example.goal)]
                    }
                },
                activate: {
                    hasPlan = true
                    path.removeAll()
                }
            )
        case let .workout(exercise):
            WorkoutScreen(
                exercise: exercise,
                progress: Binding(
                    get: { workouts[exercise, default: WorkoutProgress()] },
                    set: { workouts[exercise] = $0 }
                )
            ) {
                path.append(.exercise(exercise))
            } report: {
                if hasPlan && exercise == mainExercise {
                    workoutPaused = true
                }
                path = [.discomfort]
            } finish: {
                workoutCompleted = hasPlan && exercise == mainExercise
                path.removeLast()
            }
        case .discomfort:
            DiscomfortScreen {
                path.removeAll()
            }
        case .swap:
            SwapScreen(exercise: mainExercise) {
                path.append(.exercise(mainExercise))
            } apply: {
                hasReplacement = true
                path.removeLast()
            }
        case let .exercise(exercise):
            ExerciseDetail(exercise: exercise)
        }
    }
}

private struct PlanningChat: View {
    let initialMessage: String
    let preview: () -> Void
    @State private var reply = ""
    @State private var sentReply = AppStrings.Example.jumpHeight

    var body: some View {
        DemoPage {
            ChatBubble(text: initialMessage, isUser: true)
            ChatBubble(text: AppStrings.Example.jumpQuestion)
            ChatBubble(text: sentReply, isUser: true)
            ChatBubble(text: AppStrings.Example.draftReply)
            PrimaryAction(title: AppStrings.Plan.preview, symbol: AppSymbol.docText, action: preview)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ChatComposer(placeholder: AppStrings.Plan.messagePlaceholder, text: $reply) {
                if !reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    sentReply = reply
                    reply = ""
                }
            }
        }
        .navigationTitle(AppStrings.Plan.create)
    }
}

private struct PlanDraft: View {
    let discuss: () -> Void
    let activate: () -> Void

    var body: some View {
        DemoPage {
            HStack(alignment: .firstTextBaseline) {
                Text(AppStrings.Example.jumpGoal)
                    .font(.title2.weight(.semibold))
                Spacer()
                Text(AppStrings.Example.planDuration)
                    .font(.subheadline)
                    .foregroundStyle(DemoTheme.muted)
            }
            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(AppStrings.Plan.phases)
                Panel {
                    ForEach(MockData.phases.indices, id: \.self) { index in
                        if index > 0 {
                            Divider().padding(.horizontal, 14)
                        }
                        DemoRow(
                            title: MockData.phases[index].0,
                            value: MockData.phases[index].1,
                            symbol: AppSymbol.phase(index + 1)
                        )
                    }
                }
                Text(AppStrings.Plan.review)
                    .font(.caption)
                    .foregroundStyle(DemoTheme.muted)
            }

            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(AppStrings.Plan.firstWeek)
                Panel {
                    DemoRow(title: AppStrings.Day.tuesday, value: AppStrings.Exercise.takeoff)
                    Divider().padding(.horizontal, 14)
                    DemoRow(title: AppStrings.Day.thursday, value: AppStrings.Exercise.lowerBody)
                    Divider().padding(.horizontal, 14)
                    DemoRow(title: AppStrings.Day.saturday, value: AppStrings.Exercise.power)
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 4) {
                Button(AppStrings.Plan.discuss, action: discuss)
                    .font(.subheadline.weight(.medium))
                    .frame(minHeight: 44)
                PrimaryAction(title: AppStrings.Plan.activate, action: activate)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
            .background(DemoTheme.canvas)
        }
        .navigationTitle(AppStrings.Plan.draft)
    }
}

private struct ScheduleSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var saturday: Bool
    let onConfirm: (Bool) -> Void

    init(rescheduled: Bool, onConfirm: @escaping (Bool) -> Void) {
        _saturday = State(initialValue: rescheduled)
        self.onConfirm = onConfirm
    }

    var body: some View {
        DemoPage {
            Text(AppStrings.Plan.reschedule)
                .font(.headline)
            Panel {
                DemoRow(
                    title: AppStrings.Exercise.lowerBody,
                    value: saturday ? AppStrings.Day.saturday : AppStrings.Day.thursday,
                    symbol: AppSymbol.dumbbell
                )
            }
            Picker(AppStrings.Plan.date, selection: $saturday) {
                Text(AppStrings.Day.thursday).tag(false)
                Text(AppStrings.Day.saturday).tag(true)
            }
            .pickerStyle(.segmented)
            Text(AppStrings.Plan.unchanged)
                .font(.caption)
                .foregroundStyle(DemoTheme.muted)
            PrimaryAction(title: AppStrings.Plan.confirmReschedule) {
                onConfirm(saturday)
                dismiss()
            }
        }
    }
}
