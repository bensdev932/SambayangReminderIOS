import Foundation
import XCTest
@testable import SambayangDomain

final class SemVerAndHashTests: XCTestCase {
    func testSemVerParsingAndPrecedence() {
        XCTAssertEqual(SemVer.parse("v1.0.9"), SemVer(major: 1, minor: 0, patch: 9))
        XCTAssertTrue(SemVer.isNewerVersion(remoteVersion: "1.1.0", currentVersion: "1.0.9"))
        XCTAssertTrue(SemVer.isNewerVersion(remoteVersion: "1.0.0", currentVersion: "1.0.0-beta.1"))
        XCTAssertFalse(SemVer.isNewerVersion(remoteVersion: "1.0.0", currentVersion: "1.0.0"))
        XCTAssertEqual(SemVer.compare("2.0", "1.9.9"), 1)
    }

    func testSHA256NistVectorAndIntegrity() {
        let emptyHash = SHA256Hasher.hexDigest(of: Data())
        XCTAssertEqual(emptyHash, "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")

        let abcHash = SHA256Hasher.hexDigest(of: Data("abc".utf8))
        XCTAssertEqual(abcHash, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")

        XCTAssertTrue(SHA256Hasher.verifyIntegrity(actualHex: abcHash, expectedHex: abcHash.uppercased()))
        XCTAssertFalse(SHA256Hasher.verifyIntegrity(actualHex: abcHash, expectedHex: emptyHash))
    }

    func testWeatherCodeMappingAndTasbihCounter() {
        let storm = WeatherData.from(temperature2m: 28.6, weatherCode: 95)
        XCTAssertEqual(storm.temperatureCelsius, 29)
        XCTAssertEqual(storm.conditionLabel, "Thunderstorm")
        XCTAssertEqual(storm.symbolName, "cloud.bolt.rain.fill")

        var tasbih = TasbihCounterState()
        XCTAssertEqual(tasbih.stage, .subhanallah)
        for _ in 0..<33 { tasbih.increment() }
        XCTAssertEqual(tasbih.stage, .alhamdulillah)
        for _ in 0..<33 { tasbih.increment() }
        XCTAssertEqual(tasbih.stage, .allahuakbar)
        for _ in 0..<33 { tasbih.increment() }
        XCTAssertEqual(tasbih.stage, .completed)
        XCTAssertEqual(tasbih.totalCompleted, 99)

        tasbih.reset()
        XCTAssertEqual(tasbih.stage, .subhanallah)
        XCTAssertEqual(tasbih.totalCompleted, 0)
    }
}
