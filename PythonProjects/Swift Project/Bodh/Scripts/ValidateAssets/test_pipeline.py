"""Tests for the artwork tools on synthetic images.  python3 -m unittest Scripts/ValidateAssets/test_pipeline.py"""
import pathlib, sys, unittest
from PIL import Image, ImageDraw
ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "Scripts/ProcessArtwork"), str(ROOT / "Scripts/ValidateAssets")]
import process_artwork as pa      # noqa: E402
import validate_assets as va      # noqa: E402


def master():
    m = Image.new("RGB", (1024, 1536), (24, 62, 54))
    d = ImageDraw.Draw(m)
    d.ellipse((600, 1000, 800, 1300), fill=(142, 138, 132))     # "head"
    return m


class PipelineTests(unittest.TestCase):
    def test_magenta_key_trim_and_alignment(self):
        comp = Image.new("RGB", (1024, 1536), (255, 0, 255))
        ImageDraw.Draw(comp).ellipse((600, 1000, 800, 1300), fill=(142, 138, 132))
        keyed = pa.key_magenta(comp)
        self.assertEqual(keyed.getpixel((10, 10))[3], 0)
        self.assertEqual(keyed.getpixel((700, 1150))[3], 255)
        layer, off = pa.trim(keyed)
        self.assertLessEqual(abs(off[0] - 598), 3); self.assertLessEqual(abs(off[1] - 998), 3)
        self.assertLess(va.magenta_fringe(layer), va.FRINGE_LIMIT)
        self.assertLess(va.alignment_error(layer, master(), off), 5)
        # the same element placed 60 px off is caught
        self.assertGreater(va.alignment_error(layer, master(), (off[0] - 60, off[1])), va.ALIGN_LIMIT)

    def test_fringe_detected(self):
        img = Image.new("RGBA", (200, 200), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.ellipse((40, 40, 160, 160), fill=(250, 20, 250, 255))
        d.ellipse((46, 46, 154, 154), fill=(140, 140, 140, 255))
        self.assertGreater(va.magenta_fringe(img), va.FRINGE_LIMIT)

    def test_calm_text_area(self):
        calm = Image.new("RGB", (1024, 1536), (36, 54, 94))
        busy = calm.copy(); d = ImageDraw.Draw(busy)
        for x in range(202, 822, 6): d.line((x, 390, x, 990), fill=(240, 220, 150))
        box = (202, 390, 822, 990)
        self.assertLess(va.edge_density(calm, box), va.CALM_EDGE_LIMIT)
        self.assertGreater(va.edge_density(busy, box), va.CALM_EDGE_LIMIT)

    def test_opaque_kinds(self):
        self.assertTrue(pa.is_opaque_kind("elephant_background"))
        self.assertTrue(pa.is_opaque_kind("elephant_concept"))
        self.assertFalse(pa.is_opaque_kind("elephant_trunk"))

    def test_repository_manifest_is_consistent(self):
        self.assertEqual(va.main(["--all"]), 0)


if __name__ == "__main__":
    unittest.main()
