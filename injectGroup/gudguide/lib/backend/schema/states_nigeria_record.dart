import 'dart:async';

import 'package:collection/collection.dart';

import '/backend/schema/util/firestore_util.dart';
import '/backend/schema/util/schema_util.dart';

import 'index.dart';
import '/flutter_flow/flutter_flow_util.dart';

class StatesNigeriaRecord extends FirestoreRecord {
  StatesNigeriaRecord._(
    DocumentReference reference,
    Map<String, dynamic> data,
  ) : super(reference, data) {
    _initializeFields();
  }

  // "states_nigeria" field.
  List<String>? _statesNigeria;
  List<String> get statesNigeria => _statesNigeria ?? const [];
  bool hasStatesNigeria() => _statesNigeria != null;

  // "STATES" field.
  String? _states;
  String get states => _states ?? '';
  bool hasStates() => _states != null;

  // "user" field.
  DocumentReference? _user;
  DocumentReference? get user => _user;
  bool hasUser() => _user != null;

  void _initializeFields() {
    _statesNigeria = getDataList(snapshotData['states_nigeria']);
    _states = snapshotData['STATES'] as String?;
    _user = snapshotData['user'] as DocumentReference?;
  }

  static CollectionReference get collection =>
      FirebaseFirestore.instance.collection('states_nigeria');

  static Stream<StatesNigeriaRecord> getDocument(DocumentReference ref) =>
      ref.snapshots().map((s) => StatesNigeriaRecord.fromSnapshot(s));

  static Future<StatesNigeriaRecord> getDocumentOnce(DocumentReference ref) =>
      ref.get().then((s) => StatesNigeriaRecord.fromSnapshot(s));

  static StatesNigeriaRecord fromSnapshot(DocumentSnapshot snapshot) =>
      StatesNigeriaRecord._(
        snapshot.reference,
        mapFromFirestore(snapshot.data() as Map<String, dynamic>),
      );

  static StatesNigeriaRecord getDocumentFromData(
    Map<String, dynamic> data,
    DocumentReference reference,
  ) =>
      StatesNigeriaRecord._(reference, mapFromFirestore(data));

  @override
  String toString() =>
      'StatesNigeriaRecord(reference: ${reference.path}, data: $snapshotData)';

  @override
  int get hashCode => reference.path.hashCode;

  @override
  bool operator ==(other) =>
      other is StatesNigeriaRecord &&
      reference.path.hashCode == other.reference.path.hashCode;
}

Map<String, dynamic> createStatesNigeriaRecordData({
  String? states,
  DocumentReference? user,
}) {
  final firestoreData = mapToFirestore(
    <String, dynamic>{
      'STATES': states,
      'user': user,
    }.withoutNulls,
  );

  return firestoreData;
}

class StatesNigeriaRecordDocumentEquality
    implements Equality<StatesNigeriaRecord> {
  const StatesNigeriaRecordDocumentEquality();

  @override
  bool equals(StatesNigeriaRecord? e1, StatesNigeriaRecord? e2) {
    const listEquality = ListEquality();
    return listEquality.equals(e1?.statesNigeria, e2?.statesNigeria) &&
        e1?.states == e2?.states &&
        e1?.user == e2?.user;
  }

  @override
  int hash(StatesNigeriaRecord? e) =>
      const ListEquality().hash([e?.statesNigeria, e?.states, e?.user]);

  @override
  bool isValidKey(Object? o) => o is StatesNigeriaRecord;
}
