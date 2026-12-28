#!/usr/bin/env python3
"""TINT and COLOR work on the encoded signal, as in a set, and not on the light.

Flat colours are drawn by the real shaders (see power_harness.py). Skipped when
no browser without a window is installed. Run: python3 -m unittest tests.test_chroma
"""
import math
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import power_harness as ph  # noqa: E402

GAMMA = 2.4     # the gun's, in the drawn preset


def expected(signal, tint=0.0, saturation=1.0):
    """What the guns make of an encoded colour: chroma turned and scaled in YIQ, then the gun curve."""
    r, g, b = signal
    y = .299 * r + .587 * g + .114 * b
    i, q = .596 * r - .274 * g - .322 * b, .211 * r - .523 * g + .312 * b
    a = math.radians(tint)
    # GLSL fills a matrix by columns: mat2(ca, -sa, sa, ca)
    i, q = (math.cos(a) * i + math.sin(a) * q) * saturation, (-math.sin(a) * i + math.cos(a) * q) * saturation
    return [max(v, 0) ** GAMMA for v in (y + .956 * i + .621 * q, y - .272 * i - .647 * q, y - 1.106 * i + 1.703 * q)]


@unittest.skipUnless(ph.find_chrome(), "no browser without a window found")
class Chroma(unittest.TestCase):
    def light(self, colour, preset="lowend-igpu", **settings):
        frame = ph.render(ph.CRT, preset, 1, [1], content=colour, size=(160, 120),
                          overrides=dict({"tube_gamma": GAMMA}, power_start="warm", **settings))[0]
        return [(c / 255) ** 2.2 for c in frame["rgb"]]

    def test_red_without_colour_is_as_dark_as_its_luma(self):
        """Regression: it had the luma of the light, more than four times as bright as a set shows it."""
        # compared with that grey and not with white, which the beam limiter dims
        red, grey = (sum(self.light(c, saturation=0.0)) for c in ("#ff0000", "#4c4c4c"))
        self.assertAlmostEqual(red / grey, 1, delta=0.05)

    def test_without_colour_every_picture_is_grey(self):
        r, g, b = self.light("#c04020", saturation=0.0)
        self.assertLess(max(r, g, b) / min(r, g, b), 1.03)

    def test_tint_and_colour_give_what_a_set_gives(self):
        colour = (0xa0 / 255, 0x60 / 255, 0x50 / 255)
        for settings in ({}, {"tint": 20.0}, {"tint": -20.0}, {"saturation": 0.5}, {"saturation": 1.4}):
            with self.subTest(**settings):
                got, want = self.light("#a06050", **settings), expected(colour, **settings)
                for g, w in zip(got, want):     # as shares: the tube itself takes some of the light
                    self.assertAlmostEqual(g / sum(got), w / sum(want), delta=0.03)

    def test_neither_changes_white(self):
        plain = self.light("#808080")
        for settings in ({"tint": 30.0}, {"saturation": 1.6}):
            for a, b in zip(self.light("#808080", **settings), plain):
                self.assertAlmostEqual(a / b, 1, delta=0.03)

    def test_a_monochrome_tube_has_neither(self):
        self.assertEqual(self.light("#a06050", "terminal-green-p31"),
                         self.light("#a06050", "terminal-green-p31", tint=30.0, saturation=0.0))

    def test_a_tube_of_one_colour_mixes_colours_as_chosen(self):
        """Each colour is as bright as the grey that the choice makes of it."""
        def grey(share):
            return "#" + "%02x" % round(255 * share) * 3
        colours = {"#ff0000": .299, "#00ff00": .587, "#0000ff": .114}
        for mix, shares in (("signal", colours), ("strongest", dict.fromkeys(colours, 1.0)),
                            ("light", {c: s ** (1 / GAMMA) for c, s in colours.items()})):
            for colour, share in shares.items():
                with self.subTest(mix=mix, colour=colour):
                    got, want = (sum(self.light(c, "terminal-green-p31", color_mix=mix, noise=0.0, abl=0.0,
                                                hv_breathing=0.0)) for c in (colour, grey(share)))
                    self.assertAlmostEqual(got, want, delta=0.03 * want + 0.003)

    def test_the_mix_is_light_unless_chosen_and_leaves_white_and_colour_tubes_alone(self):
        self.assertEqual(self.light("#a06050", "terminal-green-p31"),
                         self.light("#a06050", "terminal-green-p31", color_mix="light"))
        for picture in (("#ffffff", "terminal-green-p31"), ("#a06050", "lowend-igpu")):
            self.assertEqual(*(self.light(*picture, color_mix=mix) for mix in ("light", "strongest")))


    def test_the_first_colour_phosphors_have_the_colours_rca_gives(self):
        """RCA TPM-1508A p. 9; the light of each gun is compared with what its x, y are on an sRGB screen."""
        quiet = dict(noise=0.0, abl=0.0, hv_breathing=0.0, halation=0.0, diffusion=0.0, mask_type="none", color_temp=6500.0)
        def sum_of(colour, phosphor):
            return self.light(colour, phosphor=phosphor, **quiet)
        for grey in ("#ffffff", "#808080"):
            for new, old in zip(sum_of(grey, "p22_1954"), sum_of(grey, "p22")):
                self.assertAlmostEqual(new, old, delta=0.02)
        glass = sum_of("#000000", "p22")
        for red, green in ((1.0, 0.5), (0.5, 1.0)):     # inside what the screen can show
            colour = "#%02x%02x80" % (round(255 * red), round(255 * green))
            guns = [a - b for a, b in zip(sum_of(colour, "p22"), glass)]
            want = [max(sum(m * g for m, g in zip(row, guns)), 0.0) for row in
                    ((1.4018, -.3933, -.0085), (-.0347, 1.0483, -.0136), (-.0242, -.0550, 1.0792))]
            for got, dark, light in zip(sum_of(colour, "p22_1954"), glass, want):
                with self.subTest(colour=colour):
                    self.assertAlmostEqual(got - dark, min(light, 1.0 - dark), delta=0.03)


if __name__ == "__main__":
    unittest.main()
