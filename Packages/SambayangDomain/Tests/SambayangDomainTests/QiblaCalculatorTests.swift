import XCTest
@testable import SambayangDomain

final class QiblaCalculatorTests: XCTestCase {
    func testQiblaBearingsAndDistancesMatchReferenceCities() {
        let vectors: [(name: String, coords: GeoCoordinates, bearing: Double, cardinal: String, distanceKm: Int)] = [
            ("Manila", GeoCoordinates(latitude: 14.5995, longitude: 120.9842), 289.0363, "WNW", 8525),
            ("London", GeoCoordinates(latitude: 51.5074, longitude: -0.1278), 118.9872, "ESE", 4794),
            ("NewYork", GeoCoordinates(latitude: 40.7128, longitude: -74.0060), 58.4817, "ENE", 10306),
            ("Tokyo", GeoCoordinates(latitude: 35.6762, longitude: 139.6503), 292.9987, "WNW", 9472),
            ("Jakarta", GeoCoordinates(latitude: -6.2088, longitude: 106.8456), 295.1518, "WNW", 7920),
        ]

        for v in vectors {
            let info = QiblaCalculator.compute(from: v.coords)
            XCTAssertEqual(info.bearingDegrees, v.bearing, accuracy: 0.01, "\(v.name) bearing mismatch")
            XCTAssertEqual(info.cardinalDirection, v.cardinal, "\(v.name) cardinal mismatch")
            XCTAssertEqual(info.distanceKm, v.distanceKm, "\(v.name) distance mismatch")
        }
    }

    func testAlignmentGuidanceAndCircularWraparound() {
        let aligned = QiblaCalculator.evaluateAlignment(qiblaBearing: 289.0, headingDegrees: 292.0)
        XCTAssertTrue(aligned.isAligned)
        XCTAssertEqual(aligned.guidanceText, "Facing Qibla")
        XCTAssertEqual(aligned.dialRotationDegrees, -292.0, accuracy: 0.001)
        XCTAssertEqual(aligned.pointerRotationDegrees, -3.0, accuracy: 0.001)

        let turnRight = QiblaCalculator.evaluateAlignment(qiblaBearing: 289.0, headingDegrees: 260.0)
        XCTAssertFalse(turnRight.isAligned)
        XCTAssertEqual(turnRight.guidanceText, "Turn Right 29°")

        let turnLeftWrap = QiblaCalculator.evaluateAlignment(qiblaBearing: 350.0, headingDegrees: 10.0)
        XCTAssertFalse(turnLeftWrap.isAligned)
        XCTAssertEqual(turnLeftWrap.guidanceText, "Turn Left 20°")
        XCTAssertEqual(turnLeftWrap.relativeAngleDegrees, -20.0, accuracy: 0.001)
    }

    func testCircularSmoothingShortestArc() {
        let smoothedAcrossNorth = QiblaCalculator.smoothHeading(previous: 355.0, next: 5.0, alpha: 0.25)
        XCTAssertEqual(smoothedAcrossNorth, 357.5, accuracy: 0.001)

        let smoothedBackward = QiblaCalculator.smoothHeading(previous: 5.0, next: 355.0, alpha: 0.5)
        XCTAssertEqual(smoothedBackward, 0.0, accuracy: 0.001)
    }

    func testHeadingAccuracyMapping() {
        XCTAssertEqual(HeadingAccuracyLevel.from(coreLocationAccuracyDegrees: -1), .uncalibrated)
        XCTAssertEqual(HeadingAccuracyLevel.from(coreLocationAccuracyDegrees: 10), .high)
        XCTAssertEqual(HeadingAccuracyLevel.from(coreLocationAccuracyDegrees: 20), .medium)
        XCTAssertEqual(HeadingAccuracyLevel.from(coreLocationAccuracyDegrees: 40), .low)
    }
}
