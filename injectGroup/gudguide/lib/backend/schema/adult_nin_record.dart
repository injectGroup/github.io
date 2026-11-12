import 'dart:async';

import 'package:collection/collection.dart';

import '/backend/schema/util/firestore_util.dart';
import '/backend/schema/util/schema_util.dart';

import 'index.dart';
import '/flutter_flow/flutter_flow_util.dart';

class AdultNinRecord extends FirestoreRecord {
  AdultNinRecord._(
    DocumentReference reference,
    Map<String, dynamic> data,
  ) : super(reference, data) {
    _initializeFields();
  }

  // "title" field.
  String? _title;
  String get title => _title ?? '';
  bool hasTitle() => _title != null;

  // "birthday" field.
  String? _birthday;
  String get birthday => _birthday ?? '';
  bool hasBirthday() => _birthday != null;

  // "city" field.
  String? _city;
  String get city => _city ?? '';
  bool hasCity() => _city != null;

  // "state" field.
  String? _state;
  String get state => _state ?? '';
  bool hasState() => _state != null;

  // "postcode" field.
  String? _postcode;
  String get postcode => _postcode ?? '';
  bool hasPostcode() => _postcode != null;

  // "email" field.
  String? _email;
  String get email => _email ?? '';
  bool hasEmail() => _email != null;

  // "phone_number" field.
  String? _phoneNumber;
  String get phoneNumber => _phoneNumber ?? '';
  bool hasPhoneNumber() => _phoneNumber != null;

  // "servicePricesRef" field.
  DocumentReference? _servicePricesRef;
  DocumentReference? get servicePricesRef => _servicePricesRef;
  bool hasServicePricesRef() => _servicePricesRef != null;

  // "title_dropdown_ref" field.
  List<DocumentReference>? _titleDropdownRef;
  List<DocumentReference> get titleDropdownRef => _titleDropdownRef ?? const [];
  bool hasTitleDropdownRef() => _titleDropdownRef != null;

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

  // "afternoon_shift" field.
  String? _afternoonShift;
  String get afternoonShift => _afternoonShift ?? '';
  bool hasAfternoonShift() => _afternoonShift != null;

  // "appointment_date" field.
  DateTime? _appointmentDate;
  DateTime? get appointmentDate => _appointmentDate;
  bool hasAppointmentDate() => _appointmentDate != null;

  // "bvn_number" field.
  String? _bvnNumber;
  String get bvnNumber => _bvnNumber ?? '';
  bool hasBvnNumber() => _bvnNumber != null;

  // "former_name" field.
  String? _formerName;
  String get formerName => _formerName ?? '';
  bool hasFormerName() => _formerName != null;

  // "evening_shift" field.
  String? _eveningShift;
  String get eveningShift => _eveningShift ?? '';
  bool hasEveningShift() => _eveningShift != null;

  // "morning_shift" field.
  String? _morningShift;
  String get morningShift => _morningShift ?? '';
  bool hasMorningShift() => _morningShift != null;

  // "state_of_origin" field.
  String? _stateOfOrigin;
  String get stateOfOrigin => _stateOfOrigin ?? '';
  bool hasStateOfOrigin() => _stateOfOrigin != null;

  // "country_of_origin" field.
  String? _countryOfOrigin;
  String get countryOfOrigin => _countryOfOrigin ?? '';
  bool hasCountryOfOrigin() => _countryOfOrigin != null;

  // "country_of_birth" field.
  String? _countryOfBirth;
  String get countryOfBirth => _countryOfBirth ?? '';
  bool hasCountryOfBirth() => _countryOfBirth != null;

  // "marital_status" field.
  String? _maritalStatus;
  String get maritalStatus => _maritalStatus ?? '';
  bool hasMaritalStatus() => _maritalStatus != null;

  // "bvn_mobile_number" field.
  String? _bvnMobileNumber;
  String get bvnMobileNumber => _bvnMobileNumber ?? '';
  bool hasBvnMobileNumber() => _bvnMobileNumber != null;

  // "office_should_come_to_me" field.
  String? _officeShouldComeToMe;
  String get officeShouldComeToMe => _officeShouldComeToMe ?? '';
  bool hasOfficeShouldComeToMe() => _officeShouldComeToMe != null;

  // "will_come_too_office" field.
  String? _willComeTooOffice;
  String get willComeTooOffice => _willComeTooOffice ?? '';
  bool hasWillComeTooOffice() => _willComeTooOffice != null;

  // "bvn_tracking" field.
  String? _bvnTracking;
  String get bvnTracking => _bvnTracking ?? '';
  bool hasBvnTracking() => _bvnTracking != null;

  // "yes_nin" field.
  String? _yesNin;
  String get yesNin => _yesNin ?? '';
  bool hasYesNin() => _yesNin != null;

  // "no_nin" field.
  String? _noNin;
  String get noNin => _noNin ?? '';
  bool hasNoNin() => _noNin != null;

  // "note" field.
  String? _note;
  String get note => _note ?? '';
  bool hasNote() => _note != null;

