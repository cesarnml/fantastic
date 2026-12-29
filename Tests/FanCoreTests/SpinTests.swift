import XCTest
@testable import FanCore

final class SpinTests: XCTestCase {
  /// A date-sized clock, because that's what turned a 1 RPM change into a jump of up to half a turn.
  let start = 820_000_000.0

  func testANewReadingNeverMovesTheFanMoreThanAFrameOfTurning() {
    var spin = Spin()
    var last = spin.advance(to: start, rpm: 2650)
    for frame in 1...3600 {
      let rpm = 2650 + Double((frame / 120) % 7) - 3
      let angle = spin.advance(to: start + Double(frame) / 60, rpm: rpm)
      let step = (angle - last + 360).truncatingRemainder(dividingBy: 360)
      XCTAssertEqual(step, 265.0 / 60, accuracy: 0.05, "frame \(frame)")
      last = angle
    }
  }

  func testAChangeOfModeWindsUpGradually() {
    var spin = Spin()
    spin.advance(to: start, rpm: 2000)
    spin.advance(to: start + 1.0 / 60, rpm: 4500)
    XCTAssertLessThan(spin.speed, 220)
    for frame in 2...300 { spin.advance(to: start + Double(frame) / 60, rpm: 4500) }
    XCTAssertEqual(spin.speed, 450, accuracy: 1)
  }

  func testItPicksUpWhereItWasAfterAGap() {
    var spin = Spin()
    let before = spin.advance(to: start, rpm: 2650)
    let after = spin.advance(to: start + 60, rpm: 2650)
    XCTAssertLessThanOrEqual(after - before, 27)
  }

  func testItComesToRestWhenTheFansStop() {
    var spin = Spin()
    spin.advance(to: start, rpm: 2650)
    for frame in 1...300 { spin.advance(to: start + Double(frame) / 60, rpm: 0) }
    XCTAssertEqual(spin.speed, 0)
  }
}
