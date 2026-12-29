// New Year design 1 (owner 29 Dec 2026): the island's money faces draw the
// hidden dots as dots and the currency raised after the amount, so a test
// finds what the face says (IslandMoneyFace.spoken), not one text.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movera/presentation/driver/home/components/digital_island.dart';

/// The island's money face saying [shown], e.g. "•••• kr" or "156,80 kr".
Finder islandMoney(String shown) => find.byWidgetPredicate(
  (widget) => widget is IslandMoneyFace && widget.spoken == shown,
  description: 'island money face "$shown"',
);

/// Any money face on the island.
final Finder anyIslandMoney = find.byType(IslandMoneyFace);

/// [shown] as plain text anywhere, or said by the island's money face:
/// the same check old tests made with `find.text` before design 1.
Finder moneyShown(String shown) => find.byWidgetPredicate(
  (widget) =>
      (widget is Text && widget.data == shown) ||
      (widget is IslandMoneyFace && widget.spoken == shown),
  description: 'money "$shown"',
);
