import 'dart:async';

import 'package:collection/collection.dart';

import '/backend/schema/util/firestore_util.dart';
import '/backend/schema/util/schema_util.dart';

import 'index.dart';
import '/flutter_flow/flutter_flow_util.dart';

class LocalGovernmentNigeriaRecord extends FirestoreRecord {
  LocalGovernmentNigeriaRecord._(
    DocumentReference reference,
    Map<String, dynamic> data,
  ) : super(reference, data) {
    _initializeFields();
  }

  // "LGA" field.
  String? _lga;
  String get lga => _lga ?? '';
  bool hasLga() => _lga != null;

  // "user" field.
  DocumentReference? _user;
  DocumentReference? get user => _user;
  bool hasUser() => _user != null;

  void _initializeFields() {
    _lga = snapshotData['LGA'] as String?;
    _user = snapshotData['user'] as DocumentReference?;
  }

  static CollectionReference get collection =>
      FirebaseFirestore.instance.collection('local_government_nigeria');

  static Stream<LocalGovernmentNigeriaRecord> getDocument(
          DocumentReference ref) =>
      ref.snapshots().map((s) => LocalGovernmentNigeriaRecord.fromSnapshot(s));

  static Future<LocalGovernmentNigeriaRecord> getDocumentOnce(
          DocumentReference ref) =>
      ref.get().then((s) => LocalGovernmentNigeriaRecord.fromSnapshot(s));

  static LocalGovernmentNigeriaRecord fromSnapshot(DocumentSnapshot snapshot) =>
      LocalGovernmentNigeriaRecord._(
        snapshot.reference,
        mapFromFirestore(snapshot.data() as Map<String, dynamic>),
      );

  static LocalGovernmentNigeriaRecord getDocumentFromData(
    Map<String, dynamic> data,
    DocumentReference reference,
  ) =>
      LocalGovernmentNigeriaRecord._(reference, mapFromFirestore(data));

  @override
  String toString() =>
      'LocalGovernmentNigeriaRecord(reference: ${reference.path}, data: $snapshotData)';

  @override
  int get hashCode => reference.path.hashCode;

  @override
  bool operator ==(other) =>
      other is LocalGovernmentNigeriaRecord &&
      reference.path.hashCode == other.reference.path.hashCode;
}

Map<String, dynamic> createLocalGovernmentNigeriaRecordData({
  String? lga,
  DocumentReference? user,
}) {
  final firestoreData = mapToFirestore(
    <String, dynamic>{
      'LGA': lga,
      'user': user,
    }.withoutNulls,
  );

  return firestoreData;
}

class LocalGovernmentNigeriaRecordDocumentEquality
    implements Equality<LocalGovernmentNigeriaRecord> {
  const LocalGovernmentNigeriaRecordDocumentEquality();

  @override
  bool equals(
      LocalGovernmentNigeriaRecord? e1, LocalGovernmentNigeriaRecord? e2) {
    return e1?.lga == e2?.lga && e1?.user == e2?.user;
  }

  @override
  int hash(LocalGovernmentNigeriaRecord? e) =>
      const ListEquality().hash([e?.lga, e?.user]);

  @override
  bool isValidKey(Object? o) => o is LocalGovernmentNigeriaRecord;
}
