import Flutter
import UIKit

/// Forwards touches only to the tab bar — everything else reaches Flutter below.
private final class TabBarPassThroughView: UIView {
  weak var tabBar: UITabBar?

  override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
    guard let tabBar, !tabBar.isHidden, tabBar.alpha > 0.01 else { return false }
    let tabPoint = tabBar.convert(point, from: self)
    return tabBar.bounds.contains(tabPoint)
  }

  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    guard let tabBar, !tabBar.isHidden, tabBar.alpha > 0.01 else { return nil }
    let tabPoint = tabBar.convert(point, from: self)
    guard tabBar.bounds.contains(tabPoint) else { return nil }

    for subview in tabBar.subviews.reversed() {
      let subPoint = subview.convert(tabPoint, from: tabBar)
      if let hit = subview.hitTest(subPoint, with: event) {
        return hit
      }
    }
    return tabBar.hitTest(tabPoint, with: event)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    if let top = subviews.last {
      bringSubviewToFront(top)
    }
  }
}

/// Transparent placeholder — tab content lives in the shared Flutter layer.
private final class FlutterTabPlaceholderViewController: UIViewController {
  override func loadView() {
    let view = UIView()
    view.backgroundColor = .clear
    view.isUserInteractionEnabled = false
    self.view = view
  }
}

/// Owns the system tab bar UI. Never added directly as a child of
/// `FlutterViewController` — always hosted by `TabBarOverlayHostViewController`.
@available(iOS 26.0, *)
final class NativeTabShellViewController: UITabBarController, UITabBarControllerDelegate {
  struct TabSpec {
    let title: String
    let systemImage: String?
    let selectedSystemImage: String?
    let iconPng: FlutterStandardTypedData?
    let selectedIconPng: FlutterStandardTypedData?
    let badge: String?
  }

  private var isProgrammaticSelection = false
  private(set) var isTabBarVisible = true
  private var keepsTabSelectionHighlighted = true
  private var configuredTabIcons: [(normal: UIImage?, selected: UIImage?)] = []
  private var tabSpecs: [TabSpec] = []
  var onSelectTab: ((Int) -> Void)?

  // Theme values — overridden by the Dart-side theme payload.
  private var activeTabColor = UIColor.systemBlue
  private var inactiveTabColor = UIColor.systemGray
  private var labelFontSize: CGFloat = 10
  private var activeFontWeight: Int = 600
  private var inactiveFontWeight: Int = 500
  private var fontFamily: String?
  private var glassFillOpacity: CGFloat = 0.20
  private var barCornerRadius: CGFloat = 32
  private var barContentHeight: CGFloat = 90
  private var barOuterPaddingTop: CGFloat = 8
  private var barOuterPaddingBottom: CGFloat = 0
  private var barHorizontalMargin: CGFloat = 16
  private var hostSafeAreaBottom: CGFloat = 0

  func setHostSafeAreaBottom(_ inset: CGFloat) {
    hostSafeAreaBottom = inset
    layoutTabBarFrame()
  }

  private func colorFromArgb(_ argb: Int) -> UIColor {
    let value = UInt32(bitPattern: Int32(truncatingIfNeeded: argb))
    let a = CGFloat((value >> 24) & 0xFF) / 255.0
    let r = CGFloat((value >> 16) & 0xFF) / 255.0
    let g = CGFloat((value >> 8) & 0xFF) / 255.0
    let b = CGFloat(value & 0xFF) / 255.0
    return UIColor(red: r, green: g, blue: b, alpha: a)
  }

  private func intFromTheme(_ value: Any?) -> Int? {
    if let int = value as? Int { return int }
    if let number = value as? NSNumber { return number.intValue }
    return nil
  }

  private func tabLabelFont(weightValue: Int) -> UIFont {
    // Flutter FontWeight.w500 = 500, w600 = 600.
    if let family = fontFamily {
      let suffix = weightValue >= 600 ? "SemiBold" : "Medium"
      if let font = UIFont(name: "\(family)-\(suffix)", size: labelFontSize) {
        return font
      }
      if let font = UIFont(name: family, size: labelFontSize) {
        return font
      }
    }
    let weight: UIFont.Weight = weightValue >= 600 ? .semibold : .medium
    return .systemFont(ofSize: labelFontSize, weight: weight)
  }

