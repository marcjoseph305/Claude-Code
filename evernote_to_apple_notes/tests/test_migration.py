import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from enex_parser import parse_enex
from enml_converter import convert_note_to_html

FIXTURE = Path(__file__).resolve().parent / "fixtures" / "sample.enex"


class TestEnexParser(unittest.TestCase):
    def setUp(self):
        self.notes = parse_enex(FIXTURE)

    def test_parses_all_notes(self):
        self.assertEqual(len(self.notes), 3)

    def test_titles_and_notebook(self):
        titles = [n.title for n in self.notes]
        self.assertEqual(titles, ["Grocery List", "Vacation Photo", "Secret Note"])
        self.assertTrue(all(n.source_notebook == "sample" for n in self.notes))

    def test_tags(self):
        self.assertEqual(self.notes[0].tags, ["errands", "home"])
        self.assertEqual(self.notes[1].tags, [])

    def test_dates(self):
        self.assertEqual(self.notes[0].created, "20230115T120000Z")
        self.assertEqual(self.notes[0].updated, "20230116T081500Z")

    def test_resource_hash_matches_media_reference(self):
        note = self.notes[1]
        self.assertEqual(len(note.resources), 1)
        res = note.resources[0]
        self.assertEqual(res.md5_hex, "d41d8cd98f00b204e9800998ecf8427e")
        self.assertEqual(res.mime, "image/png")
        self.assertEqual(res.file_name, "photo.png")
        self.assertIn(f'hash="{res.md5_hex}"', note.content_enml)


class TestEnmlConverter(unittest.TestCase):
    def setUp(self):
        self.notes = {n.title: n for n in parse_enex(FIXTURE)}

    def test_todo_checkboxes_rendered(self):
        html = convert_note_to_html(self.notes["Grocery List"])
        self.assertIn("☑ Milk", html)
        self.assertIn("☐ Eggs", html)

    def test_tags_rendered_as_hashtags(self):
        html = convert_note_to_html(self.notes["Grocery List"])
        self.assertIn("#errands", html)
        self.assertIn("#home", html)

    def test_title_is_bold_first_line(self):
        html = convert_note_to_html(self.notes["Grocery List"])
        self.assertTrue(html.startswith("<div><b>Grocery List</b></div>"))

    def test_image_resource_embedded_as_data_uri(self):
        html = convert_note_to_html(self.notes["Vacation Photo"])
        self.assertIn('<img src="data:image/png;base64,', html)
        self.assertNotIn("<en-media", html)

    def test_encrypted_content_replaced_with_placeholder(self):
        html = convert_note_to_html(self.notes["Secret Note"])
        self.assertIn("Encrypted content could not be migrated", html)
        self.assertNotIn("<en-crypt", html)
        self.assertIn("<div>Before</div>", html)
        self.assertIn("<div>After</div>", html)

    def test_html_escapes_title(self):
        note = self.notes["Grocery List"]
        note.title = "A & B <script>"
        html = convert_note_to_html(note)
        self.assertIn("A &amp; B &lt;script&gt;", html)
        self.assertNotIn("<script>", html)


if __name__ == "__main__":
    unittest.main()
