#!/usr/bin/env python3
"""The committed shader packs are what the exporters make from the templates and presets of the same commit.

core/slang and core/reshade are made again and compared byte for byte. The text of core/metal depends on the version
of spirv-cross, so there the checksums of the sources are compared, which the exporter leaves beside a whole pack. The browser page, core/docs/monoscope-docs.html, is compared as well.

Stale? In core/: python3 tools/transpile_slang.py; python3 tools/transpile_reshade.py;
python3 tools/transpile_metal.py --runtime; python3 tools/transpile_webgl.py
"""
import filecmp
import importlib.util
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

CRT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BY_HAND = {"VKBASALT.md"}


def files(root):
    return {os.path.relpath(os.path.join(folder, name), root)
            for folder, _, names in os.walk(root) for name in names if name != ".DS_Store"}


def differences(committed, fresh):
    """Files that are stale, missing from the pack, or in it and made by nobody."""
    here, made = files(committed) - BY_HAND, files(fresh)
    return sorted((here ^ made) | {name for name in here & made if not filecmp.cmp(
        os.path.join(committed, name), os.path.join(fresh, name), shallow=False)})


def presets(crt):
    return sorted(n[:-5] for n in os.listdir(os.path.join(crt, "presets")) if n.endswith(".json"))


def metal_exporter(crt):
    spec = importlib.util.spec_from_file_location("metal_of_" + str(abs(hash(crt))),
                                                  os.path.join(crt, "tools", "transpile_metal.py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def metal_is_current(crt):
    path = os.path.join(crt, "metal", "SOURCES.sha256")
    if not os.path.exists(path):
        return False
    with open(path) as f:
        return f.read() == metal_exporter(crt).source_sums()


class Packs(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.tmp)

    def export(self, crt, pack):
        out = os.path.join(self.tmp, "fresh-" + pack)
        subprocess.run([sys.executable, os.path.join(crt, "tools", "transpile_%s.py" % pack.split("-")[0]), "--out", out],
                       check=True, stdout=subprocess.DEVNULL)
        return out

    def copy(self):
        crt = os.path.join(self.tmp, "core")
        for name in ("templates", "presets", "tools", "slang", "reshade"):
            shutil.copytree(os.path.join(CRT, name), os.path.join(crt, name),
                            ignore=shutil.ignore_patterns("__pycache__"))
        for name in ("params.json", *(n for n in os.listdir(CRT) if n.endswith(".md"))):
            shutil.copy(os.path.join(CRT, name), crt)
        os.mkdir(os.path.join(crt, "metal"))
        shutil.copy(os.path.join(CRT, "metal", "SOURCES.sha256"), os.path.join(crt, "metal"))
        return crt

    def test_the_slang_pack_is_current(self):
        self.assertEqual(differences(os.path.join(CRT, "slang"), self.export(CRT, "slang")), [])

    def reshade(self):
        spec = importlib.util.spec_from_file_location("reshade_exporter", os.path.join(CRT, "tools", "transpile_reshade.py"))
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        return module

    def test_the_reshade_pack_names_every_parameter_as_drawn_or_not(self):
        module = self.reshade()
        params = module.load_params()
        text = module.readme(params)
        drawn, missing = text.split("\nDrawn: ")[1].split("\nNot drawn:")
        for key in params:
            has = module.is_drawn(key)
            with self.subTest(parameter=key):
                self.assertEqual(("`%s`" % key in drawn, "`%s`" % key in missing), (has, not has))
        self.assertNotIn("@", text)

    def test_what_the_reshade_pack_calls_drawn_is_used_by_the_shader(self):
        module = self.reshade()
        self.assertEqual(set(module.ENUM_UNIFORMS), set(module.ENUM_MAP))
        for uniform in {*module.PARAM_MAP.values(), *module.ENUM_UNIFORMS.values(), *module.switching_on(module.load_params(), {})}:
            with self.subTest(uniform=uniform):   # declared once and read at least once
                self.assertGreater(len(re.findall(r"\b%s\b" % uniform, module.FX)), 1)

    def test_what_the_reshade_pack_derives_changes_what_it_says(self):
        """Each parameter that counts as drawn through derived numbers moves every number it is said to move."""
        module = self.reshade()
        params, valves = module.load_params(), {"era": "tube60s", "curve_radius": 2.0}
        other = {"era": "modern90s", "tube_age": 1.0, "warmup_time_scale": 0.5, "power_light": 9.0, "power_rise": 9.0}
        self.assertEqual(set(other), set(module.DERIVED))
        before = module.switching_on(params, valves)
        for key, value in other.items():
            after = module.switching_on(params, dict(valves, **{key: value}))
            for uniform in module.DERIVED[key]:
                with self.subTest(parameter=key, uniform=uniform):
                    self.assertNotEqual(before[uniform], after[uniform])

    def test_the_reshade_shader_starts_as_the_schema_says_without_a_preset(self):
        module = self.reshade()
        for uniform, value in module.switching_on(module.load_params(), {}).items():
            if not uniform.endswith("Late"):      # the guns' order belongs to a set
                said = float(re.search(r"uniform float %s <.*> = ([\d.]+);" % uniform, module.FX)[1])
                self.assertAlmostEqual(said, value, delta=0.02, msg=uniform)

    def test_a_new_parameter_is_not_drawn_until_the_shader_has_it(self):
        module = self.reshade()
        params = dict(module.load_params(), brand_new={"group": "power"})
        self.assertIn("brand_new", module.not_drawn(params)["power"])

    def test_the_reshade_pack_is_current(self):
        self.assertEqual(differences(os.path.join(CRT, "reshade"), self.export(CRT, "reshade")), [])

    def test_the_metal_pack_is_current(self):
        self.assertTrue(metal_is_current(CRT), "core/metal is older than its sources")

    @unittest.skipUnless(os.path.exists(os.path.join(CRT, "docs", "monoscope-docs.html")), "no page is kept here")
    def test_the_browser_page_is_current(self):
        page = self.export(CRT, "webgl")
        self.assertTrue(filecmp.cmp(os.path.join(CRT, "docs", "monoscope-docs.html"), page, shallow=False),
                        "core/docs/monoscope-docs.html is older than its sources")

    def test_every_preset_is_in_every_pack(self):
        for name in presets(CRT):
            for path in ("slang/presets/%s.slangp", "reshade/Presets/%s.ini", "reshade/vkBasalt/%s.conf",
                         "metal/%s/crt-display.metal", "metal/%s/phosphor-state.metal"):
                self.assertTrue(os.path.exists(os.path.join(CRT, path % name)), path % name)

    def test_a_changed_template_makes_slang_and_metal_stale(self):
        """Regression: the beam sum and the resting tube changed both templates and left the packs as they were."""
        crt = self.copy()
        self.assertTrue(metal_is_current(crt))
        with open(os.path.join(crt, "templates", "crt-display.glsl.tmpl"), "a") as f:
            f.write("// changed\n")
        self.assertFalse(metal_is_current(crt))
        self.assertFalse(filecmp.cmp(self.export(CRT, "webgl"), self.export(crt, "webgl-changed"), shallow=False))
        self.assertEqual(len(differences(os.path.join(crt, "slang"), self.export(crt, "slang"))), len(presets(crt)))

    def test_a_changed_preset_makes_metal_stale(self):
        crt = self.copy()
        with open(os.path.join(crt, "presets", presets(crt)[0] + ".json"), "a") as f:
            f.write("\n")
        self.assertFalse(metal_is_current(crt))

    def test_a_missing_and_a_foreign_file_are_found(self):
        crt = self.copy()
        os.remove(os.path.join(crt, "reshade", "Shaders", "monoscope.fx"))
        open(os.path.join(crt, "reshade", "foreign.txt"), "w").close()
        self.assertEqual(differences(os.path.join(crt, "reshade"), self.export(crt, "reshade")),
                         ["Shaders/monoscope.fx", "foreign.txt"])


if __name__ == "__main__":
    unittest.main()
