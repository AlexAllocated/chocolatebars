"""Exercise both release entry points offline, stopping before repository access."""
from contextlib import redirect_stderr
from io import StringIO
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import deploy
import release


class TipReviewTests(unittest.TestCase):
    def test_missing_decision_stops_before_preparing_a_release(self):
        for args in (["--tag", "v1.2.3"], ["--bump", "patch"]):
            errors = StringIO()
            with patch.object(deploy, "check_origin") as origin, redirect_stderr(errors):
                self.assertEqual(deploy.main(args), 1)
                self.assertIn("--tip-review", errors.getvalue())
                origin.assert_not_called()
            with patch.object(sys, "argv", ["release.py", *args]), patch.object(release, "prepare") as prepare:
                with self.assertRaisesRegex(ValueError, "--tip-review"):
                    release.main()
                prepare.assert_not_called()

    def test_either_decision_or_a_dry_run_can_proceed(self):
        for entry in (deploy, release):
            for options in (["--tip-review", "updated"], ["--tip-review", "unchanged"], ["--check"]):
                args = ["--tag", "v1.2.3", *options]
                with patch.object(sys, "argv", [entry.__name__, *args]), \
                        patch.object(entry, "check_origin", side_effect=RuntimeError("offline stop")):
                    with self.assertRaisesRegex(RuntimeError, "offline stop"):
                        entry.main()


if __name__ == "__main__":
    unittest.main()
