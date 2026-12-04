import SwiftUI
import SambayangDomain

struct HomeView: View {
    @Bindable var viewModel: HomeViewModel
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                // 1. TOP HERO CARD WITH DYNAMIC SKY GRADIENT
                HeroCardView(
                    currentTime: viewModel.currentTime,
                    upcomingPrayer: viewModel.upcomingPrayer,
                    formattedTargetTime: viewModel.formattedNextPrayerTime,
                    weather: viewModel.weather,
                    locationName: viewModel.locationName,
                    isRefreshing: viewModel.isRefreshing,
                    isNotificationsEnabled: viewModel.isNotificationsEnabled,
                    isAudioPlaying: viewModel.audioPlayer.isPlaying,
                    currentAppVersion: IOSUpdateService.currentAppVersion,
                    latestAvailableVersion: viewModel.updateCheckResult?.hasUpdate == true ? viewModel.updateCheckResult?.latestVersion : nil,
                    onOpenUpdates: { viewModel.isUpdateSheetPresented = true },
                    onToggleAdhanAudio: { viewModel.toggleHeroAdhanPlayback() },
                    onToggleNotifications: { Task { await viewModel.toggleNotifications() } },
                    onRefreshLocation: { Task { await viewModel.refreshAll() } }
                )

                // 2. IN-APP ADHAN PLAYBACK CONTROL BAR (WHEN AUDIO IS ACTIVE)
                if viewModel.audioPlayer.isPlaying {
                    ActiveAudioBarView(
                        title: viewModel.activePrayerNameLabel,
                        currentTime: viewModel.audioPlayer.currentTime,
                        duration: viewModel.audioPlayer.duration,
                        isDark: isDark,
                        onTogglePlayPause: { viewModel.toggleHeroAdhanPlayback() },
                        onStop: { viewModel.stopAdhanPlayback() }
                    )
                    .padding(.top, 14)
                }

                // 3. PROMINENT UPDATE BANNER
                if viewModel.isUpdateBannerVisible, let update = viewModel.updateCheckResult, update.hasUpdate {
                    updateBannerCard(update: update)
                        .padding(.top, 14)
                        .padding(.bottom, 4)
                }

                // 4. iOS PRAYER ALARM RELIABILITY HUB
                ReliabilityHubCardView(
                    readiness: viewModel.alertSnapshot.readiness,
                    testAlarm: viewModel.alertSnapshot.testAlarm,
                    isExpanded: $viewModel.isReliabilityExpanded,
                    isDark: isDark,
                    onRemediate: { action in
                        Task { await viewModel.remediate(action) }
                    },
                    onDismissBanner: {
                        Task { await viewModel.dismissReliabilityBanner() }
                    },
                    onTestAlarm: {
                        Task { await viewModel.triggerTestAlarm() }
                    }
                )
                .padding(.top, 12)
                .padding(.bottom, 4)

                // 5. ISLAMIC EVENT COUNTDOWN CARD
                islamicEventCard(info: viewModel.islamicEvent)
                    .padding(.top, 18)

                // 6. QUICK ACCESS: QIBLA DIRECTION CARD
                qiblaCard
                    .padding(.top, 18)

                // 7. QUICK ACCESS: WATER INTAKE & REMINDERS CARD
                WaterIntakeCardView(
                    todayTotalMl: viewModel.todayWaterTotalMl,
                    goalMl: viewModel.hydrationState.settings.dailyGoalMl,
                    progressFraction: viewModel.waterProgressFraction,
                    isGoalReached: viewModel.isWaterGoalReached,
                    isFastingActive: viewModel.isFastingModeActive,
                    remindersEnabled: viewModel.hydrationState.settings.remindersEnabled,
                    nextReminderDate: viewModel.nextWaterReminderDate,
                    isDark: isDark,
                    onQuickAdd250: {
                        Task { await viewModel.logWater(milliliters: 250) }
                    },
                    onOpenSheet: {
                        viewModel.isHydrationSheetPresented = true
                    }
                )
                .padding(.top, 12)

