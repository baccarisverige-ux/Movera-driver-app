// AIRPORT-TERMINAL (contract v0.18.224): the driver sees the rider's chosen
// terminal ("CDG · Terminal 2F") on the offer, trip and pickup cards.
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/core/airport/airport_pickup_label.dart';

void main() {
  test('a pickup with an airport label shows the terminal first', () {
    expect(
      withAirportLabel('95700 Roissy-en-France', {
        'address': '95700 Roissy-en-France',
        'airportLabel': 'CDG · Terminal 2F',
      }),
      'CDG · Terminal 2F · 95700 Roissy-en-France',
    );
  });

  test('no label, empty label or no map: the address is unchanged', () {
    expect(
      withAirportLabel('Odlarvägen 22', {'address': 'Odlarvägen 22'}),
      'Odlarvägen 22',
    );
    expect(
      withAirportLabel('Odlarvägen 22', {'airportLabel': '  '}),
      'Odlarvägen 22',
    );
    expect(withAirportLabel('Odlarvägen 22', null), 'Odlarvägen 22');
  });

  test('no address: the label alone; never shown twice', () {
    expect(
      withAirportLabel('', {'airportLabel': 'ARN · Terminal 5'}),
      'ARN · Terminal 5',
    );
    expect(
      withAirportLabel('ARN · Terminal 5 · Arlanda', {
        'airportLabel': 'ARN · Terminal 5',
      }),
      'ARN · Terminal 5 · Arlanda',
    );
  });

  test('the contract text names the driver card', () {
    // Guard: the label is read from pickup.airportLabel exactly.
    expect(
      withAirportLabel('A', {'airportLabel': 'BMA · Terminal'}),
      'BMA · Terminal · A',
    );
  });
}
