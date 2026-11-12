import 'dart:async';

import 'package:collection/collection.dart';

import '/backend/schema/util/firestore_util.dart';
import '/backend/schema/util/schema_util.dart';

import 'index.dart';
import '/flutter_flow/flutter_flow_util.dart';

class CartItemDetailRecord extends FirestoreRecord {
  CartItemDetailRecord._(
    DocumentReference reference,
    Map<String, dynamic> data,
  ) : super(reference, data) {
    _initializeFields();
  }

  // "name" field.
  String? _name;
  String get name => _name ?? '';
  bool hasName() => _name != null;

  // "description" field.
  String? _description;
  String get description => _description ?? '';
  bool hasDescription() => _description != null;

  // "specifications" field.
  String? _specifications;
  String get specifications => _specifications ?? '';
  bool hasSpecifications() => _specifications != null;

  // "price" field.
  double? _price;
  double get price => _price ?? 0.0;
  bool hasPrice() => _price != null;

  // "created_at" field.
  DateTime? _createdAt;
  DateTime? get createdAt => _createdAt;
  bool hasCreatedAt() => _createdAt != null;

  // "modified_at" field.
  DateTime? _modifiedAt;
  DateTime? get modifiedAt => _modifiedAt;
  bool hasModifiedAt() => _modifiedAt != null;

  // "quantity" field.
  int? _quantity;
  int get quantity => _quantity ?? 0;
  bool hasQuantity() => _quantity != null;

  // "cartRef" field.
  DocumentReference? _cartRef;
  DocumentReference? get cartRef => _cartRef;
  bool hasCartRef() => _cartRef != null;

  // "modifiedByCustomer" field.
  List<String>? _modifiedByCustomer;
  List<String> get modifiedByCustomer => _modifiedByCustomer ?? const [];
  bool hasModifiedByCustomer() => _modifiedByCustomer != null;

  // "modifiers_1" field.
  List<String>? _modifiers1;
  List<String> get modifiers1 => _modifiers1 ?? const [];
  bool hasModifiers1() => _modifiers1 != null;

  // "adultNinRef" field.
  DocumentReference? _adultNinRef;
  DocumentReference? get adultNinRef => _adultNinRef;
  bool hasAdultNinRef() => _adultNinRef != null;

  // "servicePhoto" field.
  String? _servicePhoto;
  String get servicePhoto => _servicePhoto ?? '';
  bool hasServicePhoto() => _servicePhoto != null;

  // "minorNinRef" field.
  DocumentReference? _minorNinRef;
  DocumentReference? get minorNinRef => _minorNinRef;
  bool hasMinorNinRef() => _minorNinRef != null;

  // "modifiers_2" field.
  List<String>? _modifiers2;
  List<String> get modifiers2 => _modifiers2 ?? const [];
  bool hasModifiers2() => _modifiers2 != null;

  // "servicePricesRef" field.
  DocumentReference? _servicePricesRef;
  DocumentReference? get servicePricesRef => _servicePricesRef;
  bool hasServicePricesRef() => _servicePricesRef != null;

  // "form_item_photo" field.
  String? _formItemPhoto;
  String get formItemPhoto => _formItemPhoto ?? '';
  bool hasFormItemPhoto() => _formItemPhoto != null;

  // "user" field.
  DocumentReference? _user;
  DocumentReference? get user => _user;
  bool hasUser() => _user != null;

  void _initializeFields() {
    _name = snapshotData['name'] as String?;
    _description = snapshotData['description'] as String?;
    _specifications = snapshotData['specifications'] as String?;
    _price = castToType<double>(snapshotData['price']);
    _createdAt = snapshotData['created_at'] as DateTime?;
    _modifiedAt = snapshotData['modified_at'] as DateTime?;
    _quantity = castToType<int>(snapshotData['quantity']);
    _cartRef = snapshotData['cartRef'] as DocumentReference?;
    _modifiedByCustomer = getDataList(snapshotData['modifiedByCustomer']);
    _modifiers1 = getDataList(snapshotData['modifiers_1']);
    _adultNinRef = snapshotData['adultNinRef'] as DocumentReference?;
    _servicePhoto = snapshotData['servicePhoto'] as String?;
    _minorNinRef = snapshotData['minorNinRef'] as DocumentReference?;
    _modifiers2 = getDataList(snapshotData['modifiers_2']);
    _servicePricesRef = snapshotData['servicePricesRef'] as DocumentReference?;
    _formItemPhoto = snapshotData['form_item_photo'] as String?;
    _user = snapshotData['user'] as DocumentReference?;
  }

