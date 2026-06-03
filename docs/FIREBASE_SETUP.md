# Firebase Setup Guide

Complete step-by-step from zero Firebase account to working push notifications.

---

## Step 1 — Create a Firebase Project

1. Go to [console.firebase.google.com](https://console.firebase.google.com)
2. Click **Add project** → name it (e.g. `medime-prod`)
3. Disable Google Analytics (or enable if you want analytics)
4. Click **Create project**

---

## Step 2 — Add Android App

1. In your Firebase project → click the Android icon
2. **Android package name:** `com.medime.app`
3. App nickname: `MediMe Android` (optional)
4. Click **Register app**
5. Download **`google-services.json`**
6. Place it at: `medime_app/android/app/google-services.json`
7. Click **Next** through the remaining steps (the Flutter project already has the dependencies)

---

## Step 3 — Add iOS App

1. In Firebase project → click the iOS icon (+)
2. **iOS bundle ID:** `com.medime.app`
3. App nickname: `MediMe iOS` (optional)
4. Click **Register app**
5. Download **`GoogleService-Info.plist`**
6. Open Xcode: `open medime_app/ios/Runner.xcworkspace`
7. In Xcode's left panel, right-click **Runner** → **Add Files to "Runner"**
8. Select `GoogleService-Info.plist` → ensure **Copy items if needed** is checked → **Add**
9. Click **Next** through the remaining steps

---

## Step 4 — Enable Cloud Messaging

1. In Firebase Console → **Project Settings** (gear icon) → **Cloud Messaging** tab
2. Verify Cloud Messaging is enabled (it is by default)
3. For iOS: you'll later need an **APNs Authentication Key** (see iOS Push section below)

---

## Step 5 — Get Service Account Credentials (for Backend)

1. Firebase Console → **Project Settings** → **Service accounts** tab
2. Click **Generate new private key** → **Generate key**
3. A JSON file downloads — open it and extract these three values:

```
project_id      → FIREBASE_PROJECT_ID
private_key     → FIREBASE_PRIVATE_KEY  (the entire "-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----\n" string)
client_email    → FIREBASE_CLIENT_EMAIL
```

4. Add to your `.env` file:

```env
FIREBASE_PROJECT_ID=your-project-id
FIREBASE_PRIVATE_KEY="-----BEGIN PRIVATE KEY-----\nYOUR_KEY_HERE\n-----END PRIVATE KEY-----\n"
FIREBASE_CLIENT_EMAIL=firebase-adminsdk-xxxxx@your-project.iam.gserviceaccount.com
```

> **Important:** The `FIREBASE_PRIVATE_KEY` value must keep the literal `\n` characters (not real newlines) when stored in `.env`. The backend's `fcm.js` handles the conversion automatically.

---

## Step 6 — Generate firebase_options.dart

This file is required for `Firebase.initializeApp()` in the Flutter app.

```bash
# Install FlutterFire CLI (once)
dart pub global activate flutterfire_cli

# From the medime_app/ directory:
cd medime_app
flutterfire configure --project=YOUR_FIREBASE_PROJECT_ID
```

This generates `medime_app/lib/firebase_options.dart`. Once generated, update `main.dart`:

```dart
import 'firebase_options.dart';

// In main():
await Firebase.initializeApp(
  options: DefaultFirebaseOptions.currentPlatform,
);
```

> **Note:** Until `firebase_options.dart` is generated, the app gracefully skips Firebase init (try/catch in main.dart), so you can develop without it.

---

## Step 7 — iOS Push Notifications (APNs)

For iOS push notifications to work, you must configure APNs:

1. Go to [developer.apple.com](https://developer.apple.com) → **Certificates, Identifiers & Profiles**
2. **Keys** → **+** → check **Apple Push Notifications service (APNs)**
3. Download the `.p8` key file (save it securely — can only download once)
4. In Firebase Console → **Project Settings** → **Cloud Messaging** → **Apple app configuration**
5. Upload the `.p8` key file, enter your **Key ID** and **Team ID**

---

## Step 8 — Verify Backend is Sending Notifications

After setting `.env` values and restarting the backend:

```bash
docker compose up -d backend

# Check logs for:
docker compose logs backend | grep -i firebase
# Expected: ✅ Firebase Admin initialized
```

If you see `⚠️ Firebase Admin not initialized` it means env vars are missing.

---

## Step 9 — Verify Flutter App Receives Notifications

1. Run the Flutter app on a real device (push notifications don't work on emulators)
2. Log in with a patient account
3. Grant notification permission when prompted
4. The app automatically sends your FCM token to the backend via `PUT /api/users/fcm-token`
5. To test: from another account, book an appointment with a doctor — the doctor should receive a push notification

---

## Troubleshooting

| Issue | Fix |
|-------|-----|
| `FirebaseException: [core/no-app]` | `firebase_options.dart` not generated — run `flutterfire configure` |
| `google-services.json` not found | Ensure file is at `android/app/google-services.json` (not `android/`) |
| No push on iOS | APNs key not configured in Firebase Console (Step 7) |
| Backend: `Firebase Admin not initialized` | Check `.env` has all three `FIREBASE_*` vars |
| Token not registered | User must be logged in before FCM token is sent to backend |
