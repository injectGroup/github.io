import '/app_kit/app_theme.dart';
import '/app_kit/app_util.dart';
import '/app_kit/app_widgets.dart';
import 'dart:ui';
import 'under_dev_widget.dart' show UnderDevWidget;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class UnderDevModel extends AppModel<UnderDevWidget> {
  ///  State fields for stateful widgets in this page.

  // State field(s) for Slider widget.
  double? sliderValue;

  @override
  void initState(BuildContext context) {}

  @override
  void dispose() {}
}
