import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/widgets/top_notice.dart';

Widget _app() => MaterialApp(
  builder: (context, child) => TopNoticeHost(child: child!),
  home: const Scaffold(body: SizedBox.expand()),
);

void main() {
  tearDown(() => TopNoticeMessenger.instance.hideCurrent());

  testWidgets('notice appears at the top of the screen', (tester) async {
    await tester.pumpWidget(_app());
    TopNoticeMessenger.instance.showSnackBar(
      const SnackBar(content: Text('Saved')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Saved'), findsOneWidget);
    final screenHeight =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(
      tester.getTopLeft(find.text('Saved')).dy,
      lessThan(screenHeight / 4),
    );
  });

  testWidgets('a new notice replaces the current one', (tester) async {
    await tester.pumpWidget(_app());
    TopNoticeMessenger.instance
      ..showSnackBar(const SnackBar(content: Text('First')))
      ..showSnackBar(const SnackBar(content: Text('Second')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('First'), findsNothing);
    expect(find.text('Second'), findsOneWidget);
  });

  testWidgets('notice auto-dismisses after its duration', (tester) async {
    await tester.pumpWidget(_app());
    TopNoticeMessenger.instance.showSnackBar(
      const SnackBar(
        content: Text('Gone soon'),
        duration: Duration(seconds: 2),
      ),
    );
    await tester.pump();
    expect(find.text('Gone soon'), findsOneWidget);

    // Two steps so the enter animation ticks before the timer fires.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Gone soon'), findsNothing);
  });

  testWidgets('tap dismisses and the action runs', (tester) async {
    var undone = false;
    await tester.pumpWidget(_app());
    TopNoticeMessenger.instance.showSnackBar(
      SnackBar(
        content: const Text('Deleted'),
        action: SnackBarAction(label: 'Undo', onPressed: () => undone = true),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(undone, isTrue);
    expect(find.text('Deleted'), findsNothing);
  });
}
