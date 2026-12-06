import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/core/profile_merge.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/location_gate.dart';
import 'package:gudgide/services/places_client.dart';
import 'package:gudgide/widgets/change_policy_note.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

/// Address editor with UK/Nigeria choice + structured fields + Places finder.
///
/// Nothing is saved while typing — only Save persists. After a successful save
/// the button stays gray until a field changes again, and editing any field by
/// hand drops the "selected suggestion" chip because the text no longer matches
/// what the search returned.
class AddressFinderScreen extends StatefulWidget {
  const AddressFinderScreen({
    super.key,
    required this.session,
    this.auth,
    this.places,
    this.locationGate,
    this.lockedCountry,
  });

  final SessionState session;
  final AuthService? auth;
  final PlacesClient? places;
  final LocationGateClient? locationGate;

  /// When set, country toggle is fixed (UK or Nigeria section on Profile).
  final AddressCountry? lockedCountry;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    AuthService? auth,
    PlacesClient? places,
    LocationGateClient? locationGate,
    AddressCountry? lockedCountry,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AddressFinderScreen(
          session: session,
          auth: auth,
          places: places,
          locationGate: locationGate,
          lockedCountry: lockedCountry,
        ),
      ),
    );
  }

  @override
  State<AddressFinderScreen> createState() => _AddressFinderScreenState();
}

class _AddressFinderScreenState extends State<AddressFinderScreen> {
  late AddressCountry _country;
  late final TextEditingController _search;
  late final TextEditingController _house;
  late final TextEditingController _street;
  late final TextEditingController _line2;
  late final TextEditingController _city;
  late final TextEditingController _region;
  late final TextEditingController _postal;
  Timer? _searchDebounce;
  List<PlacePrediction> _predictions = [];
  String _source = 'none';
  bool _searching = false;
  bool _locating = false;
  bool _saving = false;
  bool _applyingSuggestion = false;
  String? _selectedPrimary;

  /// Snapshot of the address as last saved (null = never confirmed, so Save
  /// stays available once the fields are valid).
  String? _savedSnapshot;

  AuthService get _auth => widget.auth ?? AuthService();
  PlacesClient get _places => widget.places ?? CloudPlacesClient();
  LocationGateClient get _locationGate =>
      widget.locationGate ?? GeolocatorLocationGate();

  @override
  void initState() {
    super.initState();
    final profile = widget.session.profile;
    _country = widget.lockedCountry ??
        profile.addressCountry ??
        (widget.session.corridor == Corridor.uk
            ? AddressCountry.uk
            : AddressCountry.nigeria);
    _search = TextEditingController();
    _house = TextEditingController(text: profile.addressHouseNumber);
    _street = TextEditingController(text: profile.addressStreet);
    _line2 = TextEditingController(text: profile.addressLine2);
    _city = TextEditingController(text: profile.addressCity);
    _region = TextEditingController(text: profile.addressRegion);
    _postal = TextEditingController(text: profile.addressPostalCode);
    // Why: seed from the country-specific address when structured parts are empty.
    final countryAddress = _country == AddressCountry.uk
        ? profile.resolvedUkAddress()
        : profile.resolvedNgAddress();
    if (!_hasStructuredText() && countryAddress.trim().isNotEmpty) {
      _street.text = countryAddress.trim();
    }
    final stamped = profile.metaFor(_policyField).confirmedAt != null;
    _savedSnapshot = stamped && _hasStructuredText() ? _snapshot() : null;
    for (final c in [_house, _street, _line2, _city, _region, _postal]) {
      c.addListener(_onAddressChanged);
    }
    _search.addListener(_onSearchChanged);
  }

  String get _policyField =>
      _country == AddressCountry.uk ? ProfileField.addressUk : ProfileField.addressNg;

  String _snapshot() => [
        _country.name,
        _house.text.trim(),
        _street.text.trim(),
        _line2.text.trim(),
        _city.text.trim(),
        _region.text.trim(),
        _postal.text.trim().toUpperCase(),
      ].join('|');

  bool get _isSaved => _savedSnapshot != null && _savedSnapshot == _snapshot();

