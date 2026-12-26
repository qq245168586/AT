import SwiftUI

struct ExerciseLibrary: View {
    @State private var query = ""
    @State private var equipment = AppStrings.Library.all

    private var exercises: [Exercise] {
        Exercise.catalog.filter { exercise in
            let matchesEquipment = equipment == AppStrings.Library.all || exercise.equipment == equipment
            let matchesQuery = query.isEmpty || exercise.title.localizedStandardContains(query)
            return matchesEquipment && matchesQuery
        }
    }

    var body: some View {
        NavigationStack {
            DemoPage {
                HStack(spacing: 10) {
                    Image(systemName: AppSymbol.search)
                        .foregroundStyle(DemoTheme.muted)
                        .accessibilityHidden(true)
                    TextField(AppStrings.Library.search, text: $query)
                        .font(.subheadline)
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 46)
                .background(DemoTheme.surface, in: RoundedRectangle(cornerRadius: 12))

                Picker(AppStrings.Library.equipment, selection: $equipment) {
                    ForEach(AppStrings.Library.filters, id: \.self) { Text($0) }
                }
                .pickerStyle(.segmented)

                if exercises.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    Panel {
                        ForEach(exercises) { exercise in
                            if exercise != exercises.first {
                                Divider().padding(.horizontal, 14)
                            }
                            NavigationLink(value: exercise) {
                                exerciseRow(exercise)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(AppStrings.Tab.library)
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Exercise.self) { exercise in
                ExerciseDetail(exercise: exercise)
                    .toolbar(.hidden, for: .tabBar)
            }
        }
    }

    private func exerciseRow(_ exercise: Exercise) -> some View {
        HStack(spacing: 12) {
            Image(systemName: exercise.symbol)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(DemoTheme.accent)
                .frame(width: 50, height: 46)
                .background(DemoTheme.ember, in: RoundedRectangle(cornerRadius: 10))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(exercise.title)
                    .font(.subheadline.weight(.semibold))
                Text(AppStrings.Library.details(equipment: exercise.equipment, focus: exercise.focus))
                    .font(.caption)
                    .foregroundStyle(DemoTheme.muted)
            }
            Spacer()
            Image(systemName: AppSymbol.chevronRight)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(DemoTheme.muted)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

struct ExerciseDetail: View {
    let exercise: Exercise
    @State private var showingPreview = false

    var body: some View {
        DemoPage {
            Button {
                showingPreview = true
            } label: {
                VStack(spacing: 13) {
                    Image(systemName: exercise.symbol)
                        .font(.system(size: 54, weight: .light))
                        .accessibilityHidden(true)
                    Label(AppStrings.Library.demo, systemImage: AppSymbol.playCircle)
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(DemoTheme.accent)
                .frame(maxWidth: .infinity, minHeight: 156)
                .background(DemoTheme.ember, in: RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)

            Label(
                AppStrings.Library.details(equipment: exercise.equipment, focus: exercise.focus),
                systemImage: AppSymbol.tag
            )
                .font(.caption)
                .foregroundStyle(DemoTheme.muted)

            VStack(alignment: .leading, spacing: 8) {
                SectionTitle(AppStrings.Library.cues)
                Panel {
                    ForEach(exercise.cues, id: \.self) { cue in
                        DemoRow(title: cue, symbol: AppSymbol.checkmarkCircle)
                    }
                }
            }
        }
        .navigationTitle(exercise.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingPreview) {
            VStack {
                HStack {
                    Spacer()
                    Button(AppStrings.Common.close) { showingPreview = false }
                        .frame(minHeight: 44)
                }
                ContentUnavailableView(
                    AppStrings.Library.demoPlaceholder,
                    systemImage: exercise.symbol,
                    description: Text(exercise.title)
                )
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
    }
}

struct ProfileScreen: View {
    @State private var nickname = AppStrings.Profile.defaultName
    @State private var showingEditor = false

    var body: some View {
        NavigationStack {
            DemoPage {
                HStack(spacing: 12) {
                    Image(systemName: AppSymbol.person)
                        .font(.system(size: 22))
                        .foregroundStyle(DemoTheme.accent)
                        .frame(width: 50, height: 50)
                        .background(DemoTheme.ember, in: Circle())
                        .accessibilityHidden(true)
                    Text(nickname)
                        .font(.title3.weight(.semibold))
                }

                SectionTitle(AppStrings.Profile.basics)
                Panel {
                    DemoRow(title: AppStrings.Profile.nickname, value: nickname)
                    Divider().padding(.horizontal, 14)
                    DemoRow(title: AppStrings.Profile.experience, value: AppStrings.Example.experience)
                }

                SectionTitle(AppStrings.Profile.conditions)
                Panel {
                    DemoRow(title: AppStrings.Profile.days, value: AppStrings.Example.availableDays)
                    Divider().padding(.horizontal, 14)
                    DemoRow(title: AppStrings.Profile.equipment, value: AppStrings.Example.equipment)
                    Divider().padding(.horizontal, 14)
                    DemoRow(title: AppStrings.Profile.jumpBaseline, value: AppStrings.Example.jumpHeight)
                }

                PrimaryAction(title: AppStrings.Profile.edit, symbol: AppSymbol.pencil) {
                    showingEditor = true
                }
            }
            .navigationTitle(AppStrings.Tab.profile)
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showingEditor) {
                NavigationStack {
                    Form {
                        TextField(AppStrings.Profile.nickname, text: $nickname)
                    }
                    .navigationTitle(AppStrings.Profile.edit)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(AppStrings.Common.done) { showingEditor = false }
                        }
                    }
                }
                .presentationDetents([.medium])
            }
        }
    }
}
