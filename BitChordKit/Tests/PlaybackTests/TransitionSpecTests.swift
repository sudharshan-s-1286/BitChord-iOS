import XCTest
@testable import Playback

final class TransitionSpecTests: XCTestCase {
    func testEqualPowerCurvesSumToConstantPower() {
        for progress in stride(from: 0.0, through: 1.0, by: 0.05) {
            let rise = TransitionGainCurve.equalPowerRise.gain(at: progress)
            let fall = TransitionGainCurve.equalPowerFall.gain(at: progress)
            XCTAssertEqual(rise * rise + fall * fall, 1, accuracy: 0.0001, "progress \(progress)")
        }
        XCTAssertEqual(TransitionGainCurve.equalPowerRise.gain(at: 0), 0)
        XCTAssertEqual(TransitionGainCurve.equalPowerRise.gain(at: 1), 1, accuracy: 0.0001)
        XCTAssertEqual(TransitionGainCurve.equalPowerFall.gain(at: 0.5), Float(cos(Double.pi / 4)), accuracy: 0.0001)
        XCTAssertEqual(TransitionGainCurve.equalPowerRise.gain(at: -1), 0)
        XCTAssertEqual(TransitionGainCurve.equalPowerRise.gain(at: 2), 1, accuracy: 0.0001)
    }

    func testCrossfadeFactoryTimesAnEqualPowerFade() {
        let spec = TransitionSpec.crossfade(endingAt: 30, overlap: 6)
        XCTAssertEqual(spec.startTime, 24)
        XCTAssertEqual(spec.overlap, 6)
        XCTAssertEqual(spec.endTime, 30)
        XCTAssertEqual(spec.outgoingGain, .equalPowerFall)
        XCTAssertEqual(spec.incomingGain, .equalPowerRise)
    }
}
