import 'dart:async';

import 'package:collection/collection.dart';

import '/backend/schema/util/firestore_util.dart';
import '/backend/schema/util/schema_util.dart';

import 'index.dart';
import '/flutter_flow/flutter_flow_util.dart';

class CartRecord extends FirestoreRecord {
  CartRecord._(
    DocumentReference reference,
    Map<String, dynamic> data,
  ) : super(reference, data) {
    _initializeFields();
  }

  // "itemCount" field.
  int? _itemCount;
  int get itemCount => _itemCount ?? 0;
  bool hasItemCount() => _itemCount != null;

  // "cartActive" field.
  bool? _cartActive;
  bool get cartActive => _cartActive ?? false;
  bool hasCartActive() => _cartActive != null;

  // "subTotal" field.
  double? _subTotal;
  double get subTotal => _subTotal ?? 0.0;
  bool hasSubTotal() => _subTotal != null;

  // "cartItems" field.
  DocumentReference? _cartItems;
  DocumentReference? get cartItems => _cartItems;
  bool hasCartItems() => _cartItems != null;

  // "vat" field.
  double? _vat;
  double get vat => _vat ?? 0.0;
  bool hasVat() => _vat != null;

  // "servicePhoto" field.
  String? _servicePhoto;
  String get servicePhoto => _servicePhoto ?? '';
  bool hasServicePhoto() => _servicePhoto != null;

  // "servicePricesRef" field.
  DocumentReference? _servicePricesRef;
  DocumentReference? get servicePricesRef => _servicePricesRef;
  bool hasServicePricesRef() => _servicePricesRef != null;

  // "user" field.
  DocumentReference? _user;
  DocumentReference? get user => _user;
  bool hasUser() => _user != null;

  void _initializeFields() {
    _itemCount = castToType<int>(snapshotData['itemCount']);
    _cartActive = snapshotData['cartActive'] as bool?;
    _subTotal = castToType<double>(snapshotData['subTotal']);
    _cartItems = snapshotData['cartItems'] as DocumentReference?;
    _vat = castToType<double>(snapshotData['vat']);
    _servicePhoto = snapshotData['servicePhoto'] as String?;
    _servicePricesRef = snapshotData['servicePricesRef'] as DocumentReference?;
    _user = snapshotData['user'] as DocumentReference?;
  }

  static CollectionReference get collection =>
      FirebaseFirestore.instance.collection('cart');

  static Stream<CartRecord> getDocument(DocumentReference ref) =>
      ref.snapshots().map((s) => CartRecord.fromSnapshot(s));

  static Future<CartRecord> getDocumentOnce(DocumentReference ref) =>
      ref.get().then((s) => CartRecord.fromSnapshot(s));

  static CartRecord fromSnapshot(DocumentSnapshot snapshot) => CartRecord._(
        snapshot.reference,
        mapFromFirestore(snapshot.data() as Map<String, dynamic>),
      );

  static CartRecord getDocumentFromData(
    Map<String, dynamic> data,
    DocumentReference reference,
  ) =>
      CartRecord._(reference, mapFromFirestore(data));

  @override
  String toString() =>
      'CartRecord(reference: ${reference.path}, data: $snapshotData)';

  @override
  int get hashCode => reference.path.hashCode;

  @override
  bool operator ==(other) =>
      other is CartRecord &&
      reference.path.hashCode == other.reference.path.hashCode;
}

Map<String, dynamic> createCartRecordData({
  int? itemCount,
  bool? cartActive,
  double? subTotal,
  DocumentReference? cartItems,
  double? vat,
  String? servicePhoto,
  DocumentReference? servicePricesRef,
  DocumentReference? user,
}) {
  final firestoreData = mapToFirestore(
    <String, dynamic>{
      'itemCount': itemCount,
      'cartActive': cartActive,
      'subTotal': subTotal,
      'cartItems': cartItems,
      'vat': vat,
      'servicePhoto': servicePhoto,
      'servicePricesRef': servicePricesRef,
      'user': user,
    }.withoutNulls,
  );

  return firestoreData;
}

class CartRecordDocumentEquality implements Equality<CartRecord> {
  const CartRecordDocumentEquality();

  @override
  bool equals(CartRecord? e1, CartRecord? e2) {
    return e1?.itemCount == e2?.itemCount &&
        e1?.cartActive == e2?.cartActive &&
        e1?.subTotal == e2?.subTotal &&
        e1?.cartItems == e2?.cartItems &&
        e1?.vat == e2?.vat &&
        e1?.servicePhoto == e2?.servicePhoto &&
        e1?.servicePricesRef == e2?.servicePricesRef &&
        e1?.user == e2?.user;
  }

  @override
  int hash(CartRecord? e) => const ListEquality().hash([
        e?.itemCount,
        e?.cartActive,
        e?.subTotal,
        e?.cartItems,
        e?.vat,
        e?.servicePhoto,
        e?.servicePricesRef,
        e?.user
      ]);

  @override
  bool isValidKey(Object? o) => o is CartRecord;
}
