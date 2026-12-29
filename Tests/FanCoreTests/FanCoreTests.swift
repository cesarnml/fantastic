import XCTest
@testable import FanCore

final class FanCoreTests: XCTestCase {
  let maxima = [4296.0, 4744.0]
  /// Gentle and steady, so these tests don't move when a preset is tuned.
  let gentle = Preset(id: "gentle", name: "gentle", curve: Curve([.init(48, 1700), .init(55, 2200), .init(80, 2200)]))

  /// Runs the policy every 2 s at one temperature and returns the last decision.
  @discardableResult
  func run(_ p: inout FanPolicy, _ preset: Preset, chip: Double, from: Double, seconds: Double, apple: [Double] = [0, 0], pressure: Bool = false) -> FanPolicy.Decision {
    var d = FanPolicy.Decision.leave
    for t in stride(from: from, through: from + seconds, by: 2) {
      d = p.decide(.init(chip: chip, appleTargets: apple, maxima: maxima, pressure: pressure), curve: preset.curve, now: t)
    }
    return d
  }

  func testEveryPresetStaysAboveTheFloorAndIsFlatOutWhenHot() {
    let odd = Preset(id: "odd", name: "odd", curve: Curve([.init(200, 5), .init(5, 9000)]))
    for preset in Preset.all + [odd] {
      guard let curve = preset.curve else { continue }
      for top in maxima {
        var last = 0.0
        for t in stride(from: 0.0, through: 110, by: 0.5) {
          let v = curve.speed(at: t, max: top)
          XCTAssertGreaterThanOrEqual(v, Safety.slowest, preset.name)
          XCTAssertLessThanOrEqual(v, top)
          XCTAssertGreaterThanOrEqual(v, last, "\(preset.name) slows down at \(t)")
          last = v
        }
        XCTAssertEqual(curve.speed(at: Safety.fullSpeed, max: top), top)
      }
    }
  }

  func testMrFantasticIsSilentUpTo52() {
    for t in stride(from: 40.0, through: 52, by: 1) {
      XCTAssertLessThanOrEqual(Preset.mrFantastic.curve!.speed(at: t, max: 4296), 2200)
    }
  }

  func testMrFantasticGivesEverythingAt70() {
    let curve = Preset.mrFantastic.curve!
    for top in maxima {
      XCTAssertEqual(curve.speed(at: 70, max: top), top)
      XCTAssertGreaterThan(curve.speed(at: 65, max: top), 3600)
    }
  }

