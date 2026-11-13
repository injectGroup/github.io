import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/places_client.dart';

/// Address editor with UK/Nigeria choice + Google-style Places finder.
class AddressFinderScreen extends StatefulWidget {
  const AddressFinderScreen({
    super.key,
    required this.session,
    this.auth,
    this.places,
  });

  final SessionState session;
  final AuthService? auth;
  final PlacesClient? places;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    AuthService? auth,
    PlacesClient? places,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AddressFinderScreen(
          session: session,
          auth: auth,
          places: places,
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
  late final TextEditingController _address;
  Timer? _searchDebounce;
  Timer? _saveDebounce;
  List<PlacePrediction> _predictions = [];
  String _source = 'none';
  bool _searching = false;
  bool _saving = false;
  String? _status;
  String? _selectedPrimary;

  AuthService get _auth => widget.auth ?? AuthService();
  PlacesClient get _places => widget.places ?? CloudPlacesClient();

  @override
  void initState() {
    super.initState();
    final profile = widget.session.profile;
    _country = profile.addressCountry ??
        (widget.session.corridor == Corridor.uk
            ? AddressCountry.uk
            : AddressCountry.nigeria);
    _address = TextEditingController(text: profile.fullAddress);
    _search = TextEditingController();
    _address.addListener(_onAddressChanged);
    _search.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _saveDebounce?.cancel();
    _search.removeListener(_onSearchChanged);
    _address.removeListener(_onAddressChanged);
    _search.dispose();
    _address.dispose();
    super.dispose();
  }

  void _onAddressChanged() {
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
    // Stale response guard.
    if (_search.text.trim() != query) return;
    setState(() {
      _predictions = result.predictions;
      _source = result.source;
      _searching = false;
    });
  }

  void _selectPrediction(PlacePrediction prediction) {
    setState(() {
      _selectedPrimary = prediction.primaryText;
      _address.text = prediction.fullText;
      _predictions = [];
      _search.clear();
    });
    // Why: selecting a suggestion should persist immediately.
    unawaited(_persist(silent: true));
  }

  Future<void> _persist({required bool silent}) async {
    final address = _address.text.trim();
    widget.session.patchProfile(
      (cur) => cur.copyWith(
        fullAddress: address,
        addressCountry: _country,
      ),
    );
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
                    'Choose United Kingdom or Nigeria, then search or type '
                    'your full address.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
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
                      hintText: _country == AddressCountry.uk
                          ? 'Start typing a UK street, postcode, or place'
                          : 'Start typing a Nigeria street, area, or city',
                      prefixIcon: const Icon(Icons.search),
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
                                  icon: const Icon(Icons.close),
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
                      'below.',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.error,
                      ),
                    ),
                  ],
                  if (_predictions.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: scheme.outlineVariant.withValues(alpha: 0.8),
                        ),
                        borderRadius: BorderRadius.circular(12),
                        color: scheme.surfaceContainerLowest,
                      ),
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
                              leading: Icon(
                                Icons.place_outlined,
                                color: scheme.primary,
                              ),
                              title: Text(_predictions[i].primaryText),
                              subtitle: _predictions[i].secondaryText.isEmpty
                                  ? null
                                  : Text(_predictions[i].secondaryText),
                              onTap: () =>
                                  _selectPrediction(_predictions[i]),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Text('Full address', style: textTheme.titleSmall),
                  const SizedBox(height: 8),
                  if (_selectedPrimary != null) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Chip(
                        avatar: const Icon(Icons.check_circle, size: 18),
                        label: Text(_selectedPrimary!),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  TextField(
                    controller: _address,
                    minLines: 3,
                    maxLines: 6,
                    textCapitalization: TextCapitalization.sentences,
                    autofillHints: const [AutofillHints.fullStreetAddress],
                    decoration: const InputDecoration(
                      hintText: 'House number, street, city, postcode',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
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
