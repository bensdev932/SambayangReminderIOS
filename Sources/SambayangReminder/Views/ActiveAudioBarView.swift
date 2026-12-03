import SwiftUI
import SambayangDomain

struct ActiveAudioBarView: View {
    let title: String
    let currentTime: TimeInterval
    let duration: TimeInterval
    let isDark: Bool
    let onTogglePlayPause: () -> Void
    let onStop: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color(hex: "#DBEAFE"))
                    .frame(width: 36, height: 36)
                Image(systemName: "music.note")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppTheme.blue600)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(AppTheme.primaryText(isDark: isDark))
                    .lineLimit(1)
                Text("\(PrayerCalendar.formatAudioDuration(currentTime)) / \(PrayerCalendar.formatAudioDuration(duration))")
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(AppTheme.secondaryText(isDark: isDark))
            }

            Spacer(minLength: 4)

            HStack(spacing: 8) {
                Button(action: onTogglePlayPause) {
                    Image(systemName: "pause.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppTheme.primaryText(isDark: isDark))
                        .padding(9)
                        .background(Color(hex: "#64748B").opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Pause Adhan")

                Button(action: onStop) {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.red500)
                        .padding(9)
                        .background(AppTheme.red500.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stop Adhan")
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .background(Color(hex: isDark ? "#161F30" : "#FFFFFF"))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color(hex: isDark ? "#1D4ED8" : "#93C5FD"), lineWidth: 1)
        )
    }
}
