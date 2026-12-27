#!/usr/bin/env python3
"""The browser page carries the on-screen menu and each display's own power values."""
import contextlib
import importlib.util
import io
import json
import os
import re
import sys
import tempfile
import unittest

CRT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
spec = importlib.util.spec_from_file_location(
    "transpile_webgl", os.path.join(CRT, "tools", "transpile_webgl.py"))
webgl = importlib.util.module_from_spec(spec)
spec.loader.exec_module(webgl)


def build(*presets):
    with tempfile.TemporaryDirectory() as td:
        out = os.path.join(td, "page.html")
        argv = ["transpile_webgl.py", "--out", out]
        for name in presets:
            argv += ["--preset", name]
        old, sys.argv = sys.argv, argv
        try:
            with contextlib.redirect_stdout(io.StringIO()):
                webgl.main()
        finally:
            sys.argv = old
        with open(out) as f:
            return f.read()


class TestWebglPage(unittest.TestCase):
    def test_menu_offers_every_power_setting(self):
        params = webgl.load_params()
        offered = {e["k"] for e in webgl.menu_params(params)}
        power = {k for k, v in params.items() if v.get("group") == "power"}
        self.assertTrue(power)
        self.assertLessEqual(power, offered)
        self.assertFalse(offered & set(webgl.RUNTIME_KEYS))

    def test_each_display_keeps_its_own_power_values(self):
        names = ["zenith-porthole-1949", "ibm-5151-mda-1981"]
        page = build(*names)
        self.assertIn("boot();", page)
        self.assertNotIn("@@DATA@@", page)
        params = webgl.load_params()
        blocks = []
        for name in names:
            with open(os.path.join(CRT, "presets", name + ".json")) as f:
                values = json.load(f)["params"]
            block = webgl.define_block(params, values, webgl.BROWSER)
            spec_ = params["power_light"]
            self.assertRegex(block, "#define %s %s\\b" % (
                spec_["define"],
                re.escape(webgl.fmt_value(spec_, values["power_light"]))))
            blocks.append(block)
        self.assertNotEqual(blocks[0], blocks[1])


if __name__ == "__main__":
    unittest.main()
