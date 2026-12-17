# Nabha Seva • Telemedicine

Flutter app for appointment requests, doctor decisions, chat, clinical history and prescription PDFs. Based on the public `jaanhvid336/telemedicine_fixed` repository at `1f6f466`. This is a **source update**, not a deployed service. No real patient records are supplied. Live video calls are not implemented; the contact screen and chat notice are styled to match the app.

## Quick start

Use Flutter 3.35.7 / Dart 3.9.2 (the SDK recorded by this project), Node 22, npm and Java 21. Open the folder containing `pubspec.yaml`. The ZIP's source folder is already updated: **do not apply the patch to it again**. To keep an existing checkout's Git history, use the separate patch instead; see START-HERE.txt in the ZIP.

Run locally without credentials or production data:

```sh
flutter pub get
flutter analyze
flutter test
flutter build web --release
cd functions
npm ci
npm test
npm run sample
cd ../rules-tests
npm ci
npm test
npm run smoke
cd ..
```

The sample uses fictional records and creates `functions/sample-prescription.pdf`. The rules and smoke scripts are pinned to a **demo project**, not the configured Firebase account. The first emulator run downloads test tools. The smoke test creates synthetic users, books and completes a consultation, calls the real PDF handlers in-process, and checks Storage, Firestore, authenticated PDF retrieval and access denials. To exercise automatic event delivery, run `npm run smoke:full` from `rules-tests` on a machine that permits the Firebase Functions emulator's local sockets.

## Firebase setup before a live test

**Use a separate development Firebase project and fictitious data first.** Running the normal app uses the Firebase project identified by `lib/firebase_options.dart`, not the test emulators. The original public client configuration is preserved, not a service account key. Never put Admin SDK keys in the app.

1. In the development project enable email/password sign-in, the default Firestore database and the default Cloud Storage bucket. Confirm the bucket in Firebase Console. Reconfigure the client with FlutterFire CLI for that project, and verify `firebase.json` retained the included rules, indexes and Functions settings. [Cloud Storage setup](https://firebase.google.com/docs/storage/flutter/start) and [Functions deployment](https://firebase.google.com/docs/functions/get-started) require billing on the Blaze plan. Local emulator tests do not.
2. Review the rules against any existing collections, indexes, bucket policies, previously issued download tokens and historical records. **Do not overwrite unrelated deployed rules.** These files deny unmatched access. Keep the bucket private with public access prevention. Grant the Storage rules service the Firestore read permission if prompted. The Functions runtime needs permission to read Auth user state, read and patch Firestore, and create/read bucket objects. Keep existing users' roles and identities verified; the app retains self-selected registration roles, not clinical credential verification.
3. Install dependencies as above. With Firebase CLI authenticated and a test project selected explicitly, review the changes, then deploy only the intended components. Substitute a real test project ID for `YOUR_TEST_PROJECT`. Do not accept deletion of unrelated indexes or functions.

```sh
firebase deploy --project YOUR_TEST_PROJECT --only firestore:rules,firestore:indexes,storage
firebase deploy --project YOUR_TEST_PROJECT --only functions:generatePrescriptionPdf,functions:getPrescriptionPdf
```

4. Wait for indexes to finish building. The HTTPS endpoint checks a Firebase Auth ID token, not a Google Cloud IAM user token. Calls use the default `us-central1` Functions region. For another region, change the region in `functions/index.js` and the hostname in `lib/services/prescriptions.dart` together. Choose the region, retention and auditing appropriate for your use before handling any real health data.
5. Start with `flutter run -d chrome` or `flutter run -d DEVICE_ID`. The code targets the configured Android, iOS, web, macOS and Windows clients; Linux does not have Firebase options in this project. Use Android API 23+ and JDK 17 for Android Gradle builds, iOS 15+, macOS 12+, or a Windows development machine with [Developer Mode for pdfrx](https://pub.dev/packages/pdfrx/versions/2.2.24). Configure app signing before distribution. The existing Android release template still uses debug signing for local testing.

## Walkthrough

- Register a doctor and a patient in your test project. In the doctor account, choose **Account → Edit profile** and save an entry so patients can find the doctor.
- In the patient account, request a future appointment. Have the selected doctor accept it. A postponed appointment can be rescheduled. Accepted/completed appointments cannot be deleted by clients because their records protect chat access.
- As the doctor, open **Prescriptions**, select the accepted appointment, fill the diagnosis, medicines, dosage and INR fee, then save. Free consultations are allowed. Negative, non-numeric, exponential, blank or over-precision amounts are rejected. Diagnosis is limited to 1,000 characters, medicines and dosage to 2,000 each, and fees to ₹999999.99.
- The prescription and completed appointment commit together. In **History**, the doctor can view the PDF. In **Prescriptions**, the patient can **View**, **Download** and **Share** it. Check a second patient cannot access it.
- On web, **Download** asks the browser to download. On mobile/desktop it uses a save picker. Share asks for confirmation before opening the system share sheet. Browsers require Web Share file support and HTTPS or localhost; unsupported browsers or Windows versions show a message to download and attach manually. The app does not silently send an email, share a link or publish a new file to a third party.
- If retrieval fails, check the Functions deployment, project, bucket, connectivity, document ownership and server permissions. The original clinical record stays in Firestore; opening again can finish a missing PDF or metadata update. Do not create another prescription to retry a download.

## What changed

- `lib/services/prescriptions.dart`: input validation, authoritative appointment IDs, atomic issuance and authenticated PDF retrieval. The server date is displayed in Indian Standard Time in the app and PDF.
- `functions/`: a Firestore creation trigger renders an A4 prescription with embedded Noto fonts (license in `fonts/`), creates a private object at `prescriptions/{id}/prescription.pdf`, and writes `prescriptionId` and `pdfPath` into Firestore. The HTTPS handler authenticates and authorizes the current patient or doctor, then streams private bytes with no-store headers. Existing auto-ID prescriptions are backfilled on first authorized retrieval. No public links or client uploads are used.
- `firestore.rules`, `storage.rules`, `firestore.indexes.json`: participant-only records and file reads, immutable prescriptions, doctor-only issuance from accepted appointments, protected chats and indexes. These permissions take effect **only when deployed**. Review existing historical identities and any prior storage tokens separately.
- `lib/ui/`: shared navy, teal and warm neutral Material 3 controls, responsive navigation, readable cards, and explicit appointment statuses. The call page remains contact-only.

For a clinical rollout, verify doctor credentials with a trusted administrative process, review device/offline data handling, file sharing, privacy and retention requirements, and run a staging security review. Downloaded and shared copies are outside Firebase access rules.
