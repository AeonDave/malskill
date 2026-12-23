"""Wallet IOC coverage of offensive-techniques/reversing-technique/scripts/string_scanner.py."""
import importlib.util
import re
import unittest
from pathlib import Path

SCANNER = (Path(__file__).resolve().parents[1]
           / "offensive-techniques" / "reversing-technique" / "scripts" / "string_scanner.py")


def _load():
    spec = importlib.util.spec_from_file_location("string_scanner_under_test", SCANNER)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


# Real addresses where a public one exists (documentation examples, incident reports);
# the rest are shape vectors built from the chain's specification.
WALLETS = {
    "Bitcoin_Addr": "14U9sBVDRyEfPgR8h9QJatwtrodey4NeH4",
    "Bitcoin_Bech32": "bc1q88r38gk8ynrhdfur7yefwf5hrn2y56s90vlrvq",
    "BitcoinCash_Addr": "qrherxuw7fupud48l9xwvdcg7w64g8g7xvls9vgqyq",
    "Ethereum_Addr": "0x000000000000000000000000000000000000dEaD",
    "Litecoin_Addr": "LhMGEmEGwxcGhCEQ7QmbC1hywRbHbbv6p8",
    "Dogecoin_Addr": "D" + "k" * 32 + "7",
    "Dash_Addr": "Xj3KofSCPq97odR8hiFjfeZs2FqbwUbstk",
    "Tron_Addr": "TNPeeaaFB7K9cmo4uQpcU32zGK8G1NYqeL",
    "Zcash_Addr": "t1Nwwai9UsQxcgJVVbssnmfjfznhbq2v8ud",
    "Ripple_Addr": "rKwSuwgNNWn8P8x1ckUopKkErnPW3tVrz9",
    "Tezos_Addr": "tz1cPNzMxTsLzV1Gca2VowGgjRm7MkRzGLw5",
    "Stellar_Addr": "G" + "A" * 55,
    "Monero_Addr": "46QtL5btfnq85iGrPDFabp4mxGhRbEZJaH67i5LhQsWhCnuiURKVU74QbMpf4TcZqgDnENMWaqhpt82vQSEdyBf4Tp1v8Y9",
    "Nano_Addr": "nano_1anrzcuwe64rwxzcco8dkhpyxpi8kd7zsjc1oeimpc3ppca4mrjtwnqposrs",
}
ALTERNATES = {
    "Monero_Addr": "8" + WALLETS["Monero_Addr"][1:],            # subaddress
    "Nano_Addr": "xrb_3t6k35gi95xu6tergt6p69ck76ogmitsa8mnijtpxm9fkcm736xtoncuohr3",
    "Litecoin_Addr": "ltc1q4calyk5x5g36ckpsrcr6ndtxdlc0ea9qs4h44n",
    "BitcoinCash_Addr": "bitcoincash:" + WALLETS["BitcoinCash_Addr"],
    "Zcash_Addr": "t3" + WALLETS["Zcash_Addr"][2:],
}


class WalletIocTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ss = _load()

    def _classify(self, text: str) -> dict:
        ascii_strs, utf16_strs = self.ss.extract_strings(b"\x00" + text.encode() + b"\x00" + text.encode("utf-16-le"))
        return {k: v for k, v in self.ss.classify_strings(ascii_strs + utf16_strs).items() if k.endswith("_Addr") or k == "Bitcoin_Bech32"}

    def test_examples_classify_under_their_wallet_only(self):
        for category, address in WALLETS.items():
            with self.subTest(category=category):
                found = self._classify(address)
                self.assertEqual(found, {category: [address]})

    def test_alternate_forms(self):
        for category, address in ALTERNATES.items():
            with self.subTest(category=category, address=address[:12]):
                self.assertIn(address, self._classify(address).get(category, []))

    def test_ripple_requires_non_base64_bounds(self):
        ripple = self.ss.IOC_PATTERNS["Ripple_Addr"]
        self.assertIsNotNone(ripple.search("pay " + WALLETS["Ripple_Addr"] + " now"))
        self.assertIsNotNone(ripple.search("pay " + WALLETS["Ripple_Addr"] + "."))
        blob = "QmFzZTY0" + WALLETS["Ripple_Addr"] + "cj0i"      # embedded in a base64 run
        self.assertIsNone(ripple.search(blob))
        self.assertIsNone(ripple.search("registerMarkdownTransformer"))
        self.assertIsNotNone(ripple.search("r" + WALLETS["Ripple_Addr"][1:-3]))   # 32 characters
        self.assertIsNotNone(ripple.search(WALLETS["Ripple_Addr"] + "k"))          # 35 characters
        self.assertIsNone(ripple.search(WALLETS["Ripple_Addr"] + "k9m"))

    def test_malformed_shapes_are_rejected(self):
        ss = self.ss
        nano = ss.IOC_PATTERNS["Nano_Addr"]
        self.assertIsNone(nano.search(WALLETS["Nano_Addr"][:-1]))
        self.assertIsNone(nano.search(WALLETS["Nano_Addr"] + "1"))
        self.assertIsNone(nano.search(WALLETS["Nano_Addr"][:6] + "l"))
        self.assertIsNone(nano.search("xnano_" + WALLETS["Nano_Addr"][5:]))
        self.assertEqual(len(WALLETS["Monero_Addr"]), 95)
        self.assertEqual(len(WALLETS["Tron_Addr"]), 34)
        self.assertIsNone(ss.IOC_PATTERNS["Monero_Addr"].search(WALLETS["Monero_Addr"][:-1]))
        self.assertIsNone(ss.IOC_PATTERNS["Tron_Addr"].search(WALLETS["Tron_Addr"][:-1]))
        self.assertIsNone(ss.IOC_PATTERNS["Stellar_Addr"].search("G" + "A" * 55 + "1"))

    def test_ordinary_strings_are_not_wallets(self):
        for text in ("The quick brown fox jumps over the lazy dog and runs away",
                     "registerMarkdownTransformer", "MarkdownTransformerRegistrationProvider",
                     "removeLaunchSecurityProtection", "XRdynamoDbTableDescriptorProviderFactory",
                     "TRemoteDesktopGatewayConnectionBroker23",
                     "0" * 64, "deadbeef" * 8, "C:\\Users\\operator\\AppData\\Local\\Temp",
                     "/usr/lib/x86_64-linux-gnu/libc.so.6", "AKIAIOSFODNN7EXAMPLE"):
            with self.subTest(text=text[:40]):
                self.assertEqual(self._classify(text), {})

    def test_every_ioc_category_has_an_explicit_weight(self):
        missing = sorted(set(self.ss.IOC_PATTERNS) - set(self.ss._CATEGORY_WEIGHTS))
        self.assertEqual(missing, [])
        wallet_weights = {self.ss._CATEGORY_WEIGHTS[k] for k in WALLETS}
        self.assertEqual(wallet_weights, {4})

    def test_wallet_adds_four_to_the_score(self):
        base = self.ss.compute_risk_score({"URL": ["http://example.test"]})
        with_wallet = self.ss.compute_risk_score({"URL": ["http://example.test"], "Nano_Addr": [WALLETS["Nano_Addr"]]})
        self.assertEqual(with_wallet[0] - base[0], 4)


if __name__ == "__main__":
    unittest.main()
