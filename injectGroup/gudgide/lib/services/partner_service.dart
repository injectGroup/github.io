import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

/// Partner CRM for the admin dashboard.
///
/// Reads come straight from Firestore (`partners`, staff-only by rules); every
/// write goes through a callable so the server can enforce who may do what and
/// keep the activity log honest. Partner records never hold secrets.
abstract class PartnerClient {
  Stream<List<Partner>> watchPartners();
  Stream<List<PartnerActivity>> watchActivity(String partnerId);

  /// Creates a partner when [partnerId] is null, otherwise edits it.
  Future<PartnerActionResult> save({
    String? partnerId,
    required Map<String, dynamic> fields,
    bool markDataVerified = false,
    bool markComplianceVerified = false,
  });
  Future<PartnerActionResult> addNote(String partnerId, String text);
  Future<PartnerActionResult> setStatus(
    String partnerId,
    String status, {
    String? note,
  });

  /// With [preview] true nothing is sent; the result's `data` holds
  /// `to`, `subject` and `text`.
  Future<PartnerActionResult> sendRequest(
    String partnerId, {
    String? contactEmail,
    String? message,
    bool preview = false,
  });
  Future<PartnerActionResult> testConnection(String partnerId);
  Future<PartnerActionResult> inviteUser(String partnerId, String email);
}

class PartnerService implements PartnerClient {
  PartnerService({FirebaseFunctions? functions, FirebaseFirestore? firestore})
    : _functions = functions ?? FirebaseFunctions.instance,
      _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFunctions _functions;
  final FirebaseFirestore _db;

  @override
  Stream<List<Partner>> watchPartners({int limit = 300}) {
    return _db
        .collection('partners')
        .orderBy('updatedAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => [
            for (final doc in snap.docs) Partner.fromMap(doc.id, doc.data()),
          ],
        );
  }

  @override
  Stream<List<PartnerActivity>> watchActivity(String partnerId, {int limit = 50}) {
    return _db
        .collection('partners')
        .doc(partnerId)
        .collection('activity')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => [
            for (final doc in snap.docs) PartnerActivity.fromMap(doc.id, doc.data()),
          ],
        );
  }

  @override
  Future<PartnerActionResult> save({
    String? partnerId,
    required Map<String, dynamic> fields,
    bool markDataVerified = false,
    bool markComplianceVerified = false,
  }) {
    return _call('partnerUpsert', {
      'partnerId': ?partnerId,
      'fields': fields,
      if (markDataVerified) 'markDataVerified': true,
      if (markComplianceVerified) 'markComplianceVerified': true,
    });
  }

  @override
  Future<PartnerActionResult> addNote(String partnerId, String text) =>
      _call('partnerAddNote', {'partnerId': partnerId, 'text': text});

  @override
  Future<PartnerActionResult> setStatus(
    String partnerId,
    String status, {
    String? note,
  }) {
    return _call('partnerSetStatus', {
      'partnerId': partnerId,
      'status': status,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    });
  }

  @override
  Future<PartnerActionResult> sendRequest(
    String partnerId, {
    String? contactEmail,
    String? message,
    bool preview = false,
  }) {
    return _call('partnerSendRequest', {
      'partnerId': partnerId,
      if (contactEmail != null && contactEmail.isNotEmpty) 'contactEmail': contactEmail,
      if (message != null && message.trim().isNotEmpty) 'message': message.trim(),
      if (preview) 'preview': true,
    });
  }

  @override
  Future<PartnerActionResult> testConnection(String partnerId) =>
      _call('partnerTestConnection', {'partnerId': partnerId});

  @override
  Future<PartnerActionResult> inviteUser(String partnerId, String email) =>
      _call('partnerInviteUser', {'partnerId': partnerId, 'email': email});

  Future<PartnerActionResult> _call(String name, Map<String, dynamic> payload) async {
    try {
      final response = await _functions.httpsCallable(name).call(payload);
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return PartnerActionResult(ok: data['ok'] != false, data: data);
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) debugPrint('$name failed: ${e.code} ${e.message}');
      return PartnerActionResult(ok: false, message: _explain(e));
    } catch (e) {
      if (kDebugMode) debugPrint('$name failed: $e');
      return const PartnerActionResult(
        ok: false,
        message: 'Something went wrong. Try again.',
      );
    }
  }

  /// The server's message plus any list it attached (activation checklist,
  /// validation errors) so staff see exactly what to fix.
  static String _explain(FirebaseFunctionsException e) {
    final base = e.message ?? e.code;
    final details = e.details;
    if (details is List && details.isNotEmpty) {
      return '$base:\n${details.map((d) => '• $d').join('\n')}';
    }
    return base;
  }
}