  private func applyTheme(_ theme: [String: Any]) {
    if let active = intFromTheme(theme["activeColor"]) {
      activeTabColor = colorFromArgb(active)
    }
    if let inactive = intFromTheme(theme["inactiveColor"]) {
      inactiveTabColor = colorFromArgb(inactive)
    }
    if let size = theme["labelFontSize"] as? Double {
      labelFontSize = CGFloat(size)
    }
    if let activeWeight = intFromTheme(theme["activeFontWeight"]) {
      activeFontWeight = activeWeight
    }
    if let inactiveWeight = intFromTheme(theme["inactiveFontWeight"]) {
      inactiveFontWeight = inactiveWeight
    }
    if let family = theme["fontFamily"] as? String, !family.isEmpty {
      fontFamily = family
    }
    if let opacity = theme["glassFillOpacity"] as? Double {
      glassFillOpacity = CGFloat(opacity)
    }
    if let radius = theme["barCornerRadius"] as? Double {
      barCornerRadius = CGFloat(radius)
    }
    if let height = theme["barContentHeight"] as? Double {
      barContentHeight = CGFloat(height)
    }
    if let top = theme["barOuterPaddingTop"] as? Double {
      barOuterPaddingTop = CGFloat(top)
    }
    if let bottom = theme["barOuterPaddingBottom"] as? Double {
      barOuterPaddingBottom = CGFloat(bottom)
    }
    if let margin = theme["barHorizontalMargin"] as? Double {
      barHorizontalMargin = CGFloat(margin)
    }
    switch theme["interfaceStyle"] as? String {
    case "light": overrideUserInterfaceStyle = .light
    case "dark": overrideUserInterfaceStyle = .dark
    default: break
    }
  }

  func updateTabBarLayout() {
    layoutTabBarFrame()
    if !keepsTabSelectionHighlighted {
      removeTabSelectionPlatter()
    }
  }

  private func layoutTabBarFrame() {
    guard tabBar.superview != nil, view.bounds.width > 0 else { return }

    let width = view.bounds.width - barHorizontalMargin * 2
    let y = view.bounds.height - barOuterPaddingBottom - barContentHeight

    tabBar.frame = CGRect(
      x: barHorizontalMargin,
      y: y,
      width: max(width, 0),
      height: barContentHeight
    ).integral
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    layoutTabBarFrame()
  }

  private func tabBarImage(from value: Any?) -> UIImage? {
    guard let typed = value as? FlutterStandardTypedData else { return nil }
    return UIImage(data: typed.data, scale: UIScreen.main.scale)?
      .withRenderingMode(.alwaysOriginal)
  }

  private func icons(for spec: TabSpec) -> (normal: UIImage?, selected: UIImage?) {
    if let png = spec.iconPng {
      let normal = UIImage(data: png.data, scale: UIScreen.main.scale)?
        .withRenderingMode(.alwaysOriginal)
      let selected = spec.selectedIconPng.flatMap {
        UIImage(data: $0.data, scale: UIScreen.main.scale)?
          .withRenderingMode(.alwaysOriginal)
      }
      return (normal: normal, selected: selected ?? normal)
    }
    let normal = spec.systemImage.flatMap { UIImage(systemName: $0) }
    let selected = spec.selectedSystemImage.flatMap { UIImage(systemName: $0) }
    return (normal: normal, selected: selected ?? normal)
  }

