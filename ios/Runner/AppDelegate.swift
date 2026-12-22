import Flutter
import UIKit
import flutter_local_notifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    do {
      try protectCabinet()
    } catch {
      // Never print paths or database contents. Retry on the next launch.
      NSLog("Mamiro: unable to apply local storage protection")
    }
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Set the policy before Flutter opens SQLite, including background actions.
  /// Protect the directory so newly created WAL and SHM files inherit it.
  private func protectCabinet() throws {
    let files = FileManager.default
    var support = try files.url(
      for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try support.setResourceValues(values)

    // Notification actions must still work after the phone locks again.
    let protection = FileProtectionType.completeUntilFirstUserAuthentication
    try files.setAttributes([.protectionKey: protection], ofItemAtPath: support.path)
    for suffix in ["", "-wal", "-shm", "-journal"] {
      var file = support.appendingPathComponent("mamiro.sqlite" + suffix)
      guard files.fileExists(atPath: file.path) else { continue }
      try file.setResourceValues(values)
      try files.setAttributes([.protectionKey: protection], ofItemAtPath: file.path)
    }
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    // Lets Take, Snooze, and Skip run in the background action isolate.
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ForegroundAlarmTone") {
      ForegroundAlarmTone.register(with: registrar)
      let access = FlutterMethodChannel(
        name: "mamiro/alarm_access", binaryMessenger: registrar.messenger())
      access.setMethodCallHandler { call, result in
        guard call.method == "dismissDelivered", let ids = call.arguments as? [Int] else {
          result(FlutterMethodNotImplemented)
          return
        }
        // Removing a pending request here would also stop future repetitions.
        UNUserNotificationCenter.current().removeDeliveredNotifications(
          withIdentifiers: ids.map { String($0) })
        result(nil)
      }
    }
  }
}
