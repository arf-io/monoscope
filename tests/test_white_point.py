#!/usr/bin/env python3
"""The white point knob gives the temperature that it shows.

A flat white is drawn by the real shaders (see power_harness.py) and its colour
is compared with CIE daylight. Skipped when no browser without a window is
installed. Run: python3 -m unittest tests.test_white_point
"""
import math
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import power_harness as ph  # noqa: E402

TO_XYZ = ((.4124564, .3575761, .1804375), (.2126729, .7151522, .0721750), (.0193339, .1191920, .9503041))


def daylight(kelvin):
    """CIE xy of daylight."""
    t = 1000 / kelvin
    x = (((-4.6070 * t + 2.9678) * t + .09911) * t + .244063 if kelvin <= 7000 else
         ((-2.0064 * t + 1.9018) * t + .24748) * t + .237040)
    return x, -3 * x * x + 2.87 * x - .275


def uv(x, y):
    return 4 * x / (-2 * x + 12 * y + 3), 9 * y / (-2 * x + 12 * y + 3)


def temperature(rgb):
    """The daylight nearest to a linear sRGB colour, in kelvin, and how far off its curve it is."""
    xyz = [sum(m * c for m, c in zip(row, rgb)) for row in TO_XYZ]
    here = uv(xyz[0] / sum(xyz), xyz[1] / sum(xyz))
    return min((math.dist(here, uv(*daylight(k))), k) for k in range(4000, 12000, 10))[::-1]


@unittest.skipUnless(ph.find_chrome(), "no browser without a window found")
class WhitePoint(unittest.TestCase):
    def white(self, preset="lowend-igpu", **settings):
        # half contrast: no channel may reach the top, which would hide its gain
        frame = ph.render(ph.CRT, preset, 1, [1], content="white", size=(160, 120),
                          overrides=dict(settings, contrast=0.5, power_start="warm"))[0]
        self.assertTrue(20 < frame["max"] < 250, frame["max"])
        return [(c / 255) ** 2.2 for c in frame["rgb"]]

    def test_the_picture_has_the_temperature_of_the_knob(self):
        """Regression: 5000 gave 5960 K, and the steps between were up to 200 K off."""
        for kelvin in (5000, 5500, 6200, 6500, 7500, 9300):
            with self.subTest(kelvin=kelvin):
                got, off = temperature(self.white(color_temp=float(kelvin)))
                self.assertLess(abs(got - kelvin), 0.03 * kelvin)
                self.assertLess(off, 0.004)

    def test_the_knob_does_not_change_the_brightness(self):
        light = [sum(m * c for m, c in zip(TO_XYZ[1], self.white(color_temp=k))) for k in (5000., 6500., 9300.)]
        self.assertLess(max(light) / min(light), 1.04)

    def test_a_monochrome_tube_has_no_white_point(self):
        self.assertEqual(*(self.white("terminal-green-p31", color_temp=k) for k in (5000., 9300.)))


if __name__ == "__main__":
    unittest.main()
