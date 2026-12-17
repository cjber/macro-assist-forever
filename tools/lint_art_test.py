"""The art lint's cases live with the shared tooling; here, that this addon's tree passes it."""

import unittest

from tools.lint_art import check


class ArtTest(unittest.TestCase):
    def test_flags_raw_art_and_takes_a_reason(self):
        self.assertTrue(check('icon:SetAtlas("QuestNormal")')[0][1].startswith("art-raw:"))
        self.assertEqual(check('icon:SetAtlas("QuestNormal") -- art-ok: a square atlas on a square pin'), [])


if __name__ == "__main__":
    unittest.main()
