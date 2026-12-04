"""Editor previews stay inside the runtime editor's measured visual rows."""

import re
import unittest

import screenshots
from PIL import Image


class Ui:
    """The client-side asset access the editor draws through, without the game files."""

    scale = 1

    def texture(self, _ref):
        return Image.new("RGBA", (4, 4))

    def atlas(self, name):
        raise screenshots.wowmock.NoAtlas(name)


class Canvas(screenshots.wowmock.Canvas):
    """A canvas that records the editor's layout instead of drawing it."""

    def __init__(self):
        super().__init__(Ui(), 1, 1)
        self.texts = []
        self.fills = []
        self.insets = []

    @staticmethod
    def text_width(text, _font):
        plain = re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", text).replace("||", "|")
        return len(plain) * 8

    def fill(self, *args):
        self.fills.append(args)

    def text(self, x, y, text, font, *_args, **_kwargs):
        self.texts.append((x, y, text, self.text_width(text, font)))

    def nine_slice(self, _layout, x, y, w, h, *_args, **_kwargs):
        """Record each inset's rect; draw_nine_slice drops every piece because this Ui has no atlases."""
        self.insets.append((x, y, w, h))


class EditorPreviewTest(unittest.TestCase):
    def test_over_wide_word_never_starts_the_next_row_with_a_space(self):
        canvas = Canvas()
        rows = screenshots.wrap_indented_rows(canvas, "aaaa bbbb", "font", 7 * 8, 0)
        self.assertEqual([text for text, _ in rows], ["aaaa ", "bbbb"])
        rows = screenshots.wrap_indented_rows(canvas, "aaaaaaa bbbbbbbbbbbb", "font", 7 * 8, 0)
        self.assertEqual([text for text, _ in rows], ["aaaaaaa ", "bbbbbbb", "bbbbb"])
        rows = screenshots.wrap_indented_rows(canvas, "/cast  bbbbbbbbbbbbbbbbbbbb", "font", 6 * 8, 0)
        self.assertEqual([text for text, _ in rows], ["/cast  ", "bbbbbb", "bbbbbb", "bbbbbb", "bb"])

    def test_long_assignment_wraps_inside_editor_and_caret_follows(self):
        canvas = Canvas()
        body = screenshots.MEMBERS_BODY + " with a very long assignment for the next player"
        text_x, text_y, text_width, caret_position = screenshots.draw_editor(
            canvas, body, 1, len(body.split("\n")[1]), {"lines": {}, "diagnostics": []}
        )
        x, _, width, _ = screenshots.editor_geometry()
        text_x = x + screenshots.GUTTER_WIDTH + 10
        rows = [entry for entry in canvas.texts if entry[0] == text_x]
        self.assertGreater(len(rows), 2)
        for left, _, text, extent in rows:
            with self.subTest(text=text):
                self.assertLessEqual(left + extent, x + width - 8)
        caret = canvas.fills[-1]
        self.assertEqual(caret[1], rows[-1][1])
        self.assertLessEqual(caret[0], x + width - 8)
        screenshots.draw_completion(canvas, ([], 0, [], 0, 0), caret_position, text_x, text_y, text_width)
        popup = canvas.insets[-1]
        self.assertEqual(popup[1], caret[1] + screenshots.LINE_HEIGHT + 2)


if __name__ == "__main__":
    unittest.main()
