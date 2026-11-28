# MyDairy — Full-Stack Flutter & Dart

Unified Dairy Management System & Customer Portal built with **Flutter** (`app/`) and a **Dart** `shelf` backend (`backend/`) connected to **Supabase**.

## Project Structure

- `backend/` — Pure Dart HTTP API (`shelf`, `shelf_router`, `supabase`, `dart_jsonwebtoken`, `bcrypt`, `pdf`)
- `app/` — Unified Flutter application for **Android** & **Web** (Customer Portal + Admin Portal)

## Running the Backend (`backend/`)

1. Copy `backend/.env.example` to `backend/.env` and set `SUPABASE_URL`, `SUPABASE_SERVICE_KEY`, and `JWT_SECRET`.
2. Start the server:
   ```powershell
   cd backend
   dart pub get
   dart run bin/server.dart
   ```
3. Run backend tests:
   ```powershell
   dart test
   ```

## Running & Building the Flutter App (`app/`)

- **Run on Web / Android**:
  ```powershell
  cd app
  flutter pub get
  flutter run
  ```
- **Build Android Release APK**:
  ```powershell
  cd app
  flutter build apk --release
  ```
  Output: `app/build/app/outputs/flutter-apk/app-release.apk`
- **Build Web**:
  ```powershell
  cd app
  flutter build web
  ```