class PartnerActionResult {
  const PartnerActionResult({
    required this.ok,
    this.message,
    this.data = const {},
  });

  final bool ok;
  final String? message;
  final Map<String, dynamic> data;
}

class PartnerContact {
  const PartnerContact({this.name = '', this.role = '', this.email = '', this.phone = ''});

  final String name;
  final String role;
  final String email;
  final String phone;

  factory PartnerContact.fromMap(Map<String, dynamic> m) => PartnerContact(
    name: _text(m['name']),
    role: _text(m['role']),
    email: _text(m['email']),
    phone: _text(m['phone']),
  );

  Map<String, dynamic> toMap() => {
    'name': name,
    'role': role,
    'email': email,
    'phone': phone,
  };
}

class PartnerLink {
  const PartnerLink({this.label = '', required this.url, this.kind = 'other'});

  final String label;
  final String url;
  final String kind;

  factory PartnerLink.fromMap(Map<String, dynamic> m) => PartnerLink(
    label: _text(m['label']),
    url: _text(m['url']),
    kind: _text(m['kind']).isEmpty ? 'other' : _text(m['kind']),
  );

  Map<String, dynamic> toMap() => {'label': label, 'url': url, 'kind': kind};
}

class ActivationCheck {
  const ActivationCheck({required this.key, required this.label, required this.ok});

  final String key;
  final String label;
  final bool ok;
}

class Partner {
  const Partner({
    required this.id,
    required this.name,
    required this.status,
    this.legalName = '',
    this.description = '',
    this.category = 'other',
    this.relationship = 'partner',
    this.corridor = 'BOTH',
    this.hubs = const [],
    this.nextAction = '',
    this.nextActionAt,
    this.lastContactedAt,
    this.lastOutreachAt,
    this.statusChangedAt,
    this.updatedAt,
    this.dataVerified = false,
    this.contacts = const [],
    this.links = const [],
    this.regulator = '',
    this.regulatorNumber = '',
    this.complianceSource = '',
    this.complianceVerifiedAt,
    this.agreementType = 'none',
    this.agreementSignedAt,
    this.agreementExpiresAt,
    this.agreementDocumentUrl = '',
    this.commercialSummary = '',
    this.integrationMode = 'none',
    this.apiHosts = const [],
    this.healthUrl = '',
    this.secretRef = '',
    this.apiStatus = 'not_started',
    this.lastCheckAt,
    this.lastCheckDetail = '',
    this.publicEnabled = false,
    this.publicBlurb = '',
    this.publicArea = '',
    this.publicHub = '',
    this.citeDomains = const [],
    this.mayPushRules = false,
    this.checklist = const [],
  });

  final String id;
  final String name;
  final String status;
  final String legalName;
  final String description;
  final String category;
  final String relationship;
  final String corridor;
  final List<String> hubs;
  final String nextAction;
  final DateTime? nextActionAt;
  final DateTime? lastContactedAt;
  final DateTime? lastOutreachAt;
  final DateTime? statusChangedAt;
  final DateTime? updatedAt;
  final bool dataVerified;
  final List<PartnerContact> contacts;
  final List<PartnerLink> links;
  final String regulator;
  final String regulatorNumber;
  final String complianceSource;
  final DateTime? complianceVerifiedAt;
  final String agreementType;
  final DateTime? agreementSignedAt;
  final DateTime? agreementExpiresAt;
  final String agreementDocumentUrl;
  final String commercialSummary;
  final String integrationMode;
  final List<String> apiHosts;
  final String healthUrl;
  final String secretRef;
  final String apiStatus;
  final DateTime? lastCheckAt;
  final String lastCheckDetail;
  final bool publicEnabled;
  final String publicBlurb;
  final String publicArea;
  final String publicHub;
  final List<String> citeDomains;
  final bool mayPushRules;

  /// Computed by the server on every save; empty until the first save.
  final List<ActivationCheck> checklist;

  bool get isLive => status == 'active';

  /// A follow-up date in the past on a partner still being worked.
  bool nextActionOverdue(DateTime now) =>
      nextActionAt != null &&
      nextActionAt!.isBefore(now) &&
      !const {'active', 'ended', 'declined'}.contains(status);

