#!/usr/bin/env python3
# Tests for the rest of a tube: how long its glow and its sequences last, what
# keeps it moving, and what crtctl tells the terminal about it.
# Run: python3 tests/test_rest.py   (stdlib only, no GPU, no terminal)
#
# What is on the glass is compared by the windowless runner of the terminal
# fork. Here the numbers and conditions in tools/crtctl are held against the
# templates they were taken from.

import contextlib
import importlib.machinery
import importlib.util
import io
import json
import math
import os
import re
import shutil
import tempfile
import unittest
import unittest.mock

CORE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def _load():
    loader = importlib.machinery.SourceFileLoader(
        "crtctl_rest", os.path.join(CORE, "tools", "crtctl"))
    spec = importlib.util.spec_from_loader("crtctl_rest", loader)
    mod = importlib.util.module_from_spec(spec)
    loader.exec_module(mod)
    return mod


crtctl = _load()


def read(*parts):
    with open(os.path.join(CORE, *parts), encoding="utf-8") as f:
        return f.read()


STATE = read("templates", "phosphor-state.glsl.tmpl")
DISPLAY = read("templates", "crt-display.glsl.tmpl")
PARAMS = json.loads(read("params.json"))["params"]
DEFAULTS = {k: s["default"] for k, s in PARAMS.items()}
QUIET = dict(DEFAULTS, noise=0.0, flicker=0.0, hum_amp=0.0, emi_wobble=0.0)


def preset(name):
    doc = json.loads(read("presets", name + ".json"))
    return dict(DEFAULTS, **doc["params"])


PRESETS = sorted(n[:-5] for n in os.listdir(os.path.join(CORE, "presets"))
                 if n.endswith(".json"))


class TablesMatchTheTemplate(unittest.TestCase):
    """The shader is the source. A changed constant there must fail here."""

    def layers_in_template(self):
        block = STATE[STATE.index("#if CRT_PHOSPHOR == 0"):
                      STATE.index('#error "Unknown CRT_PHOSPHOR value"')]
        codes = {v: k for k, v in PARAMS["phosphor"]["values"].items()}
        found = {}
        for part in re.split(r"#(?:el)?if (?=CRT_PHOSPHOR)", block)[1:]:
            ids = [int(n) for n in re.findall(r"CRT_PHOSPHOR == (\d+)", part.splitlines()[0])]
            part = re.sub(r"//.*", "", part)
            columns = []
            for name in ("PH_TAU_HI", "PH_KNEE", "PH_TAU_LO"):
                body = re.search(name + r"\s*=\s*vec3\((.*?)\);", part, re.S).group(1)
                body = body.replace("* (0.5 + CRT_TRAIL_TINT)", "")
                columns.append([float(x) for x in body.split(",")])
            for i in ids:
                found[codes[i]] = tuple(row for row in zip(*columns) if any(row))
        return found

    def test_every_phosphor_has_the_constants_of_the_shader(self):
        found = self.layers_in_template()
        self.assertEqual(set(found), set(PARAMS["phosphor"]["values"]))
        self.assertIn("dvst", found)
        del found["dvst"]     # its layers are unused: storage has its own times
        self.assertEqual(found, crtctl.PHOSPHOR_LAYERS)

    def test_no_warm_up_is_longer_than_the_slowest(self):
        body = STATE[STATE.index("PowerOn powerOnAt("):STATE.index("// A set's own times")]
        cases = {"PWR_TECH == PWR_PLASMA": "pdp", "PWR_TECH == PWR_STORAGE": "dvst",
                 "PWR_TECH == PWR_XY": "vector", "CRT_ERA == 0": "tube60s",
                 "CRT_ERA == 1": "ss80s"}
        parts = re.split(r"^#(?:if|elif|else)[ ]?(.*)$", body, flags=re.M)
        slowest = {}
        for cond, text in zip(parts[1::2], parts[2::2]):
            kind = cases.get(cond.strip(), "modern90s")
            for var, op, expr in re.findall(r"s\.t(Light|Rise) (\+?=) ([^;]+);", text):
                expr = re.sub(r"\b(age|wear|ws)\b", "1.0", expr).replace("jit", "1.0")
                value = eval(expr, {"__builtins__": {}})   # numbers and + * only
                pair = slowest.setdefault(kind, [0.0, 0.0])
                i = 0 if var == "Light" else 1
                pair[i] = pair[i] + value if op == "+=" else max(pair[i], value)
        self.assertEqual(set(slowest), set(crtctl.WARMUP_SLOWEST))
        for kind, (light, rise) in slowest.items():
            self.assertLessEqual(light, crtctl.WARMUP_SLOWEST[kind][0] + 1e-9, kind)
            self.assertLessEqual(rise, crtctl.WARMUP_SLOWEST[kind][1] + 1e-9, kind)
        self.assertIn("0.92 + 0.16 * hash12", STATE)
        self.assertAlmostEqual(crtctl.WARMUP_JITTER, 0.92 + 0.16)

    def test_single_times(self):
        self.assertIn("const float V_HOLD_HOLDIN = %s;" % crtctl.V_HOLD_HOLDIN, DISPLAY)
        self.assertIn("const float H_HOLD_HOLDIN = %s;" % crtctl.H_HOLD_HOLDIN, DISPLAY)
        self.assertIn("step(dgClock, %s)" % crtctl.DEGAUSS_T, DISPLAY)
        self.assertIn("age < %s)" % crtctl.STRIKE_FLASH_T, STATE)
        lock = float(re.search(r"DVST_ERASE_LOCK_T\s*= ([\d.]+)", STATE).group(1))
        self.assertGreater(crtctl.DVST_ERASE_T, lock)
        draw = sum(float(re.search(n + r"\s*= ([\d.]+)", STATE).group(1))
                   for n in ("DVST_WRITE_BASE_T", "DVST_WRITE_FULL_T"))
        self.assertAlmostEqual(crtctl.DVST_DRAW_T, draw)
        tau = float(re.search(r"DVST_FLASH_TAU\s*= ([\d.]+)", STATE).group(1))
        self.assertLess(math.exp(-crtctl.DVST_FLASH_T / tau), 1 / 255.0)
        ends = {1: "quick", 2: "full"}
        post = DISPLAY[DISPLAY.index("float postLuma("):]
        post = post[:post.index("return -1.0;")].split("#else")
        for half, name in zip(post, (ends[1], ends[2])):
            self.assertEqual(max(map(float, re.findall(r"t < ([\d.]+)", half))),
                             crtctl.POST_TEST_T[name])


