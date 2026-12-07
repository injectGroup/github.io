import 'package:cloud_functions/cloud_functions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/destination_launch_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/option_picker_screen.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Admin Customers — launch a destination and review campaign stats.
class CountryLaunchPanel extends StatefulWidget {
  const CountryLaunchPanel({
    super.key,
    required this.canViewPersonalDetails,
    this.service,
  });

  final bool canViewPersonalDetails;
  final DestinationLaunchService? service;

  @override
  State<CountryLaunchPanel> createState() => _CountryLaunchPanelState();
}

class _CountryLaunchPanelState extends State<CountryLaunchPanel> {
  late final DestinationLaunchService _service =
      widget.service ?? DestinationLaunchService();
  final _title = TextEditingController();
  final _body = TextEditingController();
  String? _country;
  bool _launching = false;
  bool _loading = true;
  List<Map<String, dynamic>> _campaigns = const [];
  Map<String, dynamic>? _stats;
  String? _statsCampaignId;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    await _service.fetchLaunchedDestinations(force: true);
    final campaigns = await _service.listCampaigns(limit: 15);
    if (!mounted) return;
    setState(() {
      _campaigns = campaigns;
      _loading = false;
    });
    if (_statsCampaignId != null) {
      await _loadStats(_statsCampaignId!);
    } else if (campaigns.isNotEmpty) {
      final id = '${campaigns.first['id'] ?? ''}';
      if (id.isNotEmpty) await _loadStats(id);
    }
  }

  Future<void> _loadStats(String campaignId) async {
    final result = await _service.adminStats(campaignId: campaignId);
    if (!mounted) return;
    setState(() {
      _statsCampaignId = campaignId;
      _stats = result?['stats'] is Map
          ? Map<String, dynamic>.from(result!['stats'] as Map)
          : null;
    });
  }

  Future<void> _pickCountry() async {
    final chosen = await SearchableOptionPickerScreen.open<String>(
      context,
      title: 'Destination to launch',
      searchHint: 'Search country or code…',
      selected: _country,
      options: IsoCountries.all
          .map((c) => PickerOption(value: c.code, label: c.label))
          .toList(growable: false),
      suggested: IsoCountries.suggested
          .map((c) => PickerOption(value: c.code, label: c.label))
          .toList(growable: false),
    );
    if (chosen == null || !mounted) return;
    setState(() => _country = chosen.trim().toUpperCase());
  }

  Future<void> _launch() async {
    final code = _country?.trim().toUpperCase();
    if (code == null || code.length != 2 || _launching) return;
    final already = _service.isLaunched(code);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(already ? 'Notify again?' : 'Launch destination?'),
        content: Text(
          already
              ? '${IsoCountries.labelFor(code)} is already live. '
                  'Send another launch notification to members and waitlist?'
              : 'Mark ${IsoCountries.labelFor(code)} as launched and notify '
                  'matching members (in-app + email) and waitlist emails?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Launch & notify'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _launching = true);
    try {
      final result = await _service.adminLaunch(
        destinationCountry: code,
        title: _title.text.trim().isEmpty ? null : _title.text.trim(),
        body: _body.text.trim().isEmpty ? null : _body.text.trim(),
      );
      if (!mounted) return;
      final summary = result?['summary'];
      final campaignId = '${result?['campaignId'] ?? ''}';
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            summary is Map
                ? 'Launched $code — members ${summary['membersTargeted']}, '
                    'in-app ${summary['inAppSent']}, emails ${summary['emailsSent']}, '
                    'waitlist emailed ${summary['waitlistEmailed']}.'
                : 'Launch sent for $code.',
          ),
        ),
      );
      await _refresh();
      if (campaignId.isNotEmpty) await _loadStats(campaignId);
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Launch failed (${e.code})')),
      );
    } catch (e) {
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Launch failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _launching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final launched = _service.cachedCodes.join(', ');
    final scheme = Theme.of(context).colorScheme;
    return AppSectionCard(
      title: 'Country launch',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Notify members and waitlist when a destination goes live. '
            'Live today: ${launched.isEmpty ? 'GB' : launched}.',
            style: GudGideChromeText.description(context),
          ),
          if (!widget.canViewPersonalDetails) ...[
            const SizedBox(height: 8),
            Text(
              'Delivery emails are sent by the server; this panel hides raw '
              'addresses unless you have customer PII access.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Destination'),
            subtitle: Text(
              _country == null
                  ? 'Pick a country to launch'
                  : IsoCountries.labelFor(_country),
            ),
            trailing: const AppIcon(GudgideIcon.edit),
            onTap: _launching ? null : _pickCountry,
          ),
          TextField(
            controller: _title,
            enabled: !_launching,
            decoration: const InputDecoration(
              labelText: 'Notification title (optional)',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _body,
            enabled: !_launching,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Notification body (optional)',
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: (_country == null || _launching) ? null : _launch,
            icon: _launching
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const AppIcon(GudgideIcon.send),
            label: Text(_launching ? 'Sending…' : 'Launch & notify'),
          ),
          const SizedBox(height: 16),
          Text(
            'Campaign stats',
            style: GudGideChromeText.sectionTitle(context),
          ),
          const SizedBox(height: 8),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_campaigns.isEmpty)
            const Text('No launch campaigns yet.')
          else ...[
            DropdownButtonFormField<String>(
              // ignore: deprecated_member_use
              value: _statsCampaignId != null &&
                      _campaigns.any((c) => '${c['id']}' == _statsCampaignId)
                  ? _statsCampaignId
                  : '${_campaigns.first['id']}',
              decoration: const InputDecoration(labelText: 'Campaign'),
              items: [
                for (final c in _campaigns)
                  DropdownMenuItem(
                    value: '${c['id']}',
                    child: Text(
                      '${c['destinationCountry'] ?? '?'} · '
                      '${c['title'] ?? c['id']}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (id) {
                if (id == null) return;
                _loadStats(id);
              },
            ),
            const SizedBox(height: 12),
            if (_stats != null) _StatsGrid(stats: _stats!),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _loading || _launching ? null : _refresh,
              icon: const AppIcon(GudgideIcon.refresh),
              label: const Text('Refresh'),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats});

  final Map<String, dynamic> stats;

  String _n(String key) => '${stats[key] ?? 0}';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget cell(String label, String value) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: Theme.of(context).textTheme.titleMedium),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final gap = 8.0;
        final half = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            SizedBox(
              width: half,
              child: cell('Members targeted', _n('members')),
            ),
            SizedBox(
              width: half,
              child: cell('In-app seen', _n('inAppSeen')),
            ),
            SizedBox(
              width: half,
              child: cell('In-app unseen', _n('inAppUnseen')),
            ),
            SizedBox(
              width: half,
              child: cell('Emails sent', _n('emailSent')),
            ),
            SizedBox(
              width: half,
              child: cell('Waitlist rows', _n('waitlist')),
            ),
            SizedBox(
              width: half,
              child: cell('Waitlist joined', _n('waitlistJoined')),
            ),
          ],
        );
      },
    );
  }
}