  private func applyTabBarColors(highlightSelection: Bool = true) {
    let selectedColor = highlightSelection ? activeTabColor : inactiveTabColor
    let selectedWeight = highlightSelection ? activeFontWeight : inactiveFontWeight
    tabBar.tintColor = selectedColor
    tabBar.unselectedItemTintColor = inactiveTabColor
    tabBar.selectionIndicatorImage = highlightSelection ? nil : UIImage()

    let itemAppearance = UITabBarItemAppearance()
    itemAppearance.normal.iconColor = inactiveTabColor
    itemAppearance.normal.titleTextAttributes = [
      .foregroundColor: inactiveTabColor,
      .font: tabLabelFont(weightValue: inactiveFontWeight),
    ]
    itemAppearance.selected.iconColor = selectedColor
    itemAppearance.selected.titleTextAttributes = [
      .foregroundColor: selectedColor,
      .font: tabLabelFont(weightValue: selectedWeight),
    ]

    let appearance = UITabBarAppearance()
    appearance.configureWithTransparentBackground()
    appearance.backgroundEffect = nil
    appearance.backgroundColor = .clear
    appearance.shadowColor = .clear
    if !highlightSelection {
      appearance.selectionIndicatorTintColor = UIColor.clear
    }
    appearance.stackedLayoutAppearance = itemAppearance
    appearance.inlineLayoutAppearance = itemAppearance
    appearance.compactInlineLayoutAppearance = itemAppearance
    tabBar.standardAppearance = appearance
    tabBar.scrollEdgeAppearance = appearance
    tabBar.isTranslucent = true
    tabBar.layer.cornerRadius = barCornerRadius
    tabBar.layer.cornerCurve = .continuous
    tabBar.layer.masksToBounds = true
    tabBar.clipsToBounds = true
    applyItemTitleAttributes(highlightSelection: highlightSelection)
  }

  private func applyItemTitleAttributes(highlightSelection: Bool = true) {
    let selectedColor = highlightSelection ? activeTabColor : inactiveTabColor
    let selectedWeight = highlightSelection ? activeFontWeight : inactiveFontWeight
    viewControllers?.forEach { viewController in
      guard let item = viewController.tabBarItem else { return }
      item.setTitleTextAttributes(
        [
          .foregroundColor: inactiveTabColor,
          .font: tabLabelFont(weightValue: inactiveFontWeight),
        ],
        for: .normal
      )
      item.setTitleTextAttributes(
        [
          .foregroundColor: selectedColor,
          .font: tabLabelFont(weightValue: selectedWeight),
        ],
        for: .selected
      )
    }
  }

  /// Hides the system selection platter so no tab looks active.
  private func removeTabSelectionPlatter() {
    tabBar.subviews.forEach { subview in
      let className = NSStringFromClass(type(of: subview))
      guard className.contains("UITabBarButton") else { return }

      subview.subviews.forEach { child in
        let childName = NSStringFromClass(type(of: child))
        if childName.contains("Background")
          || childName.contains("Platter")
          || childName.contains("Selection")
          || child is UIVisualEffectView {
          child.isHidden = true
          child.alpha = 0
        }
      }

      if let control = subview as? UIControl {
        control.isSelected = false
      }
    }
  }

  func configurePlaceholderTabs(_ specs: [TabSpec]) {
    tabSpecs = specs
    delegate = self
    configuredTabIcons = specs.map { icons(for: $0) }
    viewControllers = specs.enumerated().map { index, spec in
      let placeholder = FlutterTabPlaceholderViewController()
      let icons = configuredTabIcons[index]
      let item = UITabBarItem(
        title: spec.title,
        image: icons.normal,
        selectedImage: icons.selected
      )
      item.badgeValue = spec.badge
      placeholder.tabBarItem = item
      return placeholder
    }
    tabBar.isTranslucent = true
    applyTabBarColors()
    selectedIndex = 0
  }

  func revealTabBar() {
    guard isTabBarVisible else { return }
    view.backgroundColor = .clear
    tabBar.isHidden = false
    tabBar.alpha = 1
    layoutTabBarFrame()
    syncSelectionAppearance()

    for subview in view.subviews {
      if containsTabBar(subview) {
        showTabBarBranch(subview)
      } else {
        subview.isHidden = true
        subview.isUserInteractionEnabled = false
      }
    }
  }

  private func applyDeselectedTabItemAppearance() {
    viewControllers?.enumerated().forEach { index, viewController in
      guard let item = viewController.tabBarItem else { return }
      let icons = index < configuredTabIcons.count
        ? configuredTabIcons[index]
        : (normal: item.image, selected: item.selectedImage)
      item.selectedImage = icons.normal ?? icons.selected ?? item.image
    }
  }

  private func applySelectedTabItemAppearance() {
    viewControllers?.enumerated().forEach { index, viewController in
      guard let item = viewController.tabBarItem else { return }
      let icons = index < configuredTabIcons.count
        ? configuredTabIcons[index]
        : (normal: item.image, selected: item.selectedImage)
      item.selectedImage = icons.selected ?? icons.normal ?? item.image
    }
  }

