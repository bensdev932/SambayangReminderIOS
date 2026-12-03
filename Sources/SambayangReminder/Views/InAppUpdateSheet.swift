import SwiftUI
import UIKit

struct InAppUpdateSheet: View {
    let isDark: Bool
    let initialCheckResult: UpdateCheckResult?
    let onUpdateAvailable: (UpdateCheckResult) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var isChecking = false
    @State private var result: UpdateCheckResult?
    @State private var copiedFeedback: String?

    init(
        isDark: Bool,
        initialCheckResult: UpdateCheckResult?,
        onUpdateAvailable: @escaping (UpdateCheckResult) -> Void
    ) {
        self.isDark = isDark
        self.initialCheckResult = initialCheckResult
        self.onUpdateAvailable = onUpdateAvailable
        _result = State(initialValue: initialCheckResult)
    }

    var body: some View {
        let primaryText = AppTheme.primaryText(isDark: isDark)
        let secondaryText = AppTheme.secondaryText(isDark: isDark)
        let cardBg = Color(hex: isDark ? "#111827" : "#FFFFFF")
        let borderColor = Color(hex: isDark ? "#1F2937" : "#E5E7EB")

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Header Card Row
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(AppTheme.blue600.opacity(0.12))
                                .frame(width: 40, height: 40)
                            Image(systemName: "sparkles")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(AppTheme.blue600)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("App Updater")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(primaryText)
                            Text("GitHub Releases & AltStore/SideStore")
                                .font(.system(size: 12))
                                .foregroundStyle(secondaryText)
                        }
                        Spacer()
                    }
                    .padding(.top, 4)

                    // Current -> Latest Comparison Card
                    HStack {
                        VStack(spacing: 4) {
                            Text("CURRENT")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(secondaryText)
                            Text("v\(IOSUpdateService.currentAppVersion)")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(primaryText)
                        }
                        .frame(maxWidth: .infinity)

                        Image(systemName: "arrow.right")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(AppTheme.blue600)

                        VStack(spacing: 4) {
                            Text("LATEST")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(secondaryText)
                            Text(result?.latestVersion.map { "v\($0)" } ?? (isChecking ? "Checking..." : "v\(IOSUpdateService.currentAppVersion)"))
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(AppTheme.blue600)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(16)
                    .background(
                        Color(hex: isDark ? "#1E293B" : "#F1F5F9"),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(borderColor, lineWidth: 1)
                    )

                    if isChecking {
                        VStack(spacing: 10) {
                            ProgressView()
                                .scaleEffect(1.2)
                                .tint(AppTheme.blue600)
                            Text("Connecting to GitHub Releases...")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(primaryText)
                            Text("Querying latest release for Sambayang Reminder iOS")
                                .font(.system(size: 12))
                                .foregroundStyle(secondaryText)
                        }
                        .padding(.vertical, 24)
                    } else if let error = result?.error {
                        VStack(spacing: 10) {
                            Image(systemName: "exclamationmark.circle.fill")
                                .font(.system(size: 36))
                                .foregroundStyle(AppTheme.red500)
                            Text("Update Check Failed")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(AppTheme.red500)
                            Text(error)
                                .font(.system(size: 12))
                                .foregroundStyle(secondaryText)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.vertical, 16)
                    } else if result?.hasUpdate == true, let res = result {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text(res.releaseTitle ?? "New Release")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(primaryText)
                                Spacer()
                                if let size = res.ipaAsset?.sizeBytes {
                                    Text(ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file))
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(AppTheme.blue600)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(AppTheme.blue600.opacity(0.12), in: Capsule())
                                }
                            }

                            if let notes = res.releaseNotes, !notes.isEmpty {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("What's New:")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(secondaryText)
                                    Text(notes)
                                        .font(.system(size: 13))
                                        .foregroundStyle(primaryText)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(
                                    Color(hex: isDark ? "#0F172A" : "#F8FAFC"),
                                    in: RoundedRectangle(cornerRadius: 12)
                                )
                            }

                            if let sha = res.ipaAsset?.sha256 {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text("IPA SHA-256 Checksum")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(secondaryText)
                                        Spacer()
                                        Button("Copy") {
                                            UIPasteboard.general.string = sha
                                            copiedFeedback = "SHA-256 copied"
                                        }
                                        .font(.system(size: 11, weight: .bold))
                                    }
                                    Text(sha)
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .foregroundStyle(secondaryText)
                                }
                                .padding(10)
                                .background(
                                    Color(hex: isDark ? "#0F172A" : "#F8FAFC"),
                                    in: RoundedRectangle(cornerRadius: 10)
                                )
                            }

                            if let downloadURL = res.ipaAsset?.downloadUrl ?? res.releasePageUrl {
                                Button {
                                    openURL(downloadURL)
                                } label: {
                                    HStack {
                                        Image(systemName: "arrow.down.circle.fill")
                                        Text("Download IPA / Open Release")
                                            .fontWeight(.bold)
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
                                        in: RoundedRectangle(cornerRadius: 14)
                                    )
                                }
                                .buttonStyle(.plain)

                                ShareLink(item: downloadURL) {
                                    HStack {
                                        Image(systemName: "square.and.arrow.up")
                                        Text("Share IPA Link to Sideloader")
                                            .fontWeight(.semibold)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(AppTheme.blue600.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                                }
                            }
                        }
                    } else {
                        VStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .fill(Color(hex: "#DCFCE7"))
                                    .frame(width: 64, height: 64)
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 36))
                                    .foregroundStyle(Color(hex: "#16A34A"))
                            }
                            Text("You're Up to Date!")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(primaryText)
                            Text("Sambayang Reminder v\(IOSUpdateService.currentAppVersion) is the latest release.")
                                .font(.system(size: 13))
                                .foregroundStyle(secondaryText)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.vertical, 16)
                    }

                    // SideStore / AltStore One-Tap Feed Card
                    VStack(alignment: .leading, spacing: 8) {
                        Text("AltStore / SideStore Repo Feed")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(primaryText)
                        HStack(spacing: 8) {
                            Button {
                                openURL(IOSUpdateService.sideStoreDeepLink)
                            } label: {
                                Text("Add to SideStore")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(AppTheme.blue600, in: RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)

                            Button {
                                UIPasteboard.general.string = IOSUpdateService.altStoreSourceURL.absoluteString
                                copiedFeedback = "Source JSON URL copied"
                            } label: {
                                Text("Copy Source URL")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(AppTheme.blue600)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(AppTheme.blue600.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                        }
                        if let copiedFeedback {
                            Text(copiedFeedback)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(AppTheme.emerald600)
                        }
                    }
                    .padding(14)
                    .background(cardBg, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(borderColor, lineWidth: 1))

                    Button {
                        Task { await runCheck() }
                    } label: {
                        Text("Check Again")
                            .font(.system(size: 14, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(AppTheme.blue600.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(isChecking)
                }
                .padding(20)
            }
            .background(AppTheme.background(isDark: isDark).ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .task {
                if result == nil {
                    await runCheck()
                }
            }
        }
    }

    private func runCheck() async {
        isChecking = true
        let fetched = await IOSUpdateService.checkForUpdate()
        result = fetched
        isChecking = false
        if fetched.hasUpdate {
            onUpdateAvailable(fetched)
        }
    }
}
