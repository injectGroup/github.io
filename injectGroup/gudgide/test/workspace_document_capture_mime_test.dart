import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';

void main() {
  group('guessDocumentContentType', () {
    test('prefers explicit mimeType', () {
      expect(
        guessDocumentContentType('x.bin', mimeType: 'application/pdf'),
        'application/pdf',
      );
    });

    test('guesses PDF and common images from extension', () {
      expect(guessDocumentContentType('lease.PDF'), 'application/pdf');
      expect(guessDocumentContentType('scan.PNG'), 'image/png');
      expect(guessDocumentContentType('photo.jpeg'), 'image/jpeg');
      expect(guessDocumentContentType('shot.webp'), 'image/webp');
    });
  });

  group('WorkspaceDocCaptureResult', () {
    test('isImage / isPdf helpers', () {
      final image = WorkspaceDocCaptureResult(
        bytes: Uint8List(0),
        fileName: 'a.jpg',
        kind: WorkspaceDocCaptureKind.gallery,
        contentType: 'image/jpeg',
      );
      expect(image.isImage, isTrue);
      expect(image.isPdf, isFalse);

      final pdf = WorkspaceDocCaptureResult(
        bytes: Uint8List(0),
        fileName: 'lease.pdf',
        kind: WorkspaceDocCaptureKind.gallery,
        contentType: 'application/pdf',
      );
      expect(pdf.isImage, isFalse);
      expect(pdf.isPdf, isTrue);
    });
  });

  test('gallery capture uses file_selector media type groups', () {
    final source = File(
      'lib/features/workspace/workspace_document_capture.dart',
    ).readAsStringSync();
    expect(source.contains('pickGalleryOrDocument'), isTrue);
    expect(source.contains('file_selector'), isTrue);
    expect(source.contains("label: 'Images'"), isTrue);
    expect(source.contains("label: 'PDF'"), isTrue);
    final flow = File(
      'lib/features/workspace/workspace_document_scan_flow.dart',
    ).readAsStringSync();
    expect(flow.contains('pickGalleryOrDocument'), isTrue);
    expect(
      flow.contains('ImageSource.gallery'),
      isFalse,
      reason: 'Gallery must not use photos-only ImagePicker',
    );
  });
}
