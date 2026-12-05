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

  test('housing lease mapping still resolves for Suggested chip', () {
    final item = resolveCatalogItemForJourneyTask('s3-housing-lease');
    expect(item?.id, 'housing_lease');
  });
}
