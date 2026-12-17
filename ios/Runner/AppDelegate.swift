import Flutter
import UIKit
import flutter_local_notifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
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
