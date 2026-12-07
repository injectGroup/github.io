import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/identity_upload.dart';
import 'package:gudgide/services/public_profile_service.dart';
import 'package:gudgide/features/journey/journey_chat_document_attach.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_pickers.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_flow.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';
import 'package:gudgide/widgets/profile_photo_cropper_screen.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Shared pick / crop / upload for the single account [UserProfile.profilePhotoUrl].
///
/// Why: Staff profile and member Profile must show and edit the same face —
/// employment identity stays separate, but the photo is one source of truth.
abstract final class ProfilePhotoEditor {
  static const noticeSlotId = 'upload-profile_photo';

  /// Open the crop editor on the current session photo (bytes or network).
  static Future<void> openCurrent(BuildContext context, SessionState session) async {
    final bytes = session.profilePhotoBytes;
    final network = ProfilePhotoAvatar.httpUrl(session.profile.profilePhotoUrl);
    final ImageProvider? current = (bytes != null && bytes.isNotEmpty)
        ? MemoryImage(bytes)
        : network == null
            ? null
            : NetworkImage(network);
    await cropAndUpload(context, session, image: current);
  }

  /// Shared Upload options sheet, then crop and upload the profile photo.
  static Future<void> pickAndUpload(
    BuildContext context,
    SessionState session,
  ) async {
    final notices = InlineNoticeManager.instance;
    try {
      final captureKind =
          await WorkspaceDocumentPickers.promptCaptureKind(context);
      if (captureKind == null || !context.mounted) return;
      final kind = workspaceDocCaptureKindFromChoice(captureKind);
      if (kind == WorkspaceDocCaptureKind.video ||
          kind == WorkspaceDocCaptureKind.files) {
        final result = await JourneyChatDocumentAttach.promptAndUpload(
          context,
          session: session,
          preselectedCaptureKind: captureKind,
        );
        if (!context.mounted || result == null) return;
        TopNoticeMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.confirmationLabel)),
        );
        return;
      }
      final captured = await WorkspaceDocumentScanFlow.captureAndEdit(
        context,
        kind: kind,
        editTitle: 'Edit profile photo',
      );
      if (captured == null || !context.mounted) return;
      if (!captured.isImage || captured.bytes.isEmpty) {
        notices.error(noticeSlotId, 'Use an image for your profile picture');
        return;
      }
      await cropAndUpload(
        context,
        session,
        image: MemoryImage(captured.bytes),
      );
    } catch (e) {
      notices.error(noticeSlotId, 'Photo could not be opened — try again');
      debugPrint('profile_photo_pick_failed error=$e');
    }
  }

  static Future<void> cropAndUpload(
    BuildContext context,
    SessionState session, {
    required ImageProvider? image,
  }) async {
    final cropped = await ProfilePhotoCropperScreen.open(context, image: image);
    if (cropped == null || !context.mounted) return;
    await _upload(context, session, preparedBytes: cropped);
  }

  static Future<void> _upload(
    BuildContext context,
    SessionState session, {
    required Uint8List preparedBytes,
  }) async {
    final notices = InlineNoticeManager.instance;
    try {
      notices.loading(noticeSlotId, 'Uploading photo…');
      // Why: show immediately — NetworkImage can fail on web CORS until reload.
      session.setProfilePhotoBytes(preparedBytes);
      final url = await IdentityUploadService().uploadIdentityImage(
        bytes: preparedBytes,
        label: 'profile_photo',
        contentType: 'image/png',
      );
      if (ProfilePhotoAvatar.httpUrl(url) == null) {
        throw StateError('upload_missing_url');
      }
      session.patchProfile((cur) => cur.copyWith(profilePhotoUrl: url));
      await AuthService().persistProfile(session);
      final uid = session.profile.uid;
      if (uid != null && uid.isNotEmpty) {
        PublicProfileService.invalidate(uid);
      }
      notices.success(noticeSlotId, 'Photo uploaded and saved');
    } catch (e) {
      // Why: drop optimistic preview so a failed upload does not look saved.
      session.setProfilePhotoBytes(null);
      final message = e.toString().contains('image_too_large')
          ? 'Photo is too large — try a smaller photo'
          : e.toString().contains('not_signed_in')
              ? 'Sign in again to upload'
              : 'Photo upload failed — try again';
      notices.error(noticeSlotId, message);
      debugPrint('profile_upload_failed label=profile_photo error=$e');
    }
  }
}
