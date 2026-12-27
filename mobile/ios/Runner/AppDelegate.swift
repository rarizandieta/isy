import Flutter
import GoogleMaps
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let key = mapsApiKey() {
      GMSServices.provideAPIKey(key)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// MAPS_API_KEY de env.json: Flutter pasa los dart-defines en base64, separados por comas.
  private func mapsApiKey() -> String? {
    let prefix = "MAPS_API_KEY="
    let defines = Bundle.main.object(forInfoDictionaryKey: "DartDefines") as? String ?? ""
    for item in defines.split(separator: ",") {
      guard let data = Data(base64Encoded: String(item)),
        let define = String(data: data, encoding: .utf8),
        define.hasPrefix(prefix)
      else { continue }
      let key = String(define.dropFirst(prefix.count))
      return key.isEmpty ? nil : key
    }
    return nil
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
