import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/remembered_account_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('load returns null when nothing is remembered', () async {
    final store = RememberedAccountStore();

    expect(await store.load(), isNull);
  });

  test('remember then load returns lowercased email and first name', () async {
    final store = RememberedAccountStore();

    await store.remember(email: '  Ada@Example.COM ', firstName: ' Ada ');
    final loaded = await store.load();

    expect(loaded, isNotNull);
    expect(loaded!.email, 'ada@example.com');
    expect(loaded.firstName, 'Ada');
  });

  test('a second store instance reads the same remembered hint', () async {
    await RememberedAccountStore().remember(
      email: 'ada@example.com',
      firstName: 'Ada',
    );

    final loaded = await RememberedAccountStore().load();

    expect(loaded?.email, 'ada@example.com');
  });

  test('forget clears the remembered account', () async {
    final store = RememberedAccountStore();
    await store.remember(email: 'ada@example.com', firstName: 'Ada');

    await store.forget();

    expect(await store.load(), isNull);
  });

  test('remember overwrites the previous account on this device', () async {
    final store = RememberedAccountStore();
    await store.remember(email: 'ada@example.com', firstName: 'Ada');

    await store.remember(email: 'grace@example.com', firstName: 'Grace');

    final loaded = await store.load();
    expect(loaded?.email, 'grace@example.com');
    expect(loaded?.firstName, 'Grace');
  });

  test('blank first name is stored as empty, not as null', () async {
    final store = RememberedAccountStore();

    await store.remember(email: 'ada@example.com', firstName: '   ');

    expect((await store.load())?.firstName, '');
  });

  test('firstNameOf takes the first word of the legal name', () {
    expect(RememberedAccountStore.firstNameOf('Ada Lovelace'), 'Ada');
    expect(RememberedAccountStore.firstNameOf('  Ada   King  '), 'Ada');
    expect(RememberedAccountStore.firstNameOf('Ada'), 'Ada');
    expect(RememberedAccountStore.firstNameOf('   '), '');
  });
}
