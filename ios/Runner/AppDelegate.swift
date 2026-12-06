import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let channelName = "com.voxpilot/platform"

  private let allowedSchemes: [String: String] = [
    "chrome": "googlechrome://",
    "youtube": "youtube://",
    "notepad": "mobilenotes://",
    "chatgpt": "https://chatgpt.com",
  ]

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(false)
        return
      }
      if call.method == "launchAllowlistedApp" {
        guard let args = call.arguments as? [String: Any],
              let appId = (args["appId"] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased(),
              let urlString = self.allowedSchemes[appId],
              let url = URL(string: urlString),
              UIApplication.shared.canOpenURL(url)
        else {
          result(false)
          return
        }
        UIApplication.shared.open(url, options: [:]) { success in
          result(success)
        }
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
