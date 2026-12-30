/// When the lid is shut but something keeps the Mac awake, the screen stays lit underneath and heats it up.
public struct LidRule {
  public var closed, screenIsOn, hasOtherScreen: Bool

  public init(closed: Bool, screenIsOn: Bool, hasOtherScreen: Bool) {
    self.closed = closed
    self.screenIsOn = screenIsOn
    self.hasOtherScreen = hasOtherScreen
  }

  /// macOS can only turn all screens off together, so with another one connected, leave them alone.
  public var turnsScreenOff: Bool { closed && screenIsOn && !hasOtherScreen }
}
