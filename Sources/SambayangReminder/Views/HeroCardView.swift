import SwiftUI
import SambayangDomain

struct HeroCardView: View {
    let currentTime: Date
    let upcomingPrayer: UpcomingPrayer
    let formattedTargetTime: String
    let weather: WeatherData?
    let locationName: String
    let isRefreshing: Bool
    let isNotificationsEnabled: Bool
    let isAudioPlaying: Bool
    let currentAppVersion: String
    let latestAvailableVersion: String?
    let onOpenUpdates: () -> Void
    let onToggleAdhanAudio: () -> Void
    let onToggleNotifications: () -> Void
    let onRefreshLocation: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Top Header Row: Dates & Update Pill
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(PrayerCalendar.formatGregorianDate(currentTime))
                        .font(.system(size: 18, weight: .bold))
                        .tracking(-0.3)
                        .foregroundStyle(.white)
                    Text(PrayerCalendar.formatHijriDate(currentTime))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                }
                Spacer()
                Button(action: onOpenUpdates) {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 12, weight: .semibold))
                        Text(latestAvailableVersion.map { "v\($0) Available" } ?? "v\(currentAppVersion)")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.white.opacity(0.22), in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.35), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Check for App Updates")
            }

            // Middle Row: Next Prayer Info & Weather Badge
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(upcomingPrayer.upcomingName.rawValue)
                            .font(.system(size: 22, weight: .semibold))
                            .tracking(-0.2)
                            .foregroundStyle(.white)

                        Button(action: onToggleAdhanAudio) {
                            Image(systemName: isAudioPlaying ? "speaker.wave.2.fill" : "speaker.slash")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(6)
                                .background(.white.opacity(isAudioPlaying ? 0.30 : 0.16), in: RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(isAudioPlaying ? "Pause Adhan recitation" : "Preview Adhan recitation")

                        Button(action: onToggleNotifications) {
                            Image(systemName: isNotificationsEnabled ? "bell.fill" : "bell.slash")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(6)
                                .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(
                            isNotificationsEnabled
                                ? "Adhan reminders enabled. Tap to mute."
                                : "Adhan reminders muted. Tap to enable."
                        )
                    }

                    Text(formattedTargetTime)
                        .font(.system(size: 38, weight: .heavy))
                        .tracking(-1)
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.8)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        Image(systemName: "timer")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.9))
                        Text(upcomingPrayer.countdownString)
                            .font(.system(size: 13, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(.white.opacity(0.95))
                    }
                    .padding(.top, 2)
                }

                Spacer(minLength: 8)

                // Weather Badge
                VStack(spacing: 4) {
                    if let weather {
                        Image(systemName: weather.symbolName)
                            .font(.system(size: 32))
                            .symbolRenderingMode(.multicolor)
                            .foregroundStyle(.white)
                        Text("\(weather.temperatureCelsius)°C")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(.white)
                        Text(weather.conditionLabel)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.85))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    } else {
                        ProgressView()
                            .tint(.white)
                            .padding(.vertical, 6)
                        Text("Open-Meteo")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 14)
                .frame(minWidth: 104)
                .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 20))
            }

            // Bottom Row: Location Info
            VStack(spacing: 0) {
                Rectangle()
                    .fill(.white.opacity(0.25))
                    .frame(height: 0.5)
                    .padding(.bottom, 12)

                Button(action: onRefreshLocation) {
                    HStack(spacing: 6) {
                        Image(systemName: "mappin.and.ellipse")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                        Text(locationName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if isRefreshing {
                            ProgressView()
                                .scaleEffect(0.75)
                                .tint(.white)
                                .padding(.leading, 2)
                        }
                        Spacer()
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Location: \(locationName). Tap to refresh coordinates.")
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 22)
        .background(AppTheme.skyGradient(for: upcomingPrayer.upcomingName))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: AppTheme.blue700.opacity(0.28), radius: 18, x: 0, y: 10)
    }
}