class NothingMovesUnseen(unittest.TestCase):
    """Every use of the clock in the shaders is one that crtctl knows of. A new
    one must be sorted here: does it end, is it slow, or does it move for ever?"""

    KNOWN = {
        STATE: {
            "advanceClock: which half-float step": ["float(iFrame & 4095)"],
            "vector_grain": ["fract(iTime * 41.0)"],
            "burn-in by chance, slow": ["fract(iTime) * 917.0", "fract(iTime) * 917.0"],
            "strike flash, ends": ["iTime - iTimeCursorChange"],
        },
        DISPLAY: {
            "degauss, ends": ["sin(iTime * 61.0)", "sin(iTime * 47.0 + 1.7)",
                              "sin(iTime * 53.0 + cuv.y * 9.0)"],
            "v_hold": ["iTime * slip;"],
            "h_hold": ["fract(iTime * slip * 0.02)"],
            "radar_sweep": ["iTime * rpm"],
            "interlace": ["float(iFrame & 1)"],
            "storage tube dims after 90 s, slow": ["iTime - iTimeCursorChange"],
            "emi_wobble": ["iTime * 61.7", "sin(iTime * 0.73)"] * 2,
            "vector_flicker": ["CRT_VECTOR_FLICKER"],
            "noise": ["fract(iTime * 7.0) * 331.0"] * 2,
            "pdp_dither": ["float(iFrame / 2)", "float(iFrame / 4)"],
            "flicker": ["9.7 * iTime"] * 2,
            "hum_amp": ["fract(iTime / CRT_HUM_PERIOD)"],
        },
    }

    def test_every_use_of_time_is_known(self):
        for text, known in self.KNOWN.items():
            code = re.sub(r"//.*", "", text)
            uses = len(re.findall(r"\b(?:iTime|iFrame|iDate)\b", code))
            listed = sum(len(v) for v in known.values())
            self.assertEqual(uses, listed, "a use of the clock nobody sorted")
            for why, snippets in known.items():
                for s in set(snippets):
                    if s.isupper():
                        self.assertIn(s, code, why)
                    else:
                        self.assertGreaterEqual(code.count(s), snippets.count(s), why)

    def test_the_clocks_run_through_a_rest_and_the_light_does_not(self):
        calls = re.findall(r"= advanceClock\(([^;]+)\);", STATE)
        self.assertGreaterEqual(len(calls), 5)
        for c in calls:
            self.assertIn("clockDt", c)
        for c in re.findall(r"= decayPiecewise3?\((hist[^;]+?)\)[,;)]", STATE):
            self.assertRegex(c, r"\bdt\b")
            self.assertNotIn("clockDt", c)

    def test_a_beat_is_never_cut(self):
        # The terminal rests half a second between two frames.
        self.assertGreater(float(re.search(r"DT_REST_MAX = ([\d.]+)", STATE).group(1)), 0.5)

    def test_the_radar_layer_settles_at_one_level_however_long_a_frame_is(self):
        # The shader's own step, once per frame and split as the shader splits
        # it. One long step alone would settle 24 % brighter.
        self.assertIn("int ySteps = dt > 0.05 ? int(ceil(dt * 60.0 - 0.01)) : 1;", STATE)
        (_, (hi, knee, lo)) = crtctl.PHOSPHOR_LAYERS["p7"]
        rise = float(re.search(r"P7_RISE_TAU = ([\d.]+)", STATE).group(1))

        def decay(y, dt):
            if y <= knee:
                return y * math.exp(-dt / lo)
            to_knee = hi * math.log(y / knee)
            if dt <= to_knee:
                return y * math.exp(-dt / hi)
            return knee * math.exp(-(dt - to_knee) / lo)

        def settle(dt, split):
            y, target = 0.0, 0.85
            n = int(math.ceil(dt * 60 - 0.01)) if split and dt > 0.05 else 1
            for _ in range(int(20 / dt) * n):
                prev = decay(y, dt / n)
                y = prev + (max(target, prev) - prev) * (1 - math.exp(-dt / n / rise))
            return y

        at_60 = settle(1 / 60.0, True)
        for dt in (0.1, 0.25, 0.5, 0.6):
            self.assertAlmostEqual(settle(dt, True), at_60, delta=at_60 * 0.002)
        self.assertGreater(settle(0.1, False), at_60 * 1.2)

    def test_other_hosts_keep_the_clamped_frame_time(self):
        for name in ("lightDelta", "clockDelta"):
            body = STATE[STATE.index("float %s()" % name):]
            other = body[body.index("#else"):body.index("#endif")]
            self.assertIn("clamp(iTimeDelta, 0.0, DT_MAX)", other)


