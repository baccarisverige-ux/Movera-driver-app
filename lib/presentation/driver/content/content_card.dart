import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/presentation/driver/home/components/home_sheet_look.dart';
import 'package:movera/core/content/driver_content.dart';
import 'package:movera/core/content/driver_app_texts.dart';

/// One admin text from the Content page (driver-home, driver-event, help):
/// its title, its text in the driver's language and its https image.
class DriverContentCard extends StatelessWidget {
  const DriverContentCard({
    super.key,
    required this.item,
    this.onHomeSheet = false,
  });

  final DriverContentItem item;

  /// On the Home sheet it is a row like every message there.
  final bool onHomeSheet;

  @override
  Widget build(BuildContext context) {
    if (onHomeSheet) return _homeSheetRow();
    return Container(
      key: ValueKey<String>('content-card-${item.slot}'),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: MoveraTokens.of(context).contentCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: MoveraTokens.of(context).contentLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?_image(120),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (item.title.isNotEmpty)
                  Text(
                    item.title,
                    style: TextStyle(
                      color: MoveraTokens.of(context).contentInk,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  item.textIn(DriverAppTexts.language),
                  style: TextStyle(
                    color: MoveraTokens.of(context).contentMuted,
                    fontSize: 13.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget? _image(double height) => switch (item.image) {
    final image? => Image.network(
      image,
      key: ValueKey<String>('content-image-${item.slot}'),
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    ),
    null => null,
  };

  Widget _homeSheetRow() {
    final text = item.textIn(DriverAppTexts.language);
    return Padding(
      key: ValueKey<String>('content-card-${item.slot}'),
      padding: const EdgeInsets.only(top: 14),
      child: HomeSheetBand(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?_image(120),
            HomeSheetRow(
              asset: item.slot == DriverContentSlots.event
                  ? AppAssets.homeBoldCalendar
                  : AppAssets.homeBoldDocument,
              name: item.title.isEmpty ? text : item.title,
              status: item.title.isEmpty ? null : text,
            ),
          ],
        ),
      ),
    );
  }
}