  static CollectionReference get collection =>
      FirebaseFirestore.instance.collection('cartItemDetail');

  static Stream<CartItemDetailRecord> getDocument(DocumentReference ref) =>
      ref.snapshots().map((s) => CartItemDetailRecord.fromSnapshot(s));

  static Future<CartItemDetailRecord> getDocumentOnce(DocumentReference ref) =>
      ref.get().then((s) => CartItemDetailRecord.fromSnapshot(s));

  static CartItemDetailRecord fromSnapshot(DocumentSnapshot snapshot) =>
      CartItemDetailRecord._(
        snapshot.reference,
        mapFromFirestore(snapshot.data() as Map<String, dynamic>),
      );

  static CartItemDetailRecord getDocumentFromData(
    Map<String, dynamic> data,
    DocumentReference reference,
  ) =>
      CartItemDetailRecord._(reference, mapFromFirestore(data));

  @override
  String toString() =>
      'CartItemDetailRecord(reference: ${reference.path}, data: $snapshotData)';

  @override
  int get hashCode => reference.path.hashCode;

  @override
  bool operator ==(other) =>
      other is CartItemDetailRecord &&
      reference.path.hashCode == other.reference.path.hashCode;
}

Map<String, dynamic> createCartItemDetailRecordData({
  String? name,
  String? description,
  String? specifications,
  double? price,
  DateTime? createdAt,
  DateTime? modifiedAt,
  int? quantity,
  DocumentReference? cartRef,
  DocumentReference? adultNinRef,
  String? servicePhoto,
  DocumentReference? minorNinRef,
  DocumentReference? servicePricesRef,
  String? formItemPhoto,
  DocumentReference? user,
}) {
  final firestoreData = mapToFirestore(
    <String, dynamic>{
      'name': name,
      'description': description,
      'specifications': specifications,
      'price': price,
      'created_at': createdAt,
      'modified_at': modifiedAt,
      'quantity': quantity,
      'cartRef': cartRef,
      'adultNinRef': adultNinRef,
      'servicePhoto': servicePhoto,
      'minorNinRef': minorNinRef,
      'servicePricesRef': servicePricesRef,
      'form_item_photo': formItemPhoto,
      'user': user,
    }.withoutNulls,
  );

  return firestoreData;
}

class CartItemDetailRecordDocumentEquality
    implements Equality<CartItemDetailRecord> {
  const CartItemDetailRecordDocumentEquality();

  @override
  bool equals(CartItemDetailRecord? e1, CartItemDetailRecord? e2) {
    const listEquality = ListEquality();
    return e1?.name == e2?.name &&
        e1?.description == e2?.description &&
        e1?.specifications == e2?.specifications &&
        e1?.price == e2?.price &&
        e1?.createdAt == e2?.createdAt &&
        e1?.modifiedAt == e2?.modifiedAt &&
        e1?.quantity == e2?.quantity &&
        e1?.cartRef == e2?.cartRef &&
        listEquality.equals(e1?.modifiedByCustomer, e2?.modifiedByCustomer) &&
        listEquality.equals(e1?.modifiers1, e2?.modifiers1) &&
        e1?.adultNinRef == e2?.adultNinRef &&
        e1?.servicePhoto == e2?.servicePhoto &&
        e1?.minorNinRef == e2?.minorNinRef &&
        listEquality.equals(e1?.modifiers2, e2?.modifiers2) &&
        e1?.servicePricesRef == e2?.servicePricesRef &&
        e1?.formItemPhoto == e2?.formItemPhoto &&
        e1?.user == e2?.user;
  }

  @override
  int hash(CartItemDetailRecord? e) => const ListEquality().hash([
        e?.name,
        e?.description,
        e?.specifications,
        e?.price,
        e?.createdAt,
        e?.modifiedAt,
        e?.quantity,
        e?.cartRef,
        e?.modifiedByCustomer,
        e?.modifiers1,
        e?.adultNinRef,
        e?.servicePhoto,
        e?.minorNinRef,
        e?.modifiers2,
        e?.servicePricesRef,
        e?.formItemPhoto,
        e?.user
      ]);

  @override
  bool isValidKey(Object? o) => o is CartItemDetailRecord;
}
