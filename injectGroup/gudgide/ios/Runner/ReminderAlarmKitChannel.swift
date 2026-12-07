import Flutter
import UIKit

#if !targetEnvironment(macCatalyst)
import AlarmKit
import SwiftUI
import AppIntents
#endif

/// Why: iOS 26+ AlarmKit is the supported path for lock-screen full-screen
/// Workspace reminder alerts (Silent/Focus break-through). Alert-only — no
/// countdown Live Activity / Widget Extension. Shares MethodChannel name with
/// Android AlarmClock so Dart stays one bridge.
final class ReminderAlarmKitChannel {
  static let channelName = "gudgide/reminder_alarm"
  fileprivate static let mapKey = "gudgide_reminder_alarm_id_map"
  fileprivate static let pendingKey = "gudgide_pending_reminder_alarm"
  private static var sharedBind: ReminderAlarmKitChannel?

  private var channel: FlutterMethodChannel?

  static func register(messenger: FlutterBinaryMessenger) {
    sharedBind?.detach()
    let instance = ReminderAlarmKitChannel()
    sharedBind = instance
    instance.bind(to: messenger)
  }

  private func bind(to messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: Self.channelName,
      binaryMessenger: messenger
    )
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  private func detach() {
    channel?.setMethodCallHandler(nil)
    channel = nil
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let reply: FlutterResult = { value in
      if Thread.isMainThread {
        result(value)
      } else {
        DispatchQueue.main.async { result(value) }
      }
    }

#if targetEnvironment(macCatalyst)
    reply(Self.unsupportedError())
#else
    if #available(iOS 26.0, *) {
      Task { await ReminderAlarmKitImpl.handle(call, result: reply) }
    } else {
      reply(Self.unsupportedError())
    }
#endif
  }

  private static func unsupportedError() -> FlutterError {
    FlutterError(
      code: "UNSUPPORTED_VERSION",
      message: "AlarmKit requires iOS 26.0+",
      details: nil
    )
  }

  /// Stash used when the Open action (or a future intent) lands while Flutter
  /// is not yet listening — consumed via `takePending`.
  static func stashPending(
    title: String,
    body: String,
    payload: String
  ) {
    UserDefaults.standard.set(
      [
        "title": title,
        "body": body,
        "payload": payload,
      ],
      forKey: pendingKey
    )
  }

  static func takePendingStash() -> [String: String]? {
    guard let raw = UserDefaults.standard.dictionary(forKey: pendingKey)
    else { return nil }
    UserDefaults.standard.removeObject(forKey: pendingKey)
    var out: [String: String] = [:]
    if let title = raw["title"] as? String { out["title"] = title }
    if let body = raw["body"] as? String { out["body"] = body }
    if let payload = raw["payload"] as? String { out["payload"] = payload }
    return out.isEmpty ? nil : out
  }
}

#if !targetEnvironment(macCatalyst)

/// Empty metadata — alert-only alarms do not need countdown Live Activity UI.
@available(iOS 26.0, *)
private struct GudgideReminderAlarmMetadata: AlarmMetadata {
}

@available(iOS 26.0, *)
private enum ReminderAlarmKitImpl {
  private static let mapKey = ReminderAlarmKitChannel.mapKey