class WhatMoves(unittest.TestCase):
    def moves(self, **kw):
        return crtctl.moving_params(dict(QUIET, **kw))

    def test_a_quiet_tube_rests(self):
        self.assertEqual(self.moves(), [])

    def test_each_knob_that_moves_the_picture(self):
        raster = dict(noise=0.002, flicker=0.001, hum_amp=0.002, emi_wobble=0.01,
                      interlace=True, rolling_scan="auto", v_hold=-0.16, h_hold=46.0,
                      radar_sweep=0.01)
        for key, value in raster.items():
            self.assertEqual(self.moves(**{key: value}), [key])
        for key in ("noise", "emi_wobble", "vector_flicker", "vector_grain"):
            self.assertEqual(self.moves(vector_mode="stroke", **{key: 0.01}), [key])
        self.assertEqual(self.moves(phosphor="pdp", pdp_dither=0.0, flicker=0.01), ["flicker"])
        self.assertEqual(self.moves(phosphor="pdp"), ["pdp_dither"])

    def test_a_knob_without_effect_on_this_tube_does_not_count(self):
        everything = dict(noise=0.1, flicker=0.05, hum_amp=0.1, emi_wobble=1.0,
                          interlace=True, rolling_scan="force", v_hold=3.0,
                          h_hold=400.0, radar_sweep=1.0, vector_flicker=0.5,
                          vector_grain=0.5, pdp_dither=1.0)
        self.assertEqual(self.moves(phosphor="dvst", **everything), [])
        self.assertEqual(self.moves(phosphor="pdp", **everything), ["flicker", "pdp_dither"])
        self.assertEqual(self.moves(vector_mode="outline", **everything),
                         ["noise", "emi_wobble", "vector_flicker", "vector_grain"])
        self.assertNotIn("pdp_dither", self.moves(**everything))

    def test_a_picture_inside_hold_in_stands_still(self):
        self.assertEqual(self.moves(v_hold=0.14, h_hold=-44.0), [])

    def test_a_tube_switched_off_rests_whatever_is_set(self):
        self.assertEqual(crtctl.moving_params(dict(DEFAULTS, power_on=False)), [])
        self.assertIsNotNone(crtctl.rest_times(dict(DEFAULTS, power_on=False)))

    def test_the_presets_that_rest(self):
        # A fork may bring tubes of its own, so this is not a full list.
        rest = {n for n in PRESETS if crtctl.rest_times(preset(n))}
        self.assertLessEqual({"lowend-igpu", "smartdark-creme", "tek4010-storage",
                              "tek4014-storage", "tek4054-opt31"}, rest)
        for name in ("terminal-green-p31", "trinitron-pvm", "sony-gdm-fw900-2000",
                     "what-if-crts-won-2026", "radar-p7", "vectrex-1982",
                     "panasonic-zt60-2013", "bw-tv-p4"):
            self.assertNotIn(name, rest)

    def test_the_help_of_every_such_knob_says_it(self):
        for key in ("noise", "flicker", "hum_amp", "emi_wobble", "interlace",
                    "rolling_scan", "v_hold", "h_hold", "radar_sweep",
                    "vector_flicker", "vector_grain", "pdp_dither"):
            self.assertIn("keeps the tube drawing", PARAMS[key]["help"].lower(), key)


