import 'dart:async';

import 'package:collection/collection.dart';

import '/backend/schema/util/firestore_util.dart';
import '/backend/schema/util/schema_util.dart';

import 'index.dart';
import '/flutter_flow/flutter_flow_util.dart';

class ServicePricesRecord extends FirestoreRecord {
  ServicePricesRecord._(
    DocumentReference reference,
    Map<String, dynamic> data,
  ) : super(reference, data) {
    _initializeFields();
  }

  // "name" field.
  String? _name;
  String get name => _name ?? '';
  bool hasName() => _name != null;

  // "status" field.
  String? _status;
  String get status => _status ?? '';
  bool hasStatus() => _status != null;

  // "tax" field.
  double? _tax;
  double get tax => _tax ?? 0.0;
  bool hasTax() => _tax != null;

  // "created_at" field.
  DateTime? _createdAt;
  DateTime? get createdAt => _createdAt;
  bool hasCreatedAt() => _createdAt != null;

  // "vendor_name" field.
  String? _vendorName;
  String get vendorName => _vendorName ?? '';
  bool hasVendorName() => _vendorName != null;

  // "description" field.
  String? _description;
  String get description => _description ?? '';
  bool hasDescription() => _description != null;

  // "specification" field.
  String? _specification;
  String get specification => _specification ?? '';
  bool hasSpecification() => _specification != null;

  // "price" field.
  double? _price;
  double get price => _price ?? 0.0;
  bool hasPrice() => _price != null;

  // "quantity" field.
  String? _quantity;
  String get quantity => _quantity ?? '';
  bool hasQuantity() => _quantity != null;

  // "cartRef" field.
  DocumentReference? _cartRef;
  DocumentReference? get cartRef => _cartRef;
  bool hasCartRef() => _cartRef != null;

  // "cartItemDetailRef" field.
  DocumentReference? _cartItemDetailRef;
  DocumentReference? get cartItemDetailRef => _cartItemDetailRef;
  bool hasCartItemDetailRef() => _cartItemDetailRef != null;

  // "modifiers" field.
  List<String>? _modifiers;
  List<String> get modifiers => _modifiers ?? const [];
  bool hasModifiers() => _modifiers != null;

  // "modifiers_1" field.
  List<String>? _modifiers1;
  List<String> get modifiers1 => _modifiers1 ?? const [];
  bool hasModifiers1() => _modifiers1 != null;

  // "morningShift" field.
  DateTime? _morningShift;
  DateTime? get morningShift => _morningShift;
  bool hasMorningShift() => _morningShift != null;

  // "eveningShift" field.
  DateTime? _eveningShift;
  DateTime? get eveningShift => _eveningShift;
  bool hasEveningShift() => _eveningShift != null;

  // "afternoonShift" field.
  DateTime? _afternoonShift;
  DateTime? get afternoonShift => _afternoonShift;
  bool hasAfternoonShift() => _afternoonShift != null;

  // "user" field.
  DocumentReference? _user;
  DocumentReference? get user => _user;
  bool hasUser() => _user != null;

  void _initializeFields() {
    _name = snapshotData['name'] as String?;
    _status = snapshotData['status'] as String?;
    _tax = castToType<double>(snapshotData['tax']);
    _createdAt = snapshotData['created_at'] as DateTime?;
    _vendorName = snapshotData['vendor_name'] as String?;
    _description = snapshotData['description'] as String?;
    _specification = snapshotData['specification'] as String?;
    _price = castToType<double>(snapshotData['price']);
    _quantity = snapshotData['quantity'] as String?;
    _cartRef = snapshotData['cartRef'] as DocumentReference?;
    _cartItemDetailRef =
        snapshotData['cartItemDetailRef'] as DocumentReference?;
    _modifiers = getDataList(snapshotData['modifiers']);
    _modifiers1 = getDataList(snapshotData['modifiers_1']);
    _morningShift = snapshotData['morningShift'] as DateTime?;
    _eveningShift = snapshotData['eveningShift'] as DateTime?;
    _afternoonShift = snapshotData['afternoonShift'] as DateTime?;
    _user = snapshotData['user'] as DocumentReference?;
  }

