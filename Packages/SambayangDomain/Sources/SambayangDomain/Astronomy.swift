import Foundation

/// Pure-Swift Batoul Apps astronomical engine matching `adhan` (Muslim World League + Shafi).
/// Verified against `node_modules/adhan` reference timestamps across global latitudes and solstices.
public enum Astronomy {
    public struct Coordinates: Sendable, Equatable {
        public let latitude: Double
        public let longitude: Double

        public init(latitude: Double, longitude: Double) {
            self.latitude = latitude
            self.longitude = longitude
        }
    }

    public enum Madhab: Sendable, Equatable {
        case shafi
        case hanafi

        var shadowLength: Double {
            switch self {
            case .shafi: return 1.0
            case .hanafi: return 2.0
            }
        }
    }

    public enum HighLatitudeRule: Sendable, Equatable {
        case middleOfTheNight
        case seventhOfTheNight
        case twilightAngle
    }

    public struct CalculationParameters: Sendable, Equatable {
        public var fajrAngle: Double
        public var ishaAngle: Double
        public var ishaIntervalMinutes: Int
        public var dhuhrAdjustmentMinutes: Int
        public var madhab: Madhab
        public var highLatitudeRule: HighLatitudeRule

        public init(
            fajrAngle: Double,
            ishaAngle: Double,
            ishaIntervalMinutes: Int = 0,
            dhuhrAdjustmentMinutes: Int = 1,
            madhab: Madhab = .shafi,
            highLatitudeRule: HighLatitudeRule = .middleOfTheNight
        ) {
            self.fajrAngle = fajrAngle
            self.ishaAngle = ishaAngle
            self.ishaIntervalMinutes = ishaIntervalMinutes
            self.dhuhrAdjustmentMinutes = dhuhrAdjustmentMinutes
            self.madhab = madhab
            self.highLatitudeRule = highLatitudeRule
        }

        public static let muslimWorldLeagueShafi = CalculationParameters(
            fajrAngle: 18.0,
            ishaAngle: 17.0,
            ishaIntervalMinutes: 0,
            dhuhrAdjustmentMinutes: 1,
            madhab: .shafi,
            highLatitudeRule: .middleOfTheNight
        )

        func nightPortions() -> (fajr: Double, isha: Double) {
            switch highLatitudeRule {
            case .middleOfTheNight:
                return (0.5, 0.5)
            case .seventhOfTheNight:
                return (1.0 / 7.0, 1.0 / 7.0)
            case .twilightAngle:
                return (fajrAngle / 60.0, ishaAngle / 60.0)
            }
        }
    }

    public struct PrayerMoments: Sendable, Equatable {
        public let fajr: Date
        public let sunrise: Date
        public let dhuhr: Date
        public let asr: Date
        public let sunset: Date
        public let maghrib: Date
        public let isha: Date
    }

    private static var utcGregorian: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    private static func degreesToRadians(_ degrees: Double) -> Double {
        degrees * .pi / 180.0
    }

    private static func radiansToDegrees(_ radians: Double) -> Double {
        radians * 180.0 / .pi
    }

    private static func normalizeToScale(_ num: Double, max: Double) -> Double {
        num - max * floor(num / max)
    }

    private static func unwindAngle(_ angle: Double) -> Double {
        normalizeToScale(angle, max: 360.0)
    }

    private static func quadrantShiftAngle(_ angle: Double) -> Double {
        if angle >= -180.0 && angle <= 180.0 {
            return angle
        }
        return angle - 360.0 * (angle / 360.0).rounded()
    }

    private static func julianDay(year: Int, month: Int, day: Int, hours: Double = 0) -> Double {
        var y = year
        var m = month
        if m <= 2 {
            y -= 1
            m += 12
        }
        let d = Double(day) + hours / 24.0
        let a = y / 100
        let b = 2 - a + (a / 4)
        let i0 = Int(365.25 * Double(y + 4716))
        let i1 = Int(30.6001 * Double(m + 1))
        return Double(i0) + Double(i1) + d + Double(b) - 1524.5
    }

    private static func julianCentury(_ julianDay: Double) -> Double {
        (julianDay - 2451545.0) / 36525.0
    }

