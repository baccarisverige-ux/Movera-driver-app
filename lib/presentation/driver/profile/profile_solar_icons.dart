import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Profile redesign (owner 2026-11-28, mockup v1 approved): Solar icon set,
/// Linear style, by 480 Design
/// (https://www.figma.com/community/file/1166831539721848736), licence
/// CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/), taken from
/// the npm package @iconify-json/solar 1.2.17 (same source as the sign-up
/// icons). Unchanged paths; the colour is set when drawn. Credit also in
/// docs/DEPENDENCIES.md.
enum ProfileSolar {
  car,
  details,
  phone,
  email,
  fleet,
  publicProfile,
  analytics,
  bank,
  documents,
  privacy,
  terms,
  help,
  delete,
  logout,
  chevron,
  back,
  settings,
}

/// One Solar Linear icon for the Profile screen, black unless [color].
class ProfileSolarIcon extends StatelessWidget {
  const ProfileSolarIcon(this.icon, {super.key, this.size = 19, this.color});

  final ProfileSolar icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Colors.black;
    final hex =
        '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    return Center(
      widthFactor: 1,
      heightFactor: 1,
      child: SvgPicture.string(
        _profileSvg[icon]!.replaceAll('currentColor', hex),
        width: size,
        height: size,
        excludeFromSemantics: true,
      ),
    );
  }
}

