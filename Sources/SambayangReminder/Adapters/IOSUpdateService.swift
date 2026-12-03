import Foundation
import SambayangDomain

struct UpdateAssetInfo: Sendable, Equatable {
    let name: String
    let downloadUrl: URL
    let sizeBytes: Int?
    let sha256: String?
}

struct UpdateCheckResult: Sendable, Equatable {
    let currentVersion: String
    let latestVersion: String?
    let hasUpdate: Bool
    let releaseTitle: String?
    let releaseNotes: String?
    let releasePageUrl: URL?
    let ipaAsset: UpdateAssetInfo?
    let error: String?
}

private struct VersionManifestDTO: Decodable {
    let version: String
    let apkFileName: String?
    let ipaFileName: String?
    let downloadUrl: String?
    let sha256: String?
    let releaseNotes: String?
}

private struct GitHubReleaseDTO: Decodable {
    struct Asset: Decodable {
        let name: String
        let browser_download_url: String
        let size: Int?
        let digest: String?
    }
    let tag_name: String
    let name: String?
    let body: String?
    let html_url: String?
    let assets: [Asset]
}

enum IOSUpdateService {
    static let repoSlug = "bensdev932/SambayangReminderIOS"
    static let altStoreSourceURL = URL(string: "https://raw.githubusercontent.com/bensdev932/SambayangReminderIOS/main/altstore-source.json")!
    static let sideStoreDeepLink = URL(string: "sidestore://source?url=https://raw.githubusercontent.com/bensdev932/SambayangReminderIOS/main/altstore-source.json")!
    static let releasesPageURL = URL(string: "https://github.com/bensdev932/SambayangReminderIOS/releases/latest")!

    static var currentAppVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }

    static func checkForUpdate() async -> UpdateCheckResult {
        let current = currentAppVersion
        let timestampMs = Int64(Date().timeIntervalSince1970 * 1000)

        if let manifestResult = await checkVersionManifest(current: current, timestampMs: timestampMs) {
            return manifestResult
        }

        return await checkGitHubReleaseAPI(current: current, timestampMs: timestampMs)
    }

    private static func checkVersionManifest(current: String, timestampMs: Int64) async -> UpdateCheckResult? {
        guard let url = URL(string: "https://raw.githubusercontent.com/\(repoSlug)/main/version.json?_t=\(timestampMs)") else {
            return nil
        }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 10)
        request.setValue("no-cache, no-store, must-revalidate", forHTTPHeaderField: "Cache-Control")
        request.setValue("no-cache", forHTTPHeaderField: "Pragma")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return nil
            }
            let manifest = try JSONDecoder().decode(VersionManifestDTO.self, from: data)
            let remoteVersion = manifest.version.trimmingCharacters(in: .whitespacesAndNewlines)
            let hasUpdate = SemVer.isNewerVersion(remoteVersion: remoteVersion, currentVersion: current)
            let downloadURL = manifest.downloadUrl.flatMap(URL.init(string:)) ?? releasesPageURL
            let cleanSha = manifest.sha256?.trimmingCharacters(in: .whitespacesAndNewlines)
            let sha = (cleanSha?.count == 64) ? cleanSha : nil

            return UpdateCheckResult(
                currentVersion: current,
                latestVersion: remoteVersion,
                hasUpdate: hasUpdate,
                releaseTitle: "Sambayang Reminder v\(remoteVersion)",
                releaseNotes: manifest.releaseNotes,
                releasePageUrl: releasesPageURL,
                ipaAsset: UpdateAssetInfo(
                    name: manifest.ipaFileName ?? "SambayangReminder.ipa",
                    downloadUrl: downloadURL,
                    sizeBytes: nil,
                    sha256: sha
                ),
                error: nil
            )
        } catch {
            return nil
        }
    }

    private static func checkGitHubReleaseAPI(current: String, timestampMs: Int64) async -> UpdateCheckResult {
        guard let url = URL(string: "https://api.github.com/repos/\(repoSlug)/releases/latest?_t=\(timestampMs)") else {
            return UpdateCheckResult(
                currentVersion: current,
                latestVersion: nil,
                hasUpdate: false,
                releaseTitle: nil,
                releaseNotes: nil,
                releasePageUrl: releasesPageURL,
                ipaAsset: nil,
                error: "Invalid GitHub Releases URL."
            )
        }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 10)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("no-cache, no-store, must-revalidate", forHTTPHeaderField: "Cache-Control")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw URLError(.badServerResponse)
            }
            if http.statusCode == 404 {
                return UpdateCheckResult(
                    currentVersion: current,
                    latestVersion: current,
                    hasUpdate: false,
                    releaseTitle: "Sambayang Reminder v\(current)",
                    releaseNotes: nil,
                    releasePageUrl: releasesPageURL,
                    ipaAsset: nil,
                    error: nil
                )
            }
            guard (200..<300).contains(http.statusCode) else {
                return UpdateCheckResult(
                    currentVersion: current,
                    latestVersion: nil,
                    hasUpdate: false,
                    releaseTitle: nil,
                    releaseNotes: nil,
                    releasePageUrl: releasesPageURL,
                    ipaAsset: nil,
                    error: "GitHub Releases returned status \(http.statusCode)."
                )
            }

            let release = try JSONDecoder().decode(GitHubReleaseDTO.self, from: data)
            let remoteVersion = release.tag_name.replacingOccurrences(of: #"^[vV]"#, with: "", options: .regularExpression)
            let hasUpdate = SemVer.isNewerVersion(remoteVersion: remoteVersion, currentVersion: current)

            let matchedAsset = release.assets.first { $0.name.lowercased().hasSuffix(".ipa") }
            let ipaAsset: UpdateAssetInfo? = matchedAsset.flatMap { asset in
                guard let url = URL(string: asset.browser_download_url) else { return nil }
                let digest = asset.digest?.replacingOccurrences(of: "sha256:", with: "")
                return UpdateAssetInfo(
                    name: asset.name,
                    downloadUrl: url,
                    sizeBytes: asset.size,
                    sha256: digest?.count == 64 ? digest : nil
                )
            }

            return UpdateCheckResult(
                currentVersion: current,
                latestVersion: remoteVersion,
                hasUpdate: hasUpdate,
                releaseTitle: release.name ?? "v\(remoteVersion)",
                releaseNotes: release.body,
                releasePageUrl: release.html_url.flatMap(URL.init(string:)) ?? releasesPageURL,
                ipaAsset: ipaAsset,
                error: nil
            )
        } catch {
            return UpdateCheckResult(
                currentVersion: current,
                latestVersion: nil,
                hasUpdate: false,
                releaseTitle: nil,
                releaseNotes: nil,
                releasePageUrl: releasesPageURL,
                ipaAsset: nil,
                error: error.localizedDescription
            )
        }
    }
}
