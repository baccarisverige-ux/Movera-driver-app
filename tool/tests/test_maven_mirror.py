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
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
WORKFLOWS = ROOT / ".github/workflows"
SCRIPT = ROOT / "android/ci/maven_mirror.init.gradle"
COPY = "cp android/ci/maven_mirror.init.gradle ~/.gradle/init.d/"


class MavenMirror(unittest.TestCase):
    def test_every_job_without_the_real_keys_asks_the_copy_of_maven_central_first(self):
        jobs = 0
        for path in sorted(WORKFLOWS.glob("*.yml")):
            for job in re.split(r"\n  (?=[\w-]+:\n)", path.read_text()):
                builds = [m.start() for m in re.finditer(r"flutter build (?:apk|appbundle)|\./gradlew ", job)]
                if not builds:
                    continue
                if re.search(r"secrets\.(MOVERA_RELEASE|MOVERA_UPLOAD|STORE_ANDROID|ANDROID_KEYSTORE|ANDROID_KEY)", job):
                    self.assertNotIn("maven_mirror", job, path.name)
                    continue
                jobs += 1
                self.assertIn(COPY, job, path.name)
                self.assertLess(job.index(COPY), builds[0], f"{path.name}: copied after the build")
        self.assertGreaterEqual(jobs, 4)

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
