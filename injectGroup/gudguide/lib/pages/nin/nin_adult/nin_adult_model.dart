import '/auth/firebase_auth/auth_util.dart';
import '/backend/backend.dart';
import '/backend/firebase_storage/storage.dart';
import '/backend/stripe/payment_manager.dart';
import '/components/thanks_for_paying_popup/thanks_for_paying_popup_widget.dart';
import '/flutter_flow/flutter_flow_calendar.dart';
import '/flutter_flow/flutter_flow_credit_card_form.dart';
import '/flutter_flow/flutter_flow_drop_down.dart';
import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_pdf_viewer.dart';
import '/flutter_flow/flutter_flow_radio_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import '/flutter_flow/form_field_controller.dart';
import '/flutter_flow/upload_data.dart';
import 'dart:ui';
import 'nin_adult_widget.dart' show NinAdultWidget;
import 'package:smooth_page_indicator/smooth_page_indicator.dart'
    as smooth_page_indicator;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_debounce/easy_debounce.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:webviewx_plus/webviewx_plus.dart';

class NinAdultModel extends FlutterFlowModel<NinAdultWidget> {
  ///  Local state fields for this page.

  DateTime? startDate;

  ///  State fields for stateful widgets in this page.

  final formKey = GlobalKey<FormState>();
  // State field(s) for PageView widget.
  PageController? pageViewController;

  int get pageViewCurrentIndex => pageViewController != null &&
          pageViewController!.hasClients &&
          pageViewController!.page != null
      ? pageViewController!.page!.round()
      : 0;
  // State field(s) for bvnTracking widget.
  FocusNode? bvnTrackingFocusNode;
  TextEditingController? bvnTrackingTextController;
  String? Function(BuildContext, String?)? bvnTrackingTextControllerValidator;
  // State field(s) for bvn_Number widget.
  FocusNode? bvnNumberFocusNode;
  TextEditingController? bvnNumberTextController;
  String? Function(BuildContext, String?)? bvnNumberTextControllerValidator;
  // State field(s) for bvnMobileNumber widget.
  FocusNode? bvnMobileNumberFocusNode;
  TextEditingController? bvnMobileNumberTextController;
  String? Function(BuildContext, String?)?
      bvnMobileNumberTextControllerValidator;
  // State field(s) for title_dropdown widget.
  String? titleDropdownValue;
  FormFieldController<String>? titleDropdownValueController;
  // State field(s) for gender widget.
  String? genderValue;
  FormFieldController<String>? genderValueController;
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
  // State field(s) for prefered_name widget.
  FocusNode? preferedNameFocusNode;
  TextEditingController? preferedNameTextController;
  String? Function(BuildContext, String?)? preferedNameTextControllerValidator;
  // State field(s) for marital_status widget.
  String? maritalStatusValue;
  FormFieldController<String>? maritalStatusValueController;
  DateTime? datePicked;
  // State field(s) for country_birth widget.
  FocusNode? countryBirthFocusNode;
  TextEditingController? countryBirthTextController;
  String? Function(BuildContext, String?)? countryBirthTextControllerValidator;
  // State field(s) for state_of_origin widget.
  String? stateOfOriginValue;
  FormFieldController<String>? stateOfOriginValueController;
  // State field(s) for local_government widget.
  String? localGovernmentValue;
  FormFieldController<String>? localGovernmentValueController;
  // State field(s) for postcode_search widget.
  FocusNode? postcodeSearchFocusNode;
  TextEditingController? postcodeSearchTextController;
  String? Function(BuildContext, String?)?
      postcodeSearchTextControllerValidator;
  // State field(s) for appartment widget.
  FocusNode? appartmentFocusNode;
  TextEditingController? appartmentTextController;
  String? Function(BuildContext, String?)? appartmentTextControllerValidator;
  // State field(s) for city widget.
  FocusNode? cityFocusNode;
  TextEditingController? cityTextController;
  String? Function(BuildContext, String?)? cityTextControllerValidator;
  // State field(s) for state widget.
  FocusNode? stateFocusNode;
  TextEditingController? stateTextController;
  String? Function(BuildContext, String?)? stateTextControllerValidator;
  // State field(s) for post_code widget.
  FocusNode? postCodeFocusNode;
  TextEditingController? postCodeTextController;
  String? Function(BuildContext, String?)? postCodeTextControllerValidator;
  bool isDataUploading = false;
  FFUploadedFile uploadedLocalFile =
      FFUploadedFile(bytes: Uint8List.fromList([]));
  String uploadedFileUrl = '';

  // Stores action output result for [Backend Call - Create Document] action in me_come widget.
  AdultNinRecord? adultNinDocument;
  // State field(s) for Calendar widget.
  DateTimeRange? calendarSelectedDay;
  // State field(s) for morning_check widget.
  bool? morningCheckValue;
  // State field(s) for afternoon_check widget.
  bool? afternoonCheckValue;
  // State field(s) for evening_check widget.
  bool? eveningCheckValue;
  // State field(s) for Phone_number widget.
  FocusNode? phoneNumberFocusNode;
  TextEditingController? phoneNumberTextController;
  String? Function(BuildContext, String?)? phoneNumberTextControllerValidator;
  // State field(s) for email widget.
  FocusNode? emailFocusNode;
  TextEditingController? emailTextController;
  String? Function(BuildContext, String?)? emailTextControllerValidator;
  // State field(s) for RadioButton widget.
  FormFieldController<String>? radioButtonValueController;
  // State field(s) for note_to_use widget.
  FocusNode? noteToUseFocusNode;
  TextEditingController? noteToUseTextController;
  String? Function(BuildContext, String?)? noteToUseTextControllerValidator;
  // State field(s) for CreditCardForm widget.
  final creditCardFormKey = GlobalKey<FormState>();
  CreditCardModel creditCardInfo = emptyCreditCard();
  // Stores action output result for [Stripe Payment] action in pay_btn widget.
  String? paymentId;

  @override
  void initState(BuildContext context) {
    calendarSelectedDay = DateTimeRange(
      start: DateTime.now().startOfDay,
      end: DateTime.now().endOfDay,
    );
  }

  @override
  void dispose() {
    bvnTrackingFocusNode?.dispose();
    bvnTrackingTextController?.dispose();

    bvnNumberFocusNode?.dispose();
    bvnNumberTextController?.dispose();

    bvnMobileNumberFocusNode?.dispose();
    bvnMobileNumberTextController?.dispose();

    firstNameFocusNode?.dispose();
    firstNameTextController?.dispose();

    middleNameFocusNode?.dispose();
    middleNameTextController?.dispose();

    lastNameFocusNode?.dispose();
    lastNameTextController?.dispose();

    formerNameFocusNode?.dispose();
    formerNameTextController?.dispose();

    preferedNameFocusNode?.dispose();
    preferedNameTextController?.dispose();

    countryBirthFocusNode?.dispose();
    countryBirthTextController?.dispose();

    postcodeSearchFocusNode?.dispose();
    postcodeSearchTextController?.dispose();

    appartmentFocusNode?.dispose();
    appartmentTextController?.dispose();

    cityFocusNode?.dispose();
    cityTextController?.dispose();

    stateFocusNode?.dispose();
    stateTextController?.dispose();

    postCodeFocusNode?.dispose();
    postCodeTextController?.dispose();

    phoneNumberFocusNode?.dispose();
    phoneNumberTextController?.dispose();

    emailFocusNode?.dispose();
    emailTextController?.dispose();

    noteToUseFocusNode?.dispose();
    noteToUseTextController?.dispose();
  }

  /// Additional helper methods.
  String? get radioButtonValue => radioButtonValueController?.value;
}
