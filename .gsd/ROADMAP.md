# MyDairy Flutter & Dart Migration Roadmap

## Phase 1: Dart Backend (`backend_dart/` -> `backend/`)
- **Goal**: Implement a clean, modular Dart `shelf` backend covering all existing Express routes, JWT/bcrypt auth, Supabase PostgREST integration, rate calculation, PDF report generation, SSE AMCU events, and Expo/FCM push notification dispatch.
- **Verification**: `dart analyze` + unit/route tests + live `dart run bin/server.dart` health check.

## Phase 2: Flutter Core, Design System & Auth
- **Goal**: Scaffold unified Flutter app (`mydairy_app/` -> `app/`), configure `google_fonts`, `flutter_lucide`, `go_router`, `flutter_riverpod`, `flutter_secure_storage`, `shared_preferences`, `connectivity_plus`, `en`/`hi` localization, Organic Biophilic theme (Light/Dark), API client, and Unified Login + Forgot Password flow.
- **Verification**: `flutter analyze` + widget tests for login & theme/i18n.

## Phase 3: Customer Portal (Mobile-First + Offline + PDF/Slips)
- **Goal**: Implement Customer Dashboard, Passbook (filters + `pdf`/`printing` + `share_plus`), Slip Manager (thermal receipt cards), Alerts, Profile/Settings/News/About/Latest Payments, and offline caching.
- **Verification**: `flutter analyze` + widget tests.

## Phase 4: Admin Portal (Responsive Web & Mobile)
- **Goal**: Implement Admin Dashboard (`fl_chart` trends, KPIs, recent entries), Customers CRUD, Milk Entries CRUD + CSV/PDF export, Payments & Advances, AMCU Status & Simulator, Reports & Print, and Settings (Rate Cards, Password Resets).
- **Verification**: `flutter analyze` + widget tests.

## Phase 5: Cutover, APK & Web Build Verification
- **Goal**: Replace old `backend/`, `frontend/`, `mobile/`, and root Node files with the verified Dart backend and Flutter app; run `flutter build apk --release` and `flutter build web` to confirm clean builds.
- **Verification**: `dart analyze`, `flutter analyze`, `flutter build web`, `flutter build apk --release`.