    private struct SolarCoordinates {
        let declination: Double
        let rightAscension: Double
        let apparentSiderealTime: Double

        init(julianDay: Double) {
            let t = Astronomy.julianCentury(julianDay)
            let l0 = Astronomy.meanSolarLongitude(t)
            let lp = Astronomy.meanLunarLongitude(t)
            let omega = Astronomy.ascendingLunarNodeLongitude(t)
            let lambda = Astronomy.degreesToRadians(Astronomy.apparentSolarLongitude(t, meanLongitude: l0))
            let theta0 = Astronomy.meanSiderealTime(t)
            let dPsi = Astronomy.nutationInLongitude(t, solarLongitude: l0, lunarLongitude: lp, ascendingNode: omega)
            let dEpsilon = Astronomy.nutationInObliquity(t, solarLongitude: l0, lunarLongitude: lp, ascendingNode: omega)
            let epsilon0 = Astronomy.meanObliquityOfTheEcliptic(t)
            let epsilonApparent = Astronomy.degreesToRadians(Astronomy.apparentObliquityOfTheEcliptic(t, meanObliquity: epsilon0))

            self.declination = Astronomy.radiansToDegrees(asin(sin(epsilonApparent) * sin(lambda)))
            self.rightAscension = Astronomy.unwindAngle(
                Astronomy.radiansToDegrees(atan2(cos(epsilonApparent) * sin(lambda), cos(lambda)))
            )
            self.apparentSiderealTime = theta0 + (dPsi * 3600.0 * cos(Astronomy.degreesToRadians(epsilon0 + dEpsilon))) / 3600.0
        }
    }

    private static func meanSolarLongitude(_ t: Double) -> Double {
        unwindAngle(280.4664567 + 36000.76983 * t + 0.0003032 * t * t)
    }

    private static func meanLunarLongitude(_ t: Double) -> Double {
        unwindAngle(218.3165 + 481267.8813 * t)
    }

    private static func ascendingLunarNodeLongitude(_ t: Double) -> Double {
        unwindAngle(125.04452 - 1934.136261 * t + 0.0020708 * t * t + (t * t * t) / 450000.0)
    }

    private static func meanSolarAnomaly(_ t: Double) -> Double {
        unwindAngle(357.52911 + 35999.05029 * t - 0.0001537 * t * t)
    }

    private static func solarEquationOfTheCenter(_ t: Double, meanAnomaly: Double) -> Double {
        let mRad = degreesToRadians(meanAnomaly)
        let term1 = (1.914602 - 0.004817 * t - 0.000014 * t * t) * sin(mRad)
        let term2 = (0.019993 - 0.000101 * t) * sin(2.0 * mRad)
        let term3 = 0.000289 * sin(3.0 * mRad)
        return term1 + term2 + term3
    }

    private static func apparentSolarLongitude(_ t: Double, meanLongitude: Double) -> Double {
        let longitude = meanLongitude + solarEquationOfTheCenter(t, meanAnomaly: meanSolarAnomaly(t))
        let omega = 125.04 - 1934.136 * t
        let lambda = longitude - 0.00569 - 0.00478 * sin(degreesToRadians(omega))
        return unwindAngle(lambda)
    }

    private static func meanObliquityOfTheEcliptic(_ t: Double) -> Double {
        23.439291 - 0.013004167 * t - 0.0000001639 * t * t + 0.0000005036 * t * t * t
    }

    private static func apparentObliquityOfTheEcliptic(_ t: Double, meanObliquity: Double) -> Double {
        let o = 125.04 - 1934.136 * t
        return meanObliquity + 0.00256 * cos(degreesToRadians(o))
    }

    private static func meanSiderealTime(_ t: Double) -> Double {
        let jd = t * 36525.0 + 2451545.0
        let theta = 280.46061837 + 360.98564736629 * (jd - 2451545.0) + 0.000387933 * t * t - (t * t * t) / 38710000.0
        return unwindAngle(theta)
    }

