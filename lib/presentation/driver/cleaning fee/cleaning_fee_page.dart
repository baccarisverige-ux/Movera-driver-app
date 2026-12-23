import 'package:flutter/material.dart';
import 'package:movera/core/cleaning_fee/cleaning_claim.dart';
import 'package:movera/presentation/driver/documents/document_file_picker.dart';

/// The driver's cleaning fee page (stub: not built yet).
class CleaningFeePage extends StatefulWidget {
  const CleaningFeePage({
    super.key,
    required this.tripId,
    required this.rideEndedAt,
    required this.service,
    this.riderFirstName,
    this.picker = const DeviceDocumentFilePicker(),
    this.now = DateTime.now,
  });

  final String tripId;
  final DateTime rideEndedAt;
  final String? riderFirstName;
  final CleaningClaimService service;
  final DocumentFilePicker picker;
  final DateTime Function() now;

  @override
  State<CleaningFeePage> createState() => _CleaningFeePageState();
}

class _CleaningFeePageState extends State<CleaningFeePage> {
  @override
  Widget build(BuildContext context) => const Scaffold();
}
