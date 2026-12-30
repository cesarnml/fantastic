import FanCore
import XCTest

final class LidRuleTests: XCTestCase {
  func testAScreenLeftOnUnderAClosedLidGoesOff() {
    XCTAssertTrue(LidRule(closed: true, screenIsOn: true, hasOtherScreen: false).turnsScreenOff)
  }

  func testAnOpenLidIsLeftAlone() {
    XCTAssertFalse(LidRule(closed: false, screenIsOn: true, hasOtherScreen: false).turnsScreenOff)
  }

  func testAnotherScreenStaysOn() {
    XCTAssertFalse(LidRule(closed: true, screenIsOn: true, hasOtherScreen: true).turnsScreenOff)
  }

  func testAScreenThatIsAlreadyOffIsLeftAlone() {
    XCTAssertFalse(LidRule(closed: true, screenIsOn: false, hasOtherScreen: false).turnsScreenOff)
  }
}
