#!/usr/bin/env python3
"""Which browser the pictures are drawn in, and that there is one for a whole run. No browser is started here."""
import os
import shutil
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import power_harness as ph  # noqa: E402


class WhichBrowser(unittest.TestCase):
    def setUp(self):
        self.tmp = os.path.realpath(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)
        os.makedirs(os.path.join(self.tmp, "bin"))
        change = patch.dict(os.environ, {"PATH": os.path.join(self.tmp, "bin"),
                                         "PLAYWRIGHT_BROWSERS_PATH": os.path.join(self.tmp, "playwright")})
        change.start()
        self.addCleanup(change.stop)
        os.environ.pop("CHROME", None)

    def program(self, *path):
        path = os.path.join(self.tmp, *path)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write("#!/bin/sh\n")
        os.chmod(path, 0o755)
        return path

    def shell(self, number):
        return self.program("playwright", "chromium_headless_shell-%d" % number, "chrome-any", ph.SHELL)

    def found(self, system):
        with patch.object(ph.sys, "platform", system):
            return ph.find_chrome()

    def test_macos_takes_the_newest_headless_shell(self):
        newest = self.shell(1255)
        self.shell(999)
        self.assertEqual(self.found("darwin"), newest)

    def test_macos_never_takes_chrome(self):
        """Regression: it took /Applications/Google Chrome.app, which came to the front at every picture."""
        for name in ph.CHROME_CANDIDATES:
            self.program("bin", name)
        self.assertIsNone(self.found("darwin"))

    def test_macos_refuses_an_app_that_is_named(self):
        app = self.program("Google Chrome.app", "Contents", "MacOS", "Google Chrome")
        os.symlink(app, os.path.join(self.tmp, "bin", "link"))
        for name in (app, "link"):
            with self.subTest(name=name), patch.dict(os.environ, CHROME=name), self.assertRaises(RuntimeError):
                self.found("darwin")

    def test_a_named_browser_goes_first(self):
        mine = self.program("mine")
        self.shell(1255)
        for system in ("darwin", "linux"):
            with self.subTest(system=system), patch.dict(os.environ, CHROME=mine):
                self.assertEqual(self.found(system), mine)

    def test_a_named_browser_that_is_missing_is_not_replaced(self):
        self.shell(1255)
        with patch.dict(os.environ, CHROME="/no/such/browser"):
            self.assertIsNone(self.found("darwin"))

    def test_linux_takes_the_shell_and_else_chrome(self):
        chrome = self.program("bin", "chromium")
        self.assertEqual(self.found("linux"), chrome)
        shell = self.shell(1)
        self.assertEqual(self.found("linux"), shell)


class OneBrowser(unittest.TestCase):
    def test_a_run_has_one_browser_and_ends_it(self):
        with patch.object(ph, "_browser", None), patch.object(ph, "Browser") as made, \
                patch.object(ph, "find_chrome", return_value="x"), patch.object(ph.atexit, "register") as at_the_end:
            self.assertIs(ph.browser(), ph.browser())
        made.assert_called_once_with("x")
        at_the_end.assert_called_once_with(made.return_value.close)

    def test_without_a_browser_it_says_so(self):
        with patch.object(ph, "_browser", None), patch.object(ph, "find_chrome", return_value=None), \
                self.assertRaises(RuntimeError):
            ph.browser()

    def test_a_browser_that_dies_is_said_and_not_waited_for(self):
        b = ph.Browser(shutil.which("true"))
        self.addCleanup(b.close)
        with self.assertRaisesRegex(RuntimeError, "ended"):
            b.ask("Browser.getVersion", timeout=20)


if __name__ == "__main__":
    unittest.main()
