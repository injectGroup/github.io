import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

/// Renders either a Material [IconData] or Font Awesome [FaIconData].
Widget buildAppIcon(
  Object? iconData, {
  Key? key,
  double? size,
  Color? color,
}) {
  if (iconData == null) {
    return const SizedBox.shrink();
  }
  if (iconData is FaIconData) {
    return FaIcon(
      iconData,
      key: key,
      size: size,
      color: color,
    );
  }
  if (iconData is IconData) {
    return Icon(
      iconData,
      key: key,
      size: size,
      color: color,
    );
  }
  throw ArgumentError(
    'Unsupported icon type: ${iconData.runtimeType}. '
    'Expected IconData or FaIconData.',
  );
}
