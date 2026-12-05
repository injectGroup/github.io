/// Gudgide dual-pack icon catalog.
///
/// UI icons are monochrome SVGs under `assets/icons/ui/{outline|filled}/`.
/// Brand icons are pre-colored PNGs under `assets/icons/brand/png/`.
/// Tintable [IconData] glyphs live in [GudgideIcons] (icon font).
library;

export 'gudgide_icon_data.dart';


/// Tintable UI chrome icons (outline + optional filled).
enum GudgideIcon {
  // Nav
  navChat,
  navDiscover,
  navJourney,
  navWorkspace,
  navProfile,
  navAdmin,
  // Universal
  home,
  search,
  menu,
  back,
  forward,
  close,
  expand,
  collapse,
  more,
  user,
  settings,
  notifications,
  lock,
  lockOpen,
  logout,
  add,
  edit,
  delete,
  check,
  checkCircle,
  copy,
  share,
  filter,
  sort,
  download,
  upload,
  uploadFile,
  folder,
  document,
  attachment,
  link,
  chat,
  email,
  mail,
  heart,
  /// Medical cross in circle — Discover Health (not favorites/likes).
  health,
  star,
  send,
  info,
  help,
  warning,
  error,
  refresh,
  camera,
  image,
  mic,
  play,
  pause,
  location,
  place,
  // App extras
  feedback,
  supportAgent,
  verified,
  verifiedUser,
  shield,
  premium,
  pin,
  calendarDay,
  calendarWeek,
  calendarMonth,
  note,
  schedule,
  visibilityOn,
  visibilityOff,
  themeLight,
  themeDark,
  themeAuto,
  openInNew,
  chevronRight,
  pending,
  radioOn,
  radioOff,
  aiSparkle,
  swap,
  alarm,
  layers,
  handshake,
  fire,
  badge,
  route,
  personAdd,
  thumbUp,
  phone,
  remove,
  save,
  paste,
  priority,
  cloud,
  description,
  event,
  editCalendar,
  volunteer,
  flag,
  forum,
  explore,
  // Material migration gaps (outline SVG + icon font)
  groups,
  insights,
  flightTakeoff,
  networkCheck,
  personOff,
  reply,
  tag,
  circle,
  // Places of worship (Discover Religious + future filters)
  church,
  temple,
  mosque,
}

