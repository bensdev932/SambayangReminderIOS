import Foundation

/// Pure-Swift Qibla bearing, Haversine distance, circular smoothing, and
/// two-layer compass alignment math.
///
/// Two-layer rotation architecture (`dial = -heading`, `pointer = bearing - heading`)
/// adapted from `osama10/OBComapssView` (MIT License).
public enum HeadingAccuracyLevel: String, Sendable, Equatable {
    case high
    case medium
    case low
    case uncalibrated

    public var label: String {
        switch self {
        case .high: return "High Accuracy"
        case .medium: return "Medium Accuracy"
        case .low: return "Low Accuracy — Move in ∞"
        case .uncalibrated: return "Calibrate — Move in ∞"
        }
    }

    public var needsCalibration: Bool {
        self == .low || self == .uncalibrated
    }

    /// Maps Apple `CLHeading.headingAccuracy` (degrees, negative = invalid) to a readiness level.
    public static func from(coreLocationAccuracyDegrees accuracy: Double) -> HeadingAccuracyLevel {
        if accuracy < 0 {
            return .uncalibrated
        } else if accuracy <= 15.0 {
            return .high
        } else if accuracy <= 25.0 {
            return .medium
        } else {
            return .low
        }
    }
}

public struct QiblaInfo: Sendable, Equatable {
    public let bearingDegrees: Double
    public let cardinalDirection: String
    public let distanceKm: Int

    public init(bearingDegrees: Double, cardinalDirection: String, distanceKm: Int) {
        self.bearingDegrees = bearingDegrees
        self.cardinalDirection = cardinalDirection
        self.distanceKm = distanceKm
    }
}

public struct QiblaAlignment: Sendable, Equatable {
    public let relativeAngleDegrees: Double
    public let isAligned: Bool
    public let dialRotationDegrees: Double
    public let pointerRotationDegrees: Double
    public let guidanceText: String

    public init(
        relativeAngleDegrees: Double,
        isAligned: Bool,
        dialRotationDegrees: Double,
        pointerRotationDegrees: Double,
        guidanceText: String
    ) {
        self.relativeAngleDegrees = relativeAngleDegrees
        self.isAligned = isAligned
        self.dialRotationDegrees = dialRotationDegrees
        self.pointerRotationDegrees = pointerRotationDegrees
        self.guidanceText = guidanceText
    }
}

public enum QiblaCalculator {
    public static let kaabaLatitude = 21.4225241
    public static let kaabaLongitude = 39.8261818
    public static let earthMeanRadiusKm = 6371.0088
    public static let defaultToleranceDegrees = 5.0
    public static let releaseHysteresisDegrees = 8.0

    private static let cardinalLabels = [
        "N", "NNE", "NE", "ENE",
        "E", "ESE", "SE", "SSE",
        "S", "SSW", "SW", "WSW",
        "W", "WNW", "NW", "NNW",
    ]

    public static func compute(from coords: GeoCoordinates) -> QiblaInfo {
        let lat1 = degreesToRadians(coords.latitude)
        let lon1 = degreesToRadians(coords.longitude)
        let lat2 = degreesToRadians(kaabaLatitude)
        let lon2 = degreesToRadians(kaabaLongitude)

        let dLon = lon2 - lon1
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let bearing = normalizeDegrees(radiansToDegrees(atan2(y, x)))

        // Haversine great-circle distance in kilometers
        let distanceKm = Int(haversineKm(from: coords, to: GeoCoordinates(latitude: kaabaLatitude, longitude: kaabaLongitude)).rounded())

        return QiblaInfo(
            bearingDegrees: bearing,
            cardinalDirection: cardinalDirection(for: bearing),
            distanceKm: distanceKm
        )
    }

    public static func haversineKm(from start: GeoCoordinates, to end: GeoCoordinates) -> Double {
        let lat1 = degreesToRadians(start.latitude)
        let lon1 = degreesToRadians(start.longitude)
        let lat2 = degreesToRadians(end.latitude)
        let lon2 = degreesToRadians(end.longitude)
        let dLat = lat2 - lat1
        let dLon = lon2 - lon1
        let a = sin(dLat / 2.0) * sin(dLat / 2.0)
            + cos(lat1) * cos(lat2) * sin(dLon / 2.0) * sin(dLon / 2.0)
        let c = 2.0 * atan2(sqrt(a), sqrt(max(0.0, 1.0 - a)))
        return earthMeanRadiusKm * c
    }

    public static func cardinalDirection(for degrees: Double) -> String {
        let normalized = normalizeDegrees(degrees)
        let index = Int(((normalized / 22.5) + 0.5).rounded(.down)) % cardinalLabels.count
        return cardinalLabels[index]
    }

    public static func evaluateAlignment(
        qiblaBearing: Double,
        headingDegrees: Double,
        toleranceDegrees: Double = defaultToleranceDegrees
    ) -> QiblaAlignment {
        let heading = normalizeDegrees(headingDegrees)
        let bearing = normalizeDegrees(qiblaBearing)
        let relative = signedDeltaDegrees(from: heading, to: bearing)
        let absDelta = abs(relative)
        let isAligned = absDelta <= toleranceDegrees

        let guidanceText: String
        if isAligned {
            guidanceText = "Facing Qibla"
        } else if relative > 0 {
            guidanceText = "Turn Right \(Int(absDelta.rounded()))°"
        } else {
            guidanceText = "Turn Left \(Int(absDelta.rounded()))°"
        }

        return QiblaAlignment(
            relativeAngleDegrees: relative,
            isAligned: isAligned,
            dialRotationDegrees: -heading,
            pointerRotationDegrees: relative,
            guidanceText: guidanceText
        )
    }

    /// Circular shortest-arc low-pass smoothing preventing 359° -> 1° wraparound snaps.
    public static func smoothHeading(previous: Double?, next: Double, alpha: Double = 0.22) -> Double {
        let cleanNext = normalizeDegrees(next)
        guard let previous else { return cleanNext }
        let cleanPrev = normalizeDegrees(previous)
        let delta = signedDeltaDegrees(from: cleanPrev, to: cleanNext)
        return normalizeDegrees(cleanPrev + alpha * delta)
    }

    public static func normalizeDegrees(_ angle: Double) -> Double {
        let mod = angle.truncatingRemainder(dividingBy: 360.0)
        return mod >= 0 ? mod : (mod + 360.0)
    }

    public static func signedDeltaDegrees(from start: Double, to target: Double) -> Double {
        var delta = normalizeDegrees(target - start)
        if delta > 180.0 {
            delta -= 360.0
        }
        return delta
    }

    private static func degreesToRadians(_ degrees: Double) -> Double {
        degrees * .pi / 180.0
    }

    private static func radiansToDegrees(_ radians: Double) -> Double {
        radians * 180.0 / .pi
    }
}