  // "preferred_name" field.
  String? _preferredName;
  String get preferredName => _preferredName ?? '';
  bool hasPreferredName() => _preferredName != null;

  // "user" field.
  DocumentReference? _user;
  DocumentReference? get user => _user;
  bool hasUser() => _user != null;

  // "gender" field.
  String? _gender;
  String get gender => _gender ?? '';
  bool hasGender() => _gender != null;

  // "proof_nigerian" field.
  String? _proofNigerian;
  String get proofNigerian => _proofNigerian ?? '';
  bool hasProofNigerian() => _proofNigerian != null;

  // "house_no_and_street" field.
  String? _houseNoAndStreet;
  String get houseNoAndStreet => _houseNoAndStreet ?? '';
  bool hasHouseNoAndStreet() => _houseNoAndStreet != null;

  void _initializeFields() {
    _title = snapshotData['title'] as String?;
    _birthday = snapshotData['birthday'] as String?;
    _city = snapshotData['city'] as String?;
    _state = snapshotData['state'] as String?;
    _postcode = snapshotData['postcode'] as String?;
    _email = snapshotData['email'] as String?;
    _phoneNumber = snapshotData['phone_number'] as String?;
    _servicePricesRef = snapshotData['servicePricesRef'] as DocumentReference?;
    _titleDropdownRef = getDataList(snapshotData['title_dropdown_ref']);
    _localGovernment = snapshotData['local_government'] as String?;
    _currentCountryResidence =
        snapshotData['current_country_residence'] as String?;
    _firstName = snapshotData['first_name'] as String?;
    _middleName = snapshotData['middle_name'] as String?;
    _lastName = snapshotData['last_name'] as String?;
    _afternoonShift = snapshotData['afternoon_shift'] as String?;
    _appointmentDate = snapshotData['appointment_date'] as DateTime?;
    _bvnNumber = snapshotData['bvn_number'] as String?;
    _formerName = snapshotData['former_name'] as String?;
    _eveningShift = snapshotData['evening_shift'] as String?;
    _morningShift = snapshotData['morning_shift'] as String?;
    _stateOfOrigin = snapshotData['state_of_origin'] as String?;
    _countryOfOrigin = snapshotData['country_of_origin'] as String?;
    _countryOfBirth = snapshotData['country_of_birth'] as String?;
    _maritalStatus = snapshotData['marital_status'] as String?;
    _bvnMobileNumber = snapshotData['bvn_mobile_number'] as String?;
    _officeShouldComeToMe = snapshotData['office_should_come_to_me'] as String?;
    _willComeTooOffice = snapshotData['will_come_too_office'] as String?;
    _bvnTracking = snapshotData['bvn_tracking'] as String?;
    _yesNin = snapshotData['yes_nin'] as String?;
    _noNin = snapshotData['no_nin'] as String?;
    _note = snapshotData['note'] as String?;
    _preferredName = snapshotData['preferred_name'] as String?;
    _user = snapshotData['user'] as DocumentReference?;
    _gender = snapshotData['gender'] as String?;
    _proofNigerian = snapshotData['proof_nigerian'] as String?;
    _houseNoAndStreet = snapshotData['house_no_and_street'] as String?;
  }

  static CollectionReference get collection =>
      FirebaseFirestore.instance.collection('adultNin');

  static Stream<AdultNinRecord> getDocument(DocumentReference ref) =>
      ref.snapshots().map((s) => AdultNinRecord.fromSnapshot(s));

  static Future<AdultNinRecord> getDocumentOnce(DocumentReference ref) =>
      ref.get().then((s) => AdultNinRecord.fromSnapshot(s));

  static AdultNinRecord fromSnapshot(DocumentSnapshot snapshot) =>
      AdultNinRecord._(
        snapshot.reference,
        mapFromFirestore(snapshot.data() as Map<String, dynamic>),
      );

  static AdultNinRecord getDocumentFromData(
    Map<String, dynamic> data,
    DocumentReference reference,
  ) =>
      AdultNinRecord._(reference, mapFromFirestore(data));

  @override
  String toString() =>
      'AdultNinRecord(reference: ${reference.path}, data: $snapshotData)';

  @override
  int get hashCode => reference.path.hashCode;

  @override
  bool operator ==(other) =>
      other is AdultNinRecord &&
      reference.path.hashCode == other.reference.path.hashCode;
}