extension GudgideIconAsset on GudgideIcon {
  String get _fileName => switch (this) {
        GudgideIcon.navChat => 'gg_nav_chat',
        GudgideIcon.navDiscover => 'gg_nav_discover',
        GudgideIcon.navJourney => 'gg_nav_journey',
        GudgideIcon.navWorkspace => 'gg_nav_workspace',
        GudgideIcon.navProfile => 'gg_nav_profile',
        GudgideIcon.navAdmin => 'gg_nav_admin',
        GudgideIcon.home => 'gg_home',
        GudgideIcon.search => 'gg_search',
        GudgideIcon.menu => 'gg_menu',
        GudgideIcon.back => 'gg_back',
        GudgideIcon.forward => 'gg_forward',
        GudgideIcon.close => 'gg_close',
        GudgideIcon.expand => 'gg_expand',
        GudgideIcon.collapse => 'gg_collapse',
        GudgideIcon.more => 'gg_more',
        GudgideIcon.user => 'gg_user',
        GudgideIcon.settings => 'gg_settings',
        GudgideIcon.notifications => 'gg_notifications',
        GudgideIcon.lock => 'gg_lock',
        GudgideIcon.lockOpen => 'gg_lock_open',
        GudgideIcon.logout => 'gg_logout',
        GudgideIcon.add => 'gg_add',
        GudgideIcon.edit => 'gg_edit',
        GudgideIcon.delete => 'gg_delete',
        GudgideIcon.check => 'gg_check',
        GudgideIcon.checkCircle => 'gg_check_circle',
        GudgideIcon.copy => 'gg_copy',
        GudgideIcon.share => 'gg_share',
        GudgideIcon.filter => 'gg_filter',
        GudgideIcon.sort => 'gg_sort',
        GudgideIcon.download => 'gg_download',
        GudgideIcon.upload => 'gg_upload',
        GudgideIcon.uploadFile => 'gg_upload_file',
        GudgideIcon.folder => 'gg_folder',
        GudgideIcon.document => 'gg_document',
        GudgideIcon.attachment => 'gg_attachment',
        GudgideIcon.link => 'gg_link',
        GudgideIcon.chat => 'gg_chat',
        GudgideIcon.email => 'gg_email',
        GudgideIcon.mail => 'gg_mail',
        GudgideIcon.heart => 'gg_heart',
        GudgideIcon.health => 'gg_health',
        GudgideIcon.star => 'gg_star',
        GudgideIcon.send => 'gg_send',
        GudgideIcon.info => 'gg_info',
        GudgideIcon.help => 'gg_help',
        GudgideIcon.warning => 'gg_warning',
        GudgideIcon.error => 'gg_error',
        GudgideIcon.refresh => 'gg_refresh',
        GudgideIcon.camera => 'gg_camera',
        GudgideIcon.image => 'gg_image',
        GudgideIcon.mic => 'gg_mic',
        GudgideIcon.play => 'gg_play',
        GudgideIcon.pause => 'gg_pause',
        GudgideIcon.location => 'gg_location',
        GudgideIcon.place => 'gg_place',
        GudgideIcon.feedback => 'gg_feedback',
        GudgideIcon.supportAgent => 'gg_support_agent',
        GudgideIcon.verified => 'gg_verified',
        GudgideIcon.verifiedUser => 'gg_verified_user',
        GudgideIcon.shield => 'gg_shield',
        GudgideIcon.premium => 'gg_premium',
        GudgideIcon.pin => 'gg_pin',
        GudgideIcon.calendarDay => 'gg_calendar_day',
        GudgideIcon.calendarWeek => 'gg_calendar_week',
        GudgideIcon.calendarMonth => 'gg_calendar_month',
        GudgideIcon.note => 'gg_note',
        GudgideIcon.schedule => 'gg_schedule',
        GudgideIcon.visibilityOn => 'gg_visibility_on',
        GudgideIcon.visibilityOff => 'gg_visibility_off',
        GudgideIcon.themeLight => 'gg_theme_light',
        GudgideIcon.themeDark => 'gg_theme_dark',
        GudgideIcon.themeAuto => 'gg_theme_auto',
        GudgideIcon.openInNew => 'gg_open_in_new',
        GudgideIcon.chevronRight => 'gg_chevron_right',
        GudgideIcon.pending => 'gg_pending',
        GudgideIcon.radioOn => 'gg_radio_on',
        GudgideIcon.radioOff => 'gg_radio_off',
        GudgideIcon.aiSparkle => 'gg_ai_sparkle',
        GudgideIcon.swap => 'gg_swap',
        GudgideIcon.alarm => 'gg_alarm',
        GudgideIcon.layers => 'gg_layers',
        GudgideIcon.handshake => 'gg_handshake',
        GudgideIcon.fire => 'gg_fire',
        GudgideIcon.badge => 'gg_badge',
        GudgideIcon.route => 'gg_route',
        GudgideIcon.personAdd => 'gg_person_add',
        GudgideIcon.thumbUp => 'gg_thumb_up',
        GudgideIcon.phone => 'gg_phone',
        GudgideIcon.remove => 'gg_remove',
        GudgideIcon.save => 'gg_save',
        GudgideIcon.paste => 'gg_paste',
        GudgideIcon.priority => 'gg_priority',
        GudgideIcon.cloud => 'gg_cloud',
        GudgideIcon.description => 'gg_description',
        GudgideIcon.event => 'gg_event',
        GudgideIcon.editCalendar => 'gg_edit_calendar',
        GudgideIcon.volunteer => 'gg_volunteer',
        GudgideIcon.flag => 'gg_flag',
        GudgideIcon.forum => 'gg_forum',
        GudgideIcon.explore => 'gg_explore',
        GudgideIcon.groups => 'gg_groups',
        GudgideIcon.insights => 'gg_insights',
        GudgideIcon.flightTakeoff => 'gg_flight_takeoff',
        GudgideIcon.networkCheck => 'gg_network_check',
        GudgideIcon.personOff => 'gg_person_off',
        GudgideIcon.reply => 'gg_reply',
        GudgideIcon.tag => 'gg_tag',
        GudgideIcon.circle => 'gg_circle',
        GudgideIcon.church => 'gg_church',
        GudgideIcon.temple => 'gg_temple',
        GudgideIcon.mosque => 'gg_mosque',
      };

  /// Whether a filled SVG exists for this glyph.
  bool get hasFilled => switch (this) {
        GudgideIcon.navChat ||
        GudgideIcon.navDiscover ||
        GudgideIcon.navJourney ||
        GudgideIcon.navWorkspace ||
        GudgideIcon.navProfile ||
        GudgideIcon.navAdmin ||
        GudgideIcon.home ||
        GudgideIcon.user ||
        GudgideIcon.settings ||
        GudgideIcon.notifications ||
        GudgideIcon.lock ||
        GudgideIcon.checkCircle ||
        GudgideIcon.folder ||
        GudgideIcon.chat ||
        GudgideIcon.heart ||
        GudgideIcon.star ||
        GudgideIcon.send ||
        GudgideIcon.warning ||
        GudgideIcon.error ||
        GudgideIcon.play ||
        GudgideIcon.pause ||
        GudgideIcon.location ||
        GudgideIcon.verified ||
        GudgideIcon.shield ||
        GudgideIcon.premium ||
        GudgideIcon.themeDark ||
        GudgideIcon.aiSparkle ||
        GudgideIcon.fire ||
        GudgideIcon.flag ||
        GudgideIcon.forum ||
        GudgideIcon.explore ||
        GudgideIcon.church ||
        GudgideIcon.temple ||
        GudgideIcon.mosque =>
          true,
        _ => false,
      };

