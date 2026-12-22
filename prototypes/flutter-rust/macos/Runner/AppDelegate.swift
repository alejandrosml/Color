import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  private var terminationRequestPending = false
  private var terminationApproved = false
  private var sessionEndPending = false

  /// The Mac shuts down, restarts, or closes the person's session: said by
  /// the reason of the request to quit, which a person who quits Color, or
  /// every application, does not give.
  private static var sessionIsEnding: Bool {
    guard let event = NSAppleEventManager.shared().currentAppleEvent,
          event.eventClass == AEEventClass(kCoreEventClass),
          event.eventID == AEEventID(kAEQuitApplication) else { return false }
    let keyword = AEKeyword(kAEQuitReason)
    guard let reason = event.attributeDescriptor(forKeyword: keyword)
            ?? event.paramDescriptor(forKeyword: keyword) else { return false }
    let given = [reason.enumCodeValue, reason.typeCodeValue]
    return [kAEShutDown, kAERestart, kAEReallyLogOut].contains { given.contains(OSType($0)) }
  }

  /// Color never stands in the way of a Mac that shuts down (Color 1.5): no
  /// question then, the drawing is kept beside, and Color offers it at its
  /// next start. macOS waits for the answer, which comes even if Color does
  /// not say that the drawing is kept.
  private func endWithSession(_ sender: NSApplication) -> NSApplication.TerminateReply {
    guard let window = mainFlutterWindow as? MainFlutterWindow else { return .terminateNow }
    if !sessionEndPending {
      sessionEndPending = true
      let answer: () -> Void = { [weak self] in
        guard let self = self, self.sessionEndPending else { return }
        self.sessionEndPending = false
        self.terminationApproved = true
        sender.reply(toApplicationShouldTerminate: true)
      }
      window.keepForNextStart(answer)
      DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: answer)
    }
    return .terminateLater
  }

  override func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    if terminationApproved { return .terminateNow }
    if AppDelegate.sessionIsEnding { return endWithSession(sender) }
    if terminationRequestPending { return .terminateCancel }
    guard let window = mainFlutterWindow as? MainFlutterWindow else {
      return .terminateCancel
    }
    terminationRequestPending = true
    window.requestExitDecision { [weak self] shouldExit in
      guard let self = self else { return }
      self.terminationRequestPending = false
      guard shouldExit else { return }
      self.terminationApproved = true
      DispatchQueue.main.async { NSApplication.shared.terminate(sender) }
    }
    // Keep the window available while Dart confirms and finishes file writes.
    // Repeated native requests cannot bypass this outstanding decision.
    return .terminateCancel
  }

  /// A drawing opened from the Finder: a double-click, « Ouvrir avec », or
  /// its file dropped on the icon of Color.
  override func application(_ application: NSApplication, open urls: [URL]) {
    (mainFlutterWindow as? MainFlutterWindow)?.openDrawings(urls)
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