                // 8. QUICK ACCESS: POST-SALAH DU'A & ADHKAR CARD
                postSalahCard
                    .padding(.top, 12)

                // 7. BOTTOM SECTION: 5 FARD PRAYERS SCHEDULE
                fardPrayersSection
                    .padding(.top, 26)
            }
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 40)
        }
        .background(AppTheme.background(isDark: isDark).ignoresSafeArea())
        .refreshable {
            await viewModel.refreshAll()
        }
        .sheet(isPresented: $viewModel.isQiblaSheetPresented) {
            QiblaCompassSheet(
                coords: viewModel.coords,
                locationName: viewModel.locationName,
                isLocationAuthorized: viewModel.isLocationAuthorized,
                isDark: isDark
            )
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $viewModel.isHydrationSheetPresented) {
            HydrationSheet(
                viewModel: viewModel,
                isDark: isDark
            )
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $viewModel.isDuaSheetPresented) {
            PostSalahDuaSheet(isDark: isDark)
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $viewModel.isUpdateSheetPresented) {
            InAppUpdateSheet(
                isDark: isDark,
                initialCheckResult: viewModel.updateCheckResult,
                onUpdateAvailable: { res in
                    viewModel.updateCheckResult = res
                    viewModel.isUpdateBannerVisible = true
                }
            )
            .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder
    private func updateBannerCard(update: UpdateCheckResult) -> some View {
        let primaryText = AppTheme.primaryText(isDark: isDark)
        let secondaryText = AppTheme.secondaryText(isDark: isDark)

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    Circle()
                        .fill(AppTheme.blue600.opacity(0.12))
                        .frame(width: 44, height: 44)
                    Image(systemName: "sparkles")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Color(hex: "#3B82F6"))
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text("New Update Available")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(primaryText)
                        if let ver = update.latestVersion {
                            Text("v\(ver)")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(Color(hex: "#3B82F6"))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(AppTheme.blue600.opacity(0.18), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                    Text(update.releaseTitle ?? "A new production build is ready for installation.")
                        .font(.system(size: 12))
                        .foregroundStyle(secondaryText)
                }
                Spacer(minLength: 4)
                Button {
                    viewModel.dismissUpdateBanner()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(secondaryText)
                        .padding(6)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss update banner")
            }

            Button {
                viewModel.isUpdateSheetPresented = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "icloud.and.arrow.down")
                        .font(.system(size: 16, weight: .semibold))
                    Text("Update to v\(update.latestVersion ?? "")")
                        .font(.system(size: 14, weight: .bold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    LinearGradient(
                        colors: [AppTheme.blue600, AppTheme.blue700],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .background(
            Color(hex: isDark ? "#0F172A" : "#FFFFFF"),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color(hex: isDark ? "#1E293B" : "#DBEAFE"), lineWidth: 1)
        )
        .shadow(color: AppTheme.blue600.opacity(0.15), radius: 10, x: 0, y: 4)
    }

    @ViewBuilder
    private func islamicEventCard(info: IslamicEventInfo) -> some View {
        let primaryText = AppTheme.primaryText(isDark: isDark)
        let secondaryText = AppTheme.secondaryText(isDark: isDark)

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color(hex: isDark ? "#1E1B4B" : "#FEF3C7"))
                        .frame(width: 38, height: 38)
                    Image(systemName: info.eventToken.symbolName)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(AppTheme.amber500)
                }

                VStack(alignment: .leading, spacing: 2) {
                    if let greeting = info.greeting {
                        Text(greeting)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppTheme.amber600)
                    }
                    Text(info.targetTitle)
                        .font(.system(size: 15, weight: .bold))
                        .tracking(-0.2)
                        .foregroundStyle(primaryText)
                }

                Spacer(minLength: 4)

                Text(info.targetHijriLabel)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(AppTheme.amber600)
                    .padding(.vertical, 4)
                    .padding(.horizontal, 10)
                    .background(AppTheme.amber500.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
            }

            MonthWindowCountdownView(
                targetDate: info.targetDate,
                currentTime: viewModel.currentTime,
                isDark: isDark
            )

            Text("Expected: \(info.targetDateFormatted)")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(secondaryText)

            if info.isAnticipatingRamadan {
                VStack(alignment: .leading, spacing: 6) {
                    Rectangle()
                        .fill(AppTheme.amber500.opacity(0.25))
                        .frame(height: 0.5)
                        .padding(.top, 12)

                    HStack {
                        HStack(spacing: 5) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 12))
                                .foregroundStyle(AppTheme.amber600)
                            Text("Anticipating Ramadan")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(AppTheme.amber600)
                        }
                        Spacer()
                        Text(
                            info.daysUntilShaban > 0
                                ? "\(info.daysUntilShaban)d until Sha'ban"
                                : "In Sha'ban (Month of Preparation)"
                        )
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(AppTheme.amber600)
                    }
                    .padding(.top, 4)

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 3)
                                .fill(Color(hex: isDark ? "#1E293B" : "#FEF3C7"))
                            RoundedRectangle(cornerRadius: 3)
                                .fill(AppTheme.amber500)
                                .frame(width: max(8, geo.size.width * CGFloat(info.preparationProgressPercent) / 100.0))
                        }
                    }
                    .frame(height: 6)
                    .padding(.vertical, 4)

                    VStack(spacing: 4) {
                        Text(info.duaArabic)
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(AppTheme.amber600)
                            .multilineTextAlignment(.center)
                        Text("\"\(info.duaTranslation)\"")
                            .font(.system(size: 12, weight: .medium))
                            .italic()
                            .foregroundStyle(secondaryText)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 16)
                    .background(
                        Color(hex: isDark ? "#172236" : "#FFFBEB"),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color(hex: isDark ? "#1E293B" : "#FEF3C7"), lineWidth: 1)
                    )
                }
            }
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 18)
        .background(
            AppTheme.cardBackground(isDark: isDark),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(AppTheme.cardBorder(isDark: isDark), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 4)
    }

    private var qiblaCard: some View {
        let primaryText = AppTheme.primaryText(isDark: isDark)
        let secondaryText = AppTheme.secondaryText(isDark: isDark)
        let qibla = viewModel.qiblaInfo
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        let distText = formatter.string(from: NSNumber(value: qibla.distanceKm)) ?? "\(qibla.distanceKm)"

        return Button {
            viewModel.isQiblaSheetPresented = true
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(AppTheme.emerald500.opacity(0.14))
                        .frame(width: 38, height: 38)
                    Image(systemName: "safari")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(AppTheme.emerald600)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Qibla Direction")
                        .font(.system(size: 15, weight: .bold))
                        .tracking(-0.2)
                        .foregroundStyle(primaryText)
                    Text("\(Int(qibla.bearingDegrees.rounded()))° \(qibla.cardinalDirection) · \(distText) km to Kaaba")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(secondaryText)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(secondaryText)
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
        .buttonStyle(.plain)
        .accessibilityLabel("Open Qibla Compass modal")
    }

    private var postSalahCard: some View {
        let primaryText = AppTheme.primaryText(isDark: isDark)
        let secondaryText = AppTheme.secondaryText(isDark: isDark)

        return Button {
            viewModel.isDuaSheetPresented = true
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(AppTheme.blue600.opacity(0.12))
                        .frame(width: 38, height: 38)
                    Image(systemName: "book")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(AppTheme.blue600)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Post-Salah Du'a & Adhkar")
                        .font(.system(size: 15, weight: .bold))
                        .tracking(-0.2)
                        .foregroundStyle(primaryText)
                    Text("Authentic Sunnah Du'a, Ayat al-Kursi & 33x Tasbih")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(secondaryText)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(secondaryText)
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
        .buttonStyle(.plain)
        .accessibilityLabel("Open Post-Salah Du'a and Adhkar modal")
    }

    private var fardPrayersSection: some View {
        let primaryText = AppTheme.primaryText(isDark: isDark)
        let secondaryText = AppTheme.secondaryText(isDark: isDark)
        let upcomingId = viewModel.upcomingPrayer.upcomingName
        let slots = viewModel.dailyWindow.prayersList

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Fard Prayers")
                    .font(.system(size: 18, weight: .bold))
                    .tracking(-0.3)
                    .foregroundStyle(primaryText)
                Spacer()
                Text("Muslim World League")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(secondaryText)
            }
            .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(slots.enumerated()), id: \.element.id) { index, slot in
                    let isNext = slot.id == upcomingId
                    let isLast = index == slots.count - 1
                    let isPrayerActive = viewModel.audioPlayer.isPlaying && viewModel.audioPlayer.playingPrayer == slot.id

                    HStack {
                        HStack(spacing: 14) {
                            ZStack {
                                Circle()
                                    .fill(
                                        isNext
                                            ? AppTheme.blue600
                                            : Color(hex: isDark ? "#0F172A" : "#F1F5F9")
                                    )
                                    .frame(width: 36, height: 36)
                                Image(systemName: slot.id.symbolName)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(
                                        isNext
                                            ? .white
                                            : Color(hex: isDark ? "#94A3B8" : "#2563EB")
                                    )
                            }
                            Text(slot.id.rawValue)
                                .font(.system(size: 16, weight: isNext ? .bold : .medium))
                                .foregroundStyle(isNext ? AppTheme.accent(isDark: isDark) : primaryText)
                        }

                        Spacer()

                        HStack(spacing: 10) {
                            if isNext {
                                Text("NEXT")
                                    .font(.system(size: 10, weight: .heavy))
                                    .tracking(0.5)
                                    .foregroundStyle(.white)
                                    .padding(.vertical, 3)
                                    .padding(.horizontal, 8)
                                    .background(AppTheme.blue600, in: RoundedRectangle(cornerRadius: 8))
                            }

                            Text(slot.formattedTime)
                                .font(.system(size: isNext ? 16 : 15, weight: isNext ? .bold : .semibold))
                                .monospacedDigit()
                                .foregroundStyle(isNext ? AppTheme.accent(isDark: isDark) : primaryText)

                            Button {
                                viewModel.previewPrayerAdhan(slot.id)
                            } label: {
                                Image(systemName: isPrayerActive ? "pause.circle.fill" : "play.circle")
                                    .font(.system(size: 22))
                                    .foregroundStyle(isPrayerActive ? AppTheme.blue600 : secondaryText)
                                    .padding(4)
                                    .background(
                                        isPrayerActive ? AppTheme.blue600.opacity(0.15) : .clear,
                                        in: RoundedRectangle(cornerRadius: 14)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(
                                isPrayerActive
                                    ? "Pause \(slot.id.rawValue) Adhan"
                                    : "Play \(slot.id.rawValue) Adhan audio preview"
                            )
                        }
                    }
                    .padding(.vertical, 15)
                    .padding(.horizontal, 18)
                    .background(
                        isNext
                            ? Color(hex: isDark ? "#1E293B" : "#EFF6FF")
                            : .clear
                    )
                    .overlay(alignment: .bottom) {
                        if !isLast {
                            Rectangle()
                                .fill(Color(hex: isDark ? "#1E293B" : "#F1F5F9"))
                                .frame(height: 0.5)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(slot.id.rawValue) prayer at \(slot.formattedTime)\(isNext ? ", next upcoming prayer" : "")")
                }
            }
            .background(
                AppTheme.cardBackground(isDark: isDark),
                in: RoundedRectangle(cornerRadius: 22, style: .continuous)
            )
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(AppTheme.cardBorder(isDark: isDark), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.06), radius: 10, x: 0, y: 4)
        }
    }
}
