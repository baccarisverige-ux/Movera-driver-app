/// Web (plan job 18): where Google's logo and legal text stand on a map, so
/// that no button of ours covers them. The map's bottom padding is the
/// logo's height over the map's lower edge.
class WebMapLegal {
  const WebMapLegal({
    this.logoLeft = 10,
    this.textRight = 0,
    this.textAbove = 0,
    this.textFloor = 0,
  });

  /// The free space under the logo, inside the padding (Google asks for at
  /// least 5; the phones' maps keep about as much).
  static const double inset = 5;

  /// The logo's free space on the left (Google asks for at least 10).
  final double logoLeft;

  /// How far the text stands from the right edge.
  final double textRight;

  /// How much higher than the logo's foot the text stands.
  final double textAbove;

  /// The least height of the text over the map's lower edge.
  final double textFloor;
}
