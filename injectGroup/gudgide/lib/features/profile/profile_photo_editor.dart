import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/identity_upload.dart';
import 'package:gudgide/services/public_profile_service.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';
import 'package:gudgide/widgets/profile_photo_cropper_screen.dart';
import 'package:image_picker/image_picker.dart';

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

  /// Gallery pick, then crop and upload into the shared profile photo fields.
  static Future<void> pickAndUpload(
    BuildContext context,
    SessionState session,
  ) async {
    final notices = InlineNoticeManager.instance;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 2400,
      );
      if (picked == null || !context.mounted) return;
      final bytes = await picked.readAsBytes();
      if (!context.mounted) return;
      await cropAndUpload(context, session, image: MemoryImage(bytes));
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
