import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Source guards: Member Private AI mentions + attach on room composers.
void main() {
  late String staffPrivateAi;
  late String chatScreen;
  late String threadSheet;
  late String roomComposer;
  late String upload;

  setUpAll(() {
    staffPrivateAi =
        File('lib/features/admin/staff_private_ai_screen.dart').readAsStringSync();
    chatScreen = File('lib/features/chat/chat_screen.dart').readAsStringSync();
    threadSheet =
        File('lib/features/chat/chat_thread_sheet.dart').readAsStringSync();
    roomComposer =
        File('lib/features/chat/chat_room_composer.dart').readAsStringSync();
    upload = File('lib/services/chat_media_upload.dart').readAsStringSync();
  });

  test('staff Private AI uses shared composer with mentions + media', () {
    expect(staffPrivateAi.contains('ChatRoomComposer'), isTrue);
    expect(staffPrivateAi.contains('enableMentions: true'), isTrue);
    expect(staffPrivateAi.contains('resolveMentionUids'), isTrue);
    expect(staffPrivateAi.contains('ChatMessageMedia'), isTrue);
  });

  test('ChatScreen and thread sheet expose attach + media send', () {
    expect(chatScreen.contains('GudgideIcon.attachment'), isTrue);
    expect(chatScreen.contains('ChatMediaUpload'), isTrue);
    expect(chatScreen.contains('media: mediaToSend'), isTrue);
    expect(threadSheet.contains('ChatRoomComposer'), isTrue);
    expect(threadSheet.contains('enableMedia: true'), isTrue);
  });

  test('shared composer and upload live under chatMedia path', () {
    expect(roomComposer.contains('ChatMediaUpload'), isTrue);
    expect(roomComposer.contains('enableMentions'), isTrue);
    expect(upload.contains('users/\$uid/chatMedia/'), isTrue);
  });
}
