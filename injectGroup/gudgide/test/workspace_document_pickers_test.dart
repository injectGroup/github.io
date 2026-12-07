import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/journey/journey_chat_document_attach.dart';

void main() {
  test('shared pickers expose destination, custom, and capture sheets', () {
    final source = File(
      'lib/features/workspace/workspace_document_pickers.dart',
    ).readAsStringSync();
    expect(source.contains('promptDestination'), isTrue);
    expect(source.contains('promptCaptureKind'), isTrue);
    expect(source.contains('promptCustomDocument'), isTrue);
    expect(source.contains('Save to Documents'), isTrue);
    expect(source.contains('Add other'), isTrue);
    expect(source.contains('Continue to upload'), isTrue);
    expect(source.contains('Upload document'), isTrue);
    expect(source.contains('Record video'), isTrue);
    expect(source.contains('What is this for?'), isTrue);
    expect(source.contains('memberPurpose'), isTrue);
    expect(
      source.contains('AppSheetHeader'),
      isTrue,
      reason: 'Attach modals use shared Back/Close sheet chrome',
    );
    expect(
      source.contains("_SheetSectionTitle('Capture')"),
      isTrue,
      reason: 'Capture modes stay under a Capture section',
    );
    expect(
      source.contains("_SheetSectionTitle('From library')"),
      isTrue,
      reason: 'Gallery stays under From library',
    );
    expect(
      source.contains("_SheetSectionTitle('Files')"),
      isTrue,
      reason: 'PDF row stays under Files',
    );
    expect(
      source.contains('Photos or videos from your library'),
      isTrue,
      reason: 'Gallery row is images/video only — no PDF type-filter copy',
    );
    expect(
      source.contains('pick a media type'),
      isFalse,
      reason: 'Gallery must not ask members to pick a media type first',
    );
    expect(
      source.contains('Choose a file'),
      isTrue,
      reason: 'PDF paperwork has its own capture row',
    );
    expect(
      source.contains("Navigator.pop(ctx, 'files')"),
      isTrue,
      reason: 'Choose a file returns the files sheet id',
    );
    expect(
      source.contains('GudgideIcon.document'),
      isTrue,
      reason: 'Choose a file uses the document glyph',
    );
    expect(
      source.contains('class _CaptureKindTile'),
      isTrue,
      reason: 'Capture kinds must be sectioned tiles, not a flat ListTile stack',
    );
    expect(
      source.contains('class _AttachOptionCard'),
      isTrue,
      reason: 'Destination + capture rows share one bordered card chrome',
    );
    expect(
      RegExp(r'return ListTile\(').hasMatch(source),
      isFalse,
      reason: 'Attach option rows must be cards, not bare ListTiles',
    );
    expect(
      source.contains('GudgideIcon.layers'),
      isTrue,
      reason: 'Scan uses layers (multi-page), not the camera glyph',
    );
    expect(
      source.contains('GudgideIcon.camera'),
      isTrue,
      reason: 'Take photo keeps the camera icon',
    );
    expect(
      source.contains('GudgideIcon.folder'),
      isTrue,
      reason: 'Gallery uses folder so it is distinct from camera/image',
    );
    expect(
      source.contains('Suggested for this step'),
      isTrue,
      reason: 'Journey mapping is a hint chip, not an auto-select',
    );
  });

  test('Documents section reuses shared pickers', () {
    final source = File(
      'lib/features/workspace/workspace_documents_section.dart',
    ).readAsStringSync();
    expect(
      source.contains('WorkspaceDocumentPickers.promptCustomDocument'),
      isTrue,
    );
    expect(
      source.contains('WorkspaceDocumentPickers.promptCaptureKind'),
      isTrue,
    );
    expect(
      source.contains('class _CustomDocumentSheet'),
      isFalse,
      reason: 'Custom name sheet must live in shared pickers only',
    );
  });

  test('chat attach always prompts destination before capture', () {
    final source = File(
      'lib/features/journey/journey_chat_document_attach.dart',
    ).readAsStringSync();
    expect(
      source.contains('WorkspaceDocumentPickers.promptDestination'),
      isTrue,
    );
    expect(
      source.contains('WorkspaceDocumentPickers.promptCaptureKind'),
      isTrue,
    );
    final destIdx = source.indexOf('promptDestination');
    final captureIdx = source.indexOf('promptCaptureKind');
    expect(destIdx, lessThan(captureIdx));
  });

  test('passport and ID cards reuse shared capture sheet', () {
    for (final path in [
      'lib/features/workspace/passport/digital_passport_screen.dart',
      'lib/features/workspace/id_cards/digital_id_card_screen.dart',
    ]) {
      final source = File(path).readAsStringSync();
      expect(
        source.contains('WorkspaceDocumentPickers.promptCaptureKind'),
        isTrue,
        reason: '$path must use shared Upload document sheet',
      );
      expect(
        source.contains('showModalBottomSheet<WorkspaceDocCaptureKind>'),
        isFalse,
        reason: '$path must not keep a forked capture sheet',
      );
    }
  });

  test('Profile identity and Journey file pick reuse shared capture sheet', () {
    final profile = File('lib/features/profile/profile_screen.dart')
        .readAsStringSync();
    expect(
      profile.contains('WorkspaceDocumentPickers.promptCaptureKind'),
      isTrue,
    );
    expect(profile.contains('ImagePicker().pickImage'), isFalse);

    final journey = File(
      'lib/features/journey/task_workspace_sheet.dart',
    ).readAsStringSync();
    expect(
      journey.contains('WorkspaceDocumentPickers.promptCaptureKind'),
      isTrue,
    );
    expect(journey.contains('ImagePicker().pickImage'), isFalse);
  });

  test('Documents dual-side catalog uses guided front/back plan', () {
    final source = File(
      'lib/features/workspace/workspace_documents_section.dart',
    ).readAsStringSync();
    expect(source.contains('DocumentCapturePlan.forCatalogItem'), isTrue);
    expect(source.contains('forceGuided: true'), isTrue);
  });

  test('chat and media-share attaches prompt capture kind before Photos', () {
    final upload = File('lib/services/chat_media_upload.dart').readAsStringSync();
    expect(upload.contains('promptAndUpload'), isTrue);
    expect(
      upload.contains('WorkspaceDocumentPickers.promptCaptureKind'),
      isTrue,
    );
    expect(
      upload.contains('allowVideo: false'),
      isFalse,
      reason: 'All five capture kinds show everywhere',
    );
    expect(
      File('lib/features/chat/chat_screen.dart')
          .readAsStringSync()
          .contains('JourneyChatDocumentAttach.promptAndUpload'),
      isTrue,
      reason: 'Chat paperclip saves into Documents vault',
    );
    expect(
      File('lib/features/chat/chat_room_composer.dart')
          .readAsStringSync()
          .contains('JourneyChatDocumentAttach.promptAndUpload'),
      isTrue,
      reason: 'Thread/composer paperclip saves into Documents vault',
    );

    final chat = File('lib/features/chat/chat_screen.dart').readAsStringSync();
    expect(chat.contains('promptAndUpload'), isTrue);
    expect(
      chat.contains('pickAndUpload(\n        roomId:'),
      isFalse,
      reason: 'Chat must not call pickAndUpload with bare gallery',
    );

    final composer =
        File('lib/features/chat/chat_room_composer.dart').readAsStringSync();
    expect(composer.contains('promptAndUpload'), isTrue);

    final feedback =
        File('lib/widgets/feedback_screen.dart').readAsStringSync();
    expect(
      feedback.contains('WorkspaceDocumentPickers.promptCaptureKind'),
      isTrue,
    );
    expect(feedback.contains('ImagePicker().pickImage'), isFalse);

    final photo =
        File('lib/features/profile/profile_photo_editor.dart').readAsStringSync();
    expect(
      photo.contains('WorkspaceDocumentPickers.promptCaptureKind'),
      isTrue,
    );
  });

  test('housing lease mapping still resolves for Suggested chip', () {
    final item = resolveCatalogItemForJourneyTask('s3-housing-lease');
    expect(item?.id, 'housing_lease');
  });
}