    private static func nutationInLongitude(_ t: Double, solarLongitude l0: Double, lunarLongitude lp: Double, ascendingNode omega: Double) -> Double {
        let term1 = (-17.2 / 3600.0) * sin(degreesToRadians(omega))
        let term2 = (1.32 / 3600.0) * sin(2.0 * degreesToRadians(l0))
        let term3 = (0.23 / 3600.0) * sin(2.0 * degreesToRadians(lp))
        let term4 = (0.21 / 3600.0) * sin(2.0 * degreesToRadians(omega))
        return term1 - term2 - term3 + term4
    }

    private static func nutationInObliquity(_ t: Double, solarLongitude l0: Double, lunarLongitude lp: Double, ascendingNode omega: Double) -> Double {
        let term1 = (9.2 / 3600.0) * cos(degreesToRadians(omega))
        let term2 = (0.57 / 3600.0) * cos(2.0 * degreesToRadians(l0))
        let term3 = (0.1 / 3600.0) * cos(2.0 * degreesToRadians(lp))
        let term4 = (0.09 / 3600.0) * cos(2.0 * degreesToRadians(omega))
        return term1 + term2 + term3 - term4
    }

    private static func altitudeOfCelestialBody(observerLatitude phi: Double, declination delta: Double, localHourAngle h: Double) -> Double {
        let term1 = sin(degreesToRadians(phi)) * sin(degreesToRadians(delta))
        let term2 = cos(degreesToRadians(phi)) * cos(degreesToRadians(delta)) * cos(degreesToRadians(h))
        return radiansToDegrees(asin(term1 + term2))
    }

    private static func approximateTransit(longitude: Double, siderealTime: Double, rightAscension: Double) -> Double {
        let lw = longitude * -1.0
        let m0 = normalizeToScale((rightAscension + lw - siderealTime) / 360.0, max: 1.0)
        let expectedTransit = normalizeToScale((12.0 - longitude / 15.0) / 24.0, max: 1.0)
        if m0 - expectedTransit > 0.5 {
            return m0 - 1.0
        } else if expectedTransit - m0 > 0.5 {
            return m0 + 1.0
        } else {
            return m0
        }
    }

    private static func interpolate(y2: Double, y1: Double, y3: Double, n: Double) -> Double {
        let a = y2 - y1
        let b = y3 - y2
        let c = b - a
        return y2 + (n / 2.0) * (a + b + n * c)
    }

    private static func interpolateAngles(y2: Double, y1: Double, y3: Double, n: Double) -> Double {
        let a = unwindAngle(y2 - y1)
        let b = unwindAngle(y3 - y2)
        let c = b - a
        return y2 + (n / 2.0) * (a + b + n * c)
    }

    private static func correctedTransit(
        approximateTransit m0: Double,
        longitude: Double,
        siderealTime theta0: Double,
        rightAscension a2: Double,
        previousRightAscension a1: Double,
        nextRightAscension a3: Double
    ) -> Double {
        let lw = longitude * -1.0
        let theta = unwindAngle(theta0 + 360.985647 * m0)
        let a = unwindAngle(interpolateAngles(y2: a2, y1: a1, y3: a3, n: m0))
        let h = quadrantShiftAngle(theta - lw - a)
        let dm = h / -360.0
        return (m0 + dm) * 24.0
    }

    private static func correctedHourAngle(
        approximateTransit m0: Double,
        angle h0: Double,
        coordinates: Coordinates,
        afterTransit: Bool,
        siderealTime theta0: Double,
        rightAscension a2: Double,
        previousRightAscension a1: Double,
        nextRightAscension a3: Double,
        declination d2: Double,
        previousDeclination d1: Double,
        nextDeclination d3: Double
    ) -> Double {
        let lw = coordinates.longitude * -1.0
        let term1 = sin(degreesToRadians(h0)) - sin(degreesToRadians(coordinates.latitude)) * sin(degreesToRadians(d2))
        let term2 = cos(degreesToRadians(coordinates.latitude)) * cos(degreesToRadians(d2))
        let ratio = term1 / term2
        let h0Deg = radiansToDegrees(acos(ratio))
        let m = afterTransit ? (m0 + h0Deg / 360.0) : (m0 - h0Deg / 360.0)
        let theta = unwindAngle(theta0 + 360.985647 * m)
        let a = unwindAngle(interpolateAngles(y2: a2, y1: a1, y3: a3, n: m))
        let delta = interpolate(y2: d2, y1: d1, y3: d3, n: m)
        let hourAngle = theta - lw - a
        let altitude = altitudeOfCelestialBody(observerLatitude: coordinates.latitude, declination: delta, localHourAngle: hourAngle)
        let term3 = altitude - h0
        let term4 = 360.0 * cos(degreesToRadians(delta)) * cos(degreesToRadians(coordinates.latitude)) * sin(degreesToRadians(hourAngle))
        let dm = term3 / term4
        return (m + dm) * 24.0
    }

