import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movera/core/account/driver_account_repository.dart';
import 'package:movera/core/account/driver_account_session.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/auth/token_store.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/vehicle/car_catalogue.dart';
import 'package:movera/core/vehicle/local_vehicle_store.dart';
import 'package:movera/presentation/driver/account/add_car_screen.dart';
import 'package:movera/presentation/driver/account/car_picker.dart';
import 'package:movera/presentation/driver/add vehicle/add_vehicle.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v0.18.178 (contract.json#carCatalogue; Rules plan/PLAN-0.18.178 §5 + §7
/// and GM conditions 1 + 5): the car picker on both add-car screens, the
/// owner's close rule, "Annat – skriv själv", the ids sent, the plain-text
/// fallback, and the look (the fleet's Add car: the driver new design, P3
/// wadd1.png; the onboarding form: black and white).
final _fixture =
    jsonDecode(File('contracts/fixtures/car_catalogue.json').readAsStringSync())
        as Map<String, dynamic>;
final _catalogueJson = _fixture['catalogue'] as Map<String, dynamic>;

void main() {
  late List<http.Request> seen;
  late bool catalogueUp;

  http.Response json(int status, Object body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  DriverAccountSession session() {
    final tokens = MemoryTokenStore()..save(access: 'a', refresh: 'r');
    final client = MockClient((request) async {
      seen.add(request);
      final key = '${request.method} ${request.url.path}';
      if (key == 'GET ${CarCatalogueStore.path}' && catalogueUp) {
        return json(200, _catalogueJson);
      }
      if (key == 'POST /api/v1/driver/vehicles') {
        final b = jsonDecode(request.body) as Map<String, dynamic>;
        return json(201, {
          'vehicleId': 'v1',
          'make': b['make'],
          'model': b['model'],
          'year': b['year'],
          'color': b['color'],
          'plate': b['plate'],
          'seats': b['seats'],
          'categoryIds': <String>[],
          'status': 'pending',
          'version': 1,
        });
      }
      return json(503, {
        'code': 'unavailable',
        'message': 'down',
        'requestId': 'x',
        'retryable': true,
      });
    });
    final api = ApiClient(
      client: client,
      baseUri: Uri.parse('https://api.test.movera.se'),
      tokens: tokens,
    );
    return DriverAccountSession(repository: DriverAccountRepository(api));
  }

  setUp(() {
    seen = [];
    catalogueUp = true;
    CarCatalogueStore.instance.reset();
    DriverAppTexts.language = 'sv';
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() => DriverAppTexts.language = 'en');

  Future<void> openFleet(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: AddCarScreen(account: session(), onAdded: (_, _) {}),
      ),
    );
    await tester.pumpAndSettle();
  }

  String text(WidgetTester tester, String key) {
    final field = find.byKey(ValueKey(key));
    final input = find.descendant(of: field, matching: find.byType(Text));
    if (tester.widget(field) is TextField) {
      return tester.widget<TextField>(field).controller!.text;
    }
    final typed = find.descendant(of: field, matching: find.byType(TextField));
    if (typed.evaluate().isNotEmpty) {
      return tester.widget<TextField>(typed).controller!.text;
    }
    return tester.widget<Text>(input.last).data ?? '';
  }

  /// [key] is a plain text field (not the picker): a TextField, or the
  /// shared field holding one.
  bool isTextField(WidgetTester tester, String key) {
    final field = find.byKey(ValueKey(key));
    return tester.widget(field) is TextField ||
        find
            .descendant(of: field, matching: find.byType(TextField))
            .evaluate()
            .isNotEmpty;
  }

  Future<void> openPicker(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String q) async {
    await tester.enterText(find.byKey(const ValueKey('car-picker-search')), q);
    await tester.pump();
  }

  Future<void> closeX(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('car-picker-close')));
    await tester.pumpAndSettle();
  }

  Future<void> fillRest(WidgetTester tester) async {
    await tester.enterText(find.byKey(const ValueKey('car-year')), '2022');
    await tester.enterText(find.byKey(const ValueKey('car-color')), 'Svart');
    await tester.enterText(find.byKey(const ValueKey('car-plate')), 'ABC123');
    await tester.pump();
    final fuel = find.byKey(const ValueKey('car-fuel-hybrid'));
    await tester.ensureVisible(fuel);
    await tester.tap(fuel);
    await tester.pump();
  }

  Future<Map<String, dynamic>> save(WidgetTester tester) async {
    final button = find.byKey(const ValueKey('car-save'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    final post = seen.lastWhere((r) => r.method == 'POST');
    return jsonDecode(post.body) as Map<String, dynamic>;
  }

  group('fleet Lägg till bil', () {
    testWidgets('pick from the list: catalogue names and ids are sent', (
      tester,
    ) async {
      await openFleet(tester);
      await openPicker(tester, 'car-make');
      expect(find.text('Välj märke'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('car-option-volkswagen')));
      await tester.pumpAndSettle();
      await openPicker(tester, 'car-model');
      expect(find.text('Välj modell'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('car-option-volkswagen.golf')),
      );
      await tester.pumpAndSettle();
      await fillRest(tester);
      final body = await save(tester);
      expect(body['make'], 'Volkswagen');
      expect(body['model'], 'Golf');
      expect(body['makeId'], 'volkswagen');
      expect(body['modelId'], 'volkswagen.golf');
    });

    testWidgets('owner close rule: ✕ while the list shows matches keeps the '
        'previous value and its id', (tester) async {
      await openFleet(tester);
      await openPicker(tester, 'car-make');
      await tester.tap(find.byKey(const ValueKey('car-option-volvo')));
      await tester.pumpAndSettle();
      await openPicker(tester, 'car-make');
      await search(tester, 'vo'); // Volkswagen, Volvo match
      await closeX(tester);
      expect(text(tester, 'car-make'), 'Volvo');
      // Klar on the keyboard with a match: the same.
      await openPicker(tester, 'car-make');
      await search(tester, 'skoda');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(text(tester, 'car-make'), 'Volvo');
      // Even an exact name only counts when tapped.
      await openPicker(tester, 'car-make');
      await search(tester, 'volkswagen');
      await closeX(tester);
      expect(text(tester, 'car-make'), 'Volvo');
      await fillRest(tester);
      await openPicker(tester, 'car-model');
      await tester.tap(find.byKey(const ValueKey('car-option-volvo.v60')));
      await tester.pumpAndSettle();
      final body = await save(tester);
      expect(body['makeId'], 'volvo');
      expect(body['modelId'], 'volvo.v60');
    });

    testWidgets('no match: the typed text is saved as is on ✕, Klar and back '
        '(make AND model), ids null, no extra tap', (tester) async {
      await openFleet(tester);
      await openPicker(tester, 'car-make');
      await search(tester, 'Zeekr');
      expect(find.byKey(const ValueKey('car-no-match')), findsOneWidget);
      expect(find.text('Inget märke hittades för ”Zeekr”.'), findsOneWidget);
      expect(find.text('Använd ”Zeekr”'), findsOneWidget);
      await closeX(tester);
      expect(text(tester, 'car-make'), 'Zeekr');
      // Typed make: Modell is a plain text field.
      expect(isTextField(tester, 'car-model'), isTrue);
      await tester.enterText(find.byKey(const ValueKey('car-model')), '001');
      await fillRest(tester);
      final body = await save(tester);
      expect(body['make'], 'Zeekr');
      expect(body['model'], '001');
      expect(body.containsKey('makeId'), isFalse);
      expect(body.containsKey('modelId'), isFalse);
    });

    testWidgets('no match on the model sheet: Klar and back save the typed '
        'model, the make keeps its id', (tester) async {
      await openFleet(tester);
      await openPicker(tester, 'car-make');
      await tester.tap(find.byKey(const ValueKey('car-option-volvo')));
      await tester.pumpAndSettle();
      await openPicker(tester, 'car-model');
      // GM 2026-11-28: the attribution is drawn on the model sheet too.
      expect(find.byKey(const ValueKey('car-attribution')), findsOneWidget);
      expect(find.textContaining('CC BY 4.0'), findsOneWidget);
      await search(tester, 'EX30');
      expect(find.text('Ingen modell hittades för ”EX30”.'), findsOneWidget);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(text(tester, 'car-model'), 'EX30');
      await openPicker(tester, 'car-model');
      await search(tester, 'EX40');
      await tester.binding.handlePopRoute(); // Android back
      await tester.pumpAndSettle();
      expect(text(tester, 'car-model'), 'EX40');
      await fillRest(tester);
      final body = await save(tester);
      expect(body['makeId'], 'volvo');
      expect(body.containsKey('modelId'), isFalse);
      expect(body['model'], 'EX40');
    });

    testWidgets('Använd ”{query}” does the same; empty search + close leaves '
        'the field unchanged', (tester) async {
      await openFleet(tester);
      await openPicker(tester, 'car-make');
      await closeX(tester);
      expect(text(tester, 'car-make'), '');
      await openPicker(tester, 'car-make');
      await search(tester, 'Lada');
      await tester.tap(find.byKey(const ValueKey('car-other')));
      await tester.pumpAndSettle();
      expect(text(tester, 'car-make'), 'Lada');
    });

    testWidgets('search is accent- and case-insensitive; the Annat row is at '
        'the bottom of every list; Annat pre-fills and Välj från listan '
        'brings the picker back', (tester) async {
      await openFleet(tester);
      await openPicker(tester, 'car-make');
      expect(find.text('Annat – skriv själv'), findsOneWidget);
      expect(
        find.text('Hittar du inte din bil? Skriv märket.'),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('car-other'))).dy,
        greaterThan(tester.getTopLeft(find.text('Volvo')).dy),
      );
      expect(find.byKey(const ValueKey('car-attribution')), findsOneWidget);
      expect(find.textContaining('CC BY 4.0'), findsOneWidget);
      await search(tester, 'skoda');
      expect(find.text('Škoda'), findsOneWidget);
      expect(find.text('Volvo'), findsNothing);
      expect(find.text('Använd ”skoda”'), findsOneWidget);
      await search(tester, '');
      await tester.tap(find.byKey(const ValueKey('car-other')));
      await tester.pumpAndSettle();
      expect(isTextField(tester, 'car-make'), isTrue);
      expect(find.text('Välj från listan'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('car-make-back-to-list')));
      await tester.pumpAndSettle();
      expect(find.text('Välj märke'), findsOneWidget);
    });

    testWidgets('Modell waits for a make', (tester) async {
      await openFleet(tester);
      await openPicker(tester, 'car-model');
      expect(find.text('Välj modell'), findsNothing);
    });

    testWidgets('catalogue cannot be read: plain text fields, the car saves', (
      tester,
    ) async {
      catalogueUp = false;
      await openFleet(tester);
      expect(isTextField(tester, 'car-make'), isTrue);
      await tester.enterText(find.byKey(const ValueKey('car-make')), 'Volvo');
      await tester.enterText(find.byKey(const ValueKey('car-model')), 'XC60');
      await fillRest(tester);
      final body = await save(tester);
      expect(body['make'], 'Volvo');
      expect(body.containsKey('makeId'), isFalse);
    });

    testWidgets('new design (wadd1.png): the chosen fuel blue with white '
        'words, the others grey; the button pale while off, blue when on', (
      tester,
    ) async {
      await openFleet(tester);
      FilledButton button() => tester.widget<FilledButton>(
        find.descendant(
          of: find.byKey(const ValueKey('car-save')),
          matching: find.byType(FilledButton),
        ),
      );
      expect(button().onPressed, isNull);
      expect(
        button().style!.backgroundColor!.resolve({WidgetState.disabled}),
        Color.alphaBlend(
          MoveraPageColors.blue.withValues(alpha: .45),
          Colors.white,
        ),
      );
      await tester.enterText(find.byKey(const ValueKey('car-color')), 'x');
      await openPicker(tester, 'car-make');
      await search(tester, 'Zeekr');
      await closeX(tester);
      await tester.enterText(find.byKey(const ValueKey('car-model')), '001');
      await fillRest(tester);
      final chips = tester
          .widgetList<FuelChoiceChip>(find.byType(FuelChoiceChip))
          .toList();
      expect(chips, hasLength(4));
      ButtonStyle styleOf(FuelChoiceChip chip) => tester
          .widget<FilledButton>(
            find.descendant(
              of: find.byWidget(chip),
              matching: find.byType(FilledButton),
            ),
          )
          .style!;
      final on = chips.singleWhere((c) => c.selected);
      expect(on.label, 'Hybrid');
      expect(
        styleOf(on).backgroundColor!.resolve(<WidgetState>{}),
        MoveraPageColors.blue,
      );
      expect(
        styleOf(on).foregroundColor!.resolve(<WidgetState>{}),
        Colors.white,
      );
      for (final off in chips.where((c) => !c.selected)) {
        expect(
          styleOf(off).backgroundColor!.resolve(<WidgetState>{}),
          MoveraPageColors.body,
        );
        expect(
          styleOf(off).foregroundColor!.resolve(<WidgetState>{}),
          MoveraPageColors.ink,
        );
      }
      expect(
        button().style!.backgroundColor!.resolve(<WidgetState>{}),
        MoveraPageColors.blue,
      );
      for (final label in [
        'Märke',
        'Modell',
        'År',
        'Färg',
        'Drivmedel',
        'Bensin',
        'Diesel',
        'Hybrid',
        'El',
      ]) {
        expect(find.text(label), findsWidgets, reason: label);
      }
    });
  });

  group('onboarding Lägg till fordon (GM condition 5)', () {
    Future<LocalVehicleStore> fill(
      WidgetTester tester, {
      required bool pick,
    }) async {
      final store = LocalVehicleStore();
      await tester.binding.setSurfaceSize(const Size(400, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: AddVehicle(
            store: store,
            catalogue: CarCatalogue.fromJson(_catalogueJson),
          ),
        ),
      );
      await openPicker(tester, 'veh-make');
      // GM 2026-11-28: the attribution is drawn in the onboarding picker too.
      expect(find.byKey(const ValueKey('car-attribution')), findsOneWidget);
      if (pick) {
        await tester.tap(find.byKey(const ValueKey('car-option-skoda')));
      } else {
        await search(tester, 'Zeekr');
        await closeX(tester);
      }
      await tester.pumpAndSettle();
      if (pick) {
        await openPicker(tester, 'veh-model');
        expect(find.byKey(const ValueKey('car-attribution')), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey('car-option-skoda.octavia')),
        );
      } else {
        await tester.enterText(find.byKey(const ValueKey('veh-model')), '001');
      }
      await tester.pumpAndSettle();
      final year = find.byWidgetPredicate(
        (w) => w is InkWell && w.child is InputDecorator && w.key == null,
      );
      await tester.ensureVisible(year);
      await tester.tap(year);
      await tester.pumpAndSettle();
      await tester.tap(find.text(DateTime.now().year.toString()));
      await tester.pumpAndSettle();
      final plate = find.byType(TextField).last;
      await tester.ensureVisible(plate);
      await tester.enterText(plate, 'ABC123');
      await tester.pump();
      tester.widget<FilledButton>(find.byType(FilledButton).last).onPressed!();
      await tester.pumpAndSettle();
      return store;
    }

    Map<String, dynamic> draft(List<Map<String, dynamic>> rows) =>
        rows.singleWhere((row) => '${row['id']}'.startsWith('local-'));

    testWidgets('picked: the draft keeps makeId / modelId and hands them on', (
      tester,
    ) async {
      final store = await fill(tester, pick: true);
      final row = draft((await tester.runAsync(store.list))!);
      expect(row['make'], 'Škoda');
      expect(row['model'], 'Octavia');
      expect(row['makeId'], 'skoda');
      expect(row['modelId'], 'skoda.octavia');
      expect(find.byType(VehicleDocuments), findsOneWidget);
    });

    testWidgets('typed: the draft has the typed text and null ids', (
      tester,
    ) async {
      final store = await fill(tester, pick: false);
      final row = draft((await tester.runAsync(store.list))!);
      expect(row['make'], 'Zeekr');
      expect(row['model'], '001');
      expect(row['makeId'], isNull);
      expect(row['modelId'], isNull);
    });
  });

  test('carKey and filterCars (fixture search cases)', () {
    final c = CarCatalogue.fromJson(_catalogueJson);
    for (final row in _fixture['search'] as List) {
      final q = row[0] as String;
      final want = (row[1] as List).cast<String>();
      expect(
        filterCars(c.makes, q).map((m) => m.name).toList(),
        want,
        reason: q,
      );
    }
    expect(carKey('Citroën'), 'citroen');
    expect(CarFormStyle.border, const Color(0xFFE3E3E3));
  });
}
