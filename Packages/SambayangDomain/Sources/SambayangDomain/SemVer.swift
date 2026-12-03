import Foundation

/// Parsed semantic version matching `src/services/semver.ts`.
public struct SemVer: Sendable, Equatable, Comparable {
    public let major: Int
    public let minor: Int
    public let patch: Int
    public let prerelease: String?

    public init(major: Int, minor: Int, patch: Int, prerelease: String? = nil) {
        self.major = major
        self.minor = minor
        self.patch = patch
        self.prerelease = prerelease
    }

    public static func parse(_ versionStr: String) -> SemVer? {
        let trimmed = versionStr.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let cleaned = (trimmed.hasPrefix("v") || trimmed.hasPrefix("V"))
            ? String(trimmed.dropFirst())
            : trimmed

        let plusParts = cleaned.split(separator: "+", maxSplits: 1, omittingEmptySubsequences: false)
        let withoutBuild = String(plusParts[0])
        guard !withoutBuild.isEmpty else { return nil }

        let dashParts = withoutBuild.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let coreStr = String(dashParts[0])
        let prerelease: String? = dashParts.count > 1 && !dashParts[1].isEmpty ? String(dashParts[1]) : nil

        let nums = coreStr.split(separator: ".", omittingEmptySubsequences: false)
        guard !nums.isEmpty, nums.count <= 3 else { return nil }

        var parsedInts: [Int] = []
        for seg in nums {
            guard !seg.isEmpty, seg.allSatisfy(\.isASCII), seg.allSatisfy(\.isNumber), let value = Int(seg) else {
                return nil
            }
            parsedInts.append(value)
        }

        return SemVer(
            major: parsedInts.count > 0 ? parsedInts[0] : 0,
            minor: parsedInts.count > 1 ? parsedInts[1] : 0,
            patch: parsedInts.count > 2 ? parsedInts[2] : 0,
            prerelease: prerelease
        )
    }

    public static func compare(_ v1: String, _ v2: String) -> Int {
        let p1 = parse(v1)
        let p2 = parse(v2)
        if let p1, let p2 {
            if p1 < p2 { return -1 }
            if p1 > p2 { return 1 }
            return 0
        }
        if p1 != nil { return 1 }
        if p2 != nil { return -1 }
        return 0
    }

    public static func isNewerVersion(remoteVersion: String, currentVersion: String) -> Bool {
        compare(remoteVersion, currentVersion) > 0
    }

    public static func < (lhs: SemVer, rhs: SemVer) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }

        switch (lhs.prerelease, rhs.prerelease) {
        case (nil, nil):
            return false
        case (.some, nil):
            return true
        case (nil, .some):
            return false
        case let (l?, r?):
            return comparePrerelease(l, r) < 0
        }
    }

    private static func comparePrerelease(_ lhs: String, _ rhs: String) -> Int {
        let partsA = lhs.split(separator: ".", omittingEmptySubsequences: false)
        let partsB = rhs.split(separator: ".", omittingEmptySubsequences: false)
        let maxLen = max(partsA.count, partsB.count)

        for i in 0..<maxLen {
            if i >= partsA.count { return -1 }
            if i >= partsB.count { return 1 }

            let segA = String(partsA[i])
            let segB = String(partsB[i])
            let numA = Int(segA)
            let numB = Int(segB)

            if let numA, let numB {
                if numA != numB { return numA < numB ? -1 : 1 }
            } else if numA != nil {
                return -1
            } else if numB != nil {
                return 1
            } else {
                if segA != segB { return segA < segB ? -1 : 1 }
            }
        }
        return 0
    }
}
