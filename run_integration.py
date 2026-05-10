"""
Driver for the MediMe Flutter integration tests.
1) Creates a fresh test patient via the live API
2) Runs `flutter test integration_test/` against it on the requested device
3) Cleans up the test account from the DB

Usage:
   python run_integration.py chrome
   python run_integration.py android        # uses first attached emulator
   python run_integration.py emulator-5554  # explicit device id
"""
import os, sys, time, subprocess, json, requests, paramiko

BASE          = "https://medime.dev/api"
TEST_EMAIL    = f"integ_test_{int(time.time())}@medime-test.com"
TEST_PASS     = "TestPass@123"
APP_DIR       = r"C:\Users\moham\.gemini\antigravity\scratch\medime\medime_app"
KEY_PATH      = r"C:\Users\moham\.ssh\medime_deploy"
SSH_HOST      = "167.99.247.130"

# ── Step 1: register the test patient ─────────────────────────────────────────
def register():
    print(f"\n[1/3] Registering test patient {TEST_EMAIL}…")
    r = requests.post(f"{BASE}/auth/register", json={
        "email": TEST_EMAIL,
        "password": TEST_PASS,
        "role": "patient",
        "firstName": "Integ",
        "lastName": "Tester",
    }, timeout=20)
    if r.status_code == 201:
        print(f"  ✓ Patient created")
        return True
    print(f"  ✗ Registration failed: {r.status_code} {r.text[:200]}")
    return False


# ── Step 2: run flutter test (mobile/desktop) or flutter drive (web) ─────────
def run_flutter(device):
    # Reset android device state and pre-grant runtime perms so no native
    # dialogs block the test.
    if device.startswith("emulator-") or device.isdigit():
        try:
            for pkg in ("com.medime.app", "com.medime.medime_app"):
                subprocess.run(["adb", "-s", device, "uninstall", pkg],
                               capture_output=True, timeout=15)

            # Auto-accept any system permission dialogs that DO appear.
            # `wm dismiss-keyguard` unlocks the screen; `appops set ... allow`
            # allows posting notifications without prompt.
            subprocess.run(["adb", "-s", device, "shell", "wm", "dismiss-keyguard"],
                           capture_output=True, timeout=10)
            subprocess.run(["adb", "-s", device, "shell", "settings", "put", "secure",
                            "long_press_timeout", "1500"], capture_output=True, timeout=5)
            # Disable animations — speeds up the test and avoids flake.
            for s in ("window_animation_scale", "transition_animation_scale", "animator_duration_scale"):
                subprocess.run(["adb", "-s", device, "shell", "settings", "put", "global", s, "0"],
                               capture_output=True, timeout=5)
        except Exception as e:
            print(f"  (adb pre-setup warning: {e})")

    print(f"\n[2/3] Running flutter integration tests on {device}…")

    # Web targets require flutter drive + a separate driver file (chromedriver
    # must be running on port 4444 for chrome). Mobile/desktop can use
    # `flutter test integration_test/` directly.
    is_web = device in ("chrome", "edge", "web-server")

    if is_web:
        cmd = [
            "flutter", "drive",
            "--driver=test_driver/integration_test.dart",
            "--target=integration_test/app_test.dart",
            "-d", device,
            "--web-browser-flag=--disable-web-security",
            f"--dart-define=API_BASE_URL={BASE}",
            f"--dart-define=TEST_EMAIL={TEST_EMAIL}",
            f"--dart-define=TEST_PASS={TEST_PASS}",
            "--dart-define=SKIP_FCM=true",
        ]
    else:
        cmd = [
            "flutter", "test",
            "integration_test/app_test.dart",
            "-d", device,
            f"--dart-define=API_BASE_URL={BASE}",
            f"--dart-define=TEST_EMAIL={TEST_EMAIL}",
            f"--dart-define=TEST_PASS={TEST_PASS}",
            "--dart-define=SKIP_FCM=true",
            "--reporter=expanded",
        ]
    print(f"  $ {' '.join(cmd)}")
    proc = subprocess.run(cmd, cwd=APP_DIR, shell=True)
    return proc.returncode


# ── Step 3: cleanup test account via DB ──────────────────────────────────────
def cleanup():
    print(f"\n[3/3] Cleaning up test account…")
    try:
        client = paramiko.SSHClient()
        client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
        key = paramiko.Ed25519Key.from_private_key_file(KEY_PATH)
        client.connect(SSH_HOST, username="root", pkey=key, timeout=15)

        DCMD = "docker compose -f /opt/medime/docker-compose.yml exec -T db psql -U medime_user -d medime_db"
        for stmt in [
            f"DELETE FROM audit_logs WHERE user_id IN (SELECT id FROM users WHERE email = '{TEST_EMAIL}')",
            f"DELETE FROM appointments WHERE patient_id IN (SELECT id FROM users WHERE email = '{TEST_EMAIL}')",
            f"DELETE FROM notifications WHERE user_id IN (SELECT id FROM users WHERE email = '{TEST_EMAIL}')",
            f"DELETE FROM users WHERE email = '{TEST_EMAIL}'",
        ]:
            stdin, stdout, stderr = client.exec_command(f'{DCMD} -c "{stmt}"', timeout=20, get_pty=True)
            out = stdout.read().decode(errors="replace").strip()
            if "DELETE" in out:
                print(f"  ✓ {out.splitlines()[-1]}")
        client.close()
    except Exception as e:
        print(f"  ⚠ Cleanup failed: {e}")


# ── main ─────────────────────────────────────────────────────────────────────
if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python run_integration.py <chrome|android|emulator-id>")
        sys.exit(1)

    device = sys.argv[1]
    if device == "android":
        # Auto-detect first attached android device/emulator
        out = subprocess.check_output(["flutter", "devices", "--machine"], cwd=APP_DIR, shell=True)
        devices = json.loads(out)
        android = next((d for d in devices if d.get("platformType") == "android"), None)
        if not android:
            print("No Android device or emulator found. Start one first.")
            sys.exit(1)
        device = android["id"]

    if not register():
        sys.exit(1)

    rc = run_flutter(device)

    cleanup()

    print(f"\n{'═'*50}")
    print(f"Result: {'PASS' if rc == 0 else 'FAIL'}  (flutter exit={rc})")
    sys.exit(rc)
