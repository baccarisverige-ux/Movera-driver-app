import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:movera/core/waybill/waybill.dart';
import 'package:movera/l10n/app_localizations.dart';

/// Shared fixtures for the guest booking tests (contract v0.18.205).
WaybillRecord guestWaybill({String? guest = 'Ali Omar'}) => WaybillRecord(
  tripId: 'trp_guest',
  statusLabel: 'In progress',
  issuedAt: DateTime(2026, 12, 6, 9, 41),
  fare: '180,00 kr',
  service: 'Comfort',
  riderName: 'Maria',
  guestName: guest,
  pickup: 'Sergels torg, Stockholm',
  dropoff: 'Medborgarplatsen, Stockholm',
  source: 'Rider app',
  driverName: 'Sara',
  vehicle: 'Volvo',
  licensePlate: 'ABC 123',
  passengerCapacity: 4,
);

Widget guestApp(Widget child, {Locale? locale}) => ScreenUtilInit(
  designSize: const Size(390, 844),
  builder: (_, _) => MaterialApp(
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: child,
  ),
);
