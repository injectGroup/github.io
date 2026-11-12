import '/components/downloadappbanner/downloadappbanner_widget.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import 'dart:ui';
import 'about_widget.dart' show AboutWidget;
import 'package:sticky_headers/sticky_headers.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class AboutModel extends FlutterFlowModel<AboutWidget> {
  ///  State fields for stateful widgets in this page.

  // State field(s) for CheckboxListTile widget.
  bool? checkboxListTileValue;
  // State field(s) for india widget.
  bool? indiaValue;
  // State field(s) for germany widget.
  bool? germanyValue;
  // State field(s) for italy widget.
  bool? italyValue;
  // State field(s) for china widget.
  bool? chinaValue;
  // State field(s) for bangladesh widget.
  bool? bangladeshValue;
  // State field(s) for france widget.
  bool? franceValue;
  // State field(s) for kenya widget.
  bool? kenyaValue;
  // State field(s) for ghana widget.
  bool? ghanaValue;
  // State field(s) for jamaica widget.
  bool? jamaicaValue;
  // State field(s) for canada widget.
  bool? canadaValue;
  // State field(s) for brazil widget.
  bool? brazilValue;
  // State field(s) for Aaustralia widget.
  bool? aaustraliaValue;
  // State field(s) for hungary widget.
  bool? hungaryValue;
  // Model for downloadappbanner component.
  late DownloadappbannerModel downloadappbannerModel;

  @override
  void initState(BuildContext context) {
    downloadappbannerModel =
        createModel(context, () => DownloadappbannerModel());
  }

  @override
  void dispose() {
    downloadappbannerModel.dispose();
  }
}
