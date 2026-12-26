import SwiftUI

struct WorkoutProgress {
    static let setCount = 3

    struct SetResult {
        let reps: Int
        let effort: String
        let stability: String
    }

    var results: [SetResult] = []
    var clips: [Int: URL] = [:]

    var nextSet: Int { results.count + 1 }
    var isComplete: Bool { results.count == Self.setCount }

    func removeClips() {
        for clip in clips.values {
            try? FileManager.default.removeItem(at: clip)
        }
    }
}

struct WorkoutScreen: View {
    private struct SelectedSet: Identifiable {
        let id: Int
    }

    let exercise: Exercise
    @Binding var progress: WorkoutProgress
    let showExercise: () -> Void
    let report: () -> Void
    let finish: () -> Void

    @State private var effort = AppStrings.Workout.moderate
    @State private var stability = AppStrings.Workout.stable
    @State private var draftReps: Int?
    @State private var selectedSet: SelectedSet?

    private var targetReps: Int { exercise == .clean ? 3 : 5 }
    private var reps: Int { draftReps ?? targetReps }

    var body: some View {
        DemoPage {
            workoutHeader
            if !progress.isComplete {
                videoAction
                feedback
            }
            setHistory
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 4) {
                PrimaryAction(
                    title: progress.isComplete ? AppStrings.Workout.finish : AppStrings.Workout.confirm(progress.nextSet),
                    symbol: AppSymbol.checkmark,
                    action: confirmSet
                )
                Button(action: report) {
                    Label(AppStrings.Common.reportDiscomfort, systemImage: AppSymbol.exclamationmarkTriangle)
                        .foregroundStyle(DemoTheme.warning)
                        .font(.subheadline.weight(.medium))
                        .frame(minHeight: 44)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .background(DemoTheme.canvas)
        }
        .sheet(item: $selectedSet) { selected in
            SetVideoScreen(
                exercise: exercise,
                set: selected.id,
                editable: selected.id > progress.results.count,
                clip: Binding(
                    get: { progress.clips[selected.id] },
                    set: { progress.clips[selected.id] = $0 }
                )
            )
        }
        .navigationTitle(AppStrings.Workout.title)
    }

    private var workoutHeader: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(exercise.focus, systemImage: AppSymbol.boltFill)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(DemoTheme.accent)
                Spacer()
                Button(AppStrings.Workout.demo, systemImage: AppSymbol.playRectangle, action: showExercise)
                    .font(.caption.weight(.semibold))
                    .frame(minHeight: 44)
            }

            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(exercise.title)
                    .font(.title.weight(.heavy))
                Spacer(minLength: 4)
                let total = WorkoutProgress.setCount
                Text(AppStrings.Workout.progress(min(progress.nextSet, total), total: total))
                    .font(.title2.monospacedDigit().weight(.heavy))
                    .foregroundStyle(DemoTheme.accent)
                    .accessibilityLabel(AppStrings.Workout.progressLabel(progress.results.count, total: total))
            }
            HStack(spacing: 5) {
                ForEach(1...WorkoutProgress.setCount, id: \.self) { set in
                    Capsule()
                        .fill(set <= progress.results.count ? DemoTheme.accent :
                            set == progress.nextSet ? DemoTheme.action : DemoTheme.line)
                        .frame(height: 4)
                }
            }
            .accessibilityHidden(true)
            Text(progress.isComplete
                ? AppStrings.Workout.confirmed
                : AppStrings.Workout.target(set: progress.nextSet, reps: targetReps))
                .font(.subheadline)
                .foregroundStyle(DemoTheme.muted)
        }
    }

    private var videoAction: some View {
        let hasClip = progress.clips[progress.nextSet] != nil

        return Button {
            selectedSet = SelectedSet(id: progress.nextSet)
        } label: {
            Panel {
                DemoRow(
                    title: hasClip ? AppStrings.Workout.review : AppStrings.Workout.record,
                    value: hasClip ? AppStrings.Workout.recorded : nil,
                    symbol: hasClip ? AppSymbol.playRectangle : AppSymbol.videoFill,
                    chevron: true
                )
            }
        }
        .buttonStyle(.plain)
    }

    private var feedback: some View {
        VStack(alignment: .leading, spacing: 10) {
            Panel {
                Stepper(value: Binding(get: { reps }, set: { draftReps = $0 }), in: 0...30) {
                    HStack {
                        Text(AppStrings.Workout.actualReps)
                        Spacer()
                        Text(AppStrings.Common.reps(reps))
                            .monospacedDigit()
                            .foregroundStyle(DemoTheme.muted)
                    }
                    .font(.subheadline)
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
            }
            SectionTitle(AppStrings.Workout.effort)
            Picker(AppStrings.Workout.effort, selection: $effort) {
                ForEach(AppStrings.Workout.effortOptions, id: \.self) { Text($0) }
            }
            .pickerStyle(.segmented)
            SectionTitle(AppStrings.Workout.stability)
            Picker(AppStrings.Workout.stability, selection: $stability) {
                ForEach(AppStrings.Workout.stabilityOptions, id: \.self) { Text($0) }
            }
            .pickerStyle(.segmented)
        }
    }

    private var setHistory: some View {
        Panel {
            ForEach(1...WorkoutProgress.setCount, id: \.self) { set in
                if set > 1 {
                    Divider().padding(.horizontal, 14)
                }
                if set <= progress.results.count {
                    let result = progress.results[set - 1]
                    let value = AppStrings.Workout.summary(
                        reps: result.reps, effort: result.effort, stability: result.stability
                    )
                    if progress.clips[set] != nil {
                        Button {
                            selectedSet = SelectedSet(id: set)
                        } label: {
                            DemoRow(
                                title: AppStrings.Workout.setTitle(set),
                                value: value,
                                symbol: AppSymbol.playRectangle,
                                chevron: true
                            )
                        }
                        .buttonStyle(.plain)
                    } else {
                        DemoRow(title: AppStrings.Workout.setTitle(set), value: value, symbol: AppSymbol.checkmark)
                    }
                } else {
                    DemoRow(
                        title: AppStrings.Workout.setTitle(set),
                        value: set == progress.nextSet ? AppStrings.Workout.current : AppStrings.Workout.pending
                    )
                }
            }
        }
    }

    private func confirmSet() {
        if progress.isComplete {
            finish()
            return
        }
        progress.results.append(.init(reps: reps, effort: effort, stability: stability))
        draftReps = nil
        effort = AppStrings.Workout.moderate
        stability = AppStrings.Workout.stable
    }
}
