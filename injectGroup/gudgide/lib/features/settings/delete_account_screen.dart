import 'package:cloud_functions/cloud_functions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/deletion_survey.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/core/phone_dial.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/settings/auth_error_messages.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

/// Full-screen confirm + password re-auth before scheduling account deletion.
///
/// Why: UK GDPR / ISO flow requires verified intent (not a stolen unlocked
/// session) and transparent copy about the 30-day grace + anonymization. It
/// also asks why the member is leaving and how the team should follow up
/// (a call by default, or email), so a leaving member is never missed.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({
    super.key,
    required this.session,
    this.auth,
  });

  final SessionState session;
  final AuthService? auth;

  /// Returns true when deletion was scheduled and the caller should sign out.
  static Future<bool> open(
    BuildContext context, {
    required SessionState session,
    AuthService? auth,
  }) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DeleteAccountScreen(
          session: session,
          auth: auth,
        ),
      ),
    );
    return result == true;
  }

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _passwordController = TextEditingController();
  final _detailController = TextEditingController();
  final _phoneController = TextEditingController();
  late final AuthService _auth = widget.auth ?? AuthService();
  late final String _phoneOnFile = phoneOnFile(
    widget.session.profile,
    widget.session.corridor,
  );
  late PhoneDialCode _dial = PhoneDialCode.fromCorridor(
    widget.session.corridor,
  );
  DeletionReason? _reason;
  DeletionContactPreference _contact = DeletionContactPreference.phone;
  bool _hasComplaint = false;
  bool _submitting = false;
  bool _obscure = true;
  String? _error;

  /// Set when the server could not use the profile number (e.g. a legacy
  /// format), so the member is asked for a fresh one instead of being stuck.
  bool _profilePhoneRejected = false;

  /// Why: the team can only call a number we hold, so ask when none is on file.
  bool get _needsPhone =>
      _contact == DeletionContactPreference.phone &&
      (_phoneOnFile.isEmpty || _profilePhoneRejected);

  bool get _contactReady =>
      !_needsPhone ||
      InputValidators.phoneNational(_phoneController.text, _dial).isOk;

  bool get _canSubmit =>
      !_submitting &&
      _reason != null &&
      _contactReady &&
      _passwordController.text.isNotEmpty;

  static const _transparencyCopy =
      'When you delete your account, your personal information, uploaded '
      'documents, and login details will be permanently erased after a 30-day '
      'grace period. To preserve the flow of community conversations, your past '
      'group chat messages and timeline milestones will remain visible but will '
      'be permanently anonymized and detached from your identity.';

  @override
  void dispose() {
    _passwordController.dispose();
    _detailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (!_canSubmit) return;
    final password = _passwordController.text;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await _auth.requestAccountDeletion(
        session: widget.session,
        password: password,
        survey: DeletionSurvey(
          reason: _reason!,
          detail: _detailController.text,
          contactPreference: _contact,
          hasComplaint: _hasComplaint,
          phone: _needsPhone
              ? PhoneDialCode.compose(_dial, _phoneController.text)
              : '',
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      final phoneRejected = e.message == 'phone_required';
      final surveyRequired = e.message == 'survey_required';
      setState(() {
        _submitting = false;
        _profilePhoneRejected = phoneRejected;
        _error = phoneRejected
            ? 'We could not use the number on your profile. Add a number '
                'below or choose email.'
            : surveyRequired
                ? 'Please tell us why you are leaving before deleting.'
                : _friendlyError(e);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = _friendlyError(e);
      });
    }
  }

  String _friendlyError(Object e) {
    final info = describeAuthError(e);
    return info.target == AuthErrorTarget.general &&
            info.message == 'Something went wrong. Please try again.'
        ? 'Could not schedule deletion. Please try again.'
        : info.message;
  }

  List<Widget> _surveySection(BuildContext context) {
    final theme = Theme.of(context);
    final tail = phoneTail(_phoneOnFile);
    final followUpCopy = switch (_contact) {
      DeletionContactPreference.email =>
        'A member of the gudgide team will email you instead of calling.',
      DeletionContactPreference.phone when _needsPhone =>
        'A member of the gudgide team will call you. Add the number to call.',
      DeletionContactPreference.phone =>
        'A member of the gudgide team will call you on the number ending '
            '$tail from your profile.',
    };

    return [
      Text('Before you go', style: theme.textTheme.titleMedium),
      const SizedBox(height: 4),
      Text(
        'Tell us why you are leaving. It helps us improve.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 8),
      RadioGroup<DeletionReason>(
        groupValue: _reason,
        onChanged: (value) {
          if (_submitting) return;
          setState(() => _reason = value);
        },
        child: Column(
          children: [
            for (final reason in DeletionReason.values)
              RadioListTile<DeletionReason>(
                value: reason,
                enabled: !_submitting,
                contentPadding: EdgeInsets.zero,
                title: Text(reason.label),
              ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      TextField(
        controller: _detailController,
        enabled: !_submitting,
        maxLength: 1000,
        maxLines: 3,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          labelText: 'Anything else you would like to tell us? (optional)',
          alignLabelWithHint: true,
        ),
      ),
      const SizedBox(height: 8),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: _hasComplaint,
        onChanged: _submitting
            ? null
            : (value) => setState(() => _hasComplaint = value == true),
        title: const Text('This includes a complaint'),
        subtitle: Text(
          'Turn this on if you are leaving because of a problem you want '
          'staff to treat as a complaint. Otherwise this is a normal '
          'deletion request.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        controlAffinity: ListTileControlAffinity.leading,
      ),
      const SizedBox(height: 20),
      Text('How should we follow up?', style: theme.textTheme.titleMedium),
      const SizedBox(height: 8),
      SegmentedButton<DeletionContactPreference>(
        segments: const [
          ButtonSegment(
            value: DeletionContactPreference.phone,
            label: Text('Call me'),
          ),
          ButtonSegment(
            value: DeletionContactPreference.email,
            label: Text('Email me'),
          ),
        ],
        selected: {_contact},
        onSelectionChanged: _submitting
            ? null
            : (selection) => setState(() => _contact = selection.first),
      ),
      const SizedBox(height: 8),
      Text(
        followUpCopy,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      if (_needsPhone) ...[
        const SizedBox(height: 12),
        SegmentedButton<PhoneDialCode>(
          segments: [
            for (final dial in PhoneDialCode.values)
              ButtonSegment(value: dial, label: Text('${dial.flag} ${dial.code}')),
          ],
          selected: {_dial},
          onSelectionChanged: _submitting
              ? null
              : (selection) => setState(() => _dial = selection.first),
        ),
        const SizedBox(height: 8),
        ValidatedTextField(
          controller: _phoneController,
          label: 'Phone number (${_dial.code})',
          validator: (raw) => InputValidators.phoneNational(raw, _dial),
          keyboardType: TextInputType.phone,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          autofillHints: const [AutofillHints.telephoneNumberNational],
          enabled: !_submitting,
          maxLength: InputValidators.phoneNationalLength,
          onChanged: (_) => setState(() {}),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final email = widget.session.profile.email;

    return Scaffold(
      appBar: AppBar(title: const Text('Delete account')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Text(
              'This starts a 30-day grace period',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(
              _transparencyCopy,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.45,
                  ),
            ),
            const SizedBox(height: 20),
            Text(
              'Log back in any time within 30 days to cancel. After that, '
              'deletion cannot be undone.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 28),
            ..._surveySection(context),
            const SizedBox(height: 28),
            if (email.isNotEmpty)
              Text(
                'Re-enter the password for $email',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            if (email.isEmpty)
              Text(
                'Re-enter your password',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            const SizedBox(height: 8),
            ValidatedTextField(
              controller: _passwordController,
              label: 'Password',
              validator: InputValidators.currentPassword,
              obscureText: _obscure,
              autocorrect: false,
              enableSuggestions: false,
              enabled: !_submitting,
              keyboardType: TextInputType.text,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.done,
              errorOverride: _error,
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _confirm(),
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Show password' : 'Hide password',
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: AppIcon(
                  _obscure ? GudgideIcon.visibilityOn : GudgideIcon.visibilityOff,
                ),
              ),
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _canSubmit ? _confirm : null,
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
                minimumSize: const Size.fromHeight(48),
              ),
              child: _submitting
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: scheme.onError,
                      ),
                    )
                  : const Text('Delete my account'),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _submitting
                  ? null
                  : () => Navigator.of(context).pop(false),
              child: const Text('Keep my account'),
            ),
          ],
        ),
      ),
    );
  }
}
