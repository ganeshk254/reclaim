import XCTest
@testable import Reclaim

final class MatchingAndTextTests: XCTestCase {
    func testEverySettingHasThreeOrderedOptions() {
        for setting in MatchingSetting.allCases {
            let values = setting.options.map(\.value)
            XCTAssertEqual(values.count, 3, "\(setting)")
            XCTAssertEqual(values, values.sorted(), "\(setting) options should get looser")
        }
    }

    func testRecommendedOptionIsInRange() {
        for setting in MatchingSetting.allCases {
            XCTAssertTrue(setting.options.indices.contains(setting.recommendedLevel))
            XCTAssertEqual(setting.recommended.level, setting.recommendedLevel)
        }
    }

    func testNearestOptionSnapsByRatio() {
        let time = MatchingSetting.time
        XCTAssertEqual(time.nearestOption(to: 1).level, 0)
        XCTAssertEqual(time.nearestOption(to: 100).level, 1)
        XCTAssertEqual(time.nearestOption(to: 10_000).level, 2)
        XCTAssertEqual(time.nearestOption(to: 20).level, 0)
    }

    func testCountsArePluralised() {
        XCTAssertEqual(photoCount(1), "1 photo")
        XCTAssertEqual(photoCount(2), "2 photos")
        XCTAssertEqual(groupCount(1), "1 group")
        XCTAssertEqual(groupCount(0), "0 groups")
    }

    func testPotentialSavingsText() {
        XCTAssertEqual(PotentialSavings(photoCount: 1).text, "1 likely extra")
        XCTAssertEqual(PotentialSavings(photoCount: 23).text, "23 likely extras")
        let partial = PotentialSavings(photoCount: 5, byteCount: 5_000_000, isComplete: false).text
        XCTAssertTrue(partial.hasSuffix("so far"), partial)
        let done = PotentialSavings(photoCount: 5, byteCount: 5_000_000, isComplete: true).text
        XCTAssertTrue(done.contains("about"), done)
    }
}
