/// Contract v0.18.205 (`contract.json#guestBooking`): the guest the account
/// holder booked for. The rider-name fields stay the account holder (the
/// person calls and chat reach); `guestName` is who the driver picks up.
library;

/// The server's `guestName`, trimmed; null when missing, blank or not a
/// string (a ride for the account holder, or an older server).
String? guestNameOf(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;

/// Who the driver picks up: the guest when there is one, else the rider.
String passengerNameOf({String? guestName, required String riderName}) =>
    guestName ?? riderName;
