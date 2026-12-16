/// D-C (owner test 2026-12-12, phone locked on Wi-Fi only): the bug log only
/// said "offline" or "timeout" for a failed call, so "no route", "host
/// lookup" and "socket closed" could not be told apart. A failed call now
/// adds its error class ([kind]) and the operating system's error number
/// ([code], e.g. 51 network unreachable, 60 timed out, 61 refused, 8 host
/// lookup on iOS). Never the message (it can hold a host or address).
///
/// No dart:io import (the web build shares this code): the OS error is read
/// from the thrown object when it has one (`SocketException.osError`, also
/// on package:http's ClientException wrapper of it).
({String kind, int? code}) netFailure(Object error) {
  final type = error.runtimeType.toString().toLowerCase();
  int? code;
  try {
    final os = (error as dynamic).osError;
    final number = os?.errorCode;
    if (number is int && number.abs() < 10000000) code = number;
  } catch (_) {
    // Not a socket error: no OS error number.
  }
  final String kind;
  if (type.contains('timeout')) {
    kind = 'timeout';
  } else if (type.contains('handshake') ||
      type.contains('tls') ||
      type.contains('certificate')) {
    kind = 'tls';
  } else if (code != null || type.contains('socket')) {
    kind = 'socket';
  } else if (type.contains('clientexception')) {
    kind = 'client';
  } else if (type.contains('httpexception')) {
    kind = 'http';
  } else {
    kind = 'other';
  }
  return (kind: kind, code: code);
}