  static CollectionReference get collection =>
      FirebaseFirestore.instance.collection('servicePrices');

  static Stream<ServicePricesRecord> getDocument(DocumentReference ref) =>
      ref.snapshots().map((s) => ServicePricesRecord.fromSnapshot(s));

  static Future<ServicePricesRecord> getDocumentOnce(DocumentReference ref) =>
      ref.get().then((s) => ServicePricesRecord.fromSnapshot(s));

  static ServicePricesRecord fromSnapshot(DocumentSnapshot snapshot) =>
      ServicePricesRecord._(
        snapshot.reference,
        mapFromFirestore(snapshot.data() as Map<String, dynamic>),
      );

  static ServicePricesRecord getDocumentFromData(
    Map<String, dynamic> data,
    DocumentReference reference,
  ) =>
      ServicePricesRecord._(reference, mapFromFirestore(data));

  @override
  String toString() =>
      'ServicePricesRecord(reference: ${reference.path}, data: $snapshotData)';

  @override
  int get hashCode => reference.path.hashCode;

  @override
  bool operator ==(other) =>
      other is ServicePricesRecord &&
      reference.path.hashCode == other.reference.path.hashCode;
}

Map<String, dynamic> createServicePricesRecordData({
  String? name,
  String? status,
  double? tax,
  DateTime? createdAt,
  String? vendorName,
  String? description,
  String? specification,
  double? price,
  String? quantity,
  DocumentReference? cartRef,
  DocumentReference? cartItemDetailRef,
  DateTime? morningShift,
  DateTime? eveningShift,
  DateTime? afternoonShift,
  DocumentReference? user,
}) {
  final firestoreData = mapToFirestore(
    <String, dynamic>{
      'name': name,
      'status': status,
      'tax': tax,
      'created_at': createdAt,
      'vendor_name': vendorName,
      'description': description,
      'specification': specification,
      'price': price,
      'quantity': quantity,
      'cartRef': cartRef,
      'cartItemDetailRef': cartItemDetailRef,
      'morningShift': morningShift,
      'eveningShift': eveningShift,
      'afternoonShift': afternoonShift,
      'user': user,
    }.withoutNulls,
  );

  return firestoreData;
}

class ServicePricesRecordDocumentEquality
    implements Equality<ServicePricesRecord> {
  const ServicePricesRecordDocumentEquality();

  @override
  bool equals(ServicePricesRecord? e1, ServicePricesRecord? e2) {
    const listEquality = ListEquality();
    return e1?.name == e2?.name &&
        e1?.status == e2?.status &&
        e1?.tax == e2?.tax &&
        e1?.createdAt == e2?.createdAt &&
        e1?.vendorName == e2?.vendorName &&
        e1?.description == e2?.description &&
        e1?.specification == e2?.specification &&
        e1?.price == e2?.price &&
        e1?.quantity == e2?.quantity &&
        e1?.cartRef == e2?.cartRef &&
        e1?.cartItemDetailRef == e2?.cartItemDetailRef &&
        listEquality.equals(e1?.modifiers, e2?.modifiers) &&
        listEquality.equals(e1?.modifiers1, e2?.modifiers1) &&
        e1?.morningShift == e2?.morningShift &&
        e1?.eveningShift == e2?.eveningShift &&
        e1?.afternoonShift == e2?.afternoonShift &&
        e1?.user == e2?.user;
  }

  @override
  int hash(ServicePricesRecord? e) => const ListEquality().hash([
        e?.name,
        e?.status,
        e?.tax,
        e?.createdAt,
        e?.vendorName,
        e?.description,
        e?.specification,
        e?.price,
        e?.quantity,
        e?.cartRef,
        e?.cartItemDetailRef,
        e?.modifiers,
        e?.modifiers1,
        e?.morningShift,
        e?.eveningShift,
        e?.afternoonShift,
        e?.user
      ]);

  @override
  bool isValidKey(Object? o) => o is ServicePricesRecord;
}