Map<String, dynamic> createAdultNinRecordData({
  String? title,
  String? birthday,
  String? city,
  String? state,
  String? postcode,
  String? email,
  String? phoneNumber,
  DocumentReference? servicePricesRef,
  String? localGovernment,
  String? currentCountryResidence,
  String? firstName,
  String? middleName,
  String? lastName,
  String? afternoonShift,
  DateTime? appointmentDate,
  String? bvnNumber,
  String? formerName,
  String? eveningShift,
  String? morningShift,
  String? stateOfOrigin,
  String? countryOfOrigin,
  String? countryOfBirth,
  String? maritalStatus,
  String? bvnMobileNumber,
  String? officeShouldComeToMe,
  String? willComeTooOffice,
  String? bvnTracking,
  String? yesNin,
  String? noNin,
  String? note,
  String? preferredName,
  DocumentReference? user,
  String? gender,
  String? proofNigerian,
  String? houseNoAndStreet,
}) {
  final firestoreData = mapToFirestore(
    <String, dynamic>{
      'title': title,
      'birthday': birthday,
      'city': city,
      'state': state,
      'postcode': postcode,
      'email': email,
      'phone_number': phoneNumber,
      'servicePricesRef': servicePricesRef,
      'local_government': localGovernment,
      'current_country_residence': currentCountryResidence,
      'first_name': firstName,
      'middle_name': middleName,
      'last_name': lastName,
      'afternoon_shift': afternoonShift,
      'appointment_date': appointmentDate,
      'bvn_number': bvnNumber,
      'former_name': formerName,
      'evening_shift': eveningShift,
      'morning_shift': morningShift,
      'state_of_origin': stateOfOrigin,
      'country_of_origin': countryOfOrigin,
      'country_of_birth': countryOfBirth,
      'marital_status': maritalStatus,
      'bvn_mobile_number': bvnMobileNumber,
      'office_should_come_to_me': officeShouldComeToMe,
      'will_come_too_office': willComeTooOffice,
      'bvn_tracking': bvnTracking,
      'yes_nin': yesNin,
      'no_nin': noNin,
      'note': note,
      'preferred_name': preferredName,
      'user': user,
      'gender': gender,
      'proof_nigerian': proofNigerian,
      'house_no_and_street': houseNoAndStreet,
    }.withoutNulls,
  );

  return firestoreData;
}

class AdultNinRecordDocumentEquality implements Equality<AdultNinRecord> {
  const AdultNinRecordDocumentEquality();

  @override
  bool equals(AdultNinRecord? e1, AdultNinRecord? e2) {
    const listEquality = ListEquality();
    return e1?.title == e2?.title &&
        e1?.birthday == e2?.birthday &&
        e1?.city == e2?.city &&
        e1?.state == e2?.state &&
        e1?.postcode == e2?.postcode &&
        e1?.email == e2?.email &&
        e1?.phoneNumber == e2?.phoneNumber &&
        e1?.servicePricesRef == e2?.servicePricesRef &&
        listEquality.equals(e1?.titleDropdownRef, e2?.titleDropdownRef) &&
        e1?.localGovernment == e2?.localGovernment &&
        e1?.currentCountryResidence == e2?.currentCountryResidence &&
        e1?.firstName == e2?.firstName &&
        e1?.middleName == e2?.middleName &&
        e1?.lastName == e2?.lastName &&
        e1?.afternoonShift == e2?.afternoonShift &&
        e1?.appointmentDate == e2?.appointmentDate &&
        e1?.bvnNumber == e2?.bvnNumber &&
        e1?.formerName == e2?.formerName &&
        e1?.eveningShift == e2?.eveningShift &&
        e1?.morningShift == e2?.morningShift &&
        e1?.stateOfOrigin == e2?.stateOfOrigin &&
        e1?.countryOfOrigin == e2?.countryOfOrigin &&
        e1?.countryOfBirth == e2?.countryOfBirth &&
        e1?.maritalStatus == e2?.maritalStatus &&
        e1?.bvnMobileNumber == e2?.bvnMobileNumber &&
        e1?.officeShouldComeToMe == e2?.officeShouldComeToMe &&
        e1?.willComeTooOffice == e2?.willComeTooOffice &&
        e1?.bvnTracking == e2?.bvnTracking &&
        e1?.yesNin == e2?.yesNin &&
        e1?.noNin == e2?.noNin &&
        e1?.note == e2?.note &&
        e1?.preferredName == e2?.preferredName &&
        e1?.user == e2?.user &&
        e1?.gender == e2?.gender &&
        e1?.proofNigerian == e2?.proofNigerian &&
        e1?.houseNoAndStreet == e2?.houseNoAndStreet;
  }

  @override
  int hash(AdultNinRecord? e) => const ListEquality().hash([
        e?.title,
        e?.birthday,
        e?.city,
        e?.state,
        e?.postcode,
        e?.email,
        e?.phoneNumber,
        e?.servicePricesRef,
        e?.titleDropdownRef,
        e?.localGovernment,
        e?.currentCountryResidence,
        e?.firstName,
        e?.middleName,
        e?.lastName,
        e?.afternoonShift,
        e?.appointmentDate,
        e?.bvnNumber,
        e?.formerName,
        e?.eveningShift,
        e?.morningShift,
        e?.stateOfOrigin,
        e?.countryOfOrigin,
        e?.countryOfBirth,
        e?.maritalStatus,
        e?.bvnMobileNumber,
        e?.officeShouldComeToMe,
        e?.willComeTooOffice,
        e?.bvnTracking,
        e?.yesNin,
        e?.noNin,
        e?.note,
        e?.preferredName,
        e?.user,
        e?.gender,
        e?.proofNigerian,
        e?.houseNoAndStreet
      ]);

  @override
  bool isValidKey(Object? o) => o is AdultNinRecord;
}
