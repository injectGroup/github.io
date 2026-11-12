import 'dart:async';

import 'package:collection/collection.dart';

import '/backend/schema/util/firestore_util.dart';
import '/backend/schema/util/schema_util.dart';

import 'index.dart';
import '/flutter_flow/flutter_flow_util.dart';

class PurchaseHistoryRecord extends FirestoreRecord {
  PurchaseHistoryRecord._(
    DocumentReference reference,
    Map<String, dynamic> data,
  ) : super(reference, data) {
    _initializeFields();
  }

  // "transaction_completed_on" field.
  DateTime? _transactionCompletedOn;
  DateTime? get transactionCompletedOn => _transactionCompletedOn;
  bool hasTransactionCompletedOn() => _transactionCompletedOn != null;

  // "service_photo" field.
  String? _servicePhoto;
  String get servicePhoto => _servicePhoto ?? '';
  bool hasServicePhoto() => _servicePhoto != null;

  // "service_name" field.
  String? _serviceName;
  String get serviceName => _serviceName ?? '';
  bool hasServiceName() => _serviceName != null;

  // "created_on" field.
  DateTime? _createdOn;
  DateTime? get createdOn => _createdOn;
  bool hasCreatedOn() => _createdOn != null;

  // "service_cost" field.
  double? _serviceCost;
  double get serviceCost => _serviceCost ?? 0.0;
  bool hasServiceCost() => _serviceCost != null;

  // "user" field.
  DocumentReference? _user;
  DocumentReference? get user => _user;
  bool hasUser() => _user != null;

  void _initializeFields() {
    _transactionCompletedOn =
        snapshotData['transaction_completed_on'] as DateTime?;
    _servicePhoto = snapshotData['service_photo'] as String?;
    _serviceName = snapshotData['service_name'] as String?;
    _createdOn = snapshotData['created_on'] as DateTime?;
    _serviceCost = castToType<double>(snapshotData['service_cost']);
    _user = snapshotData['user'] as DocumentReference?;
  }

  static CollectionReference get collection =>
      FirebaseFirestore.instance.collection('purchaseHistory');

  static Stream<PurchaseHistoryRecord> getDocument(DocumentReference ref) =>
      ref.snapshots().map((s) => PurchaseHistoryRecord.fromSnapshot(s));

  static Future<PurchaseHistoryRecord> getDocumentOnce(DocumentReference ref) =>
      ref.get().then((s) => PurchaseHistoryRecord.fromSnapshot(s));

  static PurchaseHistoryRecord fromSnapshot(DocumentSnapshot snapshot) =>
      PurchaseHistoryRecord._(
        snapshot.reference,
        mapFromFirestore(snapshot.data() as Map<String, dynamic>),
      );

  static PurchaseHistoryRecord getDocumentFromData(
    Map<String, dynamic> data,
    DocumentReference reference,
  ) =>
      PurchaseHistoryRecord._(reference, mapFromFirestore(data));

  @override
  String toString() =>
      'PurchaseHistoryRecord(reference: ${reference.path}, data: $snapshotData)';

  @override
  int get hashCode => reference.path.hashCode;

  @override
  bool operator ==(other) =>
      other is PurchaseHistoryRecord &&
      reference.path.hashCode == other.reference.path.hashCode;
}

Map<String, dynamic> createPurchaseHistoryRecordData({
  DateTime? transactionCompletedOn,
  String? servicePhoto,
  String? serviceName,
  DateTime? createdOn,
  double? serviceCost,
  DocumentReference? user,
}) {
  final firestoreData = mapToFirestore(
    <String, dynamic>{
      'transaction_completed_on': transactionCompletedOn,
      'service_photo': servicePhoto,
      'service_name': serviceName,
      'created_on': createdOn,
      'service_cost': serviceCost,
      'user': user,
    }.withoutNulls,
  );

  return firestoreData;
}

class PurchaseHistoryRecordDocumentEquality
    implements Equality<PurchaseHistoryRecord> {
  const PurchaseHistoryRecordDocumentEquality();

  @override
  bool equals(PurchaseHistoryRecord? e1, PurchaseHistoryRecord? e2) {
    return e1?.transactionCompletedOn == e2?.transactionCompletedOn &&
        e1?.servicePhoto == e2?.servicePhoto &&
        e1?.serviceName == e2?.serviceName &&
        e1?.createdOn == e2?.createdOn &&
        e1?.serviceCost == e2?.serviceCost &&
        e1?.user == e2?.user;
  }

  @override
  int hash(PurchaseHistoryRecord? e) => const ListEquality().hash([
        e?.transactionCompletedOn,
        e?.servicePhoto,
        e?.serviceName,
        e?.createdOn,
        e?.serviceCost,
        e?.user
      ]);

  @override
  bool isValidKey(Object? o) => o is PurchaseHistoryRecord;
}