    private struct SolarTime {
        let observer: Coordinates
        let solar: SolarCoordinates
        let prevSolar: SolarCoordinates
        let nextSolar: SolarCoordinates
        let approxTransit: Double
        let transit: Double
        let sunrise: Double
        let sunset: Double

        init(year: Int, month: Int, day: Int, coordinates: Coordinates) {
            let jd = Astronomy.julianDay(year: year, month: month, day: day, hours: 0)
            self.observer = coordinates
            self.solar = SolarCoordinates(julianDay: jd)
            self.prevSolar = SolarCoordinates(julianDay: jd - 1.0)
            self.nextSolar = SolarCoordinates(julianDay: jd + 1.0)

            let m0 = Astronomy.approximateTransit(
                longitude: coordinates.longitude,
                siderealTime: solar.apparentSiderealTime,
                rightAscension: solar.rightAscension
            )
            let solarAltitude = -50.0 / 60.0
            self.approxTransit = m0
            self.transit = Astronomy.correctedTransit(
                approximateTransit: m0,
                longitude: coordinates.longitude,
                siderealTime: solar.apparentSiderealTime,
                rightAscension: solar.rightAscension,
                previousRightAscension: prevSolar.rightAscension,
                nextRightAscension: nextSolar.rightAscension
            )
            self.sunrise = Astronomy.correctedHourAngle(
                approximateTransit: m0,
                angle: solarAltitude,
                coordinates: coordinates,
                afterTransit: false,
                siderealTime: solar.apparentSiderealTime,
                rightAscension: solar.rightAscension,
                previousRightAscension: prevSolar.rightAscension,
                nextRightAscension: nextSolar.rightAscension,
                declination: solar.declination,
                previousDeclination: prevSolar.declination,
                nextDeclination: nextSolar.declination
            )
            self.sunset = Astronomy.correctedHourAngle(
                approximateTransit: m0,
                angle: solarAltitude,
                coordinates: coordinates,
                afterTransit: true,
                siderealTime: solar.apparentSiderealTime,
                rightAscension: solar.rightAscension,
                previousRightAscension: prevSolar.rightAscension,
                nextRightAscension: nextSolar.rightAscension,
                declination: solar.declination,
                previousDeclination: prevSolar.declination,
                nextDeclination: nextSolar.declination
            )
        }

        func hourAngle(_ angle: Double, afterTransit: Bool) -> Double {
            Astronomy.correctedHourAngle(
                approximateTransit: approxTransit,
                angle: angle,
                coordinates: observer,
                afterTransit: afterTransit,
                siderealTime: solar.apparentSiderealTime,
                rightAscension: solar.rightAscension,
                previousRightAscension: prevSolar.rightAscension,
                nextRightAscension: nextSolar.rightAscension,
                declination: solar.declination,
                previousDeclination: prevSolar.declination,
                nextDeclination: nextSolar.declination
            )
        }

        func afternoon(shadowLength: Double) -> Double {
            let tangent = abs(observer.latitude - solar.declination)
            let inverse = shadowLength + tan(Astronomy.degreesToRadians(tangent))
            let angle = Astronomy.radiansToDegrees(atan(1.0 / inverse))
            return hourAngle(angle, afterTransit: true)
        }
    }

