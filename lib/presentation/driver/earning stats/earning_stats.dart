import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/movera_money_colours.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:dotted_line/dotted_line.dart';
import 'package:movera/constants/appassets.dart';
import 'package:movera/constants/appcolors.dart';
import 'package:movera/constants/appfontweight.dart';
import 'package:movera/widgets/custom_text_widget.dart';
import 'package:movera/widgets/responsive_size.dart';
import 'package:movera/widgets/sizedbox_extention.dart';

class EarningStatsScreen extends StatefulWidget {
  const EarningStatsScreen({super.key});

  @override
  State<EarningStatsScreen> createState() => _EarningStatsScreenState();
}

class _EarningStatsScreenState extends State<EarningStatsScreen> {
  final List<String> tabs = [
    tr.earnTypeTab,
    tr.feature,
    tr.samplePeriod,
    tr.clear,
  ];
  int selectedTab = 2;
  @override
  Widget build(BuildContext context) {
    final c = MoneyColours.of(context);
    return Scaffold(
      appBar: AppBar(
        actionsPadding: EdgeInsets.all(0),
        automaticallyImplyLeading: false,
        backgroundColor: c.pageGround,
        clipBehavior: Clip.none,
        foregroundColor: c.pageGround,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: tr.back,
          icon: Icon(
            Icons.arrow_back_ios,
            color: c.statsText,
            size: ResSize.h * 20,
          ),
          onPressed: () => popOwned(context),
        ),
        title: TextWidget(
          text: tr.earningsPreview,
          fontSize: 16,
          fontWeight: fwSemiBold,
          color: c.statsText,
        ),
        centerTitle: true,
      ),
      body: SizedBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            8.height,
            Padding(
              padding: EdgeInsets.symmetric(horizontal: screenHorizPadding),
              child: SizedBox(
                height:
                    MediaQuery.textScalerOf(context).scale(ResSize.setSp(16)) +
                    24,
                child: ListView.builder(
                  physics: const ClampingScrollPhysics(),
                  shrinkWrap: true,
                  clipBehavior: Clip.none,
                  scrollDirection: Axis.horizontal,
                  itemCount: tabs.length, // Sample data
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: EdgeInsets.only(
                        left: index == 0 ? 0 : ResSize.w * 8,
                      ),
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            selectedTab = index;
                          });
                        },
                        child: Container(
                          height:
                              MediaQuery.textScalerOf(
                                context,
                              ).scale(ResSize.setSp(16)) +
                              24,
                          padding: EdgeInsets.symmetric(
                            horizontal: ResSize.w * 16,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(30),
                            color: selectedTab == index ? c.tabOn : c.tabOff,
                          ),
                          child: Row(
                            children: [
                              TextWidget(
                                text: tabs[index],
                                fontSize: 16,
                                fontWeight: fwMedium,
                                color: selectedTab == index
                                    ? c.onTabOn
                                    : c.statsText,
                              ),
                              8.width,
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: ResSize.h * 20,
                                color: selectedTab == index
                                    ? c.onTabOn
                                    : c.statsText,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            19.height,
            // Rides List
            Expanded(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Column(
                  children: [
                    Container(
                      height: ResSize.h * 6,
                      width: double.infinity,
                      color: c.statsStrip,
                    ),
                    10.height,
                    ListView.builder(
                      padding: EdgeInsets.symmetric(
                        horizontal: screenHorizPadding,
                      ),
                      physics: NeverScrollableScrollPhysics(),
                      shrinkWrap: true,
                      clipBehavior: Clip.none,
                      itemCount: 3, // Sample data
                      itemBuilder: (context, index) {
                        return Column(
                          children: [
                            index == 0
                                ? SizedBox()
                                : Column(
                                    children: [
                                      16.height,
                                      Divider(
                                        color: c.statsDivider,
                                        thickness: 0.3,
                                        height: 0,
                                      ),
                                      16.height,
                                    ],
                                  ),

                            _buildRideCard(),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRideCard() {
    final c = MoneyColours.of(context);
    return SizedBox(
      child: Column(
        children: [
          // Ride Header
          Row(
            children: [
              Image.asset(
                AppAssets.hisImg,
                height: ResSize.h * 50,
                width: ResSize.w * 54,
              ),
              12.width,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      text: tr.demoRider,
                      fontSize: 16,
                      fontWeight: fwSemiBold,
                      color: c.statsText,
                    ),
                    4.height,
                    Wrap(
                      children: [
                        TextWidget(
                          text: tr.earnMoveraDemo,
                          fontSize: 10,
                          fontWeight: fwSemiBold,
                          color: c.statsSubtitle,
                        ),
                        TextWidget(
                          text: "  -  ",
                          fontSize: 10,
                          fontWeight: fwSemiBold,
                          color: c.statsSubtitle,
                        ),
                        TextWidget(
                          text: tr.sampleDistance,
                          fontSize: 10,
                          fontWeight: fwSemiBold,
                          color: c.statsSubtitle,
                        ),
                        TextWidget(
                          text: "  -  ",
                          fontSize: 10,
                          fontWeight: fwSemiBold,
                          color: c.statsSubtitle,
                        ),
                        TextWidget(
                          text: "—",
                          fontSize: 10,
                          fontWeight: fwSemiBold,
                          color: c.statsSubtitle,
                        ),
                        TextWidget(
                          text: "  -  ",
                          fontSize: 10,
                          fontWeight: fwSemiBold,
                          color: c.statsSubtitle,
                        ),
                        TextWidget(
                          text: tr.sample,
                          fontSize: 10,
                          fontWeight: fwSemiBold,
                          color: c.statsSubtitle,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          16.height,
          // Map Section
          Container(
            height: ResSize.h * 112,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(ResSize.w * 8),
              image: DecorationImage(
                image: AssetImage(
                  AppAssets.earningStatsCardImg,
                ), // Add your map image
                fit: BoxFit.cover,
              ),
            ),
          ),

          8.height,

          // Pickup & Dropoff Section using your component
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: ResSize.h * 92, // more height to fit A & B
                child: Column(
                  children: [
                    5.height,
                    // Pickup Circle
                    Container(
                      height: ResSize.h * 32,
                      width: ResSize.w * 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: c.statsPinGround,
                      ),
                      child: Center(
                        child: Image.asset(
                          AppAssets.locationFill,
                          height: ResSize.h * 20,
                        ),
                      ),
                    ),
                    Expanded(
                      child: DottedLine(
                        dashLength: 3,
                        dashGapLength: 3,
                        lineThickness: 1.4,
                        dashColor: AppColor.black,
                        direction: Axis.vertical,
                      ),
                    ),

                    Container(
                      height: ResSize.h * 32,
                      width: ResSize.w * 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: c.statsPinGround,
                      ),
                      child: Center(
                        child: Image.asset(
                          AppAssets.arrowUp,
                          height: ResSize.h * 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              12.width,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(
                          fontSize: 12,
                          fontWeight: fwSemiBold,
                          text: tr.pickupFrom,
                          color: c.statsLabel,
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                tr.samplePickupStockholm,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: ResSize.setSp(14),
                                  fontWeight: fwBold,
                                  color: c.statsText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    18.height,
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(
                          fontSize: 12,
                          fontWeight: fwSemiBold,
                          text: tr.dropOffLocation,
                          color: c.statsLabel,
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                tr.sampleDropOffStockholm,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: ResSize.setSp(14),
                                  fontWeight: fwBold,
                                  color: c.statsText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          16.height,
        ],
      ),
    );
  }
}
