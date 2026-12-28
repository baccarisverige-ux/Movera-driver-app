// The letters of the ride sheet, the cancel screens and the waybill, from
// the app's own files: a test that measures their words loads them.
import 'dart:io';

import 'package:flutter/services.dart';

Future<void> loadRideLetters() async {
  final inter = FontLoader('Inter');
  for (final weight in ['400', '500', '600', '700']) {
    final file = File('assets/fonts/inter/Inter-$weight.ttf');
    inter.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  }
  await inter.load();
}
