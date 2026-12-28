#!/usr/bin/env python3
"""What reaches the screen when a set is switched on and off.

Renders the real shaders in a browser without a window (see power_harness.py) and checks
the facts listed in research/power-sequences-dossier.md. Skipped when none
is installed. Run: python3 -m unittest tests.test_power_sequences

CRT_DIR can point at another checkout to see which checks it fails.
"""
import importlib.util
import json
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import power_harness as ph  # noqa: E402

CRT = os.environ.get("CRT_DIR", ph.CRT)
# A runner without a GPU renders in software, many times slower. CI sets
# POWER_QUICK there: a smaller canvas, and the long or size-dependent tests are
# left to a run on a machine with a GPU.
QUICK = bool(os.environ.get("POWER_QUICK"))
SIZE = (160, 120) if QUICK else (320, 240)
full_only = unittest.skipIf(QUICK, "needs a GPU run: POWER_QUICK is set")


def run(preset, seconds, captures, off=None, **kw):
    events = list(kw.pop("events", ()))
    if off is not None:
        events.append({"t": off, "power": False})
    kw.setdefault("content", "white")
    return ph.render(CRT, preset, seconds, captures, events, size=SIZE, **kw)


def lit_rows(f, frac=0.5):
    """Share of the screen height holding light above frac of the peak row."""
    floor = min(f["rows"])
    top = max(f["rows"]) - floor
    return sum(r - floor > frac * top for r in f["rows"]) / len(f["rows"])


def lit_cols(f, frac=0.5):
    floor = min(f["cols"])
    top = max(f["cols"]) - floor
    return sum(c - floor > frac * top for c in f["cols"]) / len(f["cols"])