  func syncSelectionAppearance() {
    applyTabBarColors(highlightSelection: keepsTabSelectionHighlighted)
    if keepsTabSelectionHighlighted {
      applySelectedTabItemAppearance()
    } else {
      applyDeselectedTabItemAppearance()
      removeTabSelectionPlatter()
      DispatchQueue.main.async { [weak self] in
        guard let self, !self.keepsTabSelectionHighlighted else { return }
        self.removeTabSelectionPlatter()
      }
    }
  }

  private func containsTabBar(_ candidate: UIView) -> Bool {
    if candidate === tabBar { return true }
    return candidate.subviews.contains { containsTabBar($0) }
  }

  private func showTabBarBranch(_ branch: UIView) {
    branch.isHidden = false
    branch.alpha = 1
    branch.isUserInteractionEnabled = true
    for child in branch.subviews where containsTabBar(child) {
      showTabBarBranch(child)
    }
  }

  func setTabBarVisible(_ visible: Bool) {
    isTabBarVisible = visible
    view.isHidden = !visible
    tabBar.isHidden = !visible
    if visible { revealTabBar() }
  }

  private func emitTabSelection(_ index: Int) {
    guard index >= 0, index < (viewControllers?.count ?? 0) else { return }
    onSelectTab?(index)
  }

  func setSelectedIndex(_ index: Int) {
    guard index >= 0, index < (viewControllers?.count ?? 0) else { return }
    keepsTabSelectionHighlighted = true
    tabBar.selectionIndicatorImage = nil

    if index != selectedIndex {
      isProgrammaticSelection = true
      selectedIndex = index
      DispatchQueue.main.async { [weak self] in
        self?.isProgrammaticSelection = false
      }
    }

    syncSelectionAppearance()
  }

  func clearSelectedIndex() {
    keepsTabSelectionHighlighted = false
    syncSelectionAppearance()
  }

  func configureTabs(_ payload: [String: Any]) {
    if let theme = payload["theme"] as? [String: Any] {
      applyTheme(theme)
    }

    // Replacing tabBarItems can disturb UIKit's selection state — restore it.
    let preservedIndex = selectedIndex

    if let tabs = payload["tabs"] as? [[String: Any]],
       tabs.count == (viewControllers?.count ?? 0) {
      configuredTabIcons = []
      for (index, tab) in tabs.enumerated() {
        let title = tab["title"] as? String ?? tabSpecs[index].title
        let icon = tabBarImage(from: tab["icon"])
          ?? (tab["systemImage"] as? String).flatMap { UIImage(systemName: $0) }
        let selectedIcon = tabBarImage(from: tab["selectedIcon"])
          ?? (tab["selectedSystemImage"] as? String).flatMap { UIImage(systemName: $0) }
          ?? icon
        configuredTabIcons.append((normal: icon, selected: selectedIcon))

        let item = UITabBarItem(
          title: title,
          image: icon,
          selectedImage: selectedIcon
        )
        item.badgeValue = tab["badge"] as? String
        viewControllers?[index].tabBarItem = item
      }
    }

    if preservedIndex != selectedIndex,
       preservedIndex < (viewControllers?.count ?? 0) {
      isProgrammaticSelection = true
      selectedIndex = preservedIndex
      DispatchQueue.main.async { [weak self] in
        self?.isProgrammaticSelection = false
      }
    }

    applyTabBarColors()
    layoutTabBarFrame()
    delegate = self
    syncSelectionAppearance()
  }

  func tabBarController(
    _ tabBarController: UITabBarController,
    shouldSelect viewController: UIViewController
  ) -> Bool {
    if !isProgrammaticSelection,
       let index = viewControllers?.firstIndex(of: viewController) {
      let wasVisuallyDeselected = !keepsTabSelectionHighlighted
      keepsTabSelectionHighlighted = true
      tabBar.selectionIndicatorImage = nil
      if index != selectedIndex || wasVisuallyDeselected {
        emitTabSelection(index)
      }
    }
    return true
  }

  func tabBarController(
    _ tabBarController: UITabBarController,
    didSelect viewController: UIViewController
  ) {
    keepsTabSelectionHighlighted = true
    syncSelectionAppearance()
    if isProgrammaticSelection {
      isProgrammaticSelection = false
    }
  }
}

