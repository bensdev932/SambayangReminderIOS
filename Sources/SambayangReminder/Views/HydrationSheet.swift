import SwiftUI
import UIKit
import SambayangDomain

struct HydrationSheet: View {
    @Bindable var viewModel: HomeViewModel
    let isDark: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var showResetConfirm = false

    private var settings: WaterSettings {
        viewModel.hydrationState.settings
    }

    private func dateFromMinutes(_ minutesFromMidnight: Int) -> Date {
        let base = Calendar.current.startOfDay(for: Date())
        let clamped = max(0, min(1439, minutesFromMidnight))
        return Calendar.current.date(byAdding: .minute, value: clamped, to: base) ?? base
    }

    private func minutesFromDate(_ date: Date) -> Int {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
    }

    private func updateSettings(_ transform: (inout WaterSettings) -> Void) {
        var copy = settings
        transform(&copy)
        Task { await viewModel.updateWaterSettings(copy) }
    }

    var body: some View {
        let primaryText = AppTheme.primaryText(isDark: isDark)
        let secondaryText = AppTheme.secondaryText(isDark: isDark)
        let bgColor = AppTheme.background(isDark: isDark)

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    progressRingCard(primaryText: primaryText, secondaryText: secondaryText)
                    quickLogCard(primaryText: primaryText, secondaryText: secondaryText)
                    weeklyHistoryCard(primaryText: primaryText, secondaryText: secondaryText)
                    settingsCard(primaryText: primaryText, secondaryText: secondaryText)
                    todayLogCard(primaryText: primaryText, secondaryText: secondaryText)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .background(bgColor.ignoresSafeArea())
            .navigationTitle("Water & Reminders")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .alert("Reset Today's Water Log?", isPresented: $showResetConfirm) {
                Button("Reset Today", role: .destructive) {
                    Task { await viewModel.resetTodayWater() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This clears all water entries logged today. Previous days' history remains intact.")
            }
        }
    }

    @ViewBuilder
    private func progressRingCard(primaryText: Color, secondaryText: Color) -> some View {
        let totalMl = viewModel.todayWaterTotalMl
        let goalMl = settings.dailyGoalMl
        let fraction = viewModel.waterProgressFraction
        let remainingMl = viewModel.waterRemainingMl
        let reached = viewModel.isWaterGoalReached
        let pct = Int((fraction * 100).rounded())

        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(
                        Color(hex: isDark ? "#1E293B" : "#E2E8F0"),
                        style: StrokeStyle(lineWidth: 16, lineCap: .round)
                    )

                Circle()
                    .trim(from: 0, to: CGFloat(fraction))
                    .stroke(
                        AngularGradient(
                            gradient: Gradient(colors: reached
                                ? [AppTheme.emerald500, AppTheme.emerald600, AppTheme.emerald500]
                                : [AppTheme.cyan500, AppTheme.blue600, AppTheme.cyan500]),
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 16, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.35), value: fraction)

                VStack(spacing: 4) {
                    Text(HydrationEngine.formatLiters(totalMl))
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .foregroundStyle(primaryText)
                        .monospacedDigit()

                    Text("of \(HydrationEngine.formatLiters(goalMl))")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(secondaryText)

                    Text(reached
                         ? "Daily Goal Met!"
                         : "\(pct)% · \(HydrationEngine.formatLiters(remainingMl)) left")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(reached ? AppTheme.emerald600 : AppTheme.cyan600)
                        .padding(.top, 2)
                }
            }
            .frame(width: 170, height: 170)

            if viewModel.isFastingModeActive {
                HStack(spacing: 6) {
                    Image(systemName: "moon.stars.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(AppTheme.amber600)
                    Text("Fasting Mode Active · Paused Fajr–Maghrib")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.amber600)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(AppTheme.amber500.opacity(0.14), in: Capsule())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .padding(.horizontal, 16)
        .background(
            AppTheme.cardBackground(isDark: isDark),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppTheme.cardBorder(isDark: isDark), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func quickLogCard(primaryText: Color, secondaryText: Color) -> some View {
        let hasEntries = !viewModel.todayWaterEntries.isEmpty

        VStack(alignment: .leading, spacing: 12) {
            Text("Quick Log")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(primaryText)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(HydrationEngine.quickAddPresetsMl, id: \.self) { ml in
                    Button {
                        let gen = UIImpactFeedbackGenerator(style: .medium)
                        gen.impactOccurred()
                        Task { await viewModel.logWater(milliliters: ml) }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 15))
                            Text(HydrationEngine.formatAmount(ml))
                                .font(.system(size: 14, weight: .bold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(AppTheme.cyan600, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 10) {
                Button {
                    let gen = UIImpactFeedbackGenerator(style: .light)
                    gen.impactOccurred()
                    Task { await viewModel.undoLastWaterEntry() }
                } label: {
                    Label("Undo Last", systemImage: "arrow.uturn.backward")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(hasEntries ? primaryText : secondaryText.opacity(0.6))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            Color(hex: isDark ? "#1E293B" : "#F1F5F9"),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .disabled(!hasEntries)

                Button {
                    showResetConfirm = true
                } label: {
                    Label("Reset Today", systemImage: "trash")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(hasEntries ? AppTheme.red500 : secondaryText.opacity(0.6))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            Color(hex: isDark ? "#1E293B" : "#F1F5F9"),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
                .disabled(!hasEntries)
            }
        }
        .padding(16)
        .background(
            AppTheme.cardBackground(isDark: isDark),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppTheme.cardBorder(isDark: isDark), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func weeklyHistoryCard(primaryText: Color, secondaryText: Color) -> some View {
        let days = viewModel.waterLast7Days
        let streak = viewModel.waterStreakDays

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("7-Day Progress")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(primaryText)
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(streak > 0 ? AppTheme.amber500 : secondaryText)
                    Text("\(streak)-day streak")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(streak > 0 ? AppTheme.amber600 : secondaryText)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    Color(hex: isDark ? "#1E293B" : "#FEF3C7").opacity(streak > 0 ? 1 : 0.4),
                    in: Capsule()
                )
            }

            HStack(alignment: .bottom, spacing: 8) {
                ForEach(days) { day in
                    let ratio = min(1.0, max(0.0, Double(day.totalMl) / Double(max(1, day.goalMl))))
                    VStack(spacing: 6) {
                        Text(String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), Double(day.totalMl) / 1000.0))
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(secondaryText)
                            .monospacedDigit()

                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color(hex: isDark ? "#1E293B" : "#E2E8F0"))
                                .frame(height: 64)

                            if ratio > 0 {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(day.goalReached ? AppTheme.emerald500 : AppTheme.cyan500)
                                    .frame(height: max(6, 64 * CGFloat(ratio)))
                            }
                        }

                        Text(day.weekdayLabel)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(day.goalReached ? AppTheme.emerald600 : secondaryText)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(16)
        .background(
            AppTheme.cardBackground(isDark: isDark),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppTheme.cardBorder(isDark: isDark), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func settingsCard(primaryText: Color, secondaryText: Color) -> some View {
        let remindersBinding = Binding<Bool>(
            get: { settings.remindersEnabled },
            set: { newVal in updateSettings { $0.remindersEnabled = newVal } }
        )
        let fastingBinding = Binding<Bool>(
            get: { settings.fastingModeEnabled },
            set: { newVal in updateSettings { $0.fastingModeEnabled = newVal } }
        )
        let autoRamadanBinding = Binding<Bool>(
            get: { settings.autoFastingInRamadan },
            set: { newVal in updateSettings { $0.autoFastingInRamadan = newVal } }
        )
        let startBinding = Binding<Date>(
            get: { dateFromMinutes(settings.startMinutesFromMidnight) },
            set: { newDate in
                let newStart = minutesFromDate(newDate)
                updateSettings {
                    $0.startMinutesFromMidnight = newStart
                    if $0.endMinutesFromMidnight < newStart {
                        $0.endMinutesFromMidnight = min(1439, newStart + 60)
                    }
                }
            }
        )
        let endBinding = Binding<Date>(
            get: { dateFromMinutes(settings.endMinutesFromMidnight) },
            set: { newDate in
                let newEnd = minutesFromDate(newDate)
                updateSettings {
                    $0.endMinutesFromMidnight = max(newEnd, $0.startMinutesFromMidnight)
                }
            }
        )
        let cutoffBinding = Binding<Date>(
            get: { dateFromMinutes(settings.fastingCutoffMinutesFromMidnight) },
            set: { newDate in
                let newCutoff = minutesFromDate(newDate)
                updateSettings { $0.fastingCutoffMinutesFromMidnight = newCutoff }
            }
        )

        VStack(alignment: .leading, spacing: 14) {
            Text("Daily Goal & Schedule")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(primaryText)

            // Daily Goal in Liters
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Daily Target")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(secondaryText)
                    Spacer()
                    HStack(spacing: 10) {
                        Button {
                            updateSettings {
                                $0.dailyGoalMl = max(HydrationEngine.minGoalMl, $0.dailyGoalMl - HydrationEngine.goalStepMl)
                            }
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(settings.dailyGoalMl > HydrationEngine.minGoalMl ? AppTheme.cyan600 : secondaryText.opacity(0.4))
                        }
                        .buttonStyle(.plain)
                        .disabled(settings.dailyGoalMl <= HydrationEngine.minGoalMl)

                        Text(HydrationEngine.formatLiters(settings.dailyGoalMl))
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(primaryText)
                            .monospacedDigit()

                        Button {
                            updateSettings {
                                $0.dailyGoalMl = min(HydrationEngine.maxGoalMl, $0.dailyGoalMl + HydrationEngine.goalStepMl)
                            }
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(settings.dailyGoalMl < HydrationEngine.maxGoalMl ? AppTheme.cyan600 : secondaryText.opacity(0.4))
                        }
                        .buttonStyle(.plain)
                        .disabled(settings.dailyGoalMl >= HydrationEngine.maxGoalMl)
                    }
                }

                HStack(spacing: 8) {
                    ForEach(HydrationEngine.goalPresetsMl, id: \.self) { goal in
                        let selected = settings.dailyGoalMl == goal
                        Button {
                            updateSettings { $0.dailyGoalMl = goal }
                        } label: {
                            Text(HydrationEngine.formatGoalShort(goal))
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(selected ? .white : primaryText)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(
                                    selected ? AppTheme.cyan600 : Color(hex: isDark ? "#1E293B" : "#F1F5F9"),
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Divider()

            Toggle(isOn: remindersBinding) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Water Reminders")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(primaryText)
                    Text("Gentle system alert with lock-screen +250 / +500 mL actions")
                        .font(.system(size: 11))
                        .foregroundStyle(secondaryText)
                }
            }
            .tint(AppTheme.cyan600)

            if settings.remindersEnabled {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Remind Every")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(secondaryText)

                    HStack(spacing: 8) {
                        ForEach(HydrationEngine.intervalPresetsMinutes, id: \.self) { mins in
                            let selected = settings.intervalMinutes == mins
                            Button {
                                updateSettings { $0.intervalMinutes = mins }
                            } label: {
                                Text(HydrationEngine.formatInterval(mins))
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(selected ? .white : primaryText)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 7)
                                    .background(
                                        selected ? AppTheme.cyan600 : Color(hex: isDark ? "#1E293B" : "#F1F5F9"),
                                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if !viewModel.isFastingModeActive {
                    HStack(spacing: 12) {
                        HStack(spacing: 6) {
                            Text("Start")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(secondaryText)
                            DatePicker("Start", selection: startBinding, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }

                        Spacer()

                        HStack(spacing: 6) {
                            Text("End")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(secondaryText)
                            DatePicker("End", selection: endBinding, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }
                    }
                }

                Divider()

                Toggle(isOn: fastingBinding) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Fasting Mode (Pause Fajr–Maghrib)")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(primaryText)
                        Text("Reminds from Iftar (Maghrib) to cutoff + 30m before Fajr")
                            .font(.system(size: 11))
                            .foregroundStyle(secondaryText)
                    }
                }
                .tint(AppTheme.amber500)

                Toggle(isOn: autoRamadanBinding) {
                    Text("Auto-enable during Ramadan")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(secondaryText)
                }
                .tint(AppTheme.amber500)

                if viewModel.isFastingModeActive {
                    HStack {
                        Text("Evening Cutoff")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(secondaryText)
                        Spacer()
                        DatePicker("Evening Cutoff", selection: cutoffBinding, displayedComponents: .hourAndMinute)
                            .labelsHidden()
                    }
                }

                Divider()

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Next Reminder")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(secondaryText)
                        if viewModel.isWaterGoalReached {
                            Text("Paused today (goal met) — resumes tomorrow")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(AppTheme.emerald600)
                        } else if let nextDate = viewModel.nextWaterReminderDate {
                            Text(PrayerCalendar.formatPrayerTime(nextDate))
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(primaryText)
                        } else {
                            Text("Enable notifications in Settings")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(secondaryText)
                        }
                    }

                    Spacer()

                    Button {
                        Task { await viewModel.triggerTestWaterReminder() }
                    } label: {
                        Text("Test Alert (5s)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppTheme.cyan600)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(AppTheme.cyan500.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }

                if let msg = viewModel.waterTestMessage {
                    Text(msg)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(AppTheme.cyan600)
                }
            }
        }
        .padding(16)
        .background(
            AppTheme.cardBackground(isDark: isDark),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppTheme.cardBorder(isDark: isDark), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func todayLogCard(primaryText: Color, secondaryText: Color) -> some View {
        let entries = Array(viewModel.todayWaterEntries.reversed())

        VStack(alignment: .leading, spacing: 10) {
            Text("Today's Log (\(entries.count))")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(primaryText)

            if entries.isEmpty {
                Text("No water logged today yet. Tap +250 mL above to start.")
                    .font(.system(size: 12))
                    .foregroundStyle(secondaryText)
                    .padding(.vertical, 4)
            } else {
                ForEach(entries) { entry in
                    HStack {
                        Image(systemName: "drop.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(AppTheme.cyan600)
                        Text("+\(HydrationEngine.formatAmount(entry.milliliters))")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(primaryText)
                        Spacer()
                        Text(PrayerCalendar.formatPrayerTime(entry.timestamp))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(secondaryText)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            AppTheme.cardBackground(isDark: isDark),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppTheme.cardBorder(isDark: isDark), lineWidth: 1)
        )
    }
}
