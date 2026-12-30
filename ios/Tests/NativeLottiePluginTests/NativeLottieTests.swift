import XCTest
@testable import NativeLottiePlugin

class NativeLottieTests: XCTestCase {
    func testGetPluginVersion() {
        let implementation = NativeLottie()
        XCTAssertEqual("9.0.0", implementation.getPluginVersion())
    }

    func testPresetResolution() {
        XCTAssertEqual(LottiePreset.resolve("success-check"), .successCheck)
        XCTAssertEqual(LottiePreset.resolve("orbital-rings"), .orbitalRings)
        XCTAssertEqual(LottiePreset.resolve("unknown-preset"), .confettiBurst)
    }

    func testLottieJsonParsingAndInterpolation() {
        let sample = """
        {
          "w": 200,
          "h": 200,
          "fr": 60,
          "ip": 0,
          "op": 120,
          "layers": [
            {
              "ty": 4,
              "ip": 0,
              "op": 120,
              "ks": {
                "p": { "a": 0, "k": [100, 100] },
                "r": { "a": 1, "k": [{ "t": 0, "s": [0], "e": [360] }, { "t": 120, "s": [360] }] }
              },
              "shapes": [
                { "ty": "el", "p": { "k": [0, 0] }, "s": { "k": [80, 80] } },
                { "ty": "fl", "c": { "k": [0.2, 0.8, 1.0] }, "o": { "k": 100 } }
              ]
            }
          ]
        }
        """
        let doc = LottieJsonDocument.parse(sample)
        XCTAssertNotNil(doc)
        XCTAssertEqual(doc?.layers.count, 1)
        let angle = doc?.layers.first?.transform.rotation.evaluateScalar(at: 60.0, fallback: -1.0) ?? -1.0
        XCTAssertTrue(angle > 150.0 && angle < 210.0)
    }

    func testProducerCommands() {
        let producer = NativeLottieProducer()
        let loadRes = producer.handleCommand("loadAnimation", payload: [
            "preset": "waveform-eq",
            "speed": "1.5",
            "loop": "true"
        ])
        XCTAssertEqual(loadRes?["preset"] as? String, "waveform-eq")

        let seekRes = producer.handleCommand("seek", payload: ["progress": "0.5"])
        XCTAssertEqual(seekRes?["progress"] as? Double, 0.5)

        let pauseRes = producer.handleCommand("pause", payload: [:])
        XCTAssertEqual(pauseRes?["playing"] as? Bool, false)
    }
}