class HowLong(unittest.TestCase):
    def glow(self, **kw):
        return crtctl.glow_seconds(dict(QUIET, **kw))

    def test_known_phosphors(self):
        # P22 on black was measured at 0.3 s to the last changed point.
        self.assertGreater(self.glow(), 0.3)
        self.assertLess(self.glow(), 0.45)
        order = [self.glow(phosphor=p) for p in ("p31", "p22", "p39", "p134", "p7")]
        self.assertEqual(order, sorted(order))

    def test_the_glow_has_left_the_glass(self):
        # Decay by the shader's own law ends under half an 8-bit step.
        for name in crtctl.PHOSPHOR_LAYERS:
            v = dict(QUIET, phosphor=name, cursor_overdrive=0.0)
            t = crtctl.glow_seconds(v)
            for hi, knee, lo in crtctl._layers(v):
                to_knee = hi * math.log(crtctl.GLOW_FULL / knee)
                left = knee * math.exp(-(t - to_knee) / lo)
                self.assertLessEqual(left, crtctl.GLOW_GONE * 1.0001, name)
        self.assertLess(crtctl.GLOW_GONE * 12.92 * 255, 0.5)

    def test_follows_the_knobs(self):
        self.assertAlmostEqual(self.glow(phosphor="p39", persistence=3.0),
                               3 * self.glow(phosphor="p39"))
        self.assertGreater(self.glow(trail_tint=1.0), self.glow(trail_tint=0.0))
        self.assertAlmostEqual(self.glow(smooth_scroll=True) - self.glow(), 4 / 6.0)
        self.assertEqual(self.glow(phosphor="p11", cursor_overdrive=0.7),
                         crtctl.STRIKE_FLASH_T)
        self.assertEqual(self.glow(persistence=0.0, cursor_overdrive=0.0), 0.0)

    def test_a_new_page_waits_for_the_beam_limiter(self):
        page = lambda **kw: crtctl.page_seconds(dict(QUIET, **kw))
        self.assertEqual(page(), crtctl.SENSE_T)
        self.assertEqual(page(abl=0.0), crtctl.SENSE_T)
        self.assertEqual(page(hv_breathing=0.0), crtctl.SENSE_T)
        self.assertEqual(page(abl=0.0, hv_breathing=0.0), self.glow())
        self.assertEqual(page(phosphor="p7"), self.glow(phosphor="p7"))
        self.assertIn("exp(-dt / 0.12)", STATE)
        self.assertLess(math.exp(-crtctl.SENSE_T / 0.12), 0.0015)

    def test_a_blinking_cursor_leaves_time_to_rest(self):
        # The terminal blinks every 600 ms.
        for name in ("lowend-igpu", "smartdark-creme"):
            self.assertLess(crtctl.rest_times(preset(name))[1], 0.45, name)

    def test_storage_tube(self):
        page = self.glow(phosphor="dvst")
        self.assertGreater(page, 0.75 + 2.48)
        self.assertGreater(self.glow(phosphor="dvst", dvst_write_rate=0.1), 24.0)
        self.assertEqual(self.glow(phosphor="dvst", dvst_auto_erase=False),
                         crtctl.DVST_FLASH_T)

    def test_a_sequence_is_never_shorter_than_the_glow(self):
        for name in PRESETS:
            for on in (True, False):
                v = dict(preset(name), power_on=on)
                self.assertGreaterEqual(crtctl.sequence_seconds(v), crtctl.page_seconds(v))
                self.assertGreaterEqual(crtctl.page_seconds(v), crtctl.glow_seconds(v))

    def test_a_sequence_follows_the_set(self):
        seq = lambda **kw: crtctl.sequence_seconds(dict(QUIET, warmup_time_scale=1.0, **kw))
        self.assertGreater(seq(era="tube60s"), seq(era="ss80s"))
        self.assertGreater(seq(era="ss80s"), seq(era="modern90s"))
        self.assertAlmostEqual(seq(post_test="full") - seq(), 11.0)
        self.assertGreater(seq(power_light=60.0), 60.0)
        self.assertGreater(seq(power_on=False, power_glow=5.0), seq(power_on=False))
        # An era this version does not know gets the longest time.
        self.assertEqual(seq(era="future"), seq(era="tube60s"))


