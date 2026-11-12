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
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import '/flutter_flow/form_field_controller.dart';
import '/flutter_flow/upload_data.dart';
import 'dart:ui';
import 'express_passport_widget.dart' show ExpressPassportWidget;
import 'package:smooth_page_indicator/smooth_page_indicator.dart'
    as smooth_page_indicator;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_debounce/easy_debounce.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:webviewx_plus/webviewx_plus.dart';

class ExpressPassportModel extends FlutterFlowModel<ExpressPassportWidget> {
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
  // State field(s) for passport_number widget.
  FocusNode? passportNumberFocusNode;
  TextEditingController? passportNumberTextController;
  String? Function(BuildContext, String?)?
      passportNumberTextControllerValidator;
  // State field(s) for pages widget.
  FocusNode? pagesFocusNode;
  TextEditingController? pagesTextController;
  String? Function(BuildContext, String?)? pagesTextControllerValidator;
  // State field(s) for nin_number widget.
  FocusNode? ninNumberFocusNode;
  TextEditingController? ninNumberTextController;
  String? Function(BuildContext, String?)? ninNumberTextControllerValidator;
  // State field(s) for title_dropdown widget.
  String? titleDropdownValue;
  FormFieldController<String>? titleDropdownValueController;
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
  // State field(s) for prefered_name1 widget.
  FocusNode? preferedName1FocusNode;
  TextEditingController? preferedName1TextController;
  String? Function(BuildContext, String?)? preferedName1TextControllerValidator;
  // State field(s) for sex widget.
  String? sexValue;
  FormFieldController<String>? sexValueController;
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
  // State field(s) for title widget.
  String? titleValue;
  FormFieldController<String>? titleValueController;
  // State field(s) for TextField widget.
  FocusNode? textFieldFocusNode;
  TextEditingController? textController10;
  String? Function(BuildContext, String?)? textController10Validator;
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
  // State field(s) for name widget.
  FocusNode? nameFocusNode;
  TextEditingController? nameTextController;
  String? Function(BuildContext, String?)? nameTextControllerValidator;
  // State field(s) for phone widget.
  FocusNode? phoneFocusNode1;
  TextEditingController? phoneTextController1;
  String? Function(BuildContext, String?)? phoneTextController1Validator;
  // State field(s) for relationship widget.
  FocusNode? relationshipFocusNode;
  TextEditingController? relationshipTextController;
  String? Function(BuildContext, String?)? relationshipTextControllerValidator;
  // State field(s) for address widget.
  FocusNode? addressFocusNode;
  TextEditingController? addressTextController;
  String? Function(BuildContext, String?)? addressTextControllerValidator;
  bool isDataUploading1 = false;
  FFUploadedFile uploadedLocalFile1 =
      FFUploadedFile(bytes: Uint8List.fromList([]));
  String uploadedFileUrl1 = '';

  bool isDataUploading2 = false;
  FFUploadedFile uploadedLocalFile2 =
      FFUploadedFile(bytes: Uint8List.fromList([]));
  String uploadedFileUrl2 = '';

  bool isDataUploading3 = false;
  FFUploadedFile uploadedLocalFile3 =
      FFUploadedFile(bytes: Uint8List.fromList([]));
  String uploadedFileUrl3 = '';

  // State field(s) for Calendar widget.
  DateTimeRange? calendarSelectedDay1;
  bool isDataUploading4 = false;
  FFUploadedFile uploadedLocalFile4 =
      FFUploadedFile(bytes: Uint8List.fromList([]));
  String uploadedFileUrl4 = '';

  // State field(s) for Calendar widget.
  DateTimeRange? calendarSelectedDay2;
  // State field(s) for Phone widget.
  FocusNode? phoneFocusNode2;
  TextEditingController? phoneTextController2;
  String? Function(BuildContext, String?)? phoneTextController2Validator;
  // State field(s) for email widget.
  FocusNode? emailFocusNode;
  TextEditingController? emailTextController;
  String? Function(BuildContext, String?)? emailTextControllerValidator;
  // State field(s) for CreditCardForm widget.
  final creditCardFormKey = GlobalKey<FormState>();
  CreditCardModel creditCardInfo = emptyCreditCard();
  // Stores action output result for [Stripe Payment] action in pay_btn widget.
  String? paymentId;

  @override
  void initState(BuildContext context) {
    calendarSelectedDay1 = DateTimeRange(
      start: DateTime.now().startOfDay,
      end: DateTime.now().endOfDay,
    );
    calendarSelectedDay2 = DateTimeRange(
      start: DateTime.now().startOfDay,
      end: DateTime.now().endOfDay,
    );
  }

  @override
  void dispose() {
    passportNumberFocusNode?.dispose();
    passportNumberTextController?.dispose();

    pagesFocusNode?.dispose();
    pagesTextController?.dispose();

    ninNumberFocusNode?.dispose();
    ninNumberTextController?.dispose();

    firstNameFocusNode?.dispose();
    firstNameTextController?.dispose();

    middleNameFocusNode?.dispose();
    middleNameTextController?.dispose();

    lastNameFocusNode?.dispose();
    lastNameTextController?.dispose();

    formerNameFocusNode?.dispose();
    formerNameTextController?.dispose();

    preferedName1FocusNode?.dispose();
    preferedName1TextController?.dispose();

    countryBirthFocusNode?.dispose();
    countryBirthTextController?.dispose();

    textFieldFocusNode?.dispose();
    textController10?.dispose();

    appartmentFocusNode?.dispose();
    appartmentTextController?.dispose();

    cityFocusNode?.dispose();
    cityTextController?.dispose();

    stateFocusNode?.dispose();
    stateTextController?.dispose();

    postCodeFocusNode?.dispose();
    postCodeTextController?.dispose();

    nameFocusNode?.dispose();
    nameTextController?.dispose();

    phoneFocusNode1?.dispose();
    phoneTextController1?.dispose();

    relationshipFocusNode?.dispose();
    relationshipTextController?.dispose();

    addressFocusNode?.dispose();
    addressTextController?.dispose();

    phoneFocusNode2?.dispose();
    phoneTextController2?.dispose();

    emailFocusNode?.dispose();
    emailTextController?.dispose();
  }
}