  func testDecodingRepairsAnUnsafeCurveAndRejectsAnEmptyOne() throws {
    let bad = Data(#"[{"temperature":90,"rpm":100},{"temperature":40,"rpm":0},{"temperature":300,"rpm":50}]"#.utf8)
    let curve = try JSONDecoder().decode(Curve.self, from: bad)
    XCTAssertTrue(curve.points.allSatisfy { $0.rpm >= Safety.slowest && $0.temperature <= 90 })
    XCTAssertThrowsError(try JSONDecoder().decode(Curve.self, from: Data("[]".utf8)))
    for c in Preset.all.compactMap(\.curve) { XCTAssertEqual(try JSONDecoder().decode(Curve.self, from: JSONEncoder().encode(c)), c) }
  }

  func testLetItBurnNeverHolds() {
    var p = FanPolicy()
    XCTAssertEqual(run(&p, .letItBurn, chip: 99, from: 0, seconds: 60, pressure: true), .leave)
  }

  func testLeavesACoolMacAloneAndIgnoresASpike() {
    var p = FanPolicy()
    XCTAssertEqual(run(&p, gentle, chip: 42, from: 0, seconds: 300), .leave)
    XCTAssertEqual(run(&p, gentle, chip: 60, from: 302, seconds: 4), .leave)
    XCTAssertEqual(run(&p, gentle, chip: 42, from: 308, seconds: 60), .leave)
  }

  func testTakesOverWhenWarmAndSettlesAtTheCurve() {
    var p = FanPolicy()
    XCTAssertEqual(run(&p, gentle, chip: 65, from: 0, seconds: 8), .leave)
    XCTAssertEqual(run(&p, gentle, chip: 65, from: 10, seconds: 60), .hold([2200, 2200]))
  }

  func testHeatGoesStraightToFullSpeed() {
    var p = FanPolicy()
    XCTAssertEqual(run(&p, gentle, chip: 96, from: 0, seconds: 0), .hold(maxima))
    var q = FanPolicy()
    XCTAssertEqual(run(&q, gentle, chip: 60, from: 0, seconds: 0, pressure: true), .hold(maxima))
  }

  func testNeverTakesOverToGoSlowerThanApple() {
    var p = FanPolicy()
    XCTAssertEqual(run(&p, gentle, chip: 65, from: 0, seconds: 120, apple: [3000, 3000]), .leave)
  }

  func testKeepsApplesSpeedFromTakeoverUntilClearlyCooler() {
    var p = FanPolicy()
    run(&p, .mrFantastic, chip: 70, from: 0, seconds: 60, apple: [2500, 2600])
    // While we hold the fans, the targets we read back are our own.
    guard case .hold(let near) = run(&p, .mrFantastic, chip: 62, from: 62, seconds: 200) else { return XCTFail() }
    XCTAssertGreaterThanOrEqual(near[0], 2500)
    guard case .hold(let cool) = run(&p, .mrFantastic, chip: 47, from: 264, seconds: 200) else { return XCTFail() }
    XCTAssertLessThan(cool[0], 2500)
  }

  func testHandsBackOnlyAfterStayingCool() {
    var p = FanPolicy()
    run(&p, gentle, chip: 60, from: 0, seconds: 200)
    XCTAssertNotEqual(run(&p, gentle, chip: 46, from: 202, seconds: 600), .leave, "46 is within the margin")
    XCTAssertNotEqual(run(&p, gentle, chip: 38, from: 804, seconds: 40), .leave)
    XCTAssertEqual(run(&p, gentle, chip: 38, from: 846, seconds: 90), .leave)
    XCTAssertFalse(p.isHolding)
  }

  func testSpeedChangesGently() {
    var p = FanPolicy()
    var last: Double?
    for t in stride(from: 0.0, through: 400, by: 2) {
      let d = p.decide(.init(chip: t < 100 ? 74 : 50, appleTargets: [0, 0], maxima: maxima), curve: Preset.mrFantastic.curve, now: t)
      guard case .hold(let v) = d else { continue }
      if let last { XCTAssertLessThanOrEqual(v[0] - last, 850); XCTAssertLessThanOrEqual(last - v[0], 150) }
      last = v[0]
    }
    XCTAssertNotNil(last)
  }

  func testLevelsDoNotFlicker() {
    let l = Levels.chip
    XCTAssertEqual(l.level(for: 55, was: .normal), .yellow)
    XCTAssertEqual(l.level(for: 53, was: .yellow), .yellow)
    XCTAssertEqual(l.level(for: 51, was: .yellow), .green)
    XCTAssertEqual(l.level(for: 46, was: .green), .green)
    XCTAssertEqual(l.level(for: 44, was: .green), .normal)
    XCTAssertEqual(l.level(for: 90, was: .normal), .red)
    XCTAssertEqual(l.level(for: 60, was: .red), .yellow)
  }

  func testColorsStartWhereTheFansAreHeard() {
    let start = Levels.fan
    func level(_ rpm: Double) -> Level { start.level(for: rpm / 4296 * 100, was: .normal) }
    XCTAssertEqual([2150, 2200, 2650, 2750, 3250, 3350, 3900].map(level), [.normal, .green, .green, .yellow, .yellow, .orange, .red])
    XCTAssertEqual(Levels.battery.level(for: 34, was: .normal), .normal)
    XCTAssertEqual(Levels.battery.level(for: 35, was: .normal), .yellow)
  }

  func testColorsSavedWithoutGreenStillLoad() throws {
    func load(_ json: String) throws -> Levels { try JSONDecoder().decode(Levels.self, from: Data(json.utf8)) }
    XCTAssertEqual(try load(#"{"yellow":60,"orange":75,"red":88}"#), Levels(53, 60, 75, 88))
    XCTAssertEqual(try load(#"{"yellow":50,"orange":70,"red":90}"#), .oldFan)
    XCTAssertEqual(try JSONDecoder().decode(Levels.self, from: JSONEncoder().encode(Levels.fan)), .fan)
  }

  func testChipIsTheHotterSide() {
    XCTAssertEqual(Status(cpu: 82, gpu: 89, battery: nil, fans: []).chip, 89)
    XCTAssertEqual(Status(cpu: 50, gpu: nil, battery: nil, fans: []).chip, 50)
  }
}
