# HireVyn HRMS

HireVyn is a cross-platform Flutter employee self-service and applicant-tracking application. It connects to an Odoo backend for HR operations and uses Firebase Cloud Messaging for chat notifications.

## Features

- Employee sign-in, onboarding, profile, job details, language, and theme preferences
- Attendance check-in/check-out with location support and attendance reporting
- Leave balances, leave requests, holidays, and events
- Payroll, IT declarations, tax-regime comparison, and PDF export/download flows
- Expenses and reimbursements, assigned assets, documents, and help desk access
- Projects and task tracking
- In-app chat with attachment support, push notifications, and quick replies
- Applicant tracking: jobs, candidate profiles, applications, interview schedules, and recruiter workflows
- English, Hindi, Telugu, and Urdu localization

## Tech stack

- Flutter and Dart (SDK `^3.9.2`)
- BLoC/Cubit state management
- Odoo JSON-RPC (`odoo_rpc`) backend integration
- Firebase Core, Cloud Messaging, and local notifications
- Android, iOS, web, Windows, macOS, and Linux targets

## Prerequisites

- Flutter SDK compatible with the version in `pubspec.yaml`
- Dart SDK `^3.9.2`
- macOS with Xcode and CocoaPods for iOS builds (iOS deployment target: 15.0)
- An Odoo server and credentials for a user account
- Firebase configuration for platforms where push notifications are enabled
- For Android release builds, a `android/key.properties` file and its referenced keystore

## Getting started

1. Fetch dependencies:

   ```bash
   flutter pub get
   ```

2. Configure Firebase for your app identifiers. Android configuration is read from `android/app/google-services.json`. For iOS, add the Firebase project's `GoogleService-Info.plist` to the Runner target; its registered bundle identifier must match `com.srivyn.HireVyn`.

3. On macOS, install iOS pods after fetching Flutter dependencies:

   ```bash
   cd ios
   pod install
   ```

4. For iOS push notifications, enable the Push Notifications capability for Runner in Xcode, configure signing with the Apple Developer team, and upload the APNs authentication key to the Firebase project. Attendance location is requested only while the app is in use.

5. Run the app on a connected device or emulator:

   ```bash
   flutter run
   ```

4. Sign in with valid Odoo credentials and the backend URL required by your deployment. The app persists session and server information locally after authentication.

## Development commands

```bash
# Static analysis
flutter analyze

# Run the test suite
flutter test

# Build Android release artifacts
flutter build apk --release
```

## Project structure

```text
lib/
  ats/             Applicant-tracking features
  core/            Shared services, storage, theming, localization, and widgets
  features/        Employee-facing HRMS features
  l10n/            ARB localization files and generated localizations
  network/         Odoo and payroll API services
  splashscreen/    App startup flow
  main.dart        Application bootstrap and global providers
  routes.dart      Employee and ATS route registration
assets/images/     Application and onboarding artwork
test/              Widget and service tests
```

## Configuration and security

- Do not commit production credentials, keystores, or environment-specific Firebase configuration to public repositories.
- Keep the Odoo server accessible over HTTPS in production.
- Release signing reads properties from `android/key.properties`, which should remain local or be supplied securely by CI.

## Localization

Localization source files are in `lib/l10n/`. After changing an `.arb` file, regenerate localization output with:

```bash
flutter gen-l10n
```

## Testing

The project includes unit coverage for the payroll API service. Add tests under `test/` and run all tests with `flutter test`.
