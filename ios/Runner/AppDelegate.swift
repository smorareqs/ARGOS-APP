import AudioToolbox
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var tones: [String: SystemSoundID] = [:]

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let registrar = registrar(forPlugin: "ArgosSound") {
      FlutterMethodChannel(name: "argos/sound", binaryMessenger: registrar.messenger())
        .setMethodCallHandler { [weak self] call, result in
          guard call.method == "play" else { return result(FlutterMethodNotImplemented) }
          self?.play(call.arguments as? String ?? "argos")
          result(nil)
        }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Suena como un aviso: respeta el interruptor de silencio. Los push traen el
  /// nombre del archivo (`argos.wav`), que iOS busca en el bundle.
  private func play(_ key: String) {
    if key == "silent" { return }
    if let id = tones[key] { return AudioServicesPlaySystemSound(id) }
    guard key != "system", let url = Bundle.main.url(forResource: key, withExtension: "wav") else {
      return AudioServicesPlaySystemSound(1007)
    }
    var id: SystemSoundID = 0
    AudioServicesCreateSystemSoundID(url as CFURL, &id)
    tones[key] = id
    AudioServicesPlaySystemSound(id)
  }
}