class WhatTheTerminalIsTold(unittest.TestCase):
    def setUp(self):
        self.base = tempfile.mkdtemp(prefix="crtctl-rest-")
        self.addCleanup(shutil.rmtree, self.base)
        crt = os.path.join(self.base, "crt")
        os.makedirs(crt)
        shutil.copy(os.path.join(CORE, "params.json"), crt)
        for d in ("presets", "templates"):
            shutil.copytree(os.path.join(CORE, d), os.path.join(crt, d))
        self.plug = "mains"
        self.addCleanup(setattr, crtctl, "detect_supply", crtctl.detect_supply)
        crtctl.detect_supply = lambda: self.plug
        self.can = crtctl.TERMINAL_CAN_REST
        self.addCleanup(setattr, crtctl, "TERMINAL_CAN_REST", self.can)
        self.ctl = crtctl.CrtCtl(base=self.base, runner=lambda argv: (0, "", ""))

    def written(self):
        with open(self.ctl.overrides_path, encoding="utf-8") as f:
            return f.read()

    def test_text(self):
        self.assertEqual(crtctl.rest_text(dict(QUIET, phosphor="p31")),
                         "custom-shader-idle-after = 800ms\n"
                         "custom-shader-idle-after-cursor = 250ms\n"
                         "custom-shader-idle-after-load = 4400ms\n")
        self.assertEqual(crtctl.rest_text(DEFAULTS),
                         "custom-shader-idle-after =\n"
                         "custom-shader-idle-after-cursor =\n"
                         "custom-shader-idle-after-load =\n")

    def test_durations_round_up(self):
        self.assertEqual([crtctl.format_ms(s) for s in (0.0, 0.05, 0.0501, 0.378, 12.0)],
                         ["0ms", "50ms", "100ms", "400ms", "12000ms"])

    def test_a_terminal_that_can_rest_is_told_at_every_generation(self):
        crtctl.TERMINAL_CAN_REST = True
        self.ctl.apply_preset("smartdark-creme")
        self.ctl.generate()
        self.assertIn("custom-shader-idle-after = 800ms\n"
                      "custom-shader-idle-after-cursor = 400ms\n", self.written())
        # The next tube never rests, and that takes the first one's time back.
        self.ctl.apply_preset("terminal-green-p31")
        self.ctl.generate()
        self.assertIn("custom-shader-idle-after =\n", self.written())

    def test_another_terminal_is_told_nothing(self):
        crtctl.TERMINAL_CAN_REST = False
        self.ctl.apply_preset("smartdark-creme")
        self.ctl.generate()
        self.assertNotIn("idle", self.written())

    def test_status_names_what_keeps_it_moving(self):
        self.ctl.apply_preset("terminal-green-p31")
        self.assertEqual(self.ctl.rest_summary(),
                         "never: SNOW, FLICKER, HUM BAR, EMI keep the picture moving")
        for key in ("noise", "hum_amp", "emi_wobble"):
            self.ctl.set(key, 0)
        self.assertEqual(self.ctl.rest_summary(), "never: FLICKER keeps the picture moving")
        self.ctl.set("flicker", 0)
        self.assertEqual(self.ctl.rest_summary(),
                         "from 800ms after a new page, 250ms after a blink, "
                         "3300ms after a switch")