/// Full-screen pass-through host added as a *proper* child of `FlutterViewController`.
///
/// Keeps the entire UIKit hierarchy under `host.view` — attaching tab-bar views
/// directly to `UIWindow` breaks containment and crashes during layout/resume.
@available(iOS 26.0, *)
final class TabBarOverlayHostViewController: UIViewController {
  private let tabShell = NativeTabShellViewController()
  private let passThroughView = TabBarPassThroughView()
  private weak var flutterHost: FlutterViewController?

  func install(on host: FlutterViewController, tabs: [NativeTabShellViewController.TabSpec]) {
    guard flutterHost == nil else { return }
    flutterHost = host

    passThroughView.backgroundColor = .clear
    passThroughView.isUserInteractionEnabled = true
    view = passThroughView

    tabShell.configurePlaceholderTabs(tabs)
    tabShell.onSelectTab = { index in
      NativeTabShellBridge.shared.notifyTabSelected(index)
    }

    addChild(tabShell)
    passThroughView.addSubview(tabShell.view)
    tabShell.view.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      tabShell.view.leadingAnchor.constraint(equalTo: passThroughView.leadingAnchor),
      tabShell.view.trailingAnchor.constraint(equalTo: passThroughView.trailingAnchor),
      tabShell.view.topAnchor.constraint(equalTo: passThroughView.topAnchor),
      tabShell.view.bottomAnchor.constraint(equalTo: passThroughView.bottomAnchor),
    ])
    tabShell.didMove(toParent: self)
    tabShell.view.isUserInteractionEnabled = true
    passThroughView.tabBar = tabShell.tabBar

    host.addChild(self)
    host.view.addSubview(view)
    view.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      view.leadingAnchor.constraint(equalTo: host.view.leadingAnchor),
      view.trailingAnchor.constraint(equalTo: host.view.trailingAnchor),
      view.topAnchor.constraint(equalTo: host.view.topAnchor),
      view.bottomAnchor.constraint(equalTo: host.view.bottomAnchor),
    ])
    didMove(toParent: host)

    tabShell.view.layoutIfNeeded()
    // Layout the bar but keep it hidden until Dart `syncVisibility` /
    // `setTabBarVisible(true)`. Avoids a race where async install reveals
    // the bar after Dart already decided it should stay hidden (PIN, etc.).
    tabShell.revealTabBar()
    tabShell.setTabBarVisible(false)
    host.view.bringSubviewToFront(view)
  }

  func uninstall() {
    tabShell.willMove(toParent: nil)
    tabShell.view.removeFromSuperview()
    tabShell.removeFromParent()

    willMove(toParent: nil)
    view.removeFromSuperview()
    removeFromParent()

    flutterHost = nil
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    if let host = flutterHost {
      tabShell.setHostSafeAreaBottom(host.view.safeAreaInsets.bottom)
    }
    tabShell.updateTabBarLayout()
    flutterHost?.view.bringSubviewToFront(view)
  }

  override func viewSafeAreaInsetsDidChange() {
    super.viewSafeAreaInsetsDidChange()
    tabShell.view.setNeedsLayout()
    tabShell.view.layoutIfNeeded()
  }

  var tabShellController: NativeTabShellViewController { tabShell }
}

/// Bridges the iOS 26+ native `UITabBarController` tab bar to Dart.
///
/// Registered from `IosLiquidGlassPlugin.register(with:)` — this plugin
/// has no direct access to the host app's `UIWindow`, so the root
/// `FlutterViewController` is resolved lazily (via the active
/// `UIWindowScene`) when Dart actually requests `installShell`, which is
/// always well after app launch / scene connection.
@available(iOS 26.0, *)
final class NativeTabShellBridge {
  static let shared = NativeTabShellBridge()

  private var channel: FlutterMethodChannel?
  private var overlayHost: TabBarOverlayHostViewController?

  private init() {}

