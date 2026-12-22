"""PUBLISH-RETRY guard (2026-12-22) for deploy-pages.yml.

Right after the upload GitHub's list of artifacts can still be empty, and
deploy-pages then ends with "No artifacts named ... were found". The workflow
must try the deploy once more by itself, and be red when that fails too.

Build and deploy are two jobs here: "Re-run failed jobs" repeats only the
deploy, with a higher attempt number, so the deploy must take the artifact's
name from the build job and never work it out itself.

Plain text parsing (no PyYAML in CI).
"""

import pathlib
import re
import unittest

WORKFLOW = pathlib.Path(__file__).resolve().parents[2] / ".github/workflows/deploy-pages.yml"
FIRST = "deployment"
ARTIFACT = "${{ needs.build.outputs.site_artifact }}"
NAME = "github-pages-${{ github.run_id }}-${{ github.run_attempt }}"


def step(text, marker):
    """The one step that holds the line [marker]."""
    found = [p for p in re.split(r"\n(?=      - )", text) if re.search(rf"^\s+{re.escape(marker)}$", p, re.M)]
    return found[0] if len(found) == 1 else ""


class PagesDeployRetry(unittest.TestCase):
    def check(self, text):
        first, again = step(text, f"id: {FIRST}"), step(text, f"id: {FIRST}_again")
        failed = f"steps.{FIRST}.outcome == 'failure'"
        for tried in (first, again):
            self.assertIn("uses: actions/deploy-pages@", tried)
            self.assertIn(f"artifact_name: {ARTIFACT}\n", tried)
            # Two tries and the pause must fit in the job's time.
            self.assertIn("timeout: 240000", tried)
        self.assertEqual(text.count("uses: actions/deploy-pages@"), 2)
        self.assertIn("continue-on-error: true", first)
        self.assertIn(failed, again, "the second try must follow only a failed first try")
        self.assertNotIn("continue-on-error", again, "a failed second try must be red")
        self.assertEqual(text.count("continue-on-error"), 1, "nothing else may hide a failure")
        self.assertRegex(text, rf"if: [^\n]*steps\.{FIRST}\.outcome == 'failure'[^\n]*\n        run: \|\n[^#]*?sleep 30")
        self.assertIn(f"failure() && steps.{FIRST}_again.outcome == 'failure'", text)
        self.assertIn("::error::NOT LIVE", text)
        self.assertIn(f"url: ${{{{ steps.{FIRST}_again.outputs.page_url || steps.{FIRST}.outputs.page_url }}}}", text)
        self.assertLess(text.index("actions/upload-pages-artifact@"), text.index("uses: actions/deploy-pages@"))
        self.assertEqual(text.count(f"          name: {NAME}\n"), 1, "upload: artifact not named per run attempt")
        self.assertEqual(text.count(f"      site_artifact: {NAME}\n"), 1, "build job must hand over the name")

    def test_second_try_and_red_end(self):
        self.check(WORKFLOW.read_text())

    def test_guard_catches_each_removal(self):
        text = WORKFLOW.read_text()
        again = step(text, f"id: {FIRST}_again")
        mutants = {
            "no first pass-over": text.replace("        continue-on-error: true\n", ""),
            "no second try": text.replace(again, ""),
            "second try hidden": text.replace(again, again.replace("        uses:", "        continue-on-error: true\n        uses:")),
            "second try always": text.replace(again, re.sub(r"        if: [^\n]*\n", "", again)),
            "no pause": text.replace("sleep 30", "true"),
            "no error line": text.replace("::error::NOT LIVE", "note"),
            "one fixed name": text.replace(f"          name: {NAME}\n", "", 1),
            "no time limit": text.replace("          timeout: 240000\n", "", 1),
            "name not handed over": text.replace(f"      site_artifact: {NAME}\n", ""),
            "name worked out in deploy": text.replace(f"artifact_name: {ARTIFACT}", f"artifact_name: {NAME}"),
        }
        for label, mutant in mutants.items():
            with self.subTest(label):
                self.assertNotEqual(mutant, text, "mutation did not apply")
                with self.assertRaises(AssertionError):
                    self.check(mutant)


if __name__ == "__main__":
    unittest.main()