class LineConditioner(WhatTheTerminalIsTold):
    """The battery switch: takes the mains' dirt out, leaves the knobs alone."""

    def shader(self):
        with open(os.path.join(self.base, "shaders", "crt-display.glsl"), encoding="utf-8") as f:
            return f.read()

    def noise(self):
        return float(re.search(r"#define CRT_NOISE ([\d.]+)", self.shader()).group(1))

    def run_crtctl(self, *argv):
        old = os.environ.get("GHOSTTY_CRT_HOME"), os.environ.get("GHOSTTY_CRT_RELOAD_CMD")
        os.environ["GHOSTTY_CRT_HOME"] = self.base
        os.environ["GHOSTTY_CRT_RELOAD_CMD"] = "touch " + os.path.join(self.base, "reloaded")
        out = io.StringIO()
        try:
            with contextlib.redirect_stdout(out):
                rc = crtctl.main(list(argv))
        finally:
            for k, v in zip(("GHOSTTY_CRT_HOME", "GHOSTTY_CRT_RELOAD_CMD"), old):
                os.environ.pop(k, None) if v is None else os.environ.__setitem__(k, v)
        flag = os.path.join(self.base, "reloaded")
        reloaded = os.path.exists(flag)
        if reloaded:
            os.remove(flag)
        return rc, out.getvalue(), reloaded

    def test_off_changes_nothing(self):
        self.ctl.apply_preset("terminal-green-p31")
        self.assertIs(self.ctl.glass_values(), self.ctl.values)
        self.assertFalse(self.ctl.set_supply("battery"))

    def test_only_what_the_mains_bring_in_is_taken_out(self):
        for name in PRESETS:
            v = preset(name)
            calm = crtctl.conditioned(v)
            changed = {k for k in v if calm[k] != v[k]}
            self.assertLessEqual(changed, set(crtctl.CONDITIONED))
            left = crtctl.moving_params(calm)
            self.assertLessEqual(set(left), {"radar_sweep", "v_hold", "h_hold"}, name)
            self.assertEqual(crtctl.rest_times(calm) is None, bool(left), name)
        # Two old sets have their hold control set so that the picture slips.
        self.assertEqual({n for n in PRESETS if crtctl.moving_params(crtctl.conditioned(preset(n)))},
                         {"zenith-porthole-1949", "wornout-office"})

    def test_every_conditioned_knob_exists_and_its_calm_value_is_valid(self):
        for key, value in crtctl.CONDITIONED.items():
            self.assertEqual(crtctl.normalize_value(key, PARAMS[key], value), value)

    def test_on_battery_and_back(self):
        crtctl.TERMINAL_CAN_REST = True
        self.assertEqual(self.run_crtctl("preset", "terminal-green-p31")[0], 0)
        noisy = self.noise()
        self.assertGreater(noisy, 0)

        rc, out, reloaded = self.run_crtctl("conditioner", "battery")
        self.assertEqual((rc, reloaded), (0, False))     # still on mains
        self.assertEqual(self.noise(), noisy)

        rc, out, reloaded = self.run_crtctl("supply", "battery")
        self.assertEqual((rc, reloaded), (0, True))
        self.assertEqual(self.noise(), 0)
        self.assertIn("idle-after = 800ms", self.written())
        # The knob still says what the operator set.
        self.assertIn(str(noisy), self.run_crtctl("get", "noise")[1])
        self.assertIn("(at work)", self.run_crtctl("status")[1])

        # Said twice, done once.
        self.assertFalse(self.run_crtctl("supply", "battery")[2])

        self.assertTrue(self.run_crtctl("supply", "mains")[2])
        self.assertEqual(self.noise(), noisy)
        self.assertIn("idle-after =\n", self.written())

    def test_always_and_off_again(self):
        self.run_crtctl("preset", "terminal-green-p31")
        self.assertTrue(self.run_crtctl("conditioner", "always")[2])
        self.assertEqual(self.noise(), 0)
        self.assertFalse(self.run_crtctl("supply", "battery")[2])
        self.assertTrue(self.run_crtctl("conditioner", "off")[2])
        self.assertGreater(self.noise(), 0)

    def test_a_quiet_tube_is_not_reloaded_when_the_plug_is_pulled(self):
        self.run_crtctl("preset", "smartdark-creme")
        self.run_crtctl("conditioner", "battery")
        self.assertFalse(self.run_crtctl("supply", "battery")[2])

    def test_nothing_is_taken_from_a_tube_it_does_not_disturb(self):
        v = preset("smartdark-creme")
        self.assertGreater(v["pdp_dither"], 0)      # set, but this is no plasma
        self.assertEqual(crtctl.conditioned(v), v)

    def test_an_open_panel_does_not_forget_the_battery(self):
        self.run_crtctl("preset", "terminal-green-p31")
        self.run_crtctl("conditioner", "battery")
        panel = crtctl.CrtCtl(base=self.base, runner=lambda argv: (0, "", ""))
        self.run_crtctl("supply", "battery")
        panel.set("brightness", 0.05)       # the panel read its state long ago
        panel.generate()
        panel.save_state()
        self.assertEqual(self.noise(), 0)

    def test_a_saved_preset_keeps_the_dirt(self):
        self.run_crtctl("preset", "terminal-green-p31")
        self.run_crtctl("conditioner", "always")
        self.run_crtctl("preset", "--save", "mine", "--description", "x")
        with open(os.path.join(self.base, "crt", "presets", "mine.json"), encoding="utf-8") as f:
            self.assertGreater(json.load(f)["params"].get("noise", PARAMS["noise"]["default"]), 0)

    def test_garbage_is_refused_or_ignored(self):
        with self.assertRaises(crtctl.ParamError):
            self.ctl.set_conditioner("sometimes")
        with self.assertRaises(crtctl.ParamError):
            self.ctl.set_supply("coal")
        with open(self.ctl.supply_path, "w") as f:
            f.write("coal")
        self.assertEqual(self.ctl.read_supply(), "auto")
        with open(self.ctl.state_path, "w") as f:
            json.dump({"conditioner": "sometimes"}, f)
        self.ctl._load_state()
        self.assertEqual(self.ctl.conditioner, "off")

    def test_status_tells_what_the_battery_would_do(self):
        self.ctl.apply_preset("terminal-green-p31")
        self.ctl.set_conditioner("battery")
        self.assertEqual(self.ctl.rest_summary(),
                         "never: SNOW, FLICKER, HUM BAR, EMI keep the picture moving "
                         "(on battery: from 800ms after a new page, 250ms after a "
                         "blink, 3300ms after a switch)")


