import Foundation
import AppIntents

@available(iOS 16.0, *)
struct OpenTexDictationIntent: AppIntent {
  static var title: LocalizedStringResource = "Start Tex Dictation"
  static var description = IntentDescription(
    "Opens Tex for local-first offline voice dictation."
  )
  static var openAppWhenRun: Bool = true

  func perform() async throws -> some IntentResult {
    return .result()
  }
}

@available(iOS 16.0, *)
struct TexShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: OpenTexDictationIntent(),
      phrases: [
        "Start dictation in \(.applicationName)",
        "Open \(.applicationName)"
      ],
      shortTitle: "Tex Dictation",
      systemImageName: "mic.fill"
    )
  }
}
