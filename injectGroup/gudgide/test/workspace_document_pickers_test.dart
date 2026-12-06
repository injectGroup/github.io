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
      source.contains('Images, PDF, or Video'),
      isTrue,
      reason: 'Gallery row must advertise media types including video',
    );
    expect(
      source.contains('class _CaptureKindTile'),
      isTrue,
      reason: 'Capture kinds must be sectioned tiles, not a flat ListTile stack',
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

  test('housing lease mapping still resolves for Suggested chip', () {
    final item = resolveCatalogItemForJourneyTask('s3-housing-lease');
    expect(item?.id, 'housing_lease');
  });
}
