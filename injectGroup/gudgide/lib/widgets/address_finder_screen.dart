import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/profile_merge.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/places_client.dart';

/// Address editor with UK/Nigeria choice + structured fields + Places finder.
class AddressFinderScreen extends StatefulWidget {
  const AddressFinderScreen({
    super.key,
    required this.session,
    this.auth,
    this.places,
    this.lockedCountry,
  });

  final SessionState session;
  final AuthService? auth;
  final PlacesClient? places;

  /// When set, country toggle is fixed (UK or Nigeria section on Profile).
  final AddressCountry? lockedCountry;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    AuthService? auth,
    PlacesClient? places,
    AddressCountry? lockedCountry,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AddressFinderScreen(
          session: session,
          auth: auth,
          places: places,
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
  Timer? _saveDebounce;
  List<PlacePrediction> _predictions = [];
  String _source = 'none';
  bool _searching = false;
  bool _saving = false;
  bool _applyingSuggestion = false;
  String? _status;
  String? _selectedPrimary;

  AuthService get _auth => widget.auth ?? AuthService();
  PlacesClient get _places => widget.places ?? CloudPlacesClient();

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
    for (final c in [_house, _street, _line2, _city, _region, _postal]) {
      c.addListener(_onAddressChanged);
    }
    _search.addListener(_onSearchChanged);
  }

  bool _hasStructuredText() =>
      _house.text.trim().isNotEmpty ||
      _street.text.trim().isNotEmpty ||
      _city.text.trim().isNotEmpty ||
      _postal.text.trim().isNotEmpty;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _saveDebounce?.cancel();
    _search.removeListener(_onSearchChanged);
    for (final c in [_house, _street, _line2, _city, _region, _postal]) {
      c.removeListener(_onAddressChanged);
      c.dispose();
    }
    _search.dispose();
    super.dispose();
  }

  void _onAddressChanged() {
    if (_applyingSuggestion) return;
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 700), () {
      unawaited(_persist(silent: true));
    });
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
    setState(() {
      _predictions = result.predictions;
      _source = result.source;
      _searching = false;
    });
  }

  Future<void> _selectPrediction(PlacePrediction prediction) async {
    _applyingSuggestion = true;
    try {
      var parts = prediction.parts;
      final details = await _places.placeDetails(placeId: prediction.placeId);
      if (details != null && details.hasAny) {
        parts = details;
      }
      if (!mounted) return;
      setState(() {
        _selectedPrimary = prediction.primaryText;
        _predictions = [];
        _search.clear();
        if (parts.houseNumber.isNotEmpty) _house.text = parts.houseNumber;
        if (parts.street.isNotEmpty) {
          _street.text = parts.street;
        } else if (prediction.primaryText.isNotEmpty &&
            parts.houseNumber.isEmpty) {
          _street.text = prediction.primaryText;
        }
        if (parts.line2.isNotEmpty) _line2.text = parts.line2;
        if (parts.city.isNotEmpty) _city.text = parts.city;
        if (parts.region.isNotEmpty) _region.text = parts.region;
        if (parts.postalCode.isNotEmpty) _postal.text = parts.postalCode;
      });
    } finally {
      _applyingSuggestion = false;
    }
    unawaited(_persist(silent: true));
  }

  Future<void> _persist({required bool silent}) async {
    final composed = UserProfile.composeFullAddress(
      houseNumber: _house.text,
      street: _street.text,
      line2: _line2.text,
      city: _city.text,
      region: _region.text,
      postalCode: _postal.text,
    );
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
      );
    });
    try {
      await _auth.persistProfile(widget.session);
      if (!mounted) return;
      if (!silent) {
        setState(() => _status = 'Saved');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Address saved')),
        );
      } else {
        setState(() => _status = 'Saved');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _status = 'Couldn’t save');
      if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e')),
        );
      }
    }
  }

  Future<void> _onSavePressed() async {
    _saveDebounce?.cancel();
    setState(() => _saving = true);
    await _persist(silent: false);
    if (mounted) setState(() => _saving = false);
  }

  void _setCountry(AddressCountry next) {
    if (next == _country) return;
    setState(() {
      _country = next;
      _predictions = [];
      _source = 'none';
    });
    unawaited(_persist(silent: true));
    final q = _search.text.trim();
    if (q.length >= 2) unawaited(_runSearch(q));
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
                  Text('Find address', style: textTheme.titleSmall),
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
                  if (_selectedPrimary != null) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Chip(
                        avatar: const AppIcon(GudgideIcon.checkCircle, filled: true, size: 18),
                        label: Text(_selectedPrimary!),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Text('Address details', style: textTheme.titleSmall),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 96,
                        child: TextField(
                          controller: _house,
                          keyboardType: TextInputType.text,
                          autofillHints: const [
                            AutofillHints.streetAddressLevel3,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'House no.',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _street,
                          textCapitalization: TextCapitalization.words,
                          autofillHints: const [
                            AutofillHints.streetAddressLine1,
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Street',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _line2,
                    textCapitalization: TextCapitalization.words,
                    autofillHints: const [AutofillHints.streetAddressLine2],
                    decoration: InputDecoration(
                      labelText: isUk ? 'Flat / building (optional)' : 'Area / landmark (optional)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _city,
                    textCapitalization: TextCapitalization.words,
                    autofillHints: const [AutofillHints.addressCity],
                    decoration: InputDecoration(
                      labelText: isUk ? 'Town / city' : 'City / town',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _region,
                    textCapitalization: TextCapitalization.words,
                    autofillHints: const [
                      AutofillHints.addressState,
                    ],
                    decoration: InputDecoration(
                      labelText: isUk ? 'County (optional)' : 'State',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _postal,
                    textCapitalization: TextCapitalization.characters,
                    autofillHints: const [AutofillHints.postalCode],
                    decoration: InputDecoration(
                      labelText: isUk ? 'Postcode' : 'Postal code',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (_status != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _status!,
                      style: textTheme.labelMedium?.copyWith(
                        color: scheme.primary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: FilledButton(
                onPressed: _saving ? null : _onSavePressed,
                child: Text(_saving ? 'Saving…' : 'Save'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
