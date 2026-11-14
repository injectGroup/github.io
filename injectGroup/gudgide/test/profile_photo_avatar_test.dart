import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';

void main() {
  group('ProfilePhotoAvatar.httpUrl', () {
    test('accepts http and https', () {
      expect(
        ProfilePhotoAvatar.httpUrl('https://example.com/a.jpg'),
        'https://example.com/a.jpg',
      );
      expect(
        ProfilePhotoAvatar.httpUrl('http://localhost/a.jpg'),
        'http://localhost/a.jpg',
      );
    });

    test('rejects empty and local preview tokens', () {
      expect(ProfilePhotoAvatar.httpUrl(''), isNull);
      expect(ProfilePhotoAvatar.httpUrl('   '), isNull);
      expect(
        ProfilePhotoAvatar.httpUrl('local://preview/profile_photo_x'),
        isNull,
      );
    });
  });
}
