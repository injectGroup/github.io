// ignore_for_file: unnecessary_getters_setters

import 'package:cloud_firestore/cloud_firestore.dart';

import '/backend/schema/util/firestore_util.dart';
import '/backend/schema/util/schema_util.dart';

import 'index.dart';
import '/flutter_flow/flutter_flow_util.dart';

class AddressStruct extends FFFirebaseStruct {
  AddressStruct({
    int? houseNo,
    String? street,
    String? area,
    String? town,
    String? postCode,
    FirestoreUtilData firestoreUtilData = const FirestoreUtilData(),
  })  : _houseNo = houseNo,
        _street = street,
        _area = area,
        _town = town,
        _postCode = postCode,
        super(firestoreUtilData);

  // "house_no" field.
  int? _houseNo;
  int get houseNo => _houseNo ?? 0;
  set houseNo(int? val) => _houseNo = val;

  void incrementHouseNo(int amount) => houseNo = houseNo + amount;

  bool hasHouseNo() => _houseNo != null;

  // "street" field.
  String? _street;
  String get street => _street ?? '';
  set street(String? val) => _street = val;

  bool hasStreet() => _street != null;

  // "area" field.
  String? _area;
  String get area => _area ?? '';
  set area(String? val) => _area = val;

  bool hasArea() => _area != null;

  // "town" field.
  String? _town;
  String get town => _town ?? '';
  set town(String? val) => _town = val;

  bool hasTown() => _town != null;

  // "post_code" field.
  String? _postCode;
  String get postCode => _postCode ?? '';
  set postCode(String? val) => _postCode = val;

  bool hasPostCode() => _postCode != null;

  static AddressStruct fromMap(Map<String, dynamic> data) => AddressStruct(
        houseNo: castToType<int>(data['house_no']),
        street: data['street'] as String?,
        area: data['area'] as String?,
        town: data['town'] as String?,
        postCode: data['post_code'] as String?,
      );

  static AddressStruct? maybeFromMap(dynamic data) =>
      data is Map ? AddressStruct.fromMap(data.cast<String, dynamic>()) : null;

  Map<String, dynamic> toMap() => {
        'house_no': _houseNo,
        'street': _street,
        'area': _area,
        'town': _town,
        'post_code': _postCode,
      }.withoutNulls;

  @override
  Map<String, dynamic> toSerializableMap() => {
        'house_no': serializeParam(
          _houseNo,
          ParamType.int,
        ),
        'street': serializeParam(
          _street,
          ParamType.String,
        ),
        'area': serializeParam(
          _area,
          ParamType.String,
        ),
        'town': serializeParam(
          _town,
          ParamType.String,
        ),
        'post_code': serializeParam(
          _postCode,
          ParamType.String,
        ),
      }.withoutNulls;

  static AddressStruct fromSerializableMap(Map<String, dynamic> data) =>
      AddressStruct(
        houseNo: deserializeParam(
          data['house_no'],
          ParamType.int,
          false,
        ),
        street: deserializeParam(
          data['street'],
          ParamType.String,
          false,
        ),
        area: deserializeParam(
          data['area'],
          ParamType.String,
          false,
        ),
        town: deserializeParam(
          data['town'],
          ParamType.String,
          false,
        ),
        postCode: deserializeParam(
          data['post_code'],
          ParamType.String,
          false,
        ),
      );

  @override
  String toString() => 'AddressStruct(${toMap()})';

  @override
  bool operator ==(Object other) {
    return other is AddressStruct &&
        houseNo == other.houseNo &&
        street == other.street &&
        area == other.area &&
        town == other.town &&
        postCode == other.postCode;
  }

  @override
  int get hashCode =>
      const ListEquality().hash([houseNo, street, area, town, postCode]);
}

AddressStruct createAddressStruct({
  int? houseNo,
  String? street,
  String? area,
  String? town,
  String? postCode,
  Map<String, dynamic> fieldValues = const {},
  bool clearUnsetFields = true,
  bool create = false,
  bool delete = false,
}) =>
    AddressStruct(
      houseNo: houseNo,
      street: street,
      area: area,
      town: town,
      postCode: postCode,
      firestoreUtilData: FirestoreUtilData(
        clearUnsetFields: clearUnsetFields,
        create: create,
        delete: delete,
        fieldValues: fieldValues,
      ),
    );

AddressStruct? updateAddressStruct(
  AddressStruct? address, {
  bool clearUnsetFields = true,
  bool create = false,
}) =>
    address
      ?..firestoreUtilData = FirestoreUtilData(
        clearUnsetFields: clearUnsetFields,
        create: create,
      );

void addAddressStructData(
  Map<String, dynamic> firestoreData,
  AddressStruct? address,
  String fieldName, [
  bool forFieldValue = false,
]) {
  firestoreData.remove(fieldName);
  if (address == null) {
    return;
  }
  if (address.firestoreUtilData.delete) {
    firestoreData[fieldName] = FieldValue.delete();
    return;
  }
  final clearFields =
      !forFieldValue && address.firestoreUtilData.clearUnsetFields;
  if (clearFields) {
    firestoreData[fieldName] = <String, dynamic>{};
  }
  final addressData = getAddressFirestoreData(address, forFieldValue);
  final nestedData = addressData.map((k, v) => MapEntry('$fieldName.$k', v));

  final mergeFields = address.firestoreUtilData.create || clearFields;
  firestoreData
      .addAll(mergeFields ? mergeNestedFields(nestedData) : nestedData);
}

Map<String, dynamic> getAddressFirestoreData(
  AddressStruct? address, [
  bool forFieldValue = false,
]) {
  if (address == null) {
    return {};
  }
  final firestoreData = mapToFirestore(address.toMap());

  // Add any Firestore field values
  address.firestoreUtilData.fieldValues.forEach((k, v) => firestoreData[k] = v);

  return forFieldValue ? mergeNestedFields(firestoreData) : firestoreData;
}

List<Map<String, dynamic>> getAddressListFirestoreData(
  List<AddressStruct>? addresss,
) =>
    addresss?.map((e) => getAddressFirestoreData(e, true)).toList() ?? [];
