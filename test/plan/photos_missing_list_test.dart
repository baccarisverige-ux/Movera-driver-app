// L-PHOTOS-MISSING-LIST (contract v0.18.252 driverOnboarding.reminders
// .photosList, JOBS-2026-12-23): the server now names every car photo that
// is still missing (DriverReminder.documentTypes). Home names only those,
// in the words that exist (the contract's own photo names in the
// "document needed" line); all four missing, or an older server without
// the list: the line stays as it was ("Add 4 photos of your car").
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/onboarding/driver_reminders.dart';

const _names = {
  'vehicle_photo_front': {
    'en': 'Photo: front with plate',
    'sv': 'Foto: framifrån med registreringsskylt',
    'fr': 'Photo : avant avec plaque',
  },
  'vehicle_photo_back': {
    'en': 'Photo: back with plate',
    'sv': 'Foto: bakifrån med registreringsskylt',
    'fr': 'Photo : arrière avec plaque',
  },
  'vehicle_photo_side': {
    'en': 'Photo: side',
    'sv': 'Foto: från sidan',
    'fr': 'Photo : côté',
  },
  'vehicle_photo_inside': {
    'en': 'Photo: inside',
    'sv': 'Foto: insidan',
    'fr': 'Photo : intérieur',
  },
};

DriverReminder _line(List<String>? missing) => DriverReminder.fromJson({
  'kind': 'vehicle_photos_needed',
  'level': 'blocks_online',
  'scope': 'vehicle',
  'vehicleId': 'veh_1',
  'documentType': missing?.first ?? 'vehicle_photo_front',
  'documentTypes': ?missing,
  'fix': {
    'target': 'document',
    'documentType': missing?.first ?? 'vehicle_photo_front',
    'scope': 'vehicle',
    'vehicleId': 'veh_1',
  },
});

ReminderWords _words(List<String>? missing, String language) =>
    reminderWords(_line(missing), nameOf: (type) => _names[type]![language]!);

void main() {
  tearDown(DriverAppTexts.reset);

  for (final language in const ['en', 'sv', 'fr']) {
    group(language, () {
      setUp(() => DriverAppTexts.language = language);

      test('one photo missing: the line names that photo, never "4"', () {
        final w = _words(['vehicle_photo_back'], language);
        final name = _names['vehicle_photo_back']![language]!;
        expect(w.title, tr.remDocumentNeeded(name, 'no'));
        expect(w.title, isNot(tr.remCarPhotos));
        // The "which" sentence lists all four: not said for one.
        expect(w.detail ?? '', isNot(contains(tr.remCarPhotosWhich)));
      });

      test('two missing: both named, the others not', () {
        final w = _words([
          'vehicle_photo_back',
          'vehicle_photo_inside',
        ], language);
        final back = _names['vehicle_photo_back']![language]!;
        final inside = _names['vehicle_photo_inside']![language]!;
        expect(w.title, tr.remDocumentNeeded('$back, $inside', 'yes'));
        expect(
          w.title,
          isNot(contains(_names['vehicle_photo_front']![language]!)),
        );
      });

      test('all four missing: as before', () {
        final w = _words(_names.keys.toList(), language);
        expect(w.title, tr.remCarPhotos);
        expect(w.detail, contains(tr.remCarPhotosWhich));
      });

      test('an older server (no list): as before', () {
        final w = _words(null, language);
        expect(w.title, tr.remCarPhotos);
        expect(w.detail, contains(tr.remCarPhotosWhich));
      });
    });
  }
}
