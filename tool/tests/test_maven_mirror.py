"""L-GRADLE-429 guard (2026-12-22): every Android job of GitHub that builds
without the real signing keys asks a copy of Maven Central first, before its
first build; a job with the real keys never does. Maven Central itself is
never asked for androidx (only Google has it) nor for lists of versions with a
plus (androidx, Stripe), so one refused question (429) cannot make a check red.

The same repair as movera-rider-app commit c10f2c1f. Plain text parsing (no
PyYAML in CI).
"""

import pathlib
import re
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
WORKFLOWS = ROOT / ".github/workflows"
SCRIPT = ROOT / "android/ci/maven_mirror.init.gradle"
COPY = "cp android/ci/maven_mirror.init.gradle ~/.gradle/init.d/"
SIGNING = r"secrets\.(MOVERA_RELEASE|MOVERA_UPLOAD|STORE_ANDROID|ANDROID_KEYSTORE|ANDROID_KEY)"

# A made-up signed build: its key has a name the guard does not know, and it
# uses the copy of Maven Central.
MADE_UP_SIGNED = """name: Play upload
on: workflow_dispatch
jobs:
  play:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Ask a copy of Maven Central first
        run: mkdir -p ~/.gradle/init.d && cp android/ci/maven_mirror.init.gradle ~/.gradle/init.d/
      - name: Signed bundle
        env:
          PLAY_SIGNING_KEY: ${{ secrets.PLAY_SIGNING_KEY }}
        run: flutter build appbundle --release
"""


def mirror_problems(workflows):
    """Every job without the real keys asks the copy of Maven Central first;
    a signed one never. Returns (problems, number of jobs that ask the copy)."""
    problems, jobs = [], 0
    for path in sorted(pathlib.Path(workflows).glob("*.yml")):
        for job in re.split(r"\n  (?=[\w-]+:\n)", path.read_text()):
            builds = [m.start() for m in re.finditer(r"flutter build (?:apk|appbundle)|\./gradlew ", job)]
            if not builds:
                continue
            if re.search(SIGNING, job):
                if "maven_mirror" in job:
                    problems.append(f"{path.name}: a signed build uses the copy of Maven Central")
                continue
            jobs += 1
            if COPY not in job:
                problems.append(f"{path.name}: a build without the copy of Maven Central")
            elif job.index(COPY) > builds[0]:
                problems.append(f"{path.name}: copied after the build")
    return problems, jobs


class MavenMirror(unittest.TestCase):
    def test_every_job_without_the_real_keys_asks_the_copy_of_maven_central_first(self):
        problems, jobs = mirror_problems(WORKFLOWS)
        self.assertEqual(problems, [])
        self.assertGreaterEqual(jobs, 4)

    def test_a_signed_build_with_new_secret_names_may_not_use_the_copy(self):
        with tempfile.TemporaryDirectory() as folder:
            (pathlib.Path(folder) / "play-upload.yml").write_text(MADE_UP_SIGNED)
            problems, _ = mirror_problems(folder)
        self.assertTrue(problems, "a signed build with unknown secret names used the copy")

    def test_never_in_the_app_store_build(self):
        self.assertNotIn("maven_mirror", (WORKFLOWS / "ios-testflight.yml").read_text())

    def test_maven_central_is_never_asked_for_androidx_or_a_list_with_a_plus(self):
        script = SCRIPT.read_text()
        self.assertIn("https://maven-central.storage-download.googleapis.com/maven2/", script)
        behind = script[script.index("repo.maven.apache.org"):]
        self.assertIn("excludeGroupByRegex('androidx(\\\\..*)?')", behind)
        self.assertIn("excludeGroup('com.stripe')", behind)

    def test_the_app_build_files_do_not_use_it(self):
        for name in ("build.gradle", "build.gradle.kts", "settings.gradle", "settings.gradle.kts",
                     "app/build.gradle", "app/build.gradle.kts", "gradle.properties"):
            path = ROOT / "android" / name
            if path.exists():
                self.assertNotIn("maven_mirror", path.read_text(), name)


if __name__ == "__main__":
    unittest.main()