const Map<ProfileSolar, String> _profileSvg = {
  // solar:car-linear
  ProfileSolar.car:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><g fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.5"><path d="M18.6875 20.8433V18.4839C19.7835 18.4766 20.4976 18.4318 21.001 18.1574V20.8433C21.001 21.3886 21.001 21.6612 20.8316 21.8306C20.6622 22 20.3895 22 19.8442 22C19.2989 22 19.0263 22 18.8569 21.8306C18.6875 21.6612 18.6875 21.3886 18.6875 20.8433Z"/><path d="M3 20.8433V18.1574C3.50341 18.4318 4.21747 18.4766 5.31348 18.4839V20.8433C5.31348 21.3886 5.31348 21.6612 5.14408 21.8306C4.97468 22 4.70203 22 4.15674 22C3.61145 22 3.3388 22 3.1694 21.8306C3 21.6612 3 21.3886 3 20.8433Z"/><path d="M6 18.4854H18C19.8856 18.4854 20.8284 18.4854 21.4142 17.8285C22 17.1716 22 16.1144 22 14C22 11.8856 22 10.8284 21.4142 10.1715C20.8284 9.51465 19.8856 9.51465 18 9.51465H6C4.11438 9.51465 3.17157 9.51465 2.58579 10.1715C2 10.8284 2 11.8856 2 14C2 16.1144 2 17.1716 2.58579 17.8285C3.17157 18.4854 4.11438 18.4854 6 18.4854Z"/><path d="M6.25586 13C6.25586 13.4142 5.92007 13.75 5.50586 13.75C5.09165 13.75 4.75586 13.4142 4.75586 13C4.75586 12.5858 5.09165 12.25 5.50586 12.25C5.92007 12.25 6.25586 12.5858 6.25586 13Z"/><path d="M19.2734 13C19.2734 13.4142 18.9377 13.75 18.5234 13.75C18.1092 13.75 17.7734 13.4142 17.7734 13C17.7734 12.5858 18.1092 12.25 18.5234 12.25C18.9377 12.25 19.2734 12.5858 19.2734 13Z"/><path d="M17.9995 9.51465C19.1727 9.51465 19.9809 9.51465 20.5652 9.67284C20.5652 7.30664 19.1982 3.47016 18.1927 2.73508C17.1873 2 16.0022 2 12.7656 2H11.2334C7.99683 2 6.81181 2 5.80633 2.73508C4.80085 3.47017 3.43359 7.3067 3.43359 9.6729C4.01795 9.51465 4.82622 9.51465 5.99953 9.51465H17.9995Z"/></g></svg>',
  // solar:clipboard-list-linear
  ProfileSolar.details:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><g fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.5"><path d="M16 4.00171C18.175 4.01382 19.3529 4.11027 20.1213 4.87865C21 5.75733 21 7.17154 21 9.99997V16C21 18.8284 21 20.2426 20.1213 21.1213C19.2426 22 17.8284 22 15 22H9C6.17157 22 4.75736 22 3.87868 21.1213C3 20.2426 3 18.8284 3 16V9.99997C3 7.17154 3 5.75733 3.87868 4.87865C4.64706 4.11027 5.82497 4.01382 8 4.00171"/><path d="M10.5 14L17 14"/><path d="M7 14H7.5"/><path d="M7 10.5H7.5"/><path d="M7 17.5H7.5"/><path d="M10.5 10.5H17"/><path d="M10.5 17.5H17"/><path d="M9.5 6H14.5C15.3284 6 16 5.32843 16 4.5V3.5C16 2.67157 15.3284 2 14.5 2H9.5C8.67157 2 8 2.67157 8 3.5V4.5C8 5.32843 8.67157 6 9.5 6Z"/></g></svg>',
  // solar:phone-linear
  ProfileSolar.phone:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.5" d="M20.0011 19.254C19.6399 19.6343 19.1917 19.9122 18.6763 19.9631C17.0468 20.1239 13.0621 19.9462 8.81536 15.4752C4.81072 11.259 4.09304 7.64546 4.00289 5.96594C3.96765 5.30945 4.25823 4.71766 4.69185 4.26114L6.26145 2.60864C7.13596 1.68795 8.61028 1.8305 9.37326 2.90961L10.6342 4.6931C11.2507 5.56497 11.1841 6.75924 10.4775 7.50311L10.1907 7.80507C10.1907 7.80507 9.10812 8.94484 12.0631 12.0559C15.0181 15.167 16.1007 14.0272 16.1007 14.0272L16.5562 13.5477C17.1858 12.8848 18.1672 12.7486 18.9728 13.2123L20.8833 14.312C22.1102 15.0182 22.3806 16.7489 21.4217 17.7584L20.0011 19.254Z"/></svg>',
  // solar:letter-linear
  ProfileSolar.email:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><g fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.5"><path d="M10 20H14C17.7712 20 19.6569 20 20.8284 18.8284C22 17.6569 22 15.7712 22 12C22 8.22876 22 6.34315 20.8284 5.17157C19.6569 4 17.7712 4 14 4H10C6.22876 4 4.34315 4 3.17157 5.17157C2 6.34315 2 8.22876 2 12C2 15.7712 2 17.6569 3.17157 18.8284C4.34315 20 6.22876 20 10 20Z"/><path d="M6 8L8.1589 9.79908C9.99553 11.3296 10.9139 12.0949 12 12.0949C13.0861 12.0949 14.0045 11.3296 15.8411 9.79908L18 8"/></g></svg>',
  // solar:users-group-two-rounded-linear
  ProfileSolar.fleet:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><g fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.5"><circle cx="12" cy="6" r="4"/><path d="M18 9C19.6569 9 21 7.88071 21 6.5C21 5.11929 19.6569 4 18 4"/><path d="M6 9C4.34315 9 3 7.88071 3 6.5C3 5.11929 4.34315 4 6 4"/><ellipse cx="12" cy="17" rx="6" ry="4"/><path d="M20 19C21.7542 18.6153 23 17.6411 23 16.5C23 15.3589 21.7542 14.3847 20 14"/><path d="M4 19C2.24575 18.6153 1 17.6411 1 16.5C1 15.3589 2.24575 14.3847 4 14"/></g></svg>',
  // solar:user-id-linear
  ProfileSolar.publicProfile:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><g fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.5"><circle cx="9" cy="9" r="2"/><path d="M13 15C13 16.1046 13 17 9 17C5 17 5 16.1046 5 15C5 13.8954 6.79086 13 9 13C11.2091 13 13 13.8954 13 15Z"/><path d="M10 20H14C17.7712 20 19.6569 20 20.8284 18.8284C22 17.6569 22 15.7712 22 12C22 8.22876 22 6.34315 20.8284 5.17157C19.6569 4 17.7712 4 14 4H10C6.22876 4 4.34315 4 3.17157 5.17157C2 6.34315 2 8.22876 2 12C2 15.7712 2 17.6569 3.17157 18.8284C4.34315 20 6.22876 20 10 20Z"/><path d="M19 12H15"/><path d="M19 9H14"/><path d="M19 15H16"/></g></svg>',
  // solar:graph-up-linear
  ProfileSolar.analytics:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><g fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.5"><path d="M12 22C7.28595 22 4.92893 22 3.46447 20.5355C2 19.0711 2 16.714 2 12C2 7.28595 2 4.92893 3.46447 3.46447C4.92893 2 7.28595 2 12 2C16.714 2 19.0711 2 20.5355 3.46447C22 4.92893 22 7.28595 22 12C22 16.714 22 19.0711 20.5355 20.5355C19.0711 22 16.714 22 12 22Z"/><path stroke-linejoin="round" d="M7 14L9.29289 11.7071C9.68342 11.3166 10.3166 11.3166 10.7071 11.7071L12.2929 13.2929C12.6834 13.6834 13.3166 13.6834 13.7071 13.2929L17 10M14.5 10H17V12.5"/></g></svg>',
  // solar:bank-linear
  ProfileSolar.bank:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><g fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.5"><path d="M7.20003 5.38928L9.37593 3.87068L9.37627 3.87045C10.613 3.0073 11.2315 2.57568 12 2.57568C12.7686 2.57568 13.387 3.0073 14.6238 3.87044L14.6241 3.87068L20.3699 7.88078C20.9498 8.28548 21.2397 8.48788 21.2002 8.61358C21.1607 8.73928 20.8071 8.73928 20.1 8.73928H3.90003C3.19293 8.73928 2.83943 8.73928 2.79983 8.61358C2.76033 8.48788 3.05023 8.28548 3.63013 7.88078L7.20003 5.38928Z"/><path d="M5.99939 11.3393V18.0893"/><path d="M9.99939 11.3393V18.0893"/><path d="M13.9994 11.3393V18.0893"/><path d="M17.9994 11.3393V18.0893"/><path d="M3.49939 19.7568V19.5893C3.49939 18.8822 3.49939 18.5287 3.71909 18.309C3.93879 18.0893 4.29229 18.0893 4.99939 18.0893H18.9994C19.7065 18.0893 20.06 18.0893 20.2797 18.309C20.4994 18.5287 20.4994 18.8822 20.4994 19.5893V19.9243C20.4994 20.6314 20.4994 20.9849 20.2797 21.2046C20.06 21.4243 19.7065 21.4243 18.9994 21.4243H4.99939C4.29229 21.4243 3.93879 21.4243 3.71909 21.2046C3.49939 20.9849 3.49939 20.6314 3.49939 19.9243V19.7568Z"/></g></svg>',
  // solar:document-text-linear
  ProfileSolar.documents:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><g fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.5"><path d="M11 22H13C16.7712 22 18.6569 22 19.8284 20.8284C21 19.6569 21 17.7712 21 14V10C21 6.22876 21 4.34315 19.8284 3.17157C18.6569 2 16.7712 2 13 2H11C7.22876 2 5.34315 2 4.17157 3.17157C3 4.34315 3 6.22876 3 10V14C3 17.7712 3 19.6569 4.17157 20.8284C5.34315 22 7.22876 22 11 22Z"/><path d="M8 12H16"/><path d="M8 8H16"/><path d="M8 16H13"/></g></svg>',
  // solar:shield-check-linear
  ProfileSolar.privacy:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><g fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.5"><path d="M21 11.9914C21 11.4234 21 10.8996 21 10.4167C21 7.21907 21 5.62028 20.6225 5.08241C20.245 4.54454 18.7417 4.02996 15.7351 3.00079L15.1623 2.80472C13.595 2.26824 12.8114 2 12 2C11.1886 2 10.405 2.26824 8.83772 2.80472L8.26491 3.00079C5.25832 4.02996 3.75503 4.54454 3.37752 5.08241C3 5.62028 3 7.21907 3 10.4167C3 10.8996 3 11.4234 3 11.9914C3 17.6294 7.23896 20.3655 9.89856 21.5273C10.62 21.8424 10.9807 22 12 22C13.0193 22 13.38 21.8424 14.1014 21.5273C16.761 20.3655 21 17.6294 21 11.9914Z"/><path stroke-linejoin="round" d="M9.5 12.4L10.9286 14L14.5 10"/></g></svg>',
  // solar:clipboard-text-linear
  ProfileSolar.terms:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><g fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.5"><path d="M16 4.00171C18.175 4.01382 19.3529 4.11027 20.1213 4.87865C21 5.75733 21 7.17154 21 9.99997V16C21 18.8284 21 20.2426 20.1213 21.1213C19.2426 22 17.8284 22 15 22H9C6.17157 22 4.75736 22 3.87868 21.1213C3 20.2426 3 18.8284 3 16V9.99997C3 7.17154 3 5.75733 3.87868 4.87865C4.64706 4.11027 5.82497 4.01382 8 4.00171"/><path d="M7 14.5H15"/><path d="M7 18H12.5"/><path d="M9.5 6H14.5C15.3284 6 16 5.32843 16 4.5V3.5C16 2.67157 15.3284 2 14.5 2H9.5C8.67157 2 8 2.67157 8 3.5V4.5C8 5.32843 8.67157 6 9.5 6Z"/></g></svg>',
  // solar:question-circle-linear
  ProfileSolar.help:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><g fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.5"><circle cx="12" cy="12" r="10"/><path d="M10.125 8.875C10.125 7.83947 10.9645 7 12 7C13.0355 7 13.875 7.83947 13.875 8.875C13.875 9.56245 13.505 10.1635 12.9534 10.4899C12.478 10.7711 12 11.1977 12 11.75V13"/><path stroke-linejoin="round" d="M12 16H12.0001"/></g></svg>',
  // solar:trash-bin-minimalistic-linear
  ProfileSolar.delete:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><g fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.5"><path d="M9.1709 4C9.58273 2.83481 10.694 2 12.0002 2C13.3064 2 14.4177 2.83481 14.8295 4"/><path d="M20.5001 6H3.5"/><path d="M18.8332 8.5L18.3732 15.3991C18.1962 18.054 18.1077 19.3815 17.2427 20.1907C16.3777 21 15.0473 21 12.3865 21H11.6132C8.95235 21 7.62195 21 6.75694 20.1907C5.89194 19.3815 5.80344 18.054 5.62644 15.3991L5.1665 8.5"/><path d="M9.5 11L10 16"/><path d="M14.5 11L14 16"/></g></svg>',
  // solar:logout-2-linear
  ProfileSolar.logout:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><g fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.5"><path d="M9.00195 7C9.01406 4.82497 9.11051 3.64706 9.87889 2.87868C10.7576 2 12.1718 2 15.0002 2L16.0002 2C18.8286 2 20.2429 2 21.1215 2.87868C22.0002 3.75736 22.0002 5.17157 22.0002 8L22.0002 16C22.0002 18.8284 22.0002 20.2426 21.1215 21.1213C20.2429 22 18.8286 22 16.0002 22H15.0002C12.1718 22 10.7576 22 9.87889 21.1213C9.11051 20.3529 9.01406 19.175 9.00195 17"/><path stroke-linejoin="round" d="M15 12L2 12M5.5 15L2 12L5.5 9"/></g></svg>',
  // solar:alt-arrow-right-linear
  ProfileSolar.chevron:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.5" d="M9 5L15 12L9 19"/></svg>',
  // solar:alt-arrow-left-linear
  ProfileSolar.back:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path fill="none" stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.5" d="M15 5L9 12L15 19"/></svg>',
  // solar:tuning-2-linear
  ProfileSolar.settings:
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><g fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="1.5"><path d="M9.5 14C11.1569 14 12.5 15.3431 12.5 17C12.5 18.6568 11.1569 20 9.5 20C7.84315 20 6.5 18.6568 6.5 17C6.5 15.3431 7.84315 14 9.5 14Z"/><path d="M14.5 3.99998C12.8431 3.99998 11.5 5.34312 11.5 6.99998C11.5 8.65683 12.8431 9.99998 14.5 9.99998C16.1569 9.99998 17.5 8.65683 17.5 6.99998C17.5 5.34312 16.1569 3.99998 14.5 3.99998Z"/><path d="M15 16.9585L22 16.9585"/><path d="M9 6.9585L2 6.9585"/><path d="M2 16.9585L4 16.9585"/><path d="M22 6.9585L20 6.9585"/></g></svg>',
};
