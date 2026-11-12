import '/backend/firebase_storage/storage.dart';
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
import 'nin_btm_widget.dart' show NinBtmWidget;
import 'package:smooth_page_indicator/smooth_page_indicator.dart'
    as smooth_page_indicator;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class NinBtmModel extends FlutterFlowModel<NinBtmWidget> {
  ///  State fields for stateful widgets in this component.

  final formKey = GlobalKey<FormState>();
  // State field(s) for PageView widget.
  PageController? pageViewController;

  int get pageViewCurrentIndex => pageViewController != null &&
          pageViewController!.hasClients &&
          pageViewController!.page != null
      ? pageViewController!.page!.round()
      : 0;
  // State field(s) for RadioButton widget.
  FormFieldController<String>? radioButtonValueController1;
  // State field(s) for TextField widget.
  FocusNode? textFieldFocusNode;
  TextEditingController? textController1;
  String? Function(BuildContext, String?)? textController1Validator;
  // State field(s) for title widget.
  String? titleValue1;
  FormFieldController<String>? titleValueController1;
  // State field(s) for first_name widget.
  FocusNode? firstNameFocusNode1;
  TextEditingController? firstNameTextController1;
  String? Function(BuildContext, String?)? firstNameTextController1Validator;
  // State field(s) for first_name widget.
  FocusNode? firstNameFocusNode2;
  TextEditingController? firstNameTextController2;
  String? Function(BuildContext, String?)? firstNameTextController2Validator;
  // State field(s) for first_name widget.
  FocusNode? firstNameFocusNode3;
  TextEditingController? firstNameTextController3;
  String? Function(BuildContext, String?)? firstNameTextController3Validator;
  // State field(s) for first_name widget.
  FocusNode? firstNameFocusNode4;
  TextEditingController? firstNameTextController4;
  String? Function(BuildContext, String?)? firstNameTextController4Validator;
  DateTime? datePicked;
  // State field(s) for RadioButton widget.
  FormFieldController<String>? radioButtonValueController2;
  // State field(s) for title widget.
  String? titleValue2;
  FormFieldController<String>? titleValueController2;
  // State field(s) for title widget.
  String? titleValue3;
  FormFieldController<String>? titleValueController3;
  // State field(s) for first_name widget.
  FocusNode? firstNameFocusNode5;
  TextEditingController? firstNameTextController5;
  String? Function(BuildContext, String?)? firstNameTextController5Validator;
  // State field(s) for first_name widget.
  FocusNode? firstNameFocusNode6;
  TextEditingController? firstNameTextController6;
  String? Function(BuildContext, String?)? firstNameTextController6Validator;
  // State field(s) for first_name widget.
  FocusNode? firstNameFocusNode7;
  TextEditingController? firstNameTextController7;
  String? Function(BuildContext, String?)? firstNameTextController7Validator;
  // State field(s) for first_name widget.
  FocusNode? firstNameFocusNode8;
  TextEditingController? firstNameTextController8;
  String? Function(BuildContext, String?)? firstNameTextController8Validator;
  bool isDataUploading1 = false;
  FFUploadedFile uploadedLocalFile1 =
      FFUploadedFile(bytes: Uint8List.fromList([]));
  String uploadedFileUrl1 = '';

  bool isDataUploading2 = false;
  FFUploadedFile uploadedLocalFile2 =
      FFUploadedFile(bytes: Uint8List.fromList([]));
  String uploadedFileUrl2 = '';

  // State field(s) for Calendar widget.
  DateTimeRange? calendarSelectedDay;
  // State field(s) for CreditCardForm widget.
  final creditCardFormKey = GlobalKey<FormState>();
  CreditCardModel creditCardInfo = emptyCreditCard();

  @override
  void initState(BuildContext context) {
    calendarSelectedDay = DateTimeRange(
      start: DateTime.now().startOfDay,
      end: DateTime.now().endOfDay,
    );
  }

  @override
  void dispose() {
    textFieldFocusNode?.dispose();
    textController1?.dispose();

    firstNameFocusNode1?.dispose();
    firstNameTextController1?.dispose();

    firstNameFocusNode2?.dispose();
    firstNameTextController2?.dispose();

    firstNameFocusNode3?.dispose();
    firstNameTextController3?.dispose();

    firstNameFocusNode4?.dispose();
    firstNameTextController4?.dispose();

    firstNameFocusNode5?.dispose();
    firstNameTextController5?.dispose();

    firstNameFocusNode6?.dispose();
    firstNameTextController6?.dispose();

    firstNameFocusNode7?.dispose();
    firstNameTextController7?.dispose();

    firstNameFocusNode8?.dispose();
    firstNameTextController8?.dispose();
  }

  /// Additional helper methods.
  String? get radioButtonValue1 => radioButtonValueController1?.value;
  String? get radioButtonValue2 => radioButtonValueController2?.value;
}
