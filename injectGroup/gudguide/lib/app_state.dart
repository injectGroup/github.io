import 'package:flutter/material.dart';
import '/backend/backend.dart';
import '/backend/schema/structs/index.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'flutter_flow/flutter_flow_util.dart';

class FFAppState extends ChangeNotifier {
  static FFAppState _instance = FFAppState._internal();

  factory FFAppState() {
    return _instance;
  }

  FFAppState._internal();

  static void reset() {
    _instance = FFAppState._internal();
  }

  Future initializePersistedState() async {
    prefs = await SharedPreferences.getInstance();
    _safeInit(() {
      _yesRegisteredForNin =
          prefs.getBool('ff_yesRegisteredForNin') ?? _yesRegisteredForNin;
    });
    _safeInit(() {
      _noDidNotRegisterForNin =
          prefs.getBool('ff_noDidNotRegisterForNin') ?? _noDidNotRegisterForNin;
    });
    _safeInit(() {
      _stateOfOrigin = prefs.getString('ff_stateOfOrigin') ?? _stateOfOrigin;
    });
    _safeInit(() {
      _firstNameSave = prefs.getString('ff_firstNameSave') ?? _firstNameSave;
    });
    _safeInit(() {
      _middleNameSave = prefs.getString('ff_middleNameSave') ?? _middleNameSave;
    });
    _safeInit(() {
      _lastNameSave = prefs.getString('ff_lastNameSave') ?? _lastNameSave;
    });
    _safeInit(() {
      _selectedDate = prefs.containsKey('ff_selectedDate')
          ? DateTime.fromMillisecondsSinceEpoch(
              prefs.getInt('ff_selectedDate')!)
          : _selectedDate;
    });
    _safeInit(() {
      _eveningUnchecked =
          prefs.getString('ff_eveningUnchecked') ?? _eveningUnchecked;
    });
    _safeInit(() {
      _eveningChecked = prefs.containsKey('ff_eveningChecked')
          ? DateTime.fromMillisecondsSinceEpoch(
              prefs.getInt('ff_eveningChecked')!)
          : _eveningChecked;
    });
    _safeInit(() {
      _title = prefs.getString('ff_title') ?? _title;
    });
  }

  void update(VoidCallback callback) {
    callback();
    notifyListeners();
  }

  late SharedPreferences prefs;

  bool _emailError = false;
  bool get emailError => _emailError;
  set emailError(bool value) {
    _emailError = value;
  }

  bool _passwordError = false;
  bool get passwordError => _passwordError;
  set passwordError(bool value) {
    _passwordError = value;
  }

  bool _confirmPasswordError = false;
  bool get confirmPasswordError => _confirmPasswordError;
  set confirmPasswordError(bool value) {
    _confirmPasswordError = value;
  }

  bool _hide = false;
  bool get hide => _hide;
  set hide(bool value) {
    _hide = value;
  }

  bool _meComeHide = false;
  bool get meComeHide => _meComeHide;
  set meComeHide(bool value) {
    _meComeHide = value;
  }

  bool _youComeHide = false;
  bool get youComeHide => _youComeHide;
  set youComeHide(bool value) {
    _youComeHide = value;
  }

  bool _OfficeComeCost = false;
  bool get OfficeComeCost => _OfficeComeCost;
  set OfficeComeCost(bool value) {
    _OfficeComeCost = value;
  }

  bool _meComeCost = false;
  bool get meComeCost => _meComeCost;
  set meComeCost(bool value) {
    _meComeCost = value;
  }

  bool _morningUnChecked = false;
  bool get morningUnChecked => _morningUnChecked;
  set morningUnChecked(bool value) {
    _morningUnChecked = value;
  }

  bool _morningChecked = false;
  bool get morningChecked => _morningChecked;
  set morningChecked(bool value) {
    _morningChecked = value;
  }

  bool _afternoonUnChecked = false;
  bool get afternoonUnChecked => _afternoonUnChecked;
  set afternoonUnChecked(bool value) {
    _afternoonUnChecked = value;
  }

  bool _afternoonChecked = false;
  bool get afternoonChecked => _afternoonChecked;
  set afternoonChecked(bool value) {
    _afternoonChecked = value;
  }

  bool _officeRowTotal = false;
  bool get officeRowTotal => _officeRowTotal;
  set officeRowTotal(bool value) {
    _officeRowTotal = value;
  }

  bool _youRowTotal = false;
  bool get youRowTotal => _youRowTotal;
  set youRowTotal(bool value) {
    _youRowTotal = value;
  }

  bool _yesRegisteredForNin = false;
  bool get yesRegisteredForNin => _yesRegisteredForNin;
  set yesRegisteredForNin(bool value) {
    _yesRegisteredForNin = value;
    prefs.setBool('ff_yesRegisteredForNin', value);
  }

  bool _noDidNotRegisterForNin = false;
  bool get noDidNotRegisterForNin => _noDidNotRegisterForNin;
  set noDidNotRegisterForNin(bool value) {
    _noDidNotRegisterForNin = value;
    prefs.setBool('ff_noDidNotRegisterForNin', value);
  }

  String _stateOfOrigin = '';
  String get stateOfOrigin => _stateOfOrigin;
  set stateOfOrigin(String value) {
    _stateOfOrigin = value;
    prefs.setString('ff_stateOfOrigin', value);
  }

  String _firstNameSave = '';
  String get firstNameSave => _firstNameSave;
  set firstNameSave(String value) {
    _firstNameSave = value;
    prefs.setString('ff_firstNameSave', value);
  }

  String _middleNameSave = '';
  String get middleNameSave => _middleNameSave;
  set middleNameSave(String value) {
    _middleNameSave = value;
    prefs.setString('ff_middleNameSave', value);
  }

  String _lastNameSave = '';
  String get lastNameSave => _lastNameSave;
  set lastNameSave(String value) {
    _lastNameSave = value;
    prefs.setString('ff_lastNameSave', value);
  }

  DateTime? _selectedDate = DateTime.fromMillisecondsSinceEpoch(1692345780000);
  DateTime? get selectedDate => _selectedDate;
  set selectedDate(DateTime? value) {
    _selectedDate = value;
    value != null
        ? prefs.setInt('ff_selectedDate', value.millisecondsSinceEpoch)
        : prefs.remove('ff_selectedDate');
  }

  String _eveningUnchecked = '';
  String get eveningUnchecked => _eveningUnchecked;
  set eveningUnchecked(String value) {
    _eveningUnchecked = value;
    prefs.setString('ff_eveningUnchecked', value);
  }

  DateTime? _eveningChecked =
      DateTime.fromMillisecondsSinceEpoch(1692373680000);
  DateTime? get eveningChecked => _eveningChecked;
  set eveningChecked(DateTime? value) {
    _eveningChecked = value;
    value != null
        ? prefs.setInt('ff_eveningChecked', value.millisecondsSinceEpoch)
        : prefs.remove('ff_eveningChecked');
  }

  String _title = '';
  String get title => _title;
  set title(String value) {
    _title = value;
    prefs.setString('ff_title', value);
  }
}

void _safeInit(Function() initializeField) {
  try {
    initializeField();
  } catch (_) {}
}

Future _safeInitAsync(Function() initializeField) async {
  try {
    await initializeField();
  } catch (_) {}
}