@unittest.skipUnless(ph.find_chrome(), "no browser without a window found")
class PowerSequences(unittest.TestCase):

    def test_colour_set_collapses_to_a_visible_line(self):
        dark, line, gone = run("hitachi-19in-1980", 18,
                               [0.2, 12.22, 17.9], off=12)
        self.assertGreater(line["max"], dark["max"] + 100)
        self.assertLess(lit_rows(line), 0.10)
        self.assertGreater(lit_cols(line), 0.3)
        self.assertLess(gone["max"], dark["max"] + 12)

    def test_valve_set_leaves_a_dot_that_fades(self):
        dot, gone = run("bw-tv-p4", 24, [13.0, 23.9], off=12)
        self.assertGreater(dot["max"], 200)
        self.assertLess(lit_rows(dot), 0.10)
        self.assertLess(lit_cols(dot), 0.10)
        self.assertLess(gone["max"], 30)

    def test_older_set_keeps_its_dot_longer(self):
        new = run("bw-tv-p4", 17, [17], off=12)[0]
        old = run("zenith-porthole-1949", 17, [17], off=12,
                  overrides={"v_hold": 0.0})[0]
        self.assertGreater(old["max"], new["max"] + 40)

    def test_long_phosphor_keeps_the_picture(self):
        p39, p31 = (run(p, 13, [12.3], off=12, overrides={"hv_breathing": 0.0})[0]
                    for p in ("ibm-5151-mda-1981", "terminal-green-p31"))
        self.assertGreater(p39["mean"], p31["mean"] + 10)

    @full_only
    def test_no_dot_or_line_at_switch_on(self):
        for preset in ("bw-tv-p4", "rca-xl100-1971", "hitachi-19in-1980",
                       "asteroids-dvg-1979", "vectrex-1982"):
            times = [0.25 * i for i in range(1, 33)]
            content = "vector" if preset[0] in "av" else "white"
            dark = None
            for f in run(preset, 8.1, times, content=content):
                dark = f["max"] if dark is None else dark
                if f["max"] > dark + 25:
                    self.assertGreater(lit_rows(f, 0.2), 0.25,
                                       "%s at %.2f s" % (preset, f["t"]))

    def test_vector_monitor_is_blanked_without_a_line_or_a_bright_dot(self):
        for preset in ("asteroids-dvg-1979", "tempest-wg6100-1981"):
            dark, *off = run(preset, 14, [0.2, 12.2, 12.6, 13.4], off=12,
                             content="vector")
            for f in off:
                if f["max"] > dark["max"] + 20:
                    self.assertGreater(lit_rows(f, 0.1), 0.2)
                    self.assertGreater(lit_cols(f, 0.1), 0.2)
            self.assertLess(off[-1]["max"], dark["max"] + 10)

    def test_storage_tube_comes_up_fully_written_then_erases(self):
        dark, flood, page = run("tek4010-storage", 14, [0.5, 4.3, 13.9],
                                content="text")
        self.assertLess(dark["mean"], 20)
        self.assertGreater(flood["rgb"][1], 60)
        self.assertGreater(lit_rows(flood), 0.8)
        self.assertLess(page["rgb"][1], flood["rgb"][1] / 1.5)

    def test_storage_tube_loses_its_page_when_switched_off(self):
        frames = run("tek4010-storage", 22, [11.9, 12.9, 13.5], off=12,
                     events=[{"t": 13, "power": True}], content="text")
        self.assertLess(frames[1]["max"], 25)
        self.assertGreater(lit_rows(frames[2]), 0.8)    # written all over again

    def test_plasma_goes_dark_without_a_collapse(self):
        on, off = run("panasonic-edtv-2000", 13, [11.9, 12.25], off=12,
                      overrides={"mask_strength": 0.0})
        self.assertGreater(on["mean"], 100)
        self.assertLess(off["max"], 12)

    def test_monochrome_sets_do_not_degauss(self):
        # A degauss coil shakes the raster edge while the picture fades in.
        def edge(preset, **kw):
            fs = run(preset, 3, [0.9, 0.95, 1.0, 1.05], content="text",
                     overrides=dict(kw, noise=0.0, emi_wobble=0.0,
                                    warmup_time_scale=0.02))
            return [round(sum(i * c for i, c in enumerate(f["cols"]))
                          / sum(f["cols"]), 1) for f in fs]
        e = edge("paperwhite")
        self.assertLess(max(e) - min(e), 0.3)

    def test_off_before_the_tube_lights_shows_nothing(self):
        for preset in ("bw-tv-p4", "hitachi-19in-1980"):
            dark, *rest = run(preset, 2, [0.2, 0.4, 0.6, 1.0, 1.9], off=0.3)
            for f in rest:
                self.assertLess(f["max"], dark["max"] + 3, preset)

    def test_hot_cathode_brings_the_picture_back_early(self):
        # 480 interlaced lines do not fit this canvas, so one field can be blank.
        flat = {"interlace": False}
        cold = run("bw-tv-p4", 1.0, [1.0], overrides=flat)[0]
        hot = run("bw-tv-p4", 16, [15.5], off=14, overrides=flat,
                  events=[{"t": 14.5, "power": True}])[0]
        self.assertLess(cold["mean"], 20)
        self.assertGreater(hot["mean"], 80)

    @full_only
    def test_collapse_does_not_depend_on_frame_rate(self):
        for t in (12.22, 12.6):
            a = run("bw-tv-p4", t + .02, [t], off=12)[0]
            b = run("bw-tv-p4", t + .02, [t], off=12, dt=1 / 120)[0]
            self.assertAlmostEqual(a["mean"], b["mean"], delta=4)
            self.assertAlmostEqual(lit_rows(a), lit_rows(b), delta=0.06)

    @full_only
    def test_warm_up_takes_the_same_time_at_any_refresh_rate(self):
        # The clocks live in half floats and used to stop after 32, 16 and 8 s.
        for preset, warm, times in (("ibm5151-green", 1.0, [10, 40, 120]),
                                    ("bw-tv-p4", 1.0, [24, 40, 120]),
                                    ("ibm5151-green", 0.15, [1.5, 10, 40])):
            runs = [ph.render(CRT, preset, times[-1], times, content="white",
                              overrides={"warmup_time_scale": warm,
                                         "interlace": False, "noise": 0.0,
                                         "hum_amp": 0.0, "flicker": 0.0},
                              size=(96, 72), dt=1 / hz)
                    for hz in (60, 120, 240)]
            for at in zip(*runs):
                means = [f["mean"] for f in at]
                self.assertLess(max(means) - min(means), 5.0,
                                "%s at %s s: %s" % (preset, at[0]["t"], means))

    @full_only
    def test_sets_look_different_from_each_other(self):
        shapes = {}
        for p in ("zenith-porthole-1949", "hitachi-19in-1980",
                  "ibm-5151-mda-1981", "nec-multisync-1986",
                  "sony-gdm-fw900-2000", "pioneer-kuro-2008"):
            fs = run(p, 13.1, [12.08, 12.25, 12.6, 13.05], off=12)
            shapes[p] = [v for f in fs for v in
                         (f["mean"], lit_rows(f) * 60, lit_cols(f) * 60)]
        names = list(shapes)
        for i, a in enumerate(names):
            for b in names[i + 1:]:
                gap = max(abs(x - y) for x, y in zip(shapes[a], shapes[b]))
                self.assertGreater(gap, 10, "%s and %s" % (a, b))


    def test_the_reshade_pack_says_when_this_set_comes_on(self):
        """The ReShade exporter works out the times that this shader works out for itself: dark before, full after."""
        spec = importlib.util.spec_from_file_location("reshade_exporter", os.path.join(CRT, "tools", "transpile_reshade.py"))
        reshade = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(reshade)
        params = reshade.load_params()
        for preset in ("bw-tv-p4", "hitachi-19in-1980", "sony-gdm-fw900-2000", "tektronix-465-scope", "vectrex-1982", "pioneer-kuro-2008"):
            with self.subTest(preset=preset), open(os.path.join(CRT, "presets", preset + ".json")) as f:
                values = dict(json.load(f)["params"], warmup_time_scale=0.1, abl=0.0)
                said = reshade.switching_on(params, values)
                light, full = said["Ghost_FirstLight"], said["Ghost_FullPicture"]
                glass, before, after, later = run(preset, 1.1 * light + 1.2 * full + 1.0, [0.02, 0.9 * light, 1.1 * light + full, 1.1 * light + 1.2 * full + 0.9],
                                           content="vector" if preset == "vectrex-1982" else "white",
                                           # few lines: on the small picture 480 of them beat with the pixels
                                           overrides={"warmup_time_scale": 0.1, "abl": 0.0, "scan_lines": 60})
                self.assertLess(before["mean"] - glass["mean"], 0.02 * (later["mean"] - glass["mean"]))
                self.assertGreater(after["mean"] - glass["mean"], 0.80 * (later["mean"] - glass["mean"]))

if __name__ == "__main__":
    unittest.main()
