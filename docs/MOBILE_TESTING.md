# Mobile Testing Guide

Instructions for running the MediMe Flutter app on Android and iOS.

---

## Prerequisites

```bash
# Flutter SDK installed (3.x+)
flutter doctor   # should show no critical errors

# From the app directory:
cd medime_app
flutter pub get
```

---

## Local Development

### Android Emulator

The default API URL points to `http://10.0.2.2:3000/api` (Android emulator's loopback to host):

```bash
# Start your Docker stack first
docker compose up -d

# Run on Android emulator (default URL works out of the box)
flutter run
```

### iOS Simulator

iOS simulator uses `localhost` for the host machine, but the default `--dart-define` uses `10.0.2.2` (Android).
Override for iOS simulator:

```bash
flutter run --dart-define=API_BASE_URL=http://localhost:3000/api
```

### Real Device on LAN

Find your machine's local IP (`ipconfig` on Windows, `ifconfig` on Mac/Linux):

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.100:3000/api
```

---

## Android Testing

### Debug APK (sideload on any Android device)

```bash
flutter build apk --debug --dart-define=API_BASE_URL=https://your-api.com/api
# Output: build/app/outputs/flutter-apk/app-debug.apk
```

### Release APK (for distribution outside Play Store)

```bash
# 1. Create a keystore (first time only)
keytool -genkey -v -keystore ~/medime-release.jks \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias medime

# 2. Configure signing in android/key.properties:
# storePassword=<password>
# keyPassword=<password>
# keyAlias=medime
# storeFile=<path to medime-release.jks>

# 3. Build signed APK
flutter build apk --release --dart-define=API_BASE_URL=https://your-api.com/api
# Output: build/app/outputs/flutter-apk/app-release.apk

# 4. Install on connected device
adb install build/app/outputs/flutter-apk/app-release.apk
```

### Google Play Internal Testing Track

```bash
flutter build appbundle --release --dart-define=API_BASE_URL=https://your-api.com/api
# Output: build/app/outputs/bundle/release/app-release.aab
```

1. Go to [play.google.com/console](https://play.google.com/console)
2. Create app → **Internal testing** → **Create new release**
3. Upload the `.aab` file
4. Add internal testers by email
5. They receive an invite link and install via Play Store

---

## iOS Testing

### TestFlight (recommended for team testing)

1. Open the project in Xcode:
   ```bash
   open medime_app/ios/Runner.xcworkspace
   ```
2. Select your **Team** in Signing & Capabilities → Runner target
3. Set scheme to **Release**
4. **Product** → **Archive**
5. In Organizer → **Distribute App** → **App Store Connect** → **Upload**
6. Go to [appstoreconnect.apple.com](https://appstoreconnect.apple.com)
7. **TestFlight** → your app → **+** next to Internal Testers
8. Testers get an email and install via the TestFlight app

### Quick local device testing (no TestFlight)

```bash
# Connect iPhone via USB, trust the computer on device
flutter run --release --dart-define=API_BASE_URL=https://your-api.com/api
```

Requires a paid Apple Developer account ($99/yr) for device signing.

---

## Environment Variables

| Variable | Android Emulator | iOS Simulator | Real Device / Production |
|----------|-----------------|---------------|--------------------------|
| `API_BASE_URL` | `http://10.0.2.2:3000/api` *(default)* | `http://localhost:3000/api` | `https://your-api.com/api` |

Pass at build time:
```bash
flutter run --dart-define=API_BASE_URL=https://your-api.com/api
flutter build apk --dart-define=API_BASE_URL=https://your-api.com/api
flutter build appbundle --dart-define=API_BASE_URL=https://your-api.com/api
flutter build ipa --dart-define=API_BASE_URL=https://your-api.com/api
```

---

## Push Notification Testing

Push notifications require:
1. **A real device** (not emulator/simulator)
2. Firebase configured (see `FIREBASE_SETUP.md`)
3. The app deployed to a device with notification permission granted

To verify the FCM token is registered:
```bash
# After logging in on the device, check backend logs:
docker compose logs backend | grep -i "fcm"
# Expected: FCM token registered for user <id>
```

---

## Flutter Integration Test Driver (definitive mobile E2E)

Raw ADB `input text` with `@` **fails** on Flutter `TextFormField`/`TextField` — Flutter
fields ignore low-level synthesized key events. For real device/emulator E2E (e.g. login
flows with email), use the native `integration_test` driver instead.

```bash
# integration_test: sdk: flutter  is in pubspec.yaml dev_dependencies
cd medime_app
flutter test integration_test/login_timeline_test.dart -d emulator-5554 --dart-define=SKIP_FCM=true
```

- `tester.enterText(find.byType(TextField).first, 'user@domain.com')` injects `@` correctly
- `tester.ensureVisible(finder)` before `tester.tap()` for off-screen widgets
- Use pump loops (`pump(500ms) × 60`) instead of `pumpAndSettle(timeout)` to avoid timer timeouts
- Timeline page uses `CustomScrollView` + `SliverList` (not `ListView`)
- `--dart-define=SKIP_FCM=true` suppresses the FCM permission dialog that blocks tests

### Emulator quick-launch

```bash
# AVD: MediMe_Pixel
%LOCALAPPDATA%\Android\Sdk\emulator\emulator.exe -avd MediMe_Pixel -no-snapshot-load
%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe install -r releases\MediMe.apk
# Package: com.medime.app / Activity: com.medime.medime_app.MainActivity
```

### Canonical release APK

The production release APK lives at `releases/MediMe.apk` and points at the live API
(`https://medime.dev/api`). Patients use the mobile app only — web portals block the `patient` role.

---

## Common Issues

| Issue | Fix |
|-------|-----|
| `Connection refused` on emulator | Backend not running, or wrong IP — use `10.0.2.2` for Android emulator |
| `Connection refused` on iOS sim | Use `localhost` not `10.0.2.2` for iOS simulator |
| SSL errors on real device | Your API must use HTTPS with a valid cert on real devices |
| Build fails on iOS | Run `cd ios && pod install` to update CocoaPods |
| Firebase not working | Ensure `google-services.json` / `GoogleService-Info.plist` are in place (see `FIREBASE_SETUP.md`) |
| Notification permission denied | Go to device Settings → Apps → MediMe → Notifications → Enable |