class WhatTheComputerRunsOn(unittest.TestCase):
    """detect_supply(), with made-up computers."""

    def setUp(self):
        self.addCleanup(setattr, crtctl, "_PLATFORM", crtctl._PLATFORM)
        self.root = tempfile.mkdtemp(prefix="supply-")
        self.addCleanup(shutil.rmtree, self.root)

    def mac(self, said, rc=0):
        crtctl._PLATFORM = "darwin"
        asked = []
        found = crtctl.detect_supply(run=lambda argv: asked.append(argv) or (rc, said, ""))
        self.assertEqual(asked, [["pmset", "-g", "batt"]])
        return found

    def linux(self, **supplies):
        crtctl._PLATFORM = "linux"
        root = tempfile.mkdtemp(dir=self.root)
        for name, files in supplies.items():
            os.mkdir(os.path.join(root, name))
            for what, text in files.items():
                with open(os.path.join(root, name, what), "w") as f:
                    f.write(text + "\n")
        return crtctl.detect_supply(root=root)

    def test_macos(self):
        self.assertEqual(self.mac("Now drawing from 'Battery Power'\n"), "battery")
        self.assertEqual(self.mac("Now drawing from 'UPS Power'\n"), "battery")
        self.assertEqual(self.mac("Now drawing from 'AC Power'\n -InternalBattery-0 80%; charging"), "mains")

    def test_macos_that_does_not_answer_is_on_mains(self):
        self.assertEqual(self.mac("Now drawing from 'Battery Power'", rc=1), "mains")
        self.assertEqual(self.mac(""), "mains")
        for error in (FileNotFoundError("pmset"), crtctl.subprocess.TimeoutExpired("pmset", 5)):
            def run(argv):
                raise error
            self.assertEqual(crtctl.detect_supply(run=run), "mains")

    def test_linux(self):
        battery = {"type": "Battery", "status": "Discharging"}
        self.assertEqual(self.linux(BAT0=battery, AC={"type": "Mains", "online": "0"}), "battery")
        self.assertEqual(self.linux(BAT0=battery), "battery")
        self.assertEqual(self.linux(BAT0=battery, AC={"type": "Mains", "online": "1"}), "mains")
        self.assertEqual(self.linux(BAT0=dict(battery, status="Charging"), usb={"type": "USB", "online": "1"}), "mains")
        self.assertEqual(self.linux(BAT0=dict(battery, status="Full")), "mains")

    def test_linux_without_a_battery_of_its_own_is_on_mains(self):
        self.assertEqual(self.linux(), "mains")
        self.assertEqual(self.linux(mouse={"type": "Battery", "status": "Discharging", "scope": "Device"}), "mains")
        self.assertEqual(crtctl.detect_supply(root=os.path.join(self.root, "none")), "mains")


