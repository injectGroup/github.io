import Flutter
import UIKit

#if !targetEnvironment(macCatalyst)
import ActivityKit
import AlarmKit
import AppIntents
import AVFoundation
import SwiftUI
#endif

/// Why: iOS 26+ AlarmKit is the supported path for lock-screen full-screen
/// Workspace reminder alerts (Silent/Focus break-through). Alert-only — no
/// countdown Live Activity. Shares MethodChannel name with Android AlarmClock.
final class ReminderAlarmKitChannel {
  static let channelName = "gudgide/reminder_alarm"
  fileprivate static let mapKey = "gudgide_reminder_alarm_id_map"
  fileprivate static let pendingKey = "gudgide_pending_reminder_alarm"
  private static var sharedBind: ReminderAlarmKitChannel?

  private var channel: FlutterMethodChannel?

  /// Why: Open intent may stash after Flutter already handled resume — nudge
  /// Dart to drain takePending without waiting for the next lifecycle event.
  static func notifyFlutterOfPending() {
    DispatchQueue.main.async {
      sharedBind?.channel?.invokeMethod("pendingAlarm", arguments: nil)
    }
  }

  static func register(messenger: FlutterBinaryMessenger) {
    sharedBind?.detach()
    let instance = ReminderAlarmKitChannel()
    sharedBind = instance
    instance.bind(to: messenger)
#if !targetEnvironment(macCatalyst)
    if #available(iOS 26.0, *) {
      // Why: observe alerting as soon as the engine is up so Island can play
      // Beacon via AVAudio (Alert volume / unlocked path often stays silent).
      GudgideAlarmRinger.startObserving()
    }
#endif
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
    if let raw = UserDefaults.standard.dictionary(forKey: pendingKey) {
      UserDefaults.standard.removeObject(forKey: pendingKey)
      if let out = stringMap(from: raw), !out.isEmpty {
        return out
      }
    }
    // Why: tapping Island body (not Open) opens the app without running
    // secondaryIntent — recover the newest due slot so Flutter can still
    // present ReminderAlarmScreen instead of only Workspace calendar.
    return takeLatestSlotStash()
  }

  fileprivate static func stringMap(from raw: [String: Any]) -> [String: String]? {
    var out: [String: String] = [:]
    if let title = raw["title"] as? String, !title.isEmpty { out["title"] = title }
    if let body = raw["body"] as? String, !body.isEmpty { out["body"] = body }
    if let payload = raw["payload"] as? String, !payload.isEmpty {
      out["payload"] = payload
    }
    return out.isEmpty ? nil : out
  }

  private static func takeLatestSlotStash() -> [String: String]? {
    // Why: cold start / TestFlight upgrade must not invent full-screen opens
    // from orphan `_slot_` UserDefaults (hash-invented Journey dues). Only
    // recover when AlarmKit is actually alerting (Island body tap).
    guard hasAlertingAlarmKit() else { return nil }

    let defaults = UserDefaults.standard
    let prefix = "\(pendingKey)_slot_"
    let fireAtMap =
      (defaults.dictionary(forKey: "gudgide.alarmkit.slotFireAt") as? [String: Double])
      ?? [:]
    let keys = defaults.dictionaryRepresentation().keys
      .filter { $0.hasPrefix(prefix) }
    // Why: alphabetical `_slot_1`/`_slot_10` order is wrong — pick the most
    // recently due (or soonest) slot by fireAt, then fall back to any stash.
    let now = Date().timeIntervalSince1970
    let ranked = keys.compactMap { key -> (key: String, score: Double)? in
      let slot = String(key.dropFirst(prefix.count))
      let fireAt = fireAtMap[slot] ?? 0
      // Prefer due/alerting slots (fireAt <= now+2), then newest fireAt.
      let dueBoost = fireAt <= now + 2 ? 1_000_000_000.0 : 0
      return (key, dueBoost + fireAt)
    }
    .sorted { $0.score > $1.score }
    guard let best = ranked.first,
          let raw = defaults.dictionary(forKey: best.key)
    else { return nil }
    defaults.removeObject(forKey: best.key)
    return stringMap(from: raw)
  }

  /// True when at least one AlarmKit alarm is currently ringing on Island/lock.
  private static func hasAlertingAlarmKit() -> Bool {
    #if !targetEnvironment(macCatalyst)
    if #available(iOS 26.0, *) {
      do {
        for alarm in try AlarmManager.shared.alarms {
          if alarm.state == .alerting { return true }
        }
      } catch {
        return false
      }
    }
    #endif
    return false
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
  private static let fireAtMapKey = "gudgide.alarmkit.slotFireAt"

  static func handle(
    _ call: FlutterMethodCall,
    result: @escaping FlutterResult
  ) async {
    switch call.method {
    case "isSupported":
      result(true)
    case "authorizationState":
      result(authStateString())
    case "requestAuthorization":
      await requestAuthorization(result: result)
    case "schedule":
      await schedule(call: call, result: result)
    case "cancelRange":
      await cancelRange(call: call, result: result)
    case "stopActive":
      await stopActive(result: result)
    case "takePending":
      // Why: read stash only here. Do NOT stop/cancel AlarmKit yet — early
      // cancel killed Island sound and wiped slot recovery so Open became
      // calendar-only. Flutter stopActive runs once ReminderAlarmScreen shows.
      result(ReminderAlarmKitChannel.takePendingStash())
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Stops alerting AlarmKit alarms so Dynamic Island chrome dismisses when
  /// the in-app full-screen ReminderAlarmScreen takes over.
  private static func stopActive(result: @escaping FlutterResult) async {
    await stopActiveAlarms(cancelDueMapped: true)
    result(true)
  }

  private static func stopActiveAlarms(cancelDueMapped: Bool) async {
    var dismissedUUIDs = Set<String>()
    do {
      for alarm in try AlarmManager.shared.alarms {
        // Why: dismiss Island/lock chrome that is already ringing only.
        guard alarm.state == .alerting else { continue }
        do {
          try AlarmManager.shared.stop(id: alarm.id)
        } catch {
          // May already have been stopped by Open intent.
        }
        dismissedUUIDs.insert(alarm.id.uuidString)
      }
    } catch {
      NSLog("gudgide AlarmKit stopActive list failed: \(error.localizedDescription)")
    }
    // Why: only when Flutter owns ReminderAlarmScreen — cancel due one-shots
    // so Island cannot re-alert. Never wipe slot stashes before takePending.
    if cancelDueMapped {
      cancelDueMappedSlots(into: &dismissedUUIDs)
    }
    removeMappings(uuids: dismissedUUIDs)
    // Why: Flutter ReminderAlarmController already owns the tone by the time
    // stopActive runs — drop the native Island loop to avoid double audio.
    GudgideAlarmRinger.stop()
  }

  private static func cancelDueMappedSlots(into dismissed: inout Set<String>) {
    let now = Date().timeIntervalSince1970
    let map = mapping()
    let atMap = fireAtMapping()
    for (slotKey, uuidString) in map {
      guard let fireAt = atMap[slotKey],
            fireAt <= now + 2,
            let uuid = UUID(uuidString: uuidString),
            !dismissed.contains(uuidString)
      else { continue }
      do {
        try AlarmManager.shared.stop(id: uuid)
      } catch {
        // Not alerting yet.
      }
      do {
        try AlarmManager.shared.cancel(id: uuid)
      } catch {
        // Already gone.
      }
      dismissed.insert(uuidString)
      // Keep `_slot_` recovery payloads until takePending consumes them —
      // only clear UUID maps here.
    }
  }

  private static func removeMappings(uuids: Set<String>) {
    guard !uuids.isEmpty else { return }
    var map = mapping()
    var atMap = fireAtMapping()
    let keys = map.filter { uuids.contains($0.value) }.map(\.key)
    for key in keys {
      map.removeValue(forKey: key)
      atMap.removeValue(forKey: key)
    }
    if map.isEmpty {
      UserDefaults.standard.removeObject(forKey: mapKey)
      UserDefaults.standard.removeObject(forKey: fireAtMapKey)
    } else {
      UserDefaults.standard.set(map, forKey: mapKey)
      UserDefaults.standard.set(atMap, forKey: fireAtMapKey)
    }
  }

  private static func authStateString() -> String {
    switch AlarmManager.shared.authorizationState {
    case .authorized: return "authorized"
    case .denied: return "denied"
    case .notDetermined: return "notDetermined"
    @unknown default: return "unknown"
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
        NSLog("gudgide AlarmKit auth error: \(error.localizedDescription)")
        result(false)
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
        NSLog("gudgide AlarmKit auth error: \(error.localizedDescription)")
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
    // Why: do NOT skip AlarmKit on the simulator — that falls back to the old
    // local banner and loses the Dynamic Island shaking-clock chrome. If
    // ToneLibrary misbehaves, prefer default system sound on sim only.
    guard await ensureAuthorized() else {
      NSLog("gudgide AlarmKit schedule skipped: not authorized")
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
    let title = (args["title"] as? String)?
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let body = (args["body"] as? String)?
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let payload = (args["payload"] as? String) ?? ""
    let label = (title?.isEmpty == false ? title! : (body ?? "gudgide reminder"))
    let date = Date(timeIntervalSince1970: triggerMs / 1000.0)
    if date.timeIntervalSinceNow < 1 {
      result(false)
      return
    }

    await cancelSlot(slotId)

    let id = UUID()
    // Why: GudGideColors.goldBright (#B48307) — same accent as ReminderAlarmScreen.
    // Tint only; do not restyle Island chrome / Open control layout here.
    let tint = Color(
      red: 180 / 255,
      green: 131 / 255,
      blue: 7 / 255
    )
    let stopButton = AlarmButton(
      text: "Stop",
      textColor: .white,
      systemImageName: "stop.circle.fill"
    )
    // Why: unlocked Dynamic Island → Open must stash payload so Flutter shows
    // ReminderAlarmScreen instead of dropping straight into Workspace calendar.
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

    let sound = resolveAlarmSound()
    // Why: use the `.alarm` factory (WWDC / docs) — traditional fixed alert,
    // not a countdown/timer configuration that expects Live Activity chrome.
    let configuration = AlarmManager.AlarmConfiguration.alarm(
      schedule: .fixed(date),
      attributes: attributes,
      stopIntent: stopIntent,
      secondaryIntent: openIntent,
      sound: sound
    )

    do {
      _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration)
      storeMapping(
        slotId: slotId,
        uuid: id.uuidString,
        fireAt: date.timeIntervalSince1970,
        payload: payload,
        title: label,
        body: body ?? ""
      )
      NSLog(
        "gudgide AlarmKit scheduled slot=\(slotId) uuid=\(id.uuidString) at=\(date)"
      )
      result(true)
    } catch {
      // Why: if App Intent + named sound fails, keep Open intent and retry
      // with system default so Island Open still works.
      NSLog(
        "gudgide AlarmKit schedule failed: \(error.localizedDescription); retrying Open + default sound"
      )
      let fallback = AlarmManager.AlarmConfiguration.alarm(
        schedule: .fixed(date),
        attributes: attributes,
        stopIntent: stopIntent,
        secondaryIntent: openIntent,
        sound: .default
      )
      do {
        _ = try await AlarmManager.shared.schedule(id: id, configuration: fallback)
        storeMapping(
          slotId: slotId,
          uuid: id.uuidString,
          fireAt: date.timeIntervalSince1970,
          payload: payload,
          title: label,
          body: body ?? ""
        )
        result(true)
      } catch {
        NSLog("gudgide AlarmKit schedule error: \(error.localizedDescription)")
        result(
          FlutterError(
            code: "SCHEDULE_ERROR",
            message: error.localizedDescription,
            details: nil
          )
        )
      }
    }
  }

  /// Why: AlarmKit `.named(...)` custom files often schedule "successfully"
  /// but play silent / error-beep on iOS 26.x. System `.default` is audible
  /// through Silent/Focus; ReminderAlarmScreen plays Beacon after Open.
  private static func resolveAlarmSound() -> AlertConfiguration.AlertSound {
    .default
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
    #if targetEnvironment(simulator)
    // Why: wipe any orphaned AlarmKit alarms left from earlier sim runs so
    // ToneLibrary cannot fire them and crash SpringBoard again.
    do {
      for alarm in try AlarmManager.shared.alarms {
        do {
          try AlarmManager.shared.cancel(id: alarm.id)
        } catch {
          // Already fired or missing.
        }
      }
    } catch {
      NSLog("gudgide AlarmKit: failed to list alarms — \(error.localizedDescription)")
    }
    #endif
    result(true)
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
      // Already fired or missing.
    }
    removeMapping(slotId: slotId)
  }

  private static func mapping() -> [String: String] {
    (UserDefaults.standard.dictionary(forKey: mapKey) as? [String: String]) ?? [:]
  }

  private static func fireAtMapping() -> [String: Double] {
    (UserDefaults.standard.dictionary(forKey: fireAtMapKey) as? [String: Double]) ?? [:]
  }

  private static func storeMapping(
    slotId: Int,
    uuid: String,
    fireAt: Double,
    payload: String,
    title: String,
    body: String
  ) {
    var map = mapping()
    map["\(slotId)"] = uuid
    UserDefaults.standard.set(map, forKey: mapKey)
    var atMap = fireAtMapping()
    atMap["\(slotId)"] = fireAt
    UserDefaults.standard.set(atMap, forKey: fireAtMapKey)
    // Why: when the alarm alerts and the member opens the app, catch-up can
    // reconstruct the Flutter ReminderAlarmLaunch payload.
    UserDefaults.standard.set(
      [
        "payload": payload,
        "title": title,
        "body": body,
        "uuid": uuid,
      ],
      forKey: "\(ReminderAlarmKitChannel.pendingKey)_slot_\(slotId)"
    )
  }

  private static func removeMapping(slotId: Int) {
    var map = mapping()
    map.removeValue(forKey: "\(slotId)")
    UserDefaults.standard.set(map, forKey: mapKey)
    var atMap = fireAtMapping()
    atMap.removeValue(forKey: "\(slotId)")
    UserDefaults.standard.set(atMap, forKey: fireAtMapKey)
    UserDefaults.standard.removeObject(
      forKey: "\(ReminderAlarmKitChannel.pendingKey)_slot_\(slotId)"
    )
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

/// Why: AlarmKit system `.default` uses the (often quiet) Ringtone & Alerts
/// volume and can stay silent on an unlocked Island. Loop Beacon with
/// `.playback` so fire / Open are audible; Flutter takes over on stopActive.
@available(iOS 26.0, *)
enum GudgideAlarmRinger {
  private static var player: AVAudioPlayer?
  private static var observeTask: Task<Void, Never>?
  private static var ringing = false

  static func startObserving() {
    guard observeTask == nil else { return }
    observeTask = Task {
      await syncFromCurrentAlarms()
      for await alarms in AlarmManager.shared.alarmUpdates {
        let alerting = alarms.contains { $0.state == .alerting }
        if alerting {
          start()
        } else {
          // Why: Open leaves AlarmKit alerting — we only stop when nothing is
          // alerting anymore (Stop / Flutter stopActive), never on Open alone.
          stop()
        }
      }
    }
  }

  private static func syncFromCurrentAlarms() async {
    do {
      if try AlarmManager.shared.alarms.contains(where: { $0.state == .alerting }) {
        start()
      }
    } catch {
      NSLog(
        "gudgide AlarmKit ringer seed failed: \(error.localizedDescription)"
      )
    }
  }

  static func start() {
    let work = {
      guard !ringing else { return }
      guard let url = Bundle.main.url(
        forResource: "gg_beacon",
        withExtension: "wav"
      ) else {
        NSLog("gudgide AlarmKit ringer: gg_beacon.wav missing from bundle")
        return
      }
      do {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(
          .playback,
          mode: .default,
          options: [.duckOthers]
        )
        try session.setActive(true)
        let audio = try AVAudioPlayer(contentsOf: url)
        audio.numberOfLoops = -1
        audio.volume = 1
        guard audio.play() else {
          NSLog("gudgide AlarmKit ringer: AVAudioPlayer.play() returned false")
          return
        }
        player = audio
        ringing = true
        NSLog("gudgide AlarmKit ringer: Beacon loop started")
      } catch {
        NSLog(
          "gudgide AlarmKit ringer start failed: \(error.localizedDescription)"
        )
      }
    }
    if Thread.isMainThread {
      work()
    } else {
      DispatchQueue.main.async(execute: work)
    }
  }

  static func stop() {
    let work = {
      guard ringing || player != nil else { return }
      player?.stop()
      player = nil
      ringing = false
      do {
        try AVAudioSession.sharedInstance().setActive(
          false,
          options: .notifyOthersOnDeactivation
        )
      } catch {
        // Other audio may still hold the session.
      }
      NSLog("gudgide AlarmKit ringer: stopped")
    }
    if Thread.isMainThread {
      work()
    } else {
      DispatchQueue.main.async(execute: work)
    }
  }
}

/// Why: must be public + LiveActivityIntent so AlarmKit can discover the
/// secondary Open control (private intents never run from Dynamic Island).
@available(iOS 26.0, *)
struct StopGudgideReminderAlarmIntent: LiveActivityIntent {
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
    // Why: system may already have stopped; never throw from Stop intent.
    do {
      try AlarmManager.shared.stop(id: uuid)
    } catch {
      NSLog(
        "gudgide AlarmKit Stop intent failed: \(error.localizedDescription)"
      )
    }
    return .result()
  }
}

/// Why: stash-only Open — never stop AlarmKit here (that silences before
/// handoff and previously opened calendar / nothing). AudioPlaybackIntent lets
/// us start the Beacon loop while foregrounding ReminderAlarmScreen.
@available(iOS 26.0, *)
struct OpenGudgideReminderAlarmIntent: LiveActivityIntent, AudioPlaybackIntent {
  static var title: LocalizedStringResource = "Open"
  static var description = IntentDescription("Open gudgide full-screen reminder alarm")
  static var openAppWhenRun: Bool { true }
  static var supportedModes: IntentModes {
    [.foreground(.immediate)]
  }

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

  func perform() async throws -> some IntentResult {
    let safeTitle = title.isEmpty ? "gudgide reminder" : title
    // Why: empty App Intent parameters still need a calendar alarm payload so
    // Flutter routes ReminderAlarmLaunch instead of a soft open.
    let safePayload = payload.isEmpty
      ? #"{"d":"workspace.calendar","a":"1"}"#
      : payload
    ReminderAlarmKitChannel.stashPending(
      title: safeTitle,
      body: body,
      payload: safePayload
    )
    // Why: start / keep Beacon before Flutter mounts — do NOT AlarmManager.stop.
    GudgideAlarmRinger.start()
    ReminderAlarmKitChannel.notifyFlutterOfPending()
    NSLog(
      "gudgide AlarmKit Open intent stashed alarmID=\(alarmID) (Beacon continues)"
    )
    return .result()
  }
}

#endif
