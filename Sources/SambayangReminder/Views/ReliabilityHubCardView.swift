import SwiftUI
import SambayangDomain

struct ReliabilityHubCardView: View {
    let readiness: IOSReadinessStatus
    let testAlarm: TestAlarmStatus
    @Binding var isExpanded: Bool
    let isDark: Bool
    let onRemediate: (RemediationAction) -> Void
    let onDismissBanner: () -> Void
    let onTestAlarm: () -> Void

    private var shouldShowChecklist: Bool {
        isExpanded || (!readiness.allPassed && !readiness.bannerDismissed)
    }

    var body: some View {
        let allPassed = readiness.allPassed
        let cardBg = allPassed
            ? Color(hex: isDark ? "#0F1F18" : "#ECFDF5")
            : Color(hex: isDark ? "#1E1B18" : "#FFFBEB")
        let cardBorder = allPassed
            ? Color(hex: isDark ? "#065F46" : "#A7F3D0")
            : Color(hex: isDark ? "#78350F" : "#FDE68A")

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(allPassed ? AppTheme.emerald500.opacity(0.16) : AppTheme.amber500.opacity(0.15))
                        .frame(width: 36, height: 36)
                    Image(systemName: allPassed ? "checkmark.shield" : "exclamationmark.triangle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(allPassed ? AppTheme.emerald500 : AppTheme.amber500)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(allPassed ? "iOS Adhan Alarms Ready" : "Enable Reliable Adhan Alerts")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(AppTheme.primaryText(isDark: isDark))

                    Text(
                        allPassed
                            ? "All 4 iOS safeguards active\(readiness.isLowPowerModeEnabled ? " (Low Power Mode is ON)" : "")."
                            : "iOS requires these permissions so lock-screen prayer alerts & 6-day queues fire reliably."
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(AppTheme.secondaryText(isDark: isDark))
                    .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 4)

                Button {
                    if !allPassed && !readiness.bannerDismissed && !isExpanded {
                        onDismissBanner()
                    } else {
                        isExpanded.toggle()
                    }
                } label: {
                    Image(systemName: shouldShowChecklist ? "chevron.up" : "chevron.down")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.secondaryText(isDark: isDark))
                        .padding(6)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Toggle iOS reliability checklist")
            }

            if shouldShowChecklist {
                VStack(alignment: .leading, spacing: 10) {
                    checklistRow(
                        title: "Prayer Notifications",
                        detail: "Required on iOS to display and ring Adhan alerts on the lock screen.",
                        ok: readiness.notificationsAuthorized,
                        action: .notifications,
                        buttonLabel: "Allow"
                    )
                    checklistRow(
                        title: readiness.isAlarmKitSupported ? "Time-Sensitive / AlarmKit" : "Time-Sensitive Alerts",
                        detail: readiness.isAlarmKitSupported
                            ? "Lets iOS 26+ AlarmKit & Time-Sensitive alerts break through Focus."
                            : "Lets prayer alerts break through Scheduled Summary & Focus.",
                        ok: readiness.timeSensitiveOrAlarmKitReady,
                        action: .timeSensitiveOrAlarmKit,
                        buttonLabel: "Allow"
                    )
                    checklistRow(
                        title: "Location Access",
                        detail: "Keeps city prayer times & weather synchronized automatically.",
                        ok: readiness.locationAuthorized,
                        action: .location,
                        buttonLabel: "Allow"
                    )
                    checklistRow(
                        title: "Background App Refresh",
                        detail: "Replenishes the 6-day rolling Adhan queue in the background.",
                        ok: readiness.backgroundRefreshAvailable,
                        action: .backgroundRefresh,
                        buttonLabel: "Open"
                    )

                    Text("Tip: Check that your iPhone Silent Switch or Focus mode is not muting notification audio.")
                        .font(.system(size: 11))
                        .foregroundStyle(AppTheme.secondaryText(isDark: isDark))
                        .padding(.top, 2)

                    if let message = testAlarm.message {
                        Text(message)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color(hex: isDark ? "#93C5FD" : "#1D4ED8"))
                            .frame(maxWidth: .infinity, alignment: .center)
                    }

                    Button(action: onTestAlarm) {
                        HStack(spacing: 8) {
                            Image(systemName: "alarm")
                                .font(.system(size: 14, weight: .semibold))
                            Text(testAlarm.pending ? "Test Alarm Armed (5s)..." : "Test Native Alarm (5s)")
                                .font(.system(size: 13, weight: .bold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            LinearGradient(
                                colors: testAlarm.pending
                                    ? [Color(hex: "#6B7280"), Color(hex: "#4B5563")]
                                    : [AppTheme.blue600, AppTheme.blue700],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(testAlarm.pending)
                }
            }
        }
        .padding(14)
        .background(cardBg, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(cardBorder, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func checklistRow(
        title: String,
        detail: String,
        ok: Bool,
        action: RemediationAction,
        buttonLabel: String
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 18))
                .foregroundStyle(ok ? AppTheme.emerald500 : AppTheme.amber500)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppTheme.primaryText(isDark: isDark))
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(AppTheme.secondaryText(isDark: isDark))
            }

            Spacer(minLength: 4)

            if !ok {
                Button {
                    onRemediate(action)
                } label: {
                    Text(buttonLabel)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(AppTheme.amber600, in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
