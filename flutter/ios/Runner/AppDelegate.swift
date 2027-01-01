import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Нажатие на напоминание приходит сюда (lib/shell/reminders.dart).
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    // Вибрация практик «Паузы» — плагин общего пакета practice_kit
    // (PracticeKitPlugin), регистрируется здесь же, вместе с остальными.
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
