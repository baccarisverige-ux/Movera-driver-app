import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import 'tapping_machine.dart';

/// Each rule of the machine, broken on purpose: the check must go red with
/// that rule's name (session A / L: a rule that cannot go red is no rule).
Future<String?> _kindAfterPushing(WidgetTester tester, Widget page) async {
  final key = GlobalKey<NavigatorState>();
  await tester.pumpWidget(MaterialApp(navigatorKey: key, home: const _Home()));
  key.currentState!.push(MaterialPageRoute<void>(builder: (_) => page));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  try {
    checkPagesForTest(tester);
    return null;
  } on MachineFault catch (f) {
    return f.kind;
  }
}

void main() {
  testWidgets('a good page is green', (tester) async {
    expect(await _kindAfterPushing(tester, const _Page()), isNull);
  });

  testWidgets('0 x 0 page', (tester) async {
    expect(
      await _kindAfterPushing(
        tester,
        const Align(alignment: Alignment.topLeft, child: SizedBox.shrink()),
      ),
      anyOf('page 0x0', 'empty page'),
    );
  });

  testWidgets('smaller on the iPhone (the ride sheet of build 94)', (
    tester,
  ) async {
    expect(
      await _kindAfterPushing(
        tester,
        Scaffold(
          body: SizedBox.expand(
            child: PointerInterceptor(
              child: const Stack(
                children: [
                  SizedBox.shrink(),
                  Positioned.fill(child: Text('the sheet')),
                ],
              ),
            ),
          ),
        ),
      ),
      'smaller on iPhone',
    );
  });

  testWidgets('empty page (nothing under the bar)', (tester) async {
    expect(
      await _kindAfterPushing(tester, const ColoredBox(color: Colors.white)),
      'empty page',
    );
  });

  testWidgets('a bar with nothing under it', (tester) async {
    expect(
      await _kindAfterPushing(
        tester,
        Scaffold(
          appBar: AppBar(title: const Text('My bank')),
          body: const SizedBox.expand(),
        ),
      ),
      'empty page',
    );
  });

  testWidgets('no way out: back refused and nothing to tap', (tester) async {
    expect(
      await _kindAfterPushing(
        tester,
        const PopScope(canPop: false, child: Material(child: Text('stuck'))),
      ),
      'no way out',
    );
  });

  testWidgets('loading forever', (tester) async {
    expect(
      await _kindAfterPushing(
        tester,
        const Material(child: Center(child: CircularProgressIndicator())),
      ),
      'loading forever',
    );
  });

  testWidgets('two different pages in the same transition are green', (
    tester,
  ) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: key, home: const _Home()),
    );
    Route<void> slide(Widget page) =>
        PageRouteBuilder<void>(pageBuilder: (_, _, _) => page);
    key.currentState!.push(slide(const _Page()));
    await tester.pump(const Duration(seconds: 1));
    key.currentState!.push(slide(const _Other()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    String? kind;
    try {
      checkPagesForTest(tester);
    } on MachineFault catch (f) {
      kind = f.kind;
    }
    expect(kind, isNull);
  });

  testWidgets('double page', (tester) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: key, home: const _Page()),
    );
    key.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const _Page()),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    String? kind;
    try {
      checkPagesForTest(tester);
    } on MachineFault catch (f) {
      kind = f.kind;
    }
    expect(kind, 'double page');
  });
}

class _Page extends StatelessWidget {
  const _Page();
  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(), body: const Text('same'));
}

class _Home extends StatelessWidget {
  const _Home();
  @override
  Widget build(BuildContext context) => Scaffold(
    body: TextButton(onPressed: () {}, child: const Text('home')),
  );
}

class _Other extends StatelessWidget {
  const _Other();
  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(), body: const Text('other'));
}