  func attach(messenger: FlutterBinaryMessenger) {
    // Drop any prior handler so a recycled engine cannot leave two sinks.
    channel?.setMethodCallHandler(nil)
    let channel = FlutterMethodChannel(
      name: "ios_liquid_glass/native_tab_shell",
      binaryMessenger: messenger
    )
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  /// Tears down any overlay immediately (main-thread). Used from plugin
  /// `detachFromEngine` on hot restart and from `dartReady` / `uninstallShell`.
  func uninstallShellNow() {
    if Thread.isMainThread {
      overlayHost?.uninstall()
      overlayHost = nil
    } else {
      DispatchQueue.main.sync {
        overlayHost?.uninstall()
        overlayHost = nil
      }
    }
  }

  /// Why: clear the singleton channel when the engine dies so UIKit callbacks
  /// cannot invokeMethod on a BinaryMessengerRelay whose parent is nil.
  func detachMessenger() {
    uninstallShellNow()
    channel?.setMethodCallHandler(nil)
    channel = nil
  }

  func notifyTabSelected(_ index: Int) {
    DispatchQueue.main.async { [weak self] in
      guard let channel = self?.channel else { return }
      channel.invokeMethod("selectTab", arguments: index)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let finishOnMain: (@escaping () -> Void) -> Void = { work in
      if Thread.isMainThread {
        work()
      } else {
        DispatchQueue.main.async(execute: work)
      }
    }

    switch call.method {
    case "dartReady":
      // Hot restart / isolate reset: drop any leftover UIKit overlay before
      // Dart remounts the tab host (or lands on PIN without remounting it).
      finishOnMain {
        self.uninstallShellNow()
        result(nil)
      }
    case "installShell":
      guard let tabs = Self.parseTabs(call.arguments), tabs.count >= 2 else {
        result(FlutterError(code: "bad_args", message: "installShell requires >= 2 tabs", details: nil))
        return
      }
      finishOnMain {
        self.installShellNow(tabs: tabs)
        result(nil)
      }
    case "uninstallShell":
      finishOnMain {
        self.uninstallShellNow()
        result(nil)
      }
    case "setTabBarVisible":
      guard let visible = call.arguments as? Bool else {
        result(FlutterError(code: "bad_args", message: nil, details: nil))
        return
      }
      finishOnMain {
        self.overlayHost?.tabShellController.setTabBarVisible(visible)
        result(nil)
      }
    case "setSelectedIndex":
      guard let index = call.arguments as? Int else {
        result(FlutterError(code: "bad_args", message: nil, details: nil))
        return
      }
      finishOnMain {
        self.overlayHost?.tabShellController.setSelectedIndex(index)
        result(nil)
      }
    case "clearSelectedIndex":
      finishOnMain {
        self.overlayHost?.tabShellController.clearSelectedIndex()
        result(nil)
      }
    case "configureTabs":
      guard let payload = call.arguments as? [String: Any] else {
        result(FlutterError(code: "bad_args", message: nil, details: nil))
        return
      }
      finishOnMain {
        self.overlayHost?.tabShellController.configureTabs(payload)
        result(nil)
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func parseTabs(_ arguments: Any?) -> [NativeTabShellViewController.TabSpec]? {
    guard let raw = arguments as? [[String: Any]] else { return nil }
    return raw.map { dict in
      NativeTabShellViewController.TabSpec(
        title: dict["title"] as? String ?? "",
        systemImage: dict["systemImage"] as? String,
        selectedSystemImage: dict["selectedSystemImage"] as? String,
        iconPng: dict["icon"] as? FlutterStandardTypedData,
        selectedIconPng: dict["selectedIcon"] as? FlutterStandardTypedData,
        badge: dict["badge"] as? String
      )
    }
  }

  /// Finds the app's root `FlutterViewController` via the active window scene.
  /// Avoids depending on `AppDelegate.window`, which a plugin can't reach and
  /// which may be unset at registration time on the modern Scene lifecycle.
  private func resolveFlutterViewController() -> FlutterViewController? {
    let windows = UIApplication.shared.connectedScenes
      .compactMap { ($0 as? UIWindowScene)?.windows }
      .flatMap { $0 }
    let window = windows.first { $0.isKeyWindow } ?? windows.first
    return window?.rootViewController as? FlutterViewController
  }

  /// Must run on the main thread. Completes before the method-channel result
  /// so Dart `syncVisibility` cannot race ahead of `revealTabBar`.
  private func installShellNow(tabs: [NativeTabShellViewController.TabSpec]) {
    if overlayHost != nil { return }
    guard let host = resolveFlutterViewController() else { return }

    let hostVC = TabBarOverlayHostViewController()
    hostVC.install(on: host, tabs: tabs)
    overlayHost = hostVC
  }
}
