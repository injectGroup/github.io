import 'dart:async';

import 'package:collection/collection.dart';

import '/backend/schema/util/firestore_util.dart';
import '/backend/schema/util/schema_util.dart';

import 'index.dart';
import '/flutter_flow/flutter_flow_util.dart';

class UsersRecord extends FirestoreRecord {
  UsersRecord._(
    DocumentReference reference,
    Map<String, dynamic> data,
  ) : super(reference, data) {
    _initializeFields();
  }

  // "email" field.
  String? _email;
  String get email => _email ?? '';
  bool hasEmail() => _email != null;

  // "uid" field.
  String? _uid;
  String get uid => _uid ?? '';
  bool hasUid() => _uid != null;

  // "created_time" field.
  DateTime? _createdTime;
  DateTime? get createdTime => _createdTime;
  bool hasCreatedTime() => _createdTime != null;

  // "photo_url" field.
  String? _photoUrl;
  String get photoUrl => _photoUrl ?? '';
  bool hasPhotoUrl() => _photoUrl != null;

  // "sex" field.
  String? _sex;
  String get sex => _sex ?? '';
  bool hasSex() => _sex != null;

  // "birthday" field.
  DateTime? _birthday;
  DateTime? get birthday => _birthday;
  bool hasBirthday() => _birthday != null;

  // "postcode" field.
  String? _postcode;
  String get postcode => _postcode ?? '';
  bool hasPostcode() => _postcode != null;

  // "full_address" field.
  String? _fullAddress;
  String get fullAddress => _fullAddress ?? '';
  bool hasFullAddress() => _fullAddress != null;

  // "city" field.
  String? _city;
  String get city => _city ?? '';
  bool hasCity() => _city != null;

  // "state" field.
  String? _state;
  String get state => _state ?? '';
  bool hasState() => _state != null;

  // "phone_number" field.
  String? _phoneNumber;
  String get phoneNumber => _phoneNumber ?? '';
  bool hasPhoneNumber() => _phoneNumber != null;

  // "local_government" field.
  String? _localGovernment;
  String get localGovernment => _localGovernment ?? '';
  bool hasLocalGovernment() => _localGovernment != null;

  // "current_country_residence" field.
  String? _currentCountryResidence;
  String get currentCountryResidence => _currentCountryResidence ?? '';
  bool hasCurrentCountryResidence() => _currentCountryResidence != null;

  // "first_name" field.
  String? _firstName;
  String get firstName => _firstName ?? '';
  bool hasFirstName() => _firstName != null;

  // "middle_name" field.
  String? _middleName;
  String get middleName => _middleName ?? '';
  bool hasMiddleName() => _middleName != null;

  // "last_name" field.
  String? _lastName;
  String get lastName => _lastName ?? '';
  bool hasLastName() => _lastName != null;

  // "title_dropdown" field.
  String? _titleDropdown;
  String get titleDropdown => _titleDropdown ?? '';
  bool hasTitleDropdown() => _titleDropdown != null;

  // "nin_number" field.
  String? _ninNumber;
  String get ninNumber => _ninNumber ?? '';
  bool hasNinNumber() => _ninNumber != null;

  // "customer_rating" field.
  String? _customerRating;
  String get customerRating => _customerRating ?? '';
  bool hasCustomerRating() => _customerRating != null;

  // "former_name" field.
  String? _formerName;
  String get formerName => _formerName ?? '';
  bool hasFormerName() => _formerName != null;

  // "bvn_mobile_number" field.
  String? _bvnMobileNumber;
  String get bvnMobileNumber => _bvnMobileNumber ?? '';
  bool hasBvnMobileNumber() => _bvnMobileNumber != null;

  // "bvn_tracking" field.
  String? _bvnTracking;
  String get bvnTracking => _bvnTracking ?? '';
  bool hasBvnTracking() => _bvnTracking != null;

  // "house_no_and_Street" field.
  String? _houseNoAndStreet;
  String get houseNoAndStreet => _houseNoAndStreet ?? '';
  bool hasHouseNoAndStreet() => _houseNoAndStreet != null;

  // "state_of_origin" field.
  String? _stateOfOrigin;
  String get stateOfOrigin => _stateOfOrigin ?? '';
  bool hasStateOfOrigin() => _stateOfOrigin != null;

  // "country_of_birth" field.
  String? _countryOfBirth;
  String get countryOfBirth => _countryOfBirth ?? '';
  bool hasCountryOfBirth() => _countryOfBirth != null;

