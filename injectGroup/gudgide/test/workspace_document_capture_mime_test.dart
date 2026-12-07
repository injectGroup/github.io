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

    test('guesses office document extensions', () {
      expect(guessDocumentContentType('offer.docx'), contains('wordprocessingml'));
      expect(guessDocumentContentType('sheet.xlsx'), contains('spreadsheetml'));
      expect(guessDocumentContentType('notes.txt'), 'text/plain');
      expect(guessDocumentContentType('table.csv'), 'text/csv');
    });
  });

  test('workspaceDocCaptureKindFromChoice maps sheet ids', () {
    expect(
      workspaceDocCaptureKindFromChoice('document'),
      WorkspaceDocCaptureKind.document,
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

  test('gallery and document capture use separate file_selector groups', () {
    final source = File(
      'lib/features/workspace/workspace_document_capture.dart',
    ).readAsStringSync();
    expect(source.contains('pickGalleryMedia'), isTrue);
    expect(source.contains('pickDocumentFile'), isTrue);
    expect(source.contains('file_selector'), isTrue);
    expect(source.contains("label: 'Images'"), isTrue);
    expect(source.contains("label: 'Video'"), isTrue);
    expect(source.contains("label: 'Documents'"), isTrue);
    expect(source.contains('pickVideo'), isTrue);
    // Gallery method body must not open Documents types (PDF/office).
    final galleryFnStart =
        source.indexOf('static Future<WorkspaceDocCaptureResult?> pickGalleryMedia');
    final documentFnStart =
        source.indexOf('static Future<WorkspaceDocCaptureResult?> pickDocumentFile');
    expect(galleryFnStart, greaterThanOrEqualTo(0));
    expect(documentFnStart, greaterThan(galleryFnStart));
    final galleryBody = source.substring(galleryFnStart, documentFnStart);
    expect(
      galleryBody.contains("label: 'Documents'"),
      isFalse,
      reason: 'Gallery picker stays images/videos only',
    );
    expect(galleryBody.contains("label: 'Images'"), isTrue);
    expect(
      galleryBody.contains('application/pdf'),
      isFalse,
      reason: 'PDF belongs on Attach document, not gallery',
    );
    final flow = File(
      'lib/features/workspace/workspace_document_scan_flow.dart',
    ).readAsStringSync();
    expect(flow.contains('pickGalleryMedia'), isTrue);
    expect(flow.contains('pickDocumentFile'), isTrue);
    expect(flow.contains('WorkspaceDocCaptureKind.video'), isTrue);
    expect(flow.contains('WorkspaceDocCaptureKind.document'), isTrue);
    expect(
      flow.contains('ImageSource.gallery'),
      isFalse,
      reason: 'Gallery must not use photos-only ImagePicker',
    );
  });

  test('chat media upload hides video to avoid Bad state', () {
    final upload = File('lib/services/chat_media_upload.dart').readAsStringSync();
    expect(upload.contains('allowVideo: false'), isTrue);
    expect(upload.contains('allowDocuments: false'), isTrue);
    expect(
      upload.contains("choice == 'video'"),
      isFalse,
      reason: 'Must not reject video after the sheet already hid that row',
    );
  });
}
