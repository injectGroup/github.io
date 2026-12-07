import Flutter
import UIKit
import UserNotifications
import flutter_local_notifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Why: call super first, then claim the notification center. Setting the
    // delegate before super lets FlutterAppDelegate / plugins overwrite it,
    // so willPresent never runs and foreground alerts stay silent.
    let ok = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    Self.claimNotificationCenterDelegate(self)
    // Why: APNs device token → FCM so killed-app pushes can reach this phone.
    application.registerForRemoteNotifications()
#if !targetEnvironment(macCatalyst)
    if #available(iOS 26.0, *) {
      // Why: start AlarmKit alerting observer before Flutter binds so an
      // unlocked Island can begin the Beacon loop as soon as the process wakes.
      GudgideAlarmRinger.startObserving()
    }
#endif
    return ok
  }

  private static func claimNotificationCenterDelegate(
    _ delegate: UNUserNotificationCenterDelegate
  ) {
    UNUserNotificationCenter.current().delegate = delegate
  }

  /// Why: assigning the delegate alone is not enough. Without returning
  /// presentation options here, iOS swallows background→foreground local
  /// alerts. Chat/inbox stay badge-only while active (in-app UI owns them).
  /// Deadline fallback ids 1–40 may show banner+sound. Sound companions
  /// 41–80 are tone-only so AlarmKit Island chrome stays the design.
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler:
      @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    let isActive = UIApplication.shared.applicationState == .active
    let rawId = notification.request.identifier
    let numericId = Int(rawId) ?? -1
    // Why: WorkspaceLocalNotifications deadline fallback 1–40; sound-only 41–80.
    let isDeadlineFallback = numericId >= 1 && numericId <= 40
    let isAlarmSoundCompanion = numericId >= 41 && numericId <= 80
    if isAlarmSoundCompanion {
      completionHandler([.sound])
      return
    }
    if isActive && !isDeadlineFallback {
      completionHandler([.badge])
      return
    }
    if #available(iOS 14.0, *) {
      completionHandler([.banner, .list, .sound, .badge])
    } else {
      completionHandler([.alert, .sound, .badge])
    }
  }

  /// Keep tap → Dart payload routing via FlutterAppDelegate / plugin chain.
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    super.userNotificationCenter(
      center,
      didReceive: response,
      withCompletionHandler: completionHandler
    )
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    // Why: background notification actions need plugins registered on the
    // background isolate the same way as the UI engine.
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Why: bind to the implicit engine messenger (UIScene launch path) so
    // permission replies never land on a recycled launch-engine relay
    // ("Communicating on a dead channel").
    let messenger = engineBridge.applicationRegistrar.messenger()
    LocationGateChannel.register(messenger: messenger)
    ReminderAlarmKitChannel.register(messenger: messenger)
    Self.registerAppBadgeChannel(messenger: messenger)
    // Why: plugin registration can steal the notification center again —
    // reclaim so willPresent (banner/list/sound/badge) stays ours.
    Self.claimNotificationCenterDelegate(self)
  }

  /// Direct icon-badge writes — avoids iOS 26+ failures on badge-only empty
  /// local notification posts (UNErrorDomain). Also clears delivered
  /// chat/inbox locals so Notification Center counts down with the badge.
  private static func registerAppBadgeChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "gudgide/app_badge",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "setBadgeCount":
        let raw = call.arguments
        let count: Int
        if let n = raw as? Int {
          count = n
        } else if let n = raw as? NSNumber {
          count = n.intValue
        } else {
          count = 0
        }
        DispatchQueue.main.async {
          UIApplication.shared.applicationIconBadgeNumber = max(0, count)
          result(nil)
        }
      case "clearDeliveredChatAndInbox":
        // Why: older builds stacked unique local ids; plugin.cancel of the new
        // stable ids alone leaves orphan NC rows that keep the OS count high.
        Self.clearDeliveredChatAndInboxAlerts {
          result(nil)
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Removes delivered + pending locals in the chat/inbox id bands only
  /// (920000–939999 and badge sync 910001). Workspace deadlines (1–179) stay.
  private static func clearDeliveredChatAndInboxAlerts(
    completion: @escaping () -> Void
  ) {
    let center = UNUserNotificationCenter.current()
    func isChatOrInboxId(_ raw: String) -> Bool {
      guard let id = Int(raw) else { return false }
      if id == 910001 { return true }
      return id >= 920000 && id < 940000
    }
    center.getDeliveredNotifications { delivered in
      let deliveredIds = delivered
        .map { $0.request.identifier }
        .filter(isChatOrInboxId)
      if !deliveredIds.isEmpty {
        center.removeDeliveredNotifications(withIdentifiers: deliveredIds)
      }
      center.getPendingNotificationRequests { pending in
        let pendingIds = pending
          .map { $0.identifier }
          .filter(isChatOrInboxId)
        if !pendingIds.isEmpty {
          center.removePendingNotificationRequests(withIdentifiers: pendingIds)
        }
        DispatchQueue.main.async {
          completion()
        }
      }
    }
  }
}
