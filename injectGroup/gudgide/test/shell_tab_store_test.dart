import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/shell_tab_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('load defaults to Chat (0) when nothing was saved', () async {
    expect(await ShellTabStore.load(), 0);
  });

  test('save then load restores the last shell tab', () async {
    await ShellTabStore.save(3);
    expect(await ShellTabStore.load(), 3);
  });

  test('negative indexes are ignored', () async {
    await ShellTabStore.save(2);
    await ShellTabStore.save(-1);
    expect(await ShellTabStore.load(), 2);
  });
}