  // "marital_status" field.
  String? _maritalStatus;
  String get maritalStatus => _maritalStatus ?? '';
  bool hasMaritalStatus() => _maritalStatus != null;

  // "country_of_residence" field.
  String? _countryOfResidence;
  String get countryOfResidence => _countryOfResidence ?? '';
  bool hasCountryOfResidence() => _countryOfResidence != null;

  // "bvn_number" field.
  String? _bvnNumber;
  String get bvnNumber => _bvnNumber ?? '';
  bool hasBvnNumber() => _bvnNumber != null;

  // "display_name" field.
  String? _displayName;
  String get displayName => _displayName ?? '';
  bool hasDisplayName() => _displayName != null;

  // "preferred_name" field.
  String? _preferredName;
  String get preferredName => _preferredName ?? '';
  bool hasPreferredName() => _preferredName != null;

  void _initializeFields() {
    _email = snapshotData['email'] as String?;
    _uid = snapshotData['uid'] as String?;
    _createdTime = snapshotData['created_time'] as DateTime?;
    _photoUrl = snapshotData['photo_url'] as String?;
    _sex = snapshotData['sex'] as String?;
    _birthday = snapshotData['birthday'] as DateTime?;
    _postcode = snapshotData['postcode'] as String?;
    _fullAddress = snapshotData['full_address'] as String?;
    _city = snapshotData['city'] as String?;
    _state = snapshotData['state'] as String?;
    _phoneNumber = snapshotData['phone_number'] as String?;
    _localGovernment = snapshotData['local_government'] as String?;
    _currentCountryResidence =
        snapshotData['current_country_residence'] as String?;
    _firstName = snapshotData['first_name'] as String?;
    _middleName = snapshotData['middle_name'] as String?;
    _lastName = snapshotData['last_name'] as String?;
    _titleDropdown = snapshotData['title_dropdown'] as String?;
    _ninNumber = snapshotData['nin_number'] as String?;
    _customerRating = snapshotData['customer_rating'] as String?;
    _formerName = snapshotData['former_name'] as String?;
    _bvnMobileNumber = snapshotData['bvn_mobile_number'] as String?;
    _bvnTracking = snapshotData['bvn_tracking'] as String?;
    _houseNoAndStreet = snapshotData['house_no_and_Street'] as String?;
    _stateOfOrigin = snapshotData['state_of_origin'] as String?;
    _countryOfBirth = snapshotData['country_of_birth'] as String?;
    _maritalStatus = snapshotData['marital_status'] as String?;
    _countryOfResidence = snapshotData['country_of_residence'] as String?;
    _bvnNumber = snapshotData['bvn_number'] as String?;
    _displayName = snapshotData['display_name'] as String?;
    _preferredName = snapshotData['preferred_name'] as String?;
  }

  static CollectionReference get collection =>
      FirebaseFirestore.instance.collection('users');

  static Stream<UsersRecord> getDocument(DocumentReference ref) =>
      ref.snapshots().map((s) => UsersRecord.fromSnapshot(s));

  static Future<UsersRecord> getDocumentOnce(DocumentReference ref) =>
      ref.get().then((s) => UsersRecord.fromSnapshot(s));

  static UsersRecord fromSnapshot(DocumentSnapshot snapshot) => UsersRecord._(
        snapshot.reference,
        mapFromFirestore(snapshot.data() as Map<String, dynamic>),
      );

  static UsersRecord getDocumentFromData(
    Map<String, dynamic> data,
    DocumentReference reference,
  ) =>
      UsersRecord._(reference, mapFromFirestore(data));

  @override
  String toString() =>
      'UsersRecord(reference: ${reference.path}, data: $snapshotData)';

  @override
  int get hashCode => reference.path.hashCode;

  @override
  bool operator ==(other) =>
      other is UsersRecord &&
      reference.path.hashCode == other.reference.path.hashCode;
}

