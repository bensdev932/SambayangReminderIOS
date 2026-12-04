import SwiftUI
import UIKit
import SambayangDomain

struct WaterIntakeCardView: View {
    let todayTotalMl: Int
    let goalMl: Int
    let progressFraction: Double
    let isGoalReached: Bool
    let isFastingActive: Bool
    let remindersEnabled: Bool
    let nextReminderDate: Date?
    let isDark: Bool
    let onQuickAdd250: () -> Void
    let onOpenSheet: () -> Void

    private var subtitleText: String {
        let base = "\(HydrationEngine.formatLiters(todayTotalMl)) / \(HydrationEngine.formatLiters(goalMl))"
        if isGoalReached {
            return "\(base) · Goal met today"
        }
        if !remindersEnabled {
            return "\(base) · Reminders off"
        }
        if let nextReminderDate {
            return "\(base) · Next \(PrayerCalendar.formatPrayerTime(nextReminderDate))"
        }
        return "\(base) · Resumes tomorrow"
    }

    var body: some View {
        let primaryText = AppTheme.primaryText(isDark: isDark)
        let secondaryText = AppTheme.secondaryText(isDark: isDark)
        let accentColor = isGoalReached ? AppTheme.emerald500 : AppTheme.cyan500

        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Button(action: onOpenSheet) {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(accentColor.opacity(0.14))
                                .frame(width: 38, height: 38)
                            Image(systemName: isGoalReached ? "checkmark.seal.fill" : "drop.fill")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(isGoalReached ? AppTheme.emerald600 : AppTheme.cyan600)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text("Water Intake")
                                    .font(.system(size: 15, weight: .bold))
                                    .tracking(-0.2)
                                    .foregroundStyle(primaryText)

                                if isGoalReached {
                                    Text("Goal Met")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(AppTheme.emerald600)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(AppTheme.emerald500.opacity(0.14), in: Capsule())
                                } else if isFastingActive && remindersEnabled {
                                    Text("Fasting")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(AppTheme.amber600)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(AppTheme.amber500.opacity(0.16), in: Capsule())
                                }
                            }

                            Text(subtitleText)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(secondaryText)
                                .lineLimit(1)
                        }

                        Spacer(minLength: 4)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open Water Intake and Reminders sheet")

                Button {
                    let generator = UIImpactFeedbackGenerator(style: .light)
                    generator.impactOccurred()
                    onQuickAdd250()
                } label: {
                    Text("+250 mL")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(
                            isGoalReached ? AppTheme.emerald600 : AppTheme.cyan600,
                            in: Capsule()
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Quick log 250 milliliters of water")

                Button(action: onOpenSheet) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(secondaryText)
                }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Color(hex: isDark ? "#1E293B" : "#E2E8F0"))

                    if progressFraction > 0 {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: isGoalReached
                                        ? [AppTheme.emerald500, AppTheme.emerald600]
                                        : [AppTheme.cyan500, AppTheme.cyan600],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(8, geo.size.width * CGFloat(progressFraction)))
                            .animation(.easeOut(duration: 0.25), value: progressFraction)
                    }
                }
            }
            .frame(height: 6)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .background(
            AppTheme.cardBackground(isDark: isDark),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppTheme.cardBorder(isDark: isDark), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 3)
    }
}
