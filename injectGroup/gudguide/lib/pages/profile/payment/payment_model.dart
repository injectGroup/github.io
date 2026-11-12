import '/flutter_flow/flutter_flow_credit_card_form.dart';
import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import 'dart:ui';
import 'payment_widget.dart' show PaymentWidget;
import 'package:easy_debounce/easy_debounce.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class PaymentModel extends FlutterFlowModel<PaymentWidget> {
  ///  State fields for stateful widgets in this page.

  // State field(s) for bank_account_number widget.
  FocusNode? bankAccountNumberFocusNode;
  TextEditingController? bankAccountNumberTextController;
  late bool bankAccountNumberVisibility;
  String? Function(BuildContext, String?)?
      bankAccountNumberTextControllerValidator;
  // State field(s) for bank_sort_code widget.
  FocusNode? bankSortCodeFocusNode;
  TextEditingController? bankSortCodeTextController;
  late bool bankSortCodeVisibility;
  String? Function(BuildContext, String?)? bankSortCodeTextControllerValidator;
  // State field(s) for Account_confirmation_code widget.
  FocusNode? accountConfirmationCodeFocusNode;
  TextEditingController? accountConfirmationCodeTextController;
  late bool accountConfirmationCodeVisibility;
  String? Function(BuildContext, String?)?
      accountConfirmationCodeTextControllerValidator;
  // State field(s) for CreditCardForm widget.
  final creditCardFormKey = GlobalKey<FormState>();
  CreditCardModel creditCardInfo = emptyCreditCard();

  @override
  void initState(BuildContext context) {
    bankAccountNumberVisibility = false;
    bankSortCodeVisibility = false;
    accountConfirmationCodeVisibility = false;
  }

  @override
  void dispose() {
    bankAccountNumberFocusNode?.dispose();
    bankAccountNumberTextController?.dispose();

    bankSortCodeFocusNode?.dispose();
    bankSortCodeTextController?.dispose();

    accountConfirmationCodeFocusNode?.dispose();
    accountConfirmationCodeTextController?.dispose();
  }
}
