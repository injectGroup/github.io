import 'package:gudgide/services/partner_service.dart';

/// In-memory [PartnerClient] for widget tests: serves a fixed list and records
/// every write so tests can assert what the admin sent to the server.
class FakePartnerClient implements PartnerClient {
  FakePartnerClient(this.partners);

  final List<Partner> partners;
  final statusCalls = <(String, String, String?)>[];
  final noteCalls = <(String, String)>[];
  final saveCalls = <({String? partnerId, Map<String, dynamic> fields, bool dataVerified, bool complianceVerified})>[];
  final requestCalls = <(String, String?, String?, bool)>[];
  PartnerActionResult statusResult = const PartnerActionResult(ok: true);
  PartnerActionResult saveResult = const PartnerActionResult(ok: true);

  @override
  Stream<List<Partner>> watchPartners() => Stream.value(partners);

  @override
  Stream<List<PartnerActivity>> watchActivity(String partnerId) =>
      Stream.value(const []);

  @override
  Future<PartnerActionResult> save({
    String? partnerId,
    required Map<String, dynamic> fields,
    bool markDataVerified = false,
    bool markComplianceVerified = false,
  }) async {
    saveCalls.add((
      partnerId: partnerId,
      fields: fields,
      dataVerified: markDataVerified,
      complianceVerified: markComplianceVerified,
    ));
    return saveResult;
  }

  @override
  Future<PartnerActionResult> addNote(String partnerId, String text) async {
    noteCalls.add((partnerId, text));
    return const PartnerActionResult(ok: true);
  }

  @override
  Future<PartnerActionResult> setStatus(
    String partnerId,
    String status, {
    String? note,
  }) async {
    statusCalls.add((partnerId, status, note));
    return statusResult;
  }

  @override
  Future<PartnerActionResult> sendRequest(
    String partnerId, {
    String? contactEmail,
    String? message,
    bool preview = false,
  }) async {
    requestCalls.add((partnerId, contactEmail, message, preview));
    return PartnerActionResult(
      ok: true,
      data: {
        'preview': {'to': contactEmail, 'message': 'Standard message'},
      },
    );
  }

  @override
  Future<PartnerActionResult> testConnection(String partnerId) async =>
      const PartnerActionResult(ok: true, data: {'apiStatus': 'ok', 'detail': 'HTTP 200'});

  @override
  Future<PartnerActionResult> inviteUser(String partnerId, String email) async =>
      const PartnerActionResult(ok: true);
}
