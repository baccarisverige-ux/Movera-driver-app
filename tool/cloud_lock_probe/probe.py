#!/usr/bin/env python3
"""LOCK-CLOUD probe (Fable order 2026-12-12, step 0 option c).

Answers ONE question before any Movera build is tested on a cloud iPhone:
can a BrowserStack real iPhone with a passcode (enablePasscode, 123456) be
locked by Appium, stay locked while the session keeps answering, and be
unlocked again? Uses BrowserStack's own sample iOS app only (no Movera build,
no server, no account).

Steps: isLocked (expect false) -> mobile: lock -> isLocked (expect true) ->
2 min locked with one status command every 60 s (each answer recorded) ->
unlock (mobile: unlock, then keypad 1-2-3-4-5-6 if still locked) ->
isLocked (expect false). Prints a plain result table and writes
probe-result.json. Never prints the credentials.

Env: BROWSERSTACK_USERNAME, BROWSERSTACK_ACCESS_KEY (GitHub secrets),
BS_APP_URL (bs://... from the upload), PROBE_DEVICE, PROBE_OS_VERSION,
PROBE_LOCKED_SECONDS (default 120), PROBE_DEADLINE_SECONDS (default 420).
"""

import json
import os
import sys
import time

DEADLINE = time.monotonic() + int(os.environ.get("PROBE_DEADLINE_SECONDS", "420"))
PASSCODE = "123456"  # BrowserStack's fixed iOS passcode (enablePasscode).
rows = []


def record(step, expected, result, ok, note=""):
    rows.append(
        {"step": step, "expected": expected, "result": str(result), "ok": ok, "note": note}
    )


def time_left():
    return DEADLINE - time.monotonic()


def safe(fn):
    """Runs fn(); returns (True, value) or (False, error type name only)."""
    try:
        return True, fn()
    except Exception as error:  # noqa: BLE001 - every failure is a probe result
        return False, type(error).__name__


def print_table():
    print("\nLOCK-CLOUD probe result")
    print(f"{'step':<34} {'expected':<10} {'result':<26} ok")
    for r in rows:
        print(f"{r['step']:<34} {r['expected']:<10} {r['result']:<26} {'yes' if r['ok'] else 'NO'}")
    locked = any(r["step"] == "isLocked after lock" and r["ok"] for r in rows)
    alive = [r for r in rows if r["step"].startswith("status while locked")]
    alive_ok = bool(alive) and all(r["ok"] for r in alive)
    unlocked = any(r["step"] == "isLocked after unlock" and r["ok"] for r in rows)
    verdict = (
        "LOCKS AND STAYS CONTROLLABLE"
        if locked and alive_ok and unlocked
        else "NOT PROVEN (see rows)"
    )
    print(f"\nVerdict: {verdict}")
    with open("probe-result.json", "w", encoding="utf-8") as out:
        json.dump({"rows": rows, "verdict": verdict}, out, indent=2)


def main():
    user = os.environ.get("BROWSERSTACK_USERNAME", "").strip()
    key = os.environ.get("BROWSERSTACK_ACCESS_KEY", "").strip()
    app = os.environ.get("BS_APP_URL", "").strip()
    if not user or not key or not app:
        print("::notice::BrowserStack credentials or app URL missing: probe not run.")
        return 0

    from appium import webdriver
    from appium.options.ios import XCUITestOptions
    from appium.webdriver.common.appiumby import AppiumBy

    options = XCUITestOptions()
    options.set_capability("platformName", "iOS")
    options.set_capability("appium:app", app)
    options.set_capability(
        "bstack:options",
        {
            "userName": user,
            "accessKey": key,
            "deviceName": os.environ.get("PROBE_DEVICE", "iPhone 15"),
            "osVersion": os.environ.get("PROBE_OS_VERSION", "17"),
            "enablePasscode": True,
            "idleTimeout": 300,
            "projectName": "Movera driver",
            "buildName": "LOCK-CLOUD probe",
            "sessionName": "passcode lock probe (sample app)",
        },
    )

    ok, driver = safe(
        lambda: webdriver.Remote("https://hub-cloud.browserstack.com/wd/hub", options=options)
    )
    record("session start", "started", "started" if ok else driver, ok)
    if not ok:
        print_table()
        return 0

    def is_locked():
        return bool(driver.execute_script("mobile: isLocked"))

    try:
        ok, value = safe(is_locked)
        record("isLocked at start", "false", value, ok and value is False,
               "passcode set, device left unlocked")

        ok, value = safe(lambda: driver.execute_script("mobile: lock"))
        record("mobile: lock", "no error", "done" if ok else value, ok)

        time.sleep(3)
        ok, value = safe(is_locked)
        record("isLocked after lock", "true", value, ok and value is True)

        locked_for = int(os.environ.get("PROBE_LOCKED_SECONDS", "120"))
        end = time.monotonic() + locked_for
        n = 0
        while time.monotonic() < end and time_left() > 90:
            time.sleep(min(60, max(1, end - time.monotonic())))
            n += 1
            ok, value = safe(is_locked)
            record(f"status while locked #{n}", "answers", value, ok,
                   "a command answered while locked" if ok else "no answer")

        ok, value = safe(lambda: driver.execute_script("mobile: unlock"))
        record("mobile: unlock", "no error", "done" if ok else value, ok)
        time.sleep(2)
        ok, value = safe(is_locked)
        if ok and value is True:
            # Documented way with a passcode: type it on the keypad.
            typed = True
            for digit in PASSCODE:
                t_ok, _ = safe(
                    lambda d=digit: driver.find_element(AppiumBy.ACCESSIBILITY_ID, d).click()
                )
                typed = typed and t_ok
            record("keypad 123456", "typed", "typed" if typed else "keys not found", typed)
            time.sleep(2)
            ok, value = safe(is_locked)
        record("isLocked after unlock", "false", value, ok and value is False)
    finally:
        verdict_ok = all(r["ok"] for r in rows)
        safe(lambda: driver.execute_script(
            "browserstack_executor: " + json.dumps({
                "action": "setSessionStatus",
                "arguments": {
                    "status": "passed" if verdict_ok else "failed",
                    "reason": "LOCK-CLOUD probe",
                },
            })
        ))
        safe(driver.quit)
        print_table()
    return 0


if __name__ == "__main__":
    sys.exit(main())
