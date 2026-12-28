#!/usr/bin/env python3
"""The wide glow of a vector stroke is smooth, as light in glass is.

Beside the straight top edge of the scene's rectangle the glow must be even
along the stroke and must only fall with the distance from it, seen as the eye
sees it: over 5 by 5 pixels, for a grain of one pixel is meant to be there. Skipped when no
browser without a window is installed. Run: python3 tests/test_vector_glow.py
"""
import functools
import os
import statistics
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import power_harness as ph  # noqa: E402

W, H = 960, 720        # small: machines without a graphics card draw it too
REACH = round(0.03 * H)
LEFT, RIGHT, TOP = round(0.10 * W), round(0.26 * W), round(0.78 * H)   # the rectangle of the scene "vector"
STILL = {"power_start": "warm", "geom_mode": "flat", "mask_type": "none", "noise": 0.0, "vector_grain": 0.0,
         "vector_flicker": 0.0, "emi_wobble": 0.0, "burnin_vintage": 0.0, "overscan": 0.0}


@functools.lru_cache(maxsize=None)      # each picture is drawn once
def glow(preset, **settings):
    """Light above the stroke, one row for each pixel of distance, the nearest first; the corners stay out of it."""
    patch = (LEFT + 2 * REACH, TOP - 2 * REACH, RIGHT - LEFT - 4 * REACH, 2 * REACH + 8)
    rows = ph.render(ph.CRT, preset, 0.05, [0.05], content="vector", size=(W, H), patch=patch,
                     overrides=dict(STILL, **settings))[0]["patch"]
    light = [[(v / 255) ** 2.2 for v in row] for row in rows]
    stroke = max(range(len(light)), key=lambda y: sum(light[y]))
    assert statistics.mean(light[stroke]) > 0.05, "the stroke was not found"
    light = light[stroke - 3::-1]
    return [[sum(sum(row[x:x + 5]) for row in light[y:y + 5]) / 25 for x in range(len(light[0]) - 4)]
            for y in range(len(light) - 4)]


@unittest.skipUnless(ph.find_chrome(), "no browser without a window found")
class VectorGlow(unittest.TestCase):
    def test_it_is_even_along_the_stroke_and_only_falls_away_from_it(self):
        """Regression: scattered taps met the stroke by chance, which gave marbling, or copies of it where they stood still."""
        for preset in ("vectrex-1982", "tempest-wg6100-1981"):
            for detail in ("light", "smooth", "fine"):
                with self.subTest(preset=preset, detail=detail):
                    near = glow(preset, vector_halo_detail=detail)[:REACH // 2]
                    means = [statistics.mean(row) for row in near]
                    self.assertGreater(means[0], 0.003, "there is no glow to judge")
                    uneven = max(statistics.pstdev(row) / mean for row, mean in zip(near, means))
                    rise = max((b - a) / a for a, b in zip(means, means[1:]))
                    self.assertLess(uneven, 0.20)      # 0.53 with the scattered taps
                    self.assertLess(rise, 0.0)

    def test_the_detail_changes_neither_strength_nor_the_default(self):
        light, smooth, fine, unset = (sum(map(sum, glow("vectrex-1982", **s))) for s in (
            {"vector_halo_detail": "light"}, {"vector_halo_detail": "smooth"}, {"vector_halo_detail": "fine"}, {}))
        self.assertEqual(unset, smooth)
        for got in (light, smooth):
            self.assertAlmostEqual(got / fine, 1.0, delta=0.10)      # few spokes favour some directions

    def test_without_halo_there_is_none_at_any_detail(self):
        dark = [glow("vectrex-1982", vector_beam_halo=0.0, vector_halo_detail=d) for d in ("light", "fine")]
        self.assertEqual(*dark)
        self.assertLess(sum(dark[0][5]), 0.2 * sum(glow("vectrex-1982")[5]))


if __name__ == "__main__":
    unittest.main()
