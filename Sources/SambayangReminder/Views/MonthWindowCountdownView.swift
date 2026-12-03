import SwiftUI
import SambayangDomain

struct MonthWindowCountdownView: View {
    let targetDate: Date
    let currentTime: Date
    let isDark: Bool

    var body: some View {
        let values = PrayerCalendar.computeCalendarWindow(from: currentTime, to: targetDate)
        let valueColor = AppTheme.accent(isDark: isDark)
        let labelColor = AppTheme.secondaryText(isDark: isDark)
        let tileBg = isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.035)
        let tileBorder = isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.06)

        let blocks: [(label: String, value: Int)] = [
            ("MO", values.months),
            ("DAYS", values.days),
            ("HOURS", values.hours),
            ("MIN", values.minutes),
            ("SEC", values.seconds),
        ]

        HStack(spacing: 6) {
            ForEach(blocks, id: \.label) { block in
                VStack(spacing: 3) {
                    Text(String(format: "%02d", block.value))
                        .font(.system(size: 18, weight: .bold))
                        .monospacedDigit()
                        .tracking(0.5)
                        .foregroundStyle(valueColor)
                    Text(block.label)
                        .font(.system(size: 9, weight: .semibold))
                        .tracking(0.6)
                        .foregroundStyle(labelColor)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .padding(.horizontal, 2)
                .background(tileBg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(tileBorder, lineWidth: 1)
                )
            }
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(values.months) months, \(values.days) days, \(values.hours) hours, \(values.minutes) minutes, \(values.seconds) seconds remaining")
    }
}