  /// Every required part is present and well-formed for the chosen country.
  bool get _isValid =>
      !InputValidators.houseNumber(_house.text).isError &&
      InputValidators.street(_street.text).isOk &&
      !InputValidators.addressLine2(_line2.text).isError &&
      InputValidators.city(_city.text).isOk &&
      !InputValidators.region(_region.text, _country).isError &&
      !InputValidators.postalCode(_postal.text, _country).isError;

  bool get _canSave => !_saving && _isValid && !_isSaved;

  bool _hasStructuredText() =>
      _house.text.trim().isNotEmpty ||
      _street.text.trim().isNotEmpty ||
      _city.text.trim().isNotEmpty ||
      _postal.text.trim().isNotEmpty;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    InlineNoticeManager.instance.clear(_noticeSlot);
    _search.removeListener(_onSearchChanged);
    for (final c in [_house, _street, _line2, _city, _region, _postal]) {
      c.removeListener(_onAddressChanged);
      c.dispose();
    }
    _search.dispose();
    super.dispose();
  }

  String get _noticeSlot => 'address-${_country.name}';

  void _onAddressChanged() {
    if (_applyingSuggestion) return;
    // Why: a hand edit means the fields no longer match the picked suggestion.
    setState(() => _selectedPrimary = null);
    InlineNoticeManager.instance.clear(_noticeSlot);
  }

  void _onSearchChanged() {
    _searchDebounce?.cancel();
    final q = _search.text.trim();
    if (q.length < 2) {
      setState(() {
        _predictions = [];
        _source = 'none';
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_runSearch(q));
    });
  }

  Future<void> _runSearch(String query) async {
    final result = await _places.autocomplete(
      input: query,
      country: _country.name,
    );
    if (!mounted) return;
    if (_search.text.trim() != query) return;

    // Why: a longer typed string can briefly return empty while a shorter
    // prefix already matched — keep prior rows that still share tokens so the
    // list does not flash blank between keystrokes (full-string contains
    // fails on typos like woodfiled vs Woodfield).
    var predictions = result.predictions;
    var source = result.source;
    if (predictions.isEmpty &&
        source != 'error' &&
        _predictions.isNotEmpty) {
      final kept = _predictions
          .where((p) => _predictionMatchesQuery(p, query))
          .toList();
      if (kept.isNotEmpty) {
        predictions = kept;
        source = 'cached';
      }
    }

    setState(() {
      _predictions = predictions;
      _source = source;
      _searching = false;
    });
  }

  /// Soft token overlap so mistyped long queries still keep useful rows.
  bool _predictionMatchesQuery(PlacePrediction p, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return false;
    final hay =
        '${p.fullText} ${p.primaryText} ${p.secondaryText}'.toLowerCase();
    if (hay.contains(q)) return true;
    final tokens = q
        .split(RegExp(r'[^a-z0-9]+'))
        .where((t) => t.length >= 3)
        .toList();
    if (tokens.isEmpty) return false;
    final need = tokens.length >= 4 ? 2 : 1;
    var hits = 0;
    for (final t in tokens) {
      if (hay.contains(t)) {
        hits += 1;
      } else {
        for (final word in hay.split(RegExp(r'[^a-z0-9]+'))) {
          if (word.length < 5 || t.length < 5) continue;
          final n = t.length < 5 ? t.length : 5;
          if (word.length >= n && t.length >= n && word.startsWith(t.substring(0, n))) {
            hits += 1;
            break;
          }
          if (word.length >= n && t.length >= n && t.startsWith(word.substring(0, n))) {
            hits += 1;
            break;
          }
        }
      }
      if (hits >= need) return true;
    }
    return hits >= need;
  }

  Future<void> _onFindMePressed() async {
    if (_locating) return;
    final notices = InlineNoticeManager.instance;
    final slot = _noticeSlot;
    setState(() => _locating = true);
    notices.loading(slot, 'Finding your location…');
    try {
      final result = await _locationGate.requestLocationDetailed();
      if (!mounted) return;
      if (!result.isSuccess || result.fix == null) {
        notices.error(slot, _findMeBlockMessage(result.block));
        return;
      }
      final fix = result.fix!;
      final parts = await _places.reverseGeocode(
        latitude: fix.latitude,
        longitude: fix.longitude,
        country: _country.name,
      );
      if (!mounted) return;
      if (parts == null || !parts.hasAny) {
        notices.error(
          slot,
          'We found you, but couldn’t resolve a street address — try search or type it below.',
        );
        return;
      }
      _applyAddressParts(
        parts,
        selectedLabel: parts.fullText.isNotEmpty
            ? parts.fullText.split(',').first.trim()
            : 'Current location',
      );
      notices.success(slot, 'Filled from your current location');
    } catch (e, st) {
      debugPrint('address_find_me_failed: $e\n$st');
      if (mounted) {
        notices.error(slot, 'Couldn’t find your location — try again');
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  String _findMeBlockMessage(LocationAccessBlock? block) {
    switch (block) {
      case LocationAccessBlock.servicesDisabled:
        return 'Turn on Location Services, then tap Find me again.';
      case LocationAccessBlock.permissionDeniedForever:
        return kIsWeb
            ? 'Location is blocked for this site — open the lock icon in the address bar, allow Location, then tap Find me.'
            : 'Location access is off for gudgide — enable it in Settings, then tap Find me.';
      case LocationAccessBlock.permissionDenied:
        return kIsWeb
            ? 'Allow location when the browser asks (or via the address-bar lock), then tap Find me again.'
            : 'Allow location access when prompted, or type your address below.';
      case LocationAccessBlock.timedOut:
        return 'Location timed out — try again, or search / type your address.';
      case LocationAccessBlock.unavailable:
      case null:
        return 'Couldn’t get your location — try search or type your address below.';
    }
  }

  void _applyAddressParts(
    PlaceAddressParts parts, {
    required String selectedLabel,
  }) {
    _applyingSuggestion = true;
    try {
      setState(() {
        _selectedPrimary = selectedLabel;
        _predictions = [];
        _search.clear();
        if (parts.houseNumber.isNotEmpty) _house.text = parts.houseNumber;
        if (parts.street.isNotEmpty) {
          _street.text = parts.street;
        } else if (parts.fullText.isNotEmpty && parts.houseNumber.isEmpty) {
          _street.text = parts.fullText.split(',').first.trim();
        }
        if (parts.line2.isNotEmpty) _line2.text = parts.line2;
        if (parts.city.isNotEmpty) _city.text = parts.city;
        if (parts.region.isNotEmpty) _region.text = parts.region;
        if (parts.postalCode.isNotEmpty) _postal.text = parts.postalCode;
      });
    } finally {
      _applyingSuggestion = false;
    }
  }

  Future<void> _selectPrediction(PlacePrediction prediction) async {
    var parts = prediction.parts;
    final details = await _places.placeDetails(placeId: prediction.placeId);
    if (details != null && details.hasAny) {
      parts = details;
    }
    if (!mounted) return;
    if (parts.street.isEmpty &&
        prediction.primaryText.isNotEmpty &&
        parts.houseNumber.isEmpty) {
      parts = PlaceAddressParts(
        houseNumber: parts.houseNumber,
        street: prediction.primaryText,
        city: parts.city,
        region: parts.region,
        postalCode: parts.postalCode,
        line2: parts.line2,
        fullText: parts.fullText.isNotEmpty ? parts.fullText : prediction.fullText,
      );
    }
    _applyAddressParts(parts, selectedLabel: prediction.primaryText);
    InlineNoticeManager.instance.clear(_noticeSlot);
  }

  Future<void> _onSavePressed() async {
    if (!_canSave) return;
    final notices = InlineNoticeManager.instance;
    final slot = _noticeSlot;
    final submitted = _snapshot();
    setState(() => _saving = true);
    notices.loading(slot, 'Saving your address…');
    try {
      await _writeProfile();
      if (!mounted) return;
      setState(() => _savedSnapshot = submitted);
      notices.success(slot, 'Address saved');
    } catch (e) {
      debugPrint('address_save_failed: $e');
      if (mounted) {
        notices.error(slot, 'Couldn’t save your address — try again');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _writeProfile() async {
    final composed = UserProfile.composeFullAddress(
      houseNumber: _house.text,
      street: _street.text,
      line2: _line2.text,
      city: _city.text,
      region: _region.text,
      postalCode: _postal.text,
    );
    double? lat;
    double? lng;
    // Why: Discover Near Me uses profile coords from the UK postcode.
    if (_country == AddressCountry.uk && _postal.text.trim().isNotEmpty) {
      final geo = await _places.geocodeUkPostcode(_postal.text.trim());
      lat = geo?.lat;
      lng = geo?.lng;
    }
    widget.session.patchProfile((cur) {
      final merged = ProfileMerge.apply(
        cur,
        fullAddress: composed,
        addressHouseNumber: _house.text,
        addressStreet: _street.text,
        addressLine2: _line2.text,
        addressCity: _city.text,
        addressRegion: _region.text,
        addressPostalCode: _postal.text,
        addressCountry: _country,
      );
      final primaryCountry = widget.session.corridor == Corridor.uk
          ? AddressCountry.uk
          : AddressCountry.nigeria;
      final isPrimary = _country == primaryCountry;
      // Why: store per-country address; keep legacy fullAddress for primary.
      return merged.copyWith(
        addressCountry: _country,
        fullAddress:
            isPrimary && composed.isNotEmpty ? composed : cur.fullAddress,
        ukFullAddress: _country == AddressCountry.uk
            ? composed
            : cur.ukFullAddress,
        ngFullAddress: _country == AddressCountry.nigeria
            ? composed
            : cur.ngFullAddress,
        addressHouseNumber: _house.text.trim(),
        addressStreet: _street.text.trim(),
        addressLine2: _line2.text.trim(),
        addressCity: _city.text.trim(),
        addressRegion: _region.text.trim(),
        addressPostalCode: _postal.text.trim(),
        addressLat: lat,
        addressLng: lng,
        clearAddressCoords: _country != AddressCountry.uk,
      );
    });
    await _auth.persistProfile(widget.session, stampFields: [_policyField]);
  }

  void _setCountry(AddressCountry next) {
    if (next == _country) return;
    InlineNoticeManager.instance.clear(_noticeSlot);
    setState(() {
      _country = next;
      _predictions = [];
      _source = 'none';
      _selectedPrimary = null;
    });
    final q = _search.text.trim();
    if (q.length >= 2) unawaited(_runSearch(q));
  }

  Widget _selectedSuggestionChip() {
    final selected = _selectedPrimary;
    if (selected == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Chip(
          avatar: const AppIcon(GudgideIcon.checkCircle, filled: true, size: 18),
          label: Text(selected),
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final showPoweredByGoogle = _source == 'google';
    final isUk = _country == AddressCountry.uk;

    return Scaffold(
      appBar: AppBar(title: const Text('Address')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                children: [
                  Text('Where is this address?', style: textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Text(
                    'Choose United Kingdom or Nigeria, search to fill the '
                    'fields, then check house number and the rest.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (widget.lockedCountry != null)
                    InputDecorator(
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      child: Text(
                        _country == AddressCountry.uk
                            ? '🇬🇧 United Kingdom'
                            : '🇳🇬 Nigeria',
                      ),
                    )
                  else
                    SegmentedButton<AddressCountry>(
                      segments: const [
                        ButtonSegment(
                          value: AddressCountry.uk,
                          label: Text('🇬🇧 UK'),
                        ),
                        ButtonSegment(
                          value: AddressCountry.nigeria,
                          label: Text('🇳🇬 Nigeria'),
                        ),
                      ],
                      selected: {_country},
                      onSelectionChanged: (set) {
                        if (set.isEmpty) return;
                        _setCountry(set.first);
                      },
                    ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text('Find address', style: textTheme.titleSmall),
                      ),
                      TextButton.icon(
                        onPressed: _locating ? null : () => unawaited(_onFindMePressed()),
                        icon: _locating
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const AppIcon(GudgideIcon.location, size: 18),
                        label: Text(_locating ? 'Finding…' : 'Find me'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    autofillHints: const [AutofillHints.streetAddressLine1],
                    decoration: InputDecoration(
                      hintText: isUk
                          ? 'Start typing a UK street, postcode, or place'
                          : 'Start typing a Nigeria street, area, or city',
                      prefixIcon: const AppIcon(GudgideIcon.search),
                      suffixIcon: _searching
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : (_search.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear',
                                  onPressed: () {
                                    _search.clear();
                                    setState(() {
                                      _predictions = [];
                                      _source = 'none';
                                    });
                                  },
                                  icon: const AppIcon(GudgideIcon.close),
                                )),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (showPoweredByGoogle) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Powered by Google',
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (_source == 'error') ...[
                    const SizedBox(height: 8),
                    Text(
                      'Search is temporarily unavailable — enter your address '
                      'in the fields below.',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.error,
                      ),
                    ),
                  ],
                  if (!_searching &&
                      _source != 'error' &&
                      _source != 'none' &&
                      _predictions.isEmpty &&
                      _search.text.trim().length >= 2) ...[
                    const SizedBox(height: 8),
                    Text(
                      'No matches yet — try a street, area, or postcode, or '
                      'fill the fields below.',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (_predictions.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Material(
                      color: scheme.surfaceContainerLowest,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: scheme.outlineVariant.withValues(alpha: 0.8),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (var i = 0; i < _predictions.length; i++) ...[
                            if (i > 0)
                              Divider(
                                height: 1,
                                color: scheme.outlineVariant.withValues(
                                  alpha: 0.5,
                                ),
                              ),
                            ListTile(
                              leading: AppIcon(GudgideIcon.place, color: scheme.primary),
                              title: Text(_predictions[i].primaryText),
                              subtitle: _predictions[i].secondaryText.isEmpty
                                  ? null
                                  : Text(_predictions[i].secondaryText),
                              onTap: () =>
                                  unawaited(_selectPrediction(_predictions[i])),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  // Why: one stable slot. The chip clears on every hand edit, and a
                  // conditional spread would shift the address fields below it,
                  // rebuilding the field being typed in and dropping its focus.
                  _selectedSuggestionChip(),
                  const SizedBox(height: 24),
                  Text('Address details', style: textTheme.titleSmall),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 104,
                        child: ValidatedTextField(
                          fieldKey: const Key('address-house'),
                          controller: _house,
                          label: 'House no.',
                          validator: InputValidators.houseNumber,
                          keyboardType: TextInputType.text,
                          autofillHints: const [
                            AutofillHints.streetAddressLevel3,
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ValidatedTextField(
                          fieldKey: const Key('address-street'),
                          controller: _street,
                          label: 'Street',
                          validator: InputValidators.street,
                          textCapitalization: TextCapitalization.words,
                          autofillHints: const [
                            AutofillHints.streetAddressLine1,
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ValidatedTextField(
                    fieldKey: const Key('address-line2'),
                    controller: _line2,
                    label: isUk
                        ? 'Flat / building (optional)'
                        : 'Area / landmark (optional)',
                    validator: InputValidators.addressLine2,
                    textCapitalization: TextCapitalization.words,
                    autofillHints: const [AutofillHints.streetAddressLine2],
                  ),
                  const SizedBox(height: 12),
                  ValidatedTextField(
                    fieldKey: const Key('address-city'),
                    controller: _city,
                    label: isUk ? 'Town / city' : 'City / town',
                    validator: InputValidators.city,
                    textCapitalization: TextCapitalization.words,
                    autofillHints: const [AutofillHints.addressCity],
                  ),
                  const SizedBox(height: 12),
                  ValidatedTextField(
                    fieldKey: const Key('address-region'),
                    controller: _region,
                    label: isUk ? 'County (optional)' : 'State',
                    validator: (v) => InputValidators.region(v, _country),
                    textCapitalization: TextCapitalization.words,
                    autofillHints: const [AutofillHints.addressState],
                  ),
                  const SizedBox(height: 12),
                  ValidatedTextField(
                    fieldKey: const Key('address-postal'),
                    controller: _postal,
                    label: isUk ? 'Postcode' : 'Postal code (optional)',
                    validator: (v) => InputValidators.postalCode(v, _country),
                    textCapitalization: TextCapitalization.characters,
                    autofillHints: const [AutofillHints.postalCode],
                  ),
                  InlineNoticeHost(slotId: _noticeSlot),
                  if (!_isSaved) ChangePolicyNote(field: _policyField),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                keyboardAwareGap(context),
              ),
              child: FilledButton(
                onPressed: _canSave ? _onSavePressed : null,
                child: Text(
                  _saving
                      ? 'Saving…'
                      : _isSaved
                          ? 'Saved'
                          : 'Save',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
