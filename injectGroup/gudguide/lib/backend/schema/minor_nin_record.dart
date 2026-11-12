import 'dart:async';

import 'package:collection/collection.dart';

import '/backend/schema/util/firestore_util.dart';
import '/backend/schema/util/schema_util.dart';

import 'index.dart';
import '/flutter_flow/flutter_flow_util.dart';

class MinorNinRecord extends FirestoreRecord {
  MinorNinRecord._(
    DocumentReference reference,
    Map<String, dynamic> data,
  ) : super(reference, data) {
    _initializeFields();
  }

  // "owner" field.
  DocumentReference? _owner;
  DocumentReference? get owner => _owner;
  bool hasOwner() => _owner != null;

  // "created_at" field.
  DateTime? _createdAt;
  DateTime? get createdAt => _createdAt;
  bool hasCreatedAt() => _createdAt != null;

  // "modified_at" field.
  DateTime? _modifiedAt;
  DateTime? get modifiedAt => _modifiedAt;
  bool hasModifiedAt() => _modifiedAt != null;

  // "archived" field.
  bool? _archived;
  bool get archived => _archived ?? false;
  bool hasArchived() => _archived != null;

  // "default_address" field.
  bool? _defaultAddress;
  bool get defaultAddress => _defaultAddress ?? false;
  bool hasDefaultAddress() => _defaultAddress != null;

  // "yesNin" field.
  bool? _yesNin;
  bool get yesNin => _yesNin ?? false;
  bool hasYesNin() => _yesNin != null;

  // "noNin" field.
  bool? _noNin;
  bool get noNin => _noNin ?? false;
  bool hasNoNin() => _noNin != null;

  // "servicePricesRef" field.
  DocumentReference? _servicePricesRef;
  DocumentReference? get servicePricesRef => _servicePricesRef;
  bool hasServicePricesRef() => _servicePricesRef != null;

  // "user" field.
  DocumentReference? _user;
  DocumentReference? get user => _user;
  bool hasUser() => _user != null;

  void _initializeFields() {
    _owner = snapshotData['owner'] as DocumentReference?;
    _createdAt = snapshotData['created_at'] as DateTime?;
    _modifiedAt = snapshotData['modified_at'] as DateTime?;
    _archived = snapshotData['archived'] as bool?;
    _defaultAddress = snapshotData['default_address'] as bool?;
    _yesNin = snapshotData['yesNin'] as bool?;
    _noNin = snapshotData['noNin'] as bool?;
    _servicePricesRef = snapshotData['servicePricesRef'] as DocumentReference?;
    _user = snapshotData['user'] as DocumentReference?;
  }

  static CollectionReference get collection =>
      FirebaseFirestore.instance.collection('minorNin');

  static Stream<MinorNinRecord> getDocument(DocumentReference ref) =>
      ref.snapshots().map((s) => MinorNinRecord.fromSnapshot(s));

  static Future<MinorNinRecord> getDocumentOnce(DocumentReference ref) =>
      ref.get().then((s) => MinorNinRecord.fromSnapshot(s));

  static MinorNinRecord fromSnapshot(DocumentSnapshot snapshot) =>
      MinorNinRecord._(
        snapshot.reference,
        mapFromFirestore(snapshot.data() as Map<String, dynamic>),
      );

  static MinorNinRecord getDocumentFromData(
    Map<String, dynamic> data,
    DocumentReference reference,
  ) =>
      MinorNinRecord._(reference, mapFromFirestore(data));

  @override
  String toString() =>
      'MinorNinRecord(reference: ${reference.path}, data: $snapshotData)';

  @override
  int get hashCode => reference.path.hashCode;

  @override
  bool operator ==(other) =>
      other is MinorNinRecord &&
      reference.path.hashCode == other.reference.path.hashCode;
}

Map<String, dynamic> createMinorNinRecordData({
  DocumentReference? owner,
  DateTime? createdAt,
  DateTime? modifiedAt,
  bool? archived,
  bool? defaultAddress,
  bool? yesNin,
  bool? noNin,
  DocumentReference? servicePricesRef,
  DocumentReference? user,
}) {
  final firestoreData = mapToFirestore(
    <String, dynamic>{
      'owner': owner,
      'created_at': createdAt,
      'modified_at': modifiedAt,
      'archived': archived,
      'default_address': defaultAddress,
      'yesNin': yesNin,
      'noNin': noNin,
      'servicePricesRef': servicePricesRef,
      'user': user,
    }.withoutNulls,
  );

  return firestoreData;
}

class MinorNinRecordDocumentEquality implements Equality<MinorNinRecord> {
  const MinorNinRecordDocumentEquality();

  @override
  bool equals(MinorNinRecord? e1, MinorNinRecord? e2) {
    return e1?.owner == e2?.owner &&
        e1?.createdAt == e2?.createdAt &&
        e1?.modifiedAt == e2?.modifiedAt &&
        e1?.archived == e2?.archived &&
        e1?.defaultAddress == e2?.defaultAddress &&
        e1?.yesNin == e2?.yesNin &&
        e1?.noNin == e2?.noNin &&
        e1?.servicePricesRef == e2?.servicePricesRef &&
        e1?.user == e2?.user;
  }

  @override
  int hash(MinorNinRecord? e) => const ListEquality().hash([
        e?.owner,
        e?.createdAt,
        e?.modifiedAt,
        e?.archived,
        e?.defaultAddress,
        e?.yesNin,
        e?.noNin,
        e?.servicePricesRef,
        e?.user
      ]);

  @override
  bool isValidKey(Object? o) => o is MinorNinRecord;
}