  String assetPath({bool filled = false}) {
    final useFilled = filled && hasFilled;
    final folder = useFilled ? 'filled' : 'outline';
    return 'assets/icons/ui/$folder/$_fileName.svg';
  }
}

/// Pre-colored brand / feature icons (PNG).
enum GudgideBrandIcon {
  phasePrepare,
  phaseTravel,
  phaseSettle,
  phaseThrive,
  discoverStores,
  discoverFaith,
  discoverActivities,
  discoverServices,
  discoverSupport,
  discoverTravel,
  macroLaunchpad,
  macroArrival,
  macroWealth,
  aiSparkle,
  badgeMedal,
  streakFire,
  /// Shelf medal — Visa Veteran (passport book).
  badgePassport,
  /// Shelf medal — Stage 2 credentials (diploma scroll).
  badgeCertificate,
  /// Shelf medal — First 90 Days lifetime (calendar 90).
  badgeCalendar90,
  /// Shelf medal — Stage 6 family / cross-border.
  badgeFamily,
  /// Shelf medal — 1 Year on Journey (sapling).
  badgeSapling,
  /// Shelf medal — Stage 7 diaspora wealth (coin + plant).
  badgeWealthGrowth,
  /// Shelf medal — Housing Sage (key; distinct from Stage 4 house).
  badgeHousingKey,
  /// Shelf medal — NMC Exam Guide (exam booklet).
  badgeExam,
  church,
  temple,
  mosque,
}

extension GudgideBrandIconAsset on GudgideBrandIcon {
  String get _fileName => switch (this) {
        GudgideBrandIcon.phasePrepare => 'gg_phase_prepare',
        GudgideBrandIcon.phaseTravel => 'gg_phase_travel',
        GudgideBrandIcon.phaseSettle => 'gg_phase_settle',
        GudgideBrandIcon.phaseThrive => 'gg_phase_thrive',
        GudgideBrandIcon.discoverStores => 'gg_discover_stores',
        GudgideBrandIcon.discoverFaith => 'gg_discover_faith',
        GudgideBrandIcon.discoverActivities => 'gg_discover_activities',
        GudgideBrandIcon.discoverServices => 'gg_discover_services',
        GudgideBrandIcon.discoverSupport => 'gg_discover_support',
        GudgideBrandIcon.discoverTravel => 'gg_discover_travel',
        GudgideBrandIcon.macroLaunchpad => 'gg_macro_launchpad',
        GudgideBrandIcon.macroArrival => 'gg_macro_arrival',
        GudgideBrandIcon.macroWealth => 'gg_macro_wealth',
        GudgideBrandIcon.aiSparkle => 'gg_ai_sparkle',
        GudgideBrandIcon.badgeMedal => 'gg_badge_medal',
        GudgideBrandIcon.streakFire => 'gg_streak_fire',
        GudgideBrandIcon.badgePassport => 'gg_badge_passport',
        GudgideBrandIcon.badgeCertificate => 'gg_badge_certificate',
        GudgideBrandIcon.badgeCalendar90 => 'gg_badge_calendar_90',
        GudgideBrandIcon.badgeFamily => 'gg_badge_family',
        GudgideBrandIcon.badgeSapling => 'gg_badge_sapling',
        GudgideBrandIcon.badgeWealthGrowth => 'gg_badge_wealth_growth',
        GudgideBrandIcon.badgeHousingKey => 'gg_badge_housing_key',
        GudgideBrandIcon.badgeExam => 'gg_badge_exam',
        GudgideBrandIcon.church => 'gg_church',
        GudgideBrandIcon.temple => 'gg_temple',
        GudgideBrandIcon.mosque => 'gg_mosque',
      };

  /// Device-pixel aware path; Flutter picks by pixel ratio via AssetImage variants
  /// when using the standard `png/` folders — we expose 2x as the primary in-app asset.
  String get assetPath => 'assets/icons/brand/png/2x/$_fileName.png';

  String get masterAssetPath => 'assets/icons/brand/png/master/$_fileName.png';

  String get flatSvgPath => 'assets/icons/brand/svg/$_fileName.svg';
}
