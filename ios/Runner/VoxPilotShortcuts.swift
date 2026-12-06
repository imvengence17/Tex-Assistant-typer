import Foundation
import AppIntents

@available(iOS 16.0, *)
struct OpenVoxPilotDictationIntent: AppIntent {
  static var title: LocalizedStringResource = "Start VoxPilot Dictation"
  static var description = IntentDescription(
    "Opens VoxPilot for local-first offline voice dictation."
  )
  static var openAppWhenRun: Bool = true

  func perform() async throws -> some IntentResult {
    return .result()
  }
}

@available(iOS 16.0, *)
struct VoxPilotShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: OpenVoxPilotDictationIntent(),
      phrases: [
        "Start dictation in \(.applicationName)",
        "Open \(.applicationName)"
      ],
      shortTitle: "VoxPilot Dictation",
      systemImageName: "mic.fill"
    )
  }
}
