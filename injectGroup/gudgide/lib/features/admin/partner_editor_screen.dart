import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/partner_pipeline.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/partner_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Full-screen create / edit partner form.
///
/// Why: Partner CRM fields are too dense for a bottom sheet; push a Scaffold
/// so staff can scroll sections like other Admin dossiers.
class PartnerEditorScreen extends StatefulWidget {
  const PartnerEditorScreen({
    super.key,
    required this.client,
    required this.isSuperAdmin,
    this.partner,
  });

  final PartnerClient client;
  final bool isSuperAdmin;
  final Partner? partner;

  /// Opens the create / edit form. Pass [partner] to edit, omit it to add.
  static Future<void> open(
    BuildContext context, {
    required PartnerClient client,
    required bool isSuperAdmin,
    Partner? partner,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PartnerEditorScreen(
          client: client,
          isSuperAdmin: isSuperAdmin,
          partner: partner,
        ),
      ),
    );
  }

  @override
  State<PartnerEditorScreen> createState() => _PartnerEditorScreenState();
}

class _ContactRow {
  _ContactRow([PartnerContact? c])
    : name = TextEditingController(text: c?.name),
      role = TextEditingController(text: c?.role),
      email = TextEditingController(text: c?.email),
      phone = TextEditingController(text: c?.phone);

  final TextEditingController name;
  final TextEditingController role;
  final TextEditingController email;
  final TextEditingController phone;

  void dispose() {
    name.dispose();
    role.dispose();
    email.dispose();
    phone.dispose();
  }
}

class _LinkRow {
  _LinkRow([PartnerLink? l])
    : label = TextEditingController(text: l?.label),
      url = TextEditingController(text: l?.url),
      kind = l?.kind ?? 'website';

  final TextEditingController label;
  final TextEditingController url;
  String kind;

  void dispose() {
    label.dispose();
    url.dispose();
  }
}

class _PartnerEditorScreenState extends State<PartnerEditorScreen> {
  late final Partner? _p = widget.partner;
  final _name = TextEditingController();
  final _legalName = TextEditingController();
  final _description = TextEditingController();
  final _hubs = TextEditingController();
  final _nextAction = TextEditingController();
  final _agreementUrl = TextEditingController();
  final _commercial = TextEditingController();
  final _regulatorNumber = TextEditingController();
  final _complianceSource = TextEditingController();
  final _apiHosts = TextEditingController();
  final _healthUrl = TextEditingController();
  final _secretRef = TextEditingController();
  final _blurb = TextEditingController();
  final _area = TextEditingController();
  final _hub = TextEditingController();
  final _citeDomains = TextEditingController();

  final _contacts = <_ContactRow>[];
  final _links = <_LinkRow>[];

  String _category = 'other';
  String _relationship = 'partner';
  String _corridor = 'BOTH';
  String _agreementType = 'none';
  String _regulator = '';
  String _integrationMode = 'none';
  bool _publicEnabled = false;
  bool _mayPushRules = false;
  bool _dataVerified = false;
  bool _complianceChecked = false;
  DateTime? _nextActionAt;
  DateTime? _signedAt;
  DateTime? _expiresAt;

  bool _saving = false;
  String? _error;

  /// Staff cannot change the public listing or AI access of a live partner.
  bool get _publicFaceLocked =>
      (_p?.isLive ?? false) && !widget.isSuperAdmin;

  @override
  void initState() {
    super.initState();
    final p = _p;
    if (p == null) return;
    _name.text = p.name;
    _legalName.text = p.legalName;
    _description.text = p.description;
    _hubs.text = p.hubs.join(', ');
    _nextAction.text = p.nextAction;
    _agreementUrl.text = p.agreementDocumentUrl;
    _commercial.text = p.commercialSummary;
    _regulatorNumber.text = p.regulatorNumber;
    _complianceSource.text = p.complianceSource;
    _apiHosts.text = p.apiHosts.join(', ');
    _healthUrl.text = p.healthUrl;
    _secretRef.text = p.secretRef;
    _blurb.text = p.publicBlurb;
    _area.text = p.publicArea;
    _hub.text = p.publicHub;
    _citeDomains.text = p.citeDomains.join(', ');
    _category = p.category;
    _relationship = p.relationship;
    _corridor = p.corridor;
    _agreementType = p.agreementType;
    _regulator = p.regulator;
    _integrationMode = p.integrationMode;
    _publicEnabled = p.publicEnabled;
    _mayPushRules = p.mayPushRules;
    _nextActionAt = p.nextActionAt;
    _signedAt = p.agreementSignedAt;
    _expiresAt = p.agreementExpiresAt;
    _contacts.addAll(p.contacts.map(_ContactRow.new));
    _links.addAll(p.links.map(_LinkRow.new));
  }

