import 'dart:async';

import 'package:collection/collection.dart';

import '/backend/schema/util/firestore_util.dart';
import '/backend/schema/util/schema_util.dart';

import 'index.dart';
import '/flutter_flow/flutter_flow_util.dart';

class TitleDropdownRecord extends FirestoreRecord {
  TitleDropdownRecord._(
    DocumentReference reference,
    Map<String, dynamic> data,
  ) : super(reference, data) {
    _initializeFields();
  }

  // "title_dropdown" field.
  String? _titleDropdown;
  String get titleDropdown => _titleDropdown ?? '';
  bool hasTitleDropdown() => _titleDropdown != null;

  // "users" field.
  List<DocumentReference>? _users;
  List<DocumentReference> get users => _users ?? const [];
  bool hasUsers() => _users != null;

  void _initializeFields() {
    _titleDropdown = snapshotData['title_dropdown'] as String?;
    _users = getDataList(snapshotData['users']);
  }

  static CollectionReference get collection =>
      FirebaseFirestore.instance.collection('titleDropdown');

  static Stream<TitleDropdownRecord> getDocument(DocumentReference ref) =>
      ref.snapshots().map((s) => TitleDropdownRecord.fromSnapshot(s));

  static Future<TitleDropdownRecord> getDocumentOnce(DocumentReference ref) =>
      ref.get().then((s) => TitleDropdownRecord.fromSnapshot(s));

  static TitleDropdownRecord fromSnapshot(DocumentSnapshot snapshot) =>
      TitleDropdownRecord._(
        snapshot.reference,
        mapFromFirestore(snapshot.data() as Map<String, dynamic>),
      );

  static TitleDropdownRecord getDocumentFromData(
    Map<String, dynamic> data,
    DocumentReference reference,
  ) =>
      TitleDropdownRecord._(reference, mapFromFirestore(data));

  @override
  String toString() =>
      'TitleDropdownRecord(reference: ${reference.path}, data: $snapshotData)';

  @override
  int get hashCode => reference.path.hashCode;

  @override
  bool operator ==(other) =>
      other is TitleDropdownRecord &&
      reference.path.hashCode == other.reference.path.hashCode;
}

Map<String, dynamic> createTitleDropdownRecordData({
  String? titleDropdown,
}) {
  final firestoreData = mapToFirestore(
    <String, dynamic>{
      'title_dropdown': titleDropdown,
    }.withoutNulls,
  );

  return firestoreData;
}

class TitleDropdownRecordDocumentEquality
    implements Equality<TitleDropdownRecord> {
  const TitleDropdownRecordDocumentEquality();

  @override
  bool equals(TitleDropdownRecord? e1, TitleDropdownRecord? e2) {
    const listEquality = ListEquality();
    return e1?.titleDropdown == e2?.titleDropdown &&
        listEquality.equals(e1?.users, e2?.users);
  }

  @override
  int hash(TitleDropdownRecord? e) =>
      const ListEquality().hash([e?.titleDropdown, e?.users]);

  @override
  bool isValidKey(Object? o) => o is TitleDropdownRecord;
}
