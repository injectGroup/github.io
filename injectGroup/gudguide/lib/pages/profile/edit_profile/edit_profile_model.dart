import '/auth/firebase_auth/auth_util.dart';
import '/backend/backend.dart';
import '/components/upload_photo_popup/upload_photo_popup_widget.dart';
import '/flutter_flow/flutter_flow_drop_down.dart';
import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import '/flutter_flow/form_field_controller.dart';
import 'dart:ui';
import 'edit_profile_widget.dart' show EditProfileWidget;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_debounce/easy_debounce.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_blurhash/flutter_blurhash.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:octo_image/octo_image.dart';
import 'package:provider/provider.dart';
import 'package:webviewx_plus/webviewx_plus.dart';

class EditProfileModel extends FlutterFlowModel<EditProfileWidget> {
  ///  State fields for stateful widgets in this page.

  final formKey = GlobalKey<FormState>();
  // State field(s) for title widget.
  String? titleValue;
  FormFieldController<String>? titleValueController;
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
  DateTime? datePicked;
  // State field(s) for phone_number widget.
  FocusNode? phoneNumberFocusNode;
  TextEditingController? phoneNumberTextController;
  String? Function(BuildContext, String?)? phoneNumberTextControllerValidator;
  // State field(s) for nin_number widget.
  FocusNode? ninNumberFocusNode;
  TextEditingController? ninNumberTextController;
  String? Function(BuildContext, String?)? ninNumberTextControllerValidator;
  // State field(s) for state_of_origin widget.
  String? stateOfOriginValue;
  FormFieldController<String>? stateOfOriginValueController;
  // State field(s) for local_government widget.
  String? localGovernmentValue;
  FormFieldController<String>? localGovernmentValueController;
  // State field(s) for country_of_residence widget.
  FocusNode? countryOfResidenceFocusNode;
  TextEditingController? countryOfResidenceTextController;
  String? Function(BuildContext, String?)?
      countryOfResidenceTextControllerValidator;
  // State field(s) for current_country_address widget.
  FocusNode? currentCountryAddressFocusNode;
  TextEditingController? currentCountryAddressTextController;
  String? Function(BuildContext, String?)?
      currentCountryAddressTextControllerValidator;

  @override
  void initState(BuildContext context) {}

  @override
  void dispose() {
    firstNameFocusNode?.dispose();
    firstNameTextController?.dispose();

    middleNameFocusNode?.dispose();
    middleNameTextController?.dispose();

    lastNameFocusNode?.dispose();
    lastNameTextController?.dispose();

    phoneNumberFocusNode?.dispose();
    phoneNumberTextController?.dispose();

    ninNumberFocusNode?.dispose();
    ninNumberTextController?.dispose();

    countryOfResidenceFocusNode?.dispose();
    countryOfResidenceTextController?.dispose();

    currentCountryAddressFocusNode?.dispose();
    currentCountryAddressTextController?.dispose();
  }
}
