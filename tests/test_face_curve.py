#!/usr/bin/env python3
"""How far the face bends the picture: FACE CURVE strong, and real.

A white picture is drawn by the real shaders (see power_harness.py), and what
the bent edges cut off is measured. Skipped when no browser without a window is
installed. Run: python3 -m unittest tests.test_face_curve
"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import power_harness as ph  # noqa: E402

W, H = 320, 240


def seen(bow_x, bow_y, n=200):
    """The share of the screen inside |x| (1 + bow_x y^2) < 1 and |y| (1 + bow_y x^2) < 1."""
    grid = [(i + .5) / n for i in range(n)]
    return sum(x * (1 + bow_x * y * y) < 1 and y * (1 + bow_y * x * x) < 1 for x in grid for y in grid) / n ** 2


@unittest.skipUnless(ph.find_chrome(), "no browser without a window found")
class FaceCurve(unittest.TestCase):
    def frame(self, **settings):
        return ph.render(ph.CRT, "lowend-igpu", 1, [1], content="white", size=(W, H), overrides=dict(
            dict(power_start="warm", bezel=0.0, corner_radius=0.0, hv_breathing=0.0), **settings))[0]

    def share(self, **settings):
        return self.frame(**settings)["mean"] / self.frame(geom_mode="flat")["mean"]

    def test_real_is_the_glass_seen_from_four_heights(self):
        for radius in (1.5, 2.0, 4.0):
            bow = 1 / (32 * radius) + 1 / (24 * radius ** 2)
            with self.subTest(radius=radius):
                self.assertAlmostEqual(self.share(geom_mode="spherical", curve_radius=radius, curve_look="real"),
                                       seen(bow, bow * (W / H) ** 2), delta=0.007)

    def test_strong_is_the_default_and_unchanged(self):
        for settings in ({}, {"curve_look": "strong"}):
            self.assertAlmostEqual(self.share(geom_mode="spherical", curve_radius=2.0, **settings),
                                   seen(.09, .12), delta=0.007)

    def test_a_real_trinitron_keeps_its_sides_straight(self):
        flat = self.frame(geom_mode="flat")
        for look, bent, straight, bow in (("real", "rows", "cols", (W / H) ** 2 / 48), ("strong", "cols", "rows", .12)):
            with self.subTest(look=look):
                f = self.frame(geom_mode="cylindrical", curve_radius=1.5, curve_look=look)
                self.assertLess(f[bent][1], 0.8 * flat[bent][1])
                # along the straight edge only the ends are gone, where the bent ones come in
                self.assertAlmostEqual(f[straight][1] / flat[straight][1], 1 / (1 + bow), delta=0.02)

    def test_a_flat_tube_has_no_curve_to_choose(self):
        self.assertEqual(*(self.frame(geom_mode="flat", curve_look=look) for look in ("strong", "real")))


if __name__ == "__main__":
    unittest.main()
