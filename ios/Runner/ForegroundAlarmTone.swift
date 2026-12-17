import AVFoundation
import Flutter
import UIKit

/// One short chime per pulse. Flutter owns the cadence and the alarm lifetime.
final class ForegroundAlarmTone: NSObject, FlutterPlugin {
  private var player: AVAudioPlayer?

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "mamiro/alarm_tone", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(ForegroundAlarmTone(), channel: channel)
  }

  override init() {
    super.init()
    NotificationCenter.default.addObserver(
      self, selector: #selector(stop), name: UIApplication.willResignActiveNotification,
      object: nil)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "play":
      guard UIApplication.shared.applicationState == .active else {
        result(nil)
        return
      }
      do {
        try play()
        result(nil)
      } catch {
        stop()
        result(FlutterError(code: "alarm_tone", message: error.localizedDescription, details: nil))
      }
    case "stop":
      stop()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func play() throws {
    if player == nil {
      guard let url = Bundle.main.url(forResource: "mamiro_chime", withExtension: "wav") else {
        throw CocoaError(.fileNoSuchFile)
      }
      // Respect Silent mode and mix with audio already playing on the phone.
      try AVAudioSession.sharedInstance().setCategory(.ambient)
      player = try AVAudioPlayer(contentsOf: url)
    }
    player?.currentTime = 0
    guard player?.play() == true else { throw CocoaError(.featureUnsupported) }
  }

  @objc private func stop() {
    player?.stop()
    player = nil
  }
}
