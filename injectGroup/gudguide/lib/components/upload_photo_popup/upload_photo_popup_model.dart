import '/auth/firebase_auth/auth_util.dart';
import '/backend/backend.dart';
import '/backend/firebase_storage/storage.dart';
import '/app_kit/app_theme.dart';
import '/app_kit/app_util.dart';
import '/app_kit/app_widgets.dart';
import '/app_kit/upload_data.dart';
import 'dart:ui';
import 'upload_photo_popup_widget.dart' show UploadPhotoPopupWidget;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class UploadPhotoPopupModel extends AppModel<UploadPhotoPopupWidget> {
  ///  State fields for stateful widgets in this component.

  bool isDataUploading = false;
  AppUploadedFile uploadedLocalFile =
      AppUploadedFile(bytes: Uint8List.fromList([]));
  String uploadedFileUrl = '';

  @override
  void initState(BuildContext context) {}

  @override
  void dispose() {}
}
