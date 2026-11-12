import '/auth/firebase_auth/auth_util.dart';
import '/flutter_flow/flutter_flow_animations.dart';
import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_pdf_viewer.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import 'dart:math';
import 'dart:ui';
import 'adult_nin_filled_form_copy_widget.dart'
    show AdultNinFilledFormCopyWidget;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_debounce/easy_debounce.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_blurhash/flutter_blurhash.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:octo_image/octo_image.dart';
import 'package:provider/provider.dart';

class AdultNinFilledFormCopyModel
    extends FlutterFlowModel<AdultNinFilledFormCopyWidget> {
  ///  State fields for stateful widgets in this page.

  // State field(s) for sex widget.
  FocusNode? sexFocusNode;
  TextEditingController? sexTextController;
  String? Function(BuildContext, String?)? sexTextControllerValidator;
  // State field(s) for title widget.
  FocusNode? titleFocusNode;
  TextEditingController? titleTextController;
  String? Function(BuildContext, String?)? titleTextControllerValidator;
  // State field(s) for first_name widget.
  FocusNode? firstNameFocusNode;
  TextEditingController? firstNameTextController;
  String? Function(BuildContext, String?)? firstNameTextControllerValidator;
  // State field(s) for middle_name widget.
  FocusNode? middleNameFocusNode;
  TextEditingController? middleNameTextController;
  String? Function(BuildContext, String?)? middleNameTextControllerValidator;
  // State field(s) for last_name widget.
  FocusNode? lastNameFocusNode;
  TextEditingController? lastNameTextController;
  String? Function(BuildContext, String?)? lastNameTextControllerValidator;
  // State field(s) for former_name widget.
  FocusNode? formerNameFocusNode;
  TextEditingController? formerNameTextController;
  String? Function(BuildContext, String?)? formerNameTextControllerValidator;
  // State field(s) for birthday widget.
  FocusNode? birthdayFocusNode;
  TextEditingController? birthdayTextController;
  String? Function(BuildContext, String?)? birthdayTextControllerValidator;
  // State field(s) for country_of_birth widget.
  FocusNode? countryOfBirthFocusNode;
  TextEditingController? countryOfBirthTextController;
  String? Function(BuildContext, String?)?
      countryOfBirthTextControllerValidator;
  // State field(s) for state_of_origin widget.
  FocusNode? stateOfOriginFocusNode;
  TextEditingController? stateOfOriginTextController;
  String? Function(BuildContext, String?)? stateOfOriginTextControllerValidator;
  // State field(s) for local_government widget.
  FocusNode? localGovernmentFocusNode1;
  TextEditingController? localGovernmentTextController1;
  String? Function(BuildContext, String?)?
      localGovernmentTextController1Validator;
  // State field(s) for residential_address widget.
  FocusNode? residentialAddressFocusNode;
  TextEditingController? residentialAddressTextController;
  String? Function(BuildContext, String?)?
      residentialAddressTextControllerValidator;
  // State field(s) for phone_number widget.
  FocusNode? phoneNumberFocusNode1;
  TextEditingController? phoneNumberTextController1;
  String? Function(BuildContext, String?)? phoneNumberTextController1Validator;
  // State field(s) for email widget.
  FocusNode? emailFocusNode;
  TextEditingController? emailTextController;
  String? Function(BuildContext, String?)? emailTextControllerValidator;
  // State field(s) for note_to_use widget.
  FocusNode? noteToUseFocusNode;
  TextEditingController? noteToUseTextController;
  String? Function(BuildContext, String?)? noteToUseTextControllerValidator;
  // State field(s) for Checkbox widget.
  bool? checkboxValue1;
  // State field(s) for Checkbox widget.
  bool? checkboxValue2;
  // State field(s) for nin_number widget.
  FocusNode? ninNumberFocusNode;
  TextEditingController? ninNumberTextController;
  String? Function(BuildContext, String?)? ninNumberTextControllerValidator;
  // State field(s) for nin_tracking_number widget.
  FocusNode? ninTrackingNumberFocusNode;
  TextEditingController? ninTrackingNumberTextController;
  String? Function(BuildContext, String?)?
      ninTrackingNumberTextControllerValidator;
  // State field(s) for nin_reg_phone_number widget.
  FocusNode? ninRegPhoneNumberFocusNode;
  TextEditingController? ninRegPhoneNumberTextController;
  String? Function(BuildContext, String?)?
      ninRegPhoneNumberTextControllerValidator;
  // State field(s) for marital_status widget.
  FocusNode? maritalStatusFocusNode;
  TextEditingController? maritalStatusTextController;
  String? Function(BuildContext, String?)? maritalStatusTextControllerValidator;
  // State field(s) for local_government widget.
  FocusNode? localGovernmentFocusNode2;
  TextEditingController? localGovernmentTextController2;
  String? Function(BuildContext, String?)?
      localGovernmentTextController2Validator;
  // State field(s) for phone_number widget.
  FocusNode? phoneNumberFocusNode2;
  TextEditingController? phoneNumberTextController2;
  String? Function(BuildContext, String?)? phoneNumberTextController2Validator;

  @override
  void initState(BuildContext context) {}

  @override
  void dispose() {
    sexFocusNode?.dispose();
    sexTextController?.dispose();

    titleFocusNode?.dispose();
    titleTextController?.dispose();

    firstNameFocusNode?.dispose();
    firstNameTextController?.dispose();

    middleNameFocusNode?.dispose();
    middleNameTextController?.dispose();

    lastNameFocusNode?.dispose();
    lastNameTextController?.dispose();

    formerNameFocusNode?.dispose();
    formerNameTextController?.dispose();

    birthdayFocusNode?.dispose();
    birthdayTextController?.dispose();

    countryOfBirthFocusNode?.dispose();
    countryOfBirthTextController?.dispose();

    stateOfOriginFocusNode?.dispose();
    stateOfOriginTextController?.dispose();

    localGovernmentFocusNode1?.dispose();
    localGovernmentTextController1?.dispose();

    residentialAddressFocusNode?.dispose();
    residentialAddressTextController?.dispose();

    phoneNumberFocusNode1?.dispose();
    phoneNumberTextController1?.dispose();

    emailFocusNode?.dispose();
    emailTextController?.dispose();

    noteToUseFocusNode?.dispose();
    noteToUseTextController?.dispose();

    ninNumberFocusNode?.dispose();
    ninNumberTextController?.dispose();

    ninTrackingNumberFocusNode?.dispose();
    ninTrackingNumberTextController?.dispose();

    ninRegPhoneNumberFocusNode?.dispose();
    ninRegPhoneNumberTextController?.dispose();

    maritalStatusFocusNode?.dispose();
    maritalStatusTextController?.dispose();

    localGovernmentFocusNode2?.dispose();
    localGovernmentTextController2?.dispose();

    phoneNumberFocusNode2?.dispose();
    phoneNumberTextController2?.dispose();
  }
}