  @override
  void dispose() {
    for (final c in [
      _name, _legalName, _description, _hubs, _nextAction, _agreementUrl,
      _commercial, _regulatorNumber, _complianceSource, _apiHosts, _healthUrl,
      _secretRef, _blurb, _area, _hub, _citeDomains,
    ]) {
      c.dispose();
    }
    for (final c in _contacts) {
      c.dispose();
    }
    for (final l in _links) {
      l.dispose();
    }
    super.dispose();
  }

  static List<String> _csv(String text) => [
    for (final part in text.split(RegExp(r'[,\n]')))
      if (part.trim().isNotEmpty) part.trim(),
  ];

  static String _isoDate(DateTime? d) =>
      d == null ? '' : DateTime.utc(d.year, d.month, d.day).toIso8601String();

  Map<String, dynamic> _fields() {
    return {
      'name': _name.text.trim(),
      'legalName': _legalName.text.trim(),
      'description': _description.text.trim(),
      'category': _category,
      'relationship': _relationship,
      'corridor': _corridor,
      'hubs': _csv(_hubs.text),
      'nextAction': _nextAction.text.trim(),
      'nextActionAt': _isoDate(_nextActionAt),
      'contacts': [
        for (final c in _contacts)
          PartnerContact(
            name: c.name.text.trim(),
            role: c.role.text.trim(),
            email: c.email.text.trim(),
            phone: c.phone.text.trim(),
          ).toMap(),
      ],
      'links': [
        for (final l in _links)
          if (l.url.text.trim().isNotEmpty)
            PartnerLink(
              label: l.label.text.trim(),
              url: l.url.text.trim(),
              kind: l.kind,
            ).toMap(),
      ],
      'agreement': {
        'type': _agreementType,
        'signedAt': _isoDate(_signedAt),
        'expiresAt': _isoDate(_expiresAt),
        'documentUrl': _agreementUrl.text.trim(),
        'commercialSummary': _commercial.text.trim(),
      },
      'compliance': {
        'regulator': _regulator,
        'regulatorNumber': _regulatorNumber.text.trim(),
        'source': _complianceSource.text.trim(),
      },
      'integration': {
        'mode': _integrationMode,
        'apiHosts': _csv(_apiHosts.text),
        'healthUrl': _healthUrl.text.trim(),
        'secretRef': _secretRef.text.trim(),
      },
      // Left out for staff on a live partner so an unrelated edit is never
      // mistaken for a change to what members see.
      if (!_publicFaceLocked) ...{
        'publicProfile': {
          'enabled': _publicEnabled,
          'blurb': _blurb.text.trim(),
          'area': _area.text.trim(),
          'hub': _hub.text.trim(),
        },
        'aiAccess': {
          'citeDomains': _csv(_citeDomains.text),
          'mayPushRules': _mayPushRules,
        },
      },
    };
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 2) {
      setState(() => _error = 'Enter the organisation name.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final result = await widget.client.save(
      partnerId: _p?.id,
      fields: _fields(),
      markDataVerified: _dataVerified,
      markComplianceVerified: _complianceChecked,
    );
    if (!mounted) return;
    if (result.ok) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _saving = false;
      _error = result.message ?? 'Could not save.';
    });
  }

  Future<DateTime?> _pickDate(DateTime? current) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 10),
    );
  }

  Widget _dateField(String label, DateTime? value, ValueChanged<DateTime?> onChanged) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () async {
              final picked = await _pickDate(value);
              if (picked != null) setState(() => onChanged(picked));
            },
            icon: const AppIcon(GudgideIcon.event),
            label: Text(
              '$label: ${value == null ? 'not set' : ProfileChangePolicy.formatDate(value)}',
            ),
          ),
        ),
        if (value != null)
          IconButton(
            tooltip: 'Clear $label',
            onPressed: () => setState(() => onChanged(null)),
            icon: const AppIcon(GudgideIcon.close),
          ),
      ],
    );
  }

  Widget _dropdown(
    String label,
    String value,
    Map<String, String> options,
    ValueChanged<String> onChanged,
  ) {
    return DropdownButtonFormField<String>(
      initialValue: options.containsKey(value) ? value : options.keys.first,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final e in options.entries)
          DropdownMenuItem(value: e.key, child: Text(e.value)),
      ],
      onChanged: (v) {
        if (v != null) setState(() => onChanged(v));
      },
    );
  }

  Widget _text(
    String label,
    TextEditingController controller, {
    int maxLines = 1,
    String? helper,
    TextInputType? keyboard,
    bool enabled = true,
  }) {
    return TextField(
      controller: controller,
      enabled: enabled,
      maxLines: maxLines,
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: label, helperText: helper),
    );
  }

  static const _gap = SizedBox(height: 12);

  Widget _section(String title, List<Widget> children) {
    return AppSectionCard(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final child in children) ...[child, _gap],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final existing = _p;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(existing == null ? 'Add partner' : 'Edit partner'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          AppSectionIntro(
            title: existing == null ? 'New organisation' : existing.name,
            hideAfterFirstOpen: false,
            child: Text(
              existing == null
                  ? 'Capture who they are, how you reach them, and what must '
                      'be true before a super admin can make them live.'
                  : 'Update details carefully — renaming clears verification, '
                      'and only a super admin can change a live partner’s '
                      'public listing or AI cite domains.',
              style: GudGideChromeText.description(context),
            ),
          ),
          // Why: keep save errors above the fold — the form is long and the
          // bottom Save row can sit offstage on phone viewports.
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                color: scheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _error!,
                    style: TextStyle(color: scheme.onErrorContainer),
                  ),
                ),
              ),
            ),
          _section('Basics', [
            _text('Organisation name', _name),
            _text('Legal name (if different)', _legalName),
            _dropdown(
              'Category',
              _category,
              PartnerPipeline.categoryLabels,
              (v) => _category = v,
            ),
            _dropdown(
              'Relationship',
              _relationship,
              PartnerPipeline.relationshipLabels,
              (v) => _relationship = v,
            ),
            _dropdown(
              'Corridor',
              _corridor,
              PartnerPipeline.corridorLabels,
              (v) => _corridor = v,
            ),
            _text(
              'Hubs',
              _hubs,
              helper: 'Airport or city codes, comma separated',
            ),
            _text('What they do', _description, maxLines: 3),
            _text('Next action', _nextAction),
            _dateField(
              'Follow up on',
              _nextActionAt,
              (d) => _nextActionAt = d,
            ),
          ]),
          _section('Contacts', [
            for (var i = 0; i < _contacts.length; i++) _contactEditor(i),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _contacts.add(_ContactRow())),
                icon: const AppIcon(GudgideIcon.personAdd),
                label: const Text('Add contact'),
              ),
            ),
          ]),
          _section('Links', [
            for (var i = 0; i < _links.length; i++) _linkEditor(i),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _links.add(_LinkRow())),
                icon: const AppIcon(GudgideIcon.link),
                label: const Text('Add link'),
              ),
            ),
          ]),
          _section('Agreement', [
            _dropdown(
              'Type',
              _agreementType,
              PartnerPipeline.agreementLabels,
              (v) => _agreementType = v,
            ),
            _dateField('Signed', _signedAt, (d) => _signedAt = d),
            _dateField('Expires', _expiresAt, (d) => _expiresAt = d),
            _text(
              'Document link',
              _agreementUrl,
              keyboard: TextInputType.url,
            ),
            _text(
              'Commercial summary',
              _commercial,
              maxLines: 2,
              helper: 'Fees, referral terms, anything agreed',
            ),
          ]),
          _section('Compliance', [
            _dropdown(
              'Regulator',
              _regulator,
              const {
                '': 'None',
                'OISC': 'OISC',
                'SRA': 'SRA',
                'other': 'Other',
              },
              (v) => _regulator = v,
            ),
            _text('Registration number', _regulatorNumber),
            _text(
              'Register link',
              _complianceSource,
              keyboard: TextInputType.url,
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _complianceChecked,
              onChanged: (v) =>
                  setState(() => _complianceChecked = v ?? false),
              title: const Text(
                'I checked this on the regulator register today',
              ),
              subtitle: Text(
                _p?.complianceVerifiedAt == null
                    ? 'Required before an immigration adviser or legal '
                        'partner goes live.'
                    : 'Last checked ${ProfileChangePolicy.formatDate(_p!.complianceVerifiedAt!)}. Changing the number clears this.',
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _dataVerified || (_p?.dataVerified ?? false),
              onChanged: (_p?.dataVerified ?? false)
                  ? null
                  : (v) => setState(() => _dataVerified = v ?? false),
              title: const Text(
                'Organisation details checked against an official source',
              ),
              subtitle: const Text('Renaming the organisation clears this.'),
            ),
          ]),
          _section('Integration', [
            _dropdown(
              'Mode',
              _integrationMode,
              PartnerPipeline.integrationModeLabels,
              (v) => _integrationMode = v,
            ),
            _text(
              'API hosts',
              _apiHosts,
              helper:
                  'Hostnames only, e.g. api.partner.org (comma separated)',
            ),
            _text(
              'Health-check URL',
              _healthUrl,
              keyboard: TextInputType.url,
              helper: 'https only, on one of the hosts above',
            ),
            _text(
              'Secret name',
              _secretRef,
              helper:
                  'Name in Secret Manager, must start with partner-. Never paste the key itself.',
            ),
          ]),
          _section('Public listing and AI', [
            if (_publicFaceLocked)
              Text(
                'This partner is live. Only a super admin can change its '
                'public listing or what the AI may cite.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _publicEnabled,
              onChanged: _publicFaceLocked
                  ? null
                  : (v) => setState(() => _publicEnabled = v),
              title: const Text('Show in the Discover directory'),
              subtitle: const Text(
                'Only takes effect once the partner is active.',
              ),
            ),
            _text(
              'Public description',
              _blurb,
              maxLines: 3,
              enabled: !_publicFaceLocked,
              helper: '20 to 280 characters',
            ),
            _text('Area', _area, enabled: !_publicFaceLocked),
            _text('Hub', _hub, enabled: !_publicFaceLocked),
            _text(
              'Websites the AI may cite',
              _citeDomains,
              enabled: !_publicFaceLocked,
              helper:
                  'Hostnames, comma separated. Added to the allowlist when active.',
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _mayPushRules,
              onChanged: _publicFaceLocked
                  ? null
                  : (v) => setState(() => _mayPushRules = v),
              title: const Text('Partner may push rules'),
              subtitle: const Text(
                'Lets their signed-in user or webhook update prices and rules.',
              ),
            ),
          ]),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed:
                      _saving ? null : () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Saving…' : 'Save'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _contactEditor(int i) {
    final row = _contacts[i];
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _text('Name', row.name)),
            IconButton(
              tooltip: 'Remove contact',
              onPressed: () => setState(() => _contacts.removeAt(i).dispose()),
              icon: const AppIcon(GudgideIcon.delete),
            ),
          ],
        ),
        _text('Role', row.role),
        _text('Email', row.email, keyboard: TextInputType.emailAddress),
        _text('Phone', row.phone, keyboard: TextInputType.phone),
        const Divider(),
      ],
    );
  }

  Widget _linkEditor(int i) {
    final row = _links[i];
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _text('Label', row.label)),
            IconButton(
              tooltip: 'Remove link',
              onPressed: () => setState(() => _links.removeAt(i).dispose()),
              icon: const AppIcon(GudgideIcon.delete),
            ),
          ],
        ),
        _text('Address', row.url, keyboard: TextInputType.url),
        _dropdown('Kind', row.kind, PartnerPipeline.linkKindLabels,
            (v) => row.kind = v),
        const Divider(),
      ],
    );
  }
}