Map<String, dynamic> createUsersRecordData({
  String? email,
  String? uid,
  DateTime? createdTime,
  String? photoUrl,
  String? sex,
  DateTime? birthday,
  String? postcode,
  String? fullAddress,
  String? city,
  String? state,
  String? phoneNumber,
  String? localGovernment,
  String? currentCountryResidence,
  String? firstName,
  String? middleName,
  String? lastName,
  String? titleDropdown,
  String? ninNumber,
  String? customerRating,
  String? formerName,
  String? bvnMobileNumber,
  String? bvnTracking,
  String? houseNoAndStreet,
  String? stateOfOrigin,
  String? countryOfBirth,
  String? maritalStatus,
  String? countryOfResidence,
  String? bvnNumber,
  String? displayName,
  String? preferredName,
}) {
  final firestoreData = mapToFirestore(
    <String, dynamic>{
      'email': email,
      'uid': uid,
      'created_time': createdTime,
      'photo_url': photoUrl,
      'sex': sex,
      'birthday': birthday,
      'postcode': postcode,
      'full_address': fullAddress,
      'city': city,
      'state': state,
      'phone_number': phoneNumber,
      'local_government': localGovernment,
      'current_country_residence': currentCountryResidence,
      'first_name': firstName,
      'middle_name': middleName,
      'last_name': lastName,
      'title_dropdown': titleDropdown,
      'nin_number': ninNumber,
      'customer_rating': customerRating,
      'former_name': formerName,
      'bvn_mobile_number': bvnMobileNumber,
      'bvn_tracking': bvnTracking,
      'house_no_and_Street': houseNoAndStreet,
      'state_of_origin': stateOfOrigin,
      'country_of_birth': countryOfBirth,
      'marital_status': maritalStatus,
      'country_of_residence': countryOfResidence,
      'bvn_number': bvnNumber,
      'display_name': displayName,
      'preferred_name': preferredName,
    }.withoutNulls,
  );

  return firestoreData;
}

class UsersRecordDocumentEquality implements Equality<UsersRecord> {
  const UsersRecordDocumentEquality();

  @override
  bool equals(UsersRecord? e1, UsersRecord? e2) {
    return e1?.email == e2?.email &&
        e1?.uid == e2?.uid &&
        e1?.createdTime == e2?.createdTime &&
        e1?.photoUrl == e2?.photoUrl &&
        e1?.sex == e2?.sex &&
        e1?.birthday == e2?.birthday &&
        e1?.postcode == e2?.postcode &&
        e1?.fullAddress == e2?.fullAddress &&
        e1?.city == e2?.city &&
        e1?.state == e2?.state &&
        e1?.phoneNumber == e2?.phoneNumber &&
        e1?.localGovernment == e2?.localGovernment &&
        e1?.currentCountryResidence == e2?.currentCountryResidence &&
        e1?.firstName == e2?.firstName &&
        e1?.middleName == e2?.middleName &&
        e1?.lastName == e2?.lastName &&
        e1?.titleDropdown == e2?.titleDropdown &&
        e1?.ninNumber == e2?.ninNumber &&
        e1?.customerRating == e2?.customerRating &&
        e1?.formerName == e2?.formerName &&
        e1?.bvnMobileNumber == e2?.bvnMobileNumber &&
        e1?.bvnTracking == e2?.bvnTracking &&
        e1?.houseNoAndStreet == e2?.houseNoAndStreet &&
        e1?.stateOfOrigin == e2?.stateOfOrigin &&
        e1?.countryOfBirth == e2?.countryOfBirth &&
        e1?.maritalStatus == e2?.maritalStatus &&
        e1?.countryOfResidence == e2?.countryOfResidence &&
        e1?.bvnNumber == e2?.bvnNumber &&
        e1?.displayName == e2?.displayName &&
        e1?.preferredName == e2?.preferredName;
  }

  @override
  int hash(UsersRecord? e) => const ListEquality().hash([
        e?.email,
        e?.uid,
        e?.createdTime,
        e?.photoUrl,
        e?.sex,
        e?.birthday,
        e?.postcode,
        e?.fullAddress,
        e?.city,
        e?.state,
        e?.phoneNumber,
        e?.localGovernment,
        e?.currentCountryResidence,
        e?.firstName,
        e?.middleName,
        e?.lastName,
        e?.titleDropdown,
        e?.ninNumber,
        e?.customerRating,
        e?.formerName,
        e?.bvnMobileNumber,
        e?.bvnTracking,
        e?.houseNoAndStreet,
        e?.stateOfOrigin,
        e?.countryOfBirth,
        e?.maritalStatus,
        e?.countryOfResidence,
        e?.bvnNumber,
        e?.displayName,
        e?.preferredName
      ]);

  @override
  bool isValidKey(Object? o) => o is UsersRecord;
}
