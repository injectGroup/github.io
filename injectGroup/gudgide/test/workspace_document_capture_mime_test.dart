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

    test('guesses video from extension', () {
      expect(guessDocumentContentType('clip.mp4'), 'video/mp4');
      expect(guessDocumentContentType('clip.MOV'), 'video/quicktime');
      expect(guessDocumentContentType('clip.webm'), 'video/webm');
    });
  });

  group('WorkspaceDocCaptureResult', () {
    test('isImage / isPdf / isVideo helpers', () {
      final image = WorkspaceDocCaptureResult(
        bytes: Uint8List(0),
        fileName: 'a.jpg',
        kind: WorkspaceDocCaptureKind.gallery,
        contentType: 'image/jpeg',
      );
      expect(image.isImage, isTrue);
      expect(image.isPdf, isFalse);
      expect(image.isVideo, isFalse);

      final pdf = WorkspaceDocCaptureResult(
        bytes: Uint8List(0),
        fileName: 'lease.pdf',
        kind: WorkspaceDocCaptureKind.gallery,
        contentType: 'application/pdf',
      );
      expect(pdf.isImage, isFalse);
      expect(pdf.isPdf, isTrue);
      expect(pdf.isVideo, isFalse);

      final video = WorkspaceDocCaptureResult(
        bytes: Uint8List(0),
        fileName: 'meter.mp4',
        kind: WorkspaceDocCaptureKind.video,
        contentType: 'video/mp4',
      );
      expect(video.isImage, isFalse);
      expect(video.isPdf, isFalse);
      expect(video.isVideo, isTrue);
    });
  });

  test('gallery capture uses file_selector media type groups', () {
    final source = File(
      'lib/features/workspace/workspace_document_capture.dart',
    ).readAsStringSync();
    expect(source.contains('pickGalleryMedia'), isTrue);
    expect(source.contains('pickDocumentFile'), isTrue);
    expect(source.contains('file_selector'), isTrue);
    expect(source.contains("label: 'Images'"), isTrue);
    expect(source.contains("label: 'PDF'"), isTrue);
    expect(source.contains("label: 'Video'"), isTrue);
    expect(source.contains('pickVideo'), isTrue);
    expect(
      source.contains('WorkspaceDocCaptureKind.files'),
      isTrue,
      reason: 'PDF picks map to the files capture kind',
    );
    final flow = File(
      'lib/features/workspace/workspace_document_scan_flow.dart',
    ).readAsStringSync();
    expect(flow.contains('pickGalleryMedia'), isTrue);
    expect(flow.contains('pickDocumentFile'), isTrue);
    expect(flow.contains('WorkspaceDocCaptureKind.video'), isTrue);
    expect(flow.contains('WorkspaceDocCaptureKind.files'), isTrue);
    expect(
      flow.contains('ImageSource.gallery'),
      isFalse,
      reason: 'Gallery must not use photos-only ImagePicker',
    );
  });

  test('sheet choice maps files to files kind', () {
    expect(
      workspaceDocCaptureKindFromChoice('files'),
      WorkspaceDocCaptureKind.files,
    );
    expect(
      workspaceDocCaptureKindFromChoice('gallery'),
      WorkspaceDocCaptureKind.gallery,
    );
    expect(
      workspaceDocCaptureKindFromChoice('video'),
      WorkspaceDocCaptureKind.video,
    );
  });
}
