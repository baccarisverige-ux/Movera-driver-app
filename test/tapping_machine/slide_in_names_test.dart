import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/widgets/navigation_transition.dart';

import 'tapping_machine.dart';

/// Since dm4-design d0f10799 every slide-in page is built as
/// DriverPageTop(child: page). The machine names a slide-in page by what it
/// builds, so two different slide-in pages in a row read as "DriverPageTop
/// twice" (E: seed_2 after Home > Profile > Documents). A DriverPageTop page
/// is named by its child; a real double page must still go red.
Future<String?> _faultAfter(WidgetTester tester, List<Widget> pages) async {
  final key = GlobalKey<NavigatorState>();
  await tester.pumpWidget(MaterialApp(navigatorKey: key, home: const _Home()));
  for (final page in pages) {
    key.currentState!.push(RightToLeftTransition(page)).ignore();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }
  try {
    checkPagesForTest(tester);
    return null;
  } on MachineFault catch (f) {
    return '${f.kind}: ${f.detail}';
  }
}

void main() {
  testWidgets('two different slide-in pages in a row are not a double page', (
    tester,
  ) async {
    expect(await _faultAfter(tester, const [_Profile(), _Documents()]), isNull);
  });

  testWidgets('the same slide-in page twice is still a double page', (
    tester,
  ) async {
    final fault = await _faultAfter(tester, const [_Profile(), _Profile()]);
    expect(fault, startsWith('double page'));
    expect(fault, contains('_Profile twice'));
  });
}

class _Profile extends StatelessWidget {
  const _Profile();
  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(), body: const Text('Profile'));
}

class _Documents extends StatelessWidget {
  const _Documents();
  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(), body: const Text('Documents'));
}

class _Home extends StatelessWidget {
  const _Home();
  @override
  Widget build(BuildContext context) => Scaffold(
    body: TextButton(onPressed: () {}, child: const Text('home')),
  );
}