  factory Partner.fromMap(String id, Map<String, dynamic> data) {
    Map<String, dynamic> section(String key) =>
        data[key] is Map ? Map<String, dynamic>.from(data[key] as Map) : const {};
    List<Map<String, dynamic>> rows(dynamic v) => v is List
        ? [for (final e in v) if (e is Map) Map<String, dynamic>.from(e)]
        : const [];
    List<String> strings(dynamic v) =>
        v is List ? [for (final e in v) _text(e)].where((e) => e.isNotEmpty).toList() : const [];

    final compliance = section('compliance');
    final agreement = section('agreement');
    final integration = section('integration');
    final publicProfile = section('publicProfile');
    final aiAccess = section('aiAccess');

    return Partner(
      id: id,
      name: _text(data['name']).isEmpty ? id : _text(data['name']),
      status: _text(data['status']).isEmpty ? 'prospect' : _text(data['status']),
      legalName: _text(data['legalName']),
      description: _text(data['description']),
      category: _text(data['category']).isEmpty ? 'other' : _text(data['category']),
      relationship: _text(data['relationship']).isEmpty ? 'partner' : _text(data['relationship']),
      corridor: _text(data['corridor']).isEmpty ? 'BOTH' : _text(data['corridor']),
      hubs: strings(data['hubs']),
      nextAction: _text(data['nextAction']),
      nextActionAt: _date(data['nextActionAt']),
      lastContactedAt: _date(data['lastContactedAt']),
      lastOutreachAt: _date(data['lastOutreachAt']),
      statusChangedAt: _date(data['statusChangedAt']),
      updatedAt: _date(data['updatedAt']),
      dataVerified: data['dataVerified'] == true,
      contacts: rows(data['contacts']).map(PartnerContact.fromMap).toList(),
      links: rows(data['links']).map(PartnerLink.fromMap).toList(),
      regulator: _text(compliance['regulator']),
      regulatorNumber: _text(compliance['regulatorNumber']),
      complianceSource: _text(compliance['source']),
      complianceVerifiedAt: _date(compliance['verifiedAt']),
      agreementType: _text(agreement['type']).isEmpty ? 'none' : _text(agreement['type']),
      agreementSignedAt: _date(agreement['signedAt']),
      agreementExpiresAt: _date(agreement['expiresAt']),
      agreementDocumentUrl: _text(agreement['documentUrl']),
      commercialSummary: _text(agreement['commercialSummary']),
      integrationMode: _text(integration['mode']).isEmpty ? 'none' : _text(integration['mode']),
      apiHosts: strings(integration['apiHosts']),
      healthUrl: _text(integration['healthUrl']),
      secretRef: _text(integration['secretRef']),
      apiStatus: _text(integration['apiStatus']).isEmpty
          ? 'not_started'
          : _text(integration['apiStatus']),
      lastCheckAt: _date(integration['lastCheckAt']),
      lastCheckDetail: _text(integration['lastCheckDetail']),
      publicEnabled: publicProfile['enabled'] == true,
      publicBlurb: _text(publicProfile['blurb']),
      publicArea: _text(publicProfile['area']),
      publicHub: _text(publicProfile['hub']),
      citeDomains: strings(aiAccess['citeDomains']),
      mayPushRules: aiAccess['mayPushRules'] == true,
      checklist: [
        for (final row in rows(data['activationChecklist']))
          ActivationCheck(
            key: _text(row['key']),
            label: _text(row['label']),
            ok: row['ok'] == true,
          ),
      ],
    );
  }
}

class PartnerActivity {
  const PartnerActivity({
    required this.id,
    required this.type,
    this.text = '',
    this.from,
    this.to,
    this.by = '',
    this.createdAt,
  });

  final String id;
  final String type;
  final String text;
  final String? from;
  final String? to;
  final String by;
  final DateTime? createdAt;

  factory PartnerActivity.fromMap(String id, Map<String, dynamic> data) =>
      PartnerActivity(
        id: id,
        type: _text(data['type']),
        text: _text(data['text']),
        from: _text(data['from']).isEmpty ? null : _text(data['from']),
        to: _text(data['to']).isEmpty ? null : _text(data['to']),
        by: _text(data['by']),
        createdAt: _date(data['createdAt']),
      );
}

String _text(dynamic v) => v?.toString().trim() ?? '';

/// Firestore timestamps, or the ISO strings the server stores for agreement dates.
DateTime? _date(dynamic v) {
  if (v is Timestamp) return v.toDate();
  if (v is String && v.isNotEmpty) return DateTime.tryParse(v);
  return null;
}