class FollowsThePlug(WhatTheTerminalIsTold):
    """supply auto, the default, and supply --watch."""
    shader, noise = LineConditioner.shader, LineConditioner.noise
    run_crtctl = LineConditioner.run_crtctl

    def setUp(self):
        super().setUp()
        self.run_crtctl("preset", "terminal-green-p31")
        self.run_crtctl("conditioner", "battery")

    def watch(self, *plugs):
        """One look for each plug: how often the terminal was told to reload after each."""
        reloads, told = [], []
        plugs = list(plugs)

        def sleep(_seconds):
            if told:
                reloads.append(told.pop())
            if not plugs:
                raise KeyboardInterrupt
            self.plug = plugs.pop(0)
            told.append(0)

        def runner(argv):
            told[-1] += 1
            return 0, "", ""

        with self.assertRaises(KeyboardInterrupt):
            crtctl.watch_supply("x", 1, sleep=sleep, make=lambda: crtctl.CrtCtl(base=self.base, runner=runner))
        return reloads

    def test_battery_works_without_anybody_saying_so(self):
        """Regression: on "battery" nothing ever happened until a terminal reported the supply, and none did."""
        self.assertGreater(self.noise(), 0)
        self.plug = "battery"
        self.run_crtctl("apply")
        self.assertEqual(self.noise(), 0)
        self.assertIn("supply = battery (auto)", self.run_crtctl("supply")[1])

    def test_what_is_said_goes_before_what_is_found_and_auto_takes_it_back(self):
        self.plug = "battery"
        self.run_crtctl("supply", "mains")
        self.assertGreater(self.noise(), 0)
        self.assertEqual(self.run_crtctl("supply")[1], "supply = mains\n")
        self.assertTrue(self.run_crtctl("supply", "auto")[2])
        self.assertEqual(self.noise(), 0)

    def test_the_computer_is_asked_only_on_battery(self):
        def asked():
            raise AssertionError("asked without need")
        for mode in ("off", "always"):
            self.run_crtctl("conditioner", mode)
            with unittest.mock.patch.object(crtctl, "detect_supply", asked):
                self.assertEqual(self.run_crtctl("apply")[0], 0)

    def test_the_watcher_reloads_once_for_each_change(self):
        self.assertEqual(self.watch("mains", "battery", "battery", "mains", "mains"), [0, 1, 0, 1, 0])

    def test_the_watcher_leaves_off_and_always_alone(self):
        for mode in ("off", "always"):
            with self.subTest(mode=mode):
                self.run_crtctl("conditioner", mode)
                self.assertEqual(self.watch("mains", "battery", "mains"), [0, 0, 0])

    def test_the_watcher_leaves_a_quiet_tube_alone(self):
        self.run_crtctl("preset", "smartdark-creme")
        self.assertEqual(self.watch("battery", "mains"), [0, 0])

    def test_the_watcher_sees_a_mode_that_is_changed_while_it_runs(self):
        plugs, reloads = iter(("battery", "battery")), []
        self.run_crtctl("conditioner", "off")

        def sleep(_seconds):
            self.plug = next(plugs, None)
            if self.plug is None:
                raise KeyboardInterrupt
            if reloads == [] and self.noise() > 0 and self.seen:
                ctl = crtctl.CrtCtl(base=self.base)
                ctl.set_conditioner("battery")
                ctl.save_state()
            self.seen = True

        self.seen = False
        with self.assertRaises(KeyboardInterrupt):
            crtctl.watch_supply("x", 1, sleep=sleep, make=lambda: crtctl.CrtCtl(
                base=self.base, runner=lambda argv: reloads.append(argv) or (0, "", "")))
        self.assertEqual(len(reloads), 1)
        self.assertEqual(self.noise(), 0)

    def test_the_watcher_waits_first_and_ends_with_its_terminal(self):
        looked, slept = [], []
        child = crtctl.subprocess.Popen(["true"])
        child.wait()
        self.assertEqual(crtctl.watch_supply("x", 7, pid=child.pid, sleep=slept.append,
                                             make=lambda: looked.append(1)), 0)
        self.assertEqual((slept, looked), ([7], []))
        self.assertTrue(crtctl.is_running(os.getpid()))

    def test_wrong_words_are_refused(self):
        for argv in (("supply", "--watch", "0"), ("supply", "mains", "--watch", "5")):
            with self.subTest(argv=argv), contextlib.redirect_stderr(io.StringIO()):
                self.assertNotEqual(self.run_crtctl(*argv)[0], 0)


if __name__ == "__main__":
    unittest.main()