    private static func utcDate(year: Int, month: Int, day: Int, decimalHours: Double) -> Date? {
        guard decimalHours.isFinite else { return nil }
        let hours = floor(decimalHours)
        let minutes = floor((decimalHours - hours) * 60.0)
        let seconds = floor((decimalHours - (hours + minutes / 60.0)) * 3600.0)

        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = 0
        comps.minute = 0
        comps.second = 0
        guard let midnightUTC = utcGregorian.date(from: comps) else { return nil }
        let offsetSeconds = hours * 3600.0 + minutes * 60.0 + seconds
        return midnightUTC.addingTimeInterval(offsetSeconds)
    }

    private static func roundedMinute(_ date: Date) -> Date {
        let second = utcGregorian.component(.second, from: date)
        let offset = second >= 30 ? (60 - second) : (-second)
        return date.addingTimeInterval(TimeInterval(offset))
    }

    /// Computes exact prayer moments for the given Gregorian calendar date `(year, month, day)`.
    public static func prayerMoments(
        coordinates: Coordinates,
        year: Int,
        month: Int,
        day: Int,
        parameters: CalculationParameters = .muslimWorldLeagueShafi
    ) -> PrayerMoments {
        let cal = utcGregorian
        var baseComps = DateComponents()
        baseComps.year = year
        baseComps.month = month
        baseComps.day = day
        let todayMid = cal.date(from: baseComps)!
        let tomorrowDate = cal.date(byAdding: .day, value: 1, to: todayMid)!
        let tomY = cal.component(.year, from: tomorrowDate)
        let tomM = cal.component(.month, from: tomorrowDate)
        let tomD = cal.component(.day, from: tomorrowDate)

        let solarTime = SolarTime(year: year, month: month, day: day, coordinates: coordinates)
        let tomorrowSolarTime = SolarTime(year: tomY, month: tomM, day: tomD, coordinates: coordinates)

        let fallbackDate = todayMid
        let dhuhrBase = utcDate(year: year, month: month, day: day, decimalHours: solarTime.transit) ?? fallbackDate
        let sunriseTime = utcDate(year: year, month: month, day: day, decimalHours: solarTime.sunrise) ?? fallbackDate
        let sunsetTime = utcDate(year: year, month: month, day: day, decimalHours: solarTime.sunset) ?? fallbackDate
        let asrBase = utcDate(year: year, month: month, day: day, decimalHours: solarTime.afternoon(shadowLength: parameters.madhab.shadowLength)) ?? fallbackDate

        let tomorrowSunrise = utcDate(year: tomY, month: tomM, day: tomD, decimalHours: tomorrowSolarTime.sunrise) ?? tomorrowDate
        let nightSeconds = tomorrowSunrise.timeIntervalSince(sunsetTime)
        let portions = parameters.nightPortions()

        let rawFajr = utcDate(year: year, month: month, day: day, decimalHours: solarTime.hourAngle(-parameters.fajrAngle, afterTransit: false))
        let safeFajr = sunriseTime.addingTimeInterval(-(portions.fajr * nightSeconds))
        let fajrBase: Date = if let rawFajr, safeFajr <= rawFajr { rawFajr } else { safeFajr }

        let ishaBase: Date
        if parameters.ishaIntervalMinutes > 0 {
            ishaBase = sunsetTime.addingTimeInterval(TimeInterval(parameters.ishaIntervalMinutes * 60))
        } else {
            let rawIsha = utcDate(year: year, month: month, day: day, decimalHours: solarTime.hourAngle(-parameters.ishaAngle, afterTransit: true))
            let safeIsha = sunsetTime.addingTimeInterval(portions.isha * nightSeconds)
            ishaBase = if let rawIsha, safeIsha >= rawIsha { rawIsha } else { safeIsha }
        }

        let maghribBase = sunsetTime

        let dhuhrAdjusted = dhuhrBase.addingTimeInterval(TimeInterval(parameters.dhuhrAdjustmentMinutes * 60))

        return PrayerMoments(
            fajr: roundedMinute(fajrBase),
            sunrise: roundedMinute(sunriseTime),
            dhuhr: roundedMinute(dhuhrAdjusted),
            asr: roundedMinute(asrBase),
            sunset: roundedMinute(sunsetTime),
            maghrib: roundedMinute(maghribBase),
            isha: roundedMinute(ishaBase)
        )
    }
}
