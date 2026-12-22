"""An iPhone opens Movera Driver from the bank's app only when Info.plist
registers its own address. The same rule as in the rider app."""
import plistlib
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class BankReturnAddress(unittest.TestCase):
    def setUp(self):
        with open(ROOT / 'ios/Runner/Info.plist', 'rb') as f:
            self.plist = plistlib.load(f)
        self.schemes = [s for t in self.plist['CFBundleURLTypes'] for s in t['CFBundleURLSchemes']]

    def test_google_sign_in_keeps_its_address(self):
        self.assertIn('$(GOOGLE_REVERSED_CLIENT_ID)', self.schemes)

    def test_the_iphone_registers_the_drivers_own_address(self):
        self.assertIn('movera-driver', self.schemes)
        self.assertNotIn('movera-rider', self.schemes)  # both apps can be on one phone

    def test_flutter_does_not_open_the_address_as_a_page(self):
        # Missing = on: an address nobody waits for would open the first screen twice.
        self.assertIs(self.plist.get('FlutterDeepLinkingEnabled'), False)

    def test_stripe_is_set_up_in_one_place_only(self):
        # Anywhere else the way back from the bank app could be forgotten.
        setup = re.compile(r'\bapplySettings\s*\(|\bStripe\s*\.\s*(?:publishableKey|merchantIdentifier|urlScheme)\s*=(?!=)')
        places = {p.relative_to(ROOT).as_posix() for p in (ROOT / 'lib').rglob('*.dart')
                  if setup.search(p.read_text(encoding='utf-8'))}
        self.assertEqual(places, {'lib/core/payments/stripe_settings.dart'})


if __name__ == '__main__':
    unittest.main()