  static func handle(
    _ call: FlutterMethodCall,
    result: @escaping FlutterResult
  ) async {
    switch call.method {
    case "isSupported":
      result(true)
    case "requestAuthorization":
      await requestAuthorization(result: result)
    case "schedule":
      await schedule(call: call, result: result)
    case "cancelRange":
      await cancelRange(call: call, result: result)
    case "takePending":
      result(ReminderAlarmKitChannel.takePendingStash())
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func requestAuthorization(result: @escaping FlutterResult) async {
    let manager = AlarmManager.shared
    switch manager.authorizationState {
    case .authorized:
      result(true)
    case .denied:
      result(false)
    case .notDetermined:
      do {
        let state = try await manager.requestAuthorization()
        result(state == .authorized)
      } catch {
        result(
          FlutterError(
            code: "AUTH_ERROR",
            message: error.localizedDescription,
            details: nil
          )
        )
      }
    @unknown default:
      result(false)
    }
  }

  private static func ensureAuthorized() async -> Bool {
    let manager = AlarmManager.shared
    switch manager.authorizationState {
    case .authorized:
      return true
    case .denied:
      return false
    case .notDetermined:
      do {
        return try await manager.requestAuthorization() == .authorized
      } catch {
        return false
      }
    @unknown default:
      return false
    }
  }

  private static func schedule(
    call: FlutterMethodCall,
    result: @escaping FlutterResult
  ) async {
    guard await ensureAuthorized() else {
      result(
        FlutterError(
          code: "NOT_AUTHORIZED",
          message: "AlarmKit authorization denied",
          details: nil
        )
      )
      return
    }
    guard let args = call.arguments as? [String: Any],
          let slotId = intArg(args["id"]),
          let triggerMs = doubleArg(args["triggerAtMillis"])
    else {
      result(
        FlutterError(
          code: "BAD_ARGS",
          message: "Expected id, triggerAtMillis, title, body, payload",
          details: nil
        )
      )
      return
    }
    let title = (args["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
    let body = (args["body"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
    let payload = (args["payload"] as? String) ?? ""
    let label = (title?.isEmpty == false ? title! : (body ?? "gudgide reminder"))
    let date = Date(timeIntervalSince1970: triggerMs / 1000.0)
    if date.timeIntervalSinceNow < 1 {
      result(nil)
      return
    }

    // Why: replace any prior UUID for this deadline slot before scheduling.
    await cancelSlot(slotId)

    let id = UUID()
    let stopButton = AlarmButton(
      text: "Stop",
      textColor: .white,
      systemImageName: "stop.circle"
    )
    let openButton = AlarmButton(
      text: "Open",
      textColor: .white,
      systemImageName: "arrow.up.forward.app"
    )

    let alert: AlarmPresentation.Alert
    if #available(iOS 26.1, *) {
      alert = AlarmPresentation.Alert(
        title: LocalizedStringResource(stringLiteral: label),
        secondaryButton: openButton,
        secondaryButtonBehavior: .custom
      )
    } else {
      alert = AlarmPresentation.Alert(
        title: LocalizedStringResource(stringLiteral: label),
        stopButton: stopButton,
        secondaryButton: openButton,
        secondaryButtonBehavior: .custom
      )
    }

    let presentation = AlarmPresentation(alert: alert)
    let tint = Color(
      red: 26 / 255,
      green: 95 / 255,
      blue: 74 / 255
    )
    let attributes = AlarmAttributes<GudgideReminderAlarmMetadata>(
      presentation: presentation,
      metadata: GudgideReminderAlarmMetadata(),
      tintColor: tint
    )

    let openIntent = OpenGudgideReminderAlarmIntent(
      alarmID: id.uuidString,
      title: title ?? label,
      body: body ?? "",
      payload: payload
    )
    let stopIntent = StopGudgideReminderAlarmIntent(alarmID: id.uuidString)

    let configuration = AlarmManager.AlarmConfiguration(
      schedule: .fixed(date),
      attributes: attributes,
      stopIntent: stopIntent,
      secondaryIntent: openIntent,
      sound: .default
    )

    do {
      _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration)
      storeMapping(slotId: slotId, uuid: id.uuidString)
      result(id.uuidString)
    } catch {
      result(
        FlutterError(
          code: "SCHEDULE_ERROR",
          message: error.localizedDescription,
          details: nil
        )
      )
    }
  }

  private static func cancelRange(
    call: FlutterMethodCall,
    result: @escaping FlutterResult
  ) async {
    let args = call.arguments as? [String: Any]
    let fromId = intArg(args?["fromId"]) ?? 1
    let toId = intArg(args?["toId"]) ?? 40
    for slot in fromId...toId {
      await cancelSlot(slot)
    }
    result(nil)
  }

  private static func cancelSlot(_ slotId: Int) async {
    guard let uuidString = mapping()["\(slotId)"],
          let uuid = UUID(uuidString: uuidString)
    else {
      removeMapping(slotId: slotId)
      return
    }
    do {
      try AlarmManager.shared.cancel(id: uuid)
    } catch {
      // Already fired or missing — still drop the map entry.
    }
    removeMapping(slotId: slotId)
  }

  private static func mapping() -> [String: String] {
    (UserDefaults.standard.dictionary(forKey: mapKey) as? [String: String]) ?? [:]
  }

  private static func storeMapping(slotId: Int, uuid: String) {
    var map = mapping()
    map["\(slotId)"] = uuid
    UserDefaults.standard.set(map, forKey: mapKey)
  }

  private static func removeMapping(slotId: Int) {
    var map = mapping()
    map.removeValue(forKey: "\(slotId)")
    UserDefaults.standard.set(map, forKey: mapKey)
  }

  private static func intArg(_ raw: Any?) -> Int? {
    if let n = raw as? Int { return n }
    if let n = raw as? NSNumber { return n.intValue }
    return nil
  }

  private static func doubleArg(_ raw: Any?) -> Double? {
    if let n = raw as? Double { return n }
    if let n = raw as? Int { return Double(n) }
    if let n = raw as? NSNumber { return n.doubleValue }
    return nil
  }
}

@available(iOS 26.0, *)
private struct StopGudgideReminderAlarmIntent: LiveActivityIntent {
  static var title: LocalizedStringResource = "Stop"
  static var description = IntentDescription("Stop a gudgide reminder alarm")

  @Parameter(title: "alarmID")
  var alarmID: String

  init(alarmID: String) {
    self.alarmID = alarmID
  }

  init() {
    self.alarmID = ""
  }

  func perform() throws -> some IntentResult {
    guard let uuid = UUID(uuidString: alarmID) else {
      return .result()
    }
    try AlarmManager.shared.stop(id: uuid)
    return .result()
  }
}

@available(iOS 26.0, *)
private struct OpenGudgideReminderAlarmIntent: LiveActivityIntent {
  static var title: LocalizedStringResource = "Open"
  static var description = IntentDescription("Open gudgide for a reminder alarm")

  @Parameter(title: "alarmID")
  var alarmID: String
  @Parameter(title: "title")
  var title: String
  @Parameter(title: "body")
  var body: String
  @Parameter(title: "payload")
  var payload: String

  init(alarmID: String, title: String, body: String, payload: String) {
    self.alarmID = alarmID
    self.title = title
    self.body = body
    self.payload = payload
  }

  init() {
    self.alarmID = ""
    self.title = ""
    self.body = ""
    self.payload = ""
  }

  func perform() throws -> some IntentResult {
    ReminderAlarmKitChannel.stashPending(
      title: title,
      body: body,
      payload: payload
    )
    if let uuid = UUID(uuidString: alarmID) {
      try AlarmManager.shared.stop(id: uuid)
    }
    return .result()
  }
}

#endif
