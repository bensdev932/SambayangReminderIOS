import Foundation
import CoreLocation
import Observation
import SambayangDomain

/// Modernized Swift 6 compass heading service adapted from `osama10/OBComapssView` (MIT).
/// Uses `WhenInUse` permission only, prefers `trueHeading` over `magneticHeading`,
/// applies circular shortest-arc smoothing, and stops magnetometer updates when dismissed.
@MainActor
@Observable
final class IOSCompassHeadingService: NSObject, CLLocationManagerDelegate {
    private(set) var headingDegrees: Double?
    private(set) var accuracyLevel: HeadingAccuracyLevel = .uncalibrated
    private(set) var isUsingTrueNorth = false
    private(set) var isHeadingAvailable = CLLocationManager.headingAvailable()

    @ObservationIgnored
    private let manager = CLLocationManager()
    @ObservationIgnored
    private var isRunning = false

    override init() {
        super.init()
        manager.delegate = self
        manager.headingFilter = 1
        manager.headingOrientation = .portrait
    }

    func start() {
        isHeadingAvailable = CLLocationManager.headingAvailable()
        guard isHeadingAvailable, !isRunning else { return }
        isRunning = true

        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        manager.startUpdatingHeading()
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        manager.stopUpdatingHeading()
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let rawTrue = newHeading.trueHeading
        let rawMag = newHeading.magneticHeading
        let rawAccuracy = newHeading.headingAccuracy

        Task { @MainActor [weak self] in
            guard let self, self.isRunning else { return }
            let level = HeadingAccuracyLevel.from(coreLocationAccuracyDegrees: rawAccuracy)
            self.accuracyLevel = level

            let useTrue = rawTrue >= 0
            let chosen = useTrue ? rawTrue : rawMag
            guard chosen >= 0 else { return }

            self.isUsingTrueNorth = useTrue
            self.headingDegrees = QiblaCalculator.smoothHeading(previous: self.headingDegrees, next: chosen)
        }
    }

    nonisolated func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool {
        true
    }
}
