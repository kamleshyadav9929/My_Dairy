# MyDairy — Full-Stack Flutter & Dart Migration Specification

Status: FINALIZED
Date: 2026-11-28

## 1. Objective
Convert the entire MyDairy stack from Node.js/Express + React/Vite/Capacitor + React Native/Expo into:
1. **Dart Backend (`backend/`)**: Replacing the Node.js/Express backend with a pure Dart HTTP server (`shelf` + `shelf_router`) preserving 100% API and Supabase schema compatibility.
2. **Unified Flutter App (`app/` or `flutter_app/` → replacing `frontend/` and `mobile/`)**: A single cross-platform Flutter application (Android APK + Web) combining both **Admin** and **Customer** portals with a completely redesigned, high-craft UI.
3. **Clean Repository**: Replace the old `backend/`, `frontend/`, and `mobile/` folders once the new Dart backend and Flutter app are built and verified.

---

## 2. Database & Backend Requirements (`backend/` in Dart)
- **Database**: Connect to existing **Supabase** PostgreSQL (`SUPABASE_URL`, `SUPABASE_SERVICE_KEY`) via PostgREST/Supabase Dart client.
- **Tables**: `users`, `customers`, `milk_entries`, `payments`, `advances`, `settings`, `rate_cards`, `amcu_logs`, `fcm_tokens`, `notifications`, `news`, `password_reset_requests`.
- **Auth**:
  - `POST /api/auth/admin/login`, `POST /api/auth/customer/login`, `POST /api/customer/auth/login`
  - `POST /api/auth/request-reset`, `GET /api/auth/me`, `POST /api/auth/change-password`, `POST /api/auth/admin/reset-customer-password`
  - JWT (`dart_jsonwebtoken`) + bcrypt password verification (`bcrypt`).
- **Admin & Shared Endpoints**:
  - `/api/customers` (CRUD, `/:id/summary`, `/:id/passbook`)
  - `/api/entries` (CRUD, `/today`, `/export/csv`, `/export/pdf` using Dart `pdf`, `/customer/:customerId`)
  - `/api/payments` (CRUD, `/customer/:customerId`)
  - `/api/advances` (CRUD, `/customer/:customerId`)
  - `/api/settings` (GET/PUT, `/rate-cards` CRUD, `/password-reset-requests` GET/PUT)
  - `/api/amcu` (`/events` SSE stream, `/status`, `/logs`, `/simulate`)
  - `/api/notifications` (`/register`, `/send`, `/broadcast`, `/test`, `/unregister`)
  - `/api/health`
- **Customer Portal Endpoints (`/api/customer/me/*` & `/api/customer/news`)**:
  - `/summary`, `/today-collection`, `/last-days-collection`, `/collection-trends`, `/payments`, `/passbook`, `/notifications`, `/notifications/unread-count`, `/notifications/:id/read`, `/notifications/read-all`, `/profile`, `/news`.

---

## 3. Unified Flutter App Requirements (`mydairy` — Android + Web)
- **Architecture**: Clean layered feature architecture (`core/`, `data/`, `features/auth/`, `features/admin/`, `features/customer/`) using `go_router`, `flutter_riverpod` (or `provider`), `http`/`dio`, `flutter_secure_storage`, `shared_preferences`, `connectivity_plus`.
- **UI & Design System** (strictly following `ui-ux-pro-max` rules):
  - **Palette**: Organic Biophilic Dairy theme — Deep Emerald (`#15803D`), Growth Green (`#22C55E`), Harvest Ochre/Amber (`#A16207` / `#D97706`), Crisp White (`#FFFFFF`) cards on Warm Tinted Canvas (`#F0FDF4` / `#F7F9F6`), Deep Slate Pine (`#0F172A` / `#14532D`) text, 1px subtle borders (`#BBF7D0` / `rgba(0,0,0,0.08)`). Full Light & Dark mode support.
  - **Icons**: `flutter_lucide` (no emojis as UI icons).
  - **Typography**: `google_fonts` (`Poppins` / `Plus Jakarta Sans` headers, `Inter` body, `Noto Sans Devanagari` for Hindi with `height: 1.45` minimum).
  - **Motion & Feedback**: `flutter_animate`, `skeletonizer` loading shimmers, `fl_chart` smoothed Bezier/area charts, `HapticFeedback.lightImpact()` on key actions, minimum 48x48dp touch targets.
- **Auth**:
  - Unified Login screen (Customer AMCU ID/Phone + Password, hidden/toggleable Admin mode, Remember Me, Forgot Password request modal).
- **Admin Features** (responsive layout: collapsible sidebar on Web/Desktop, drawer/bottom nav on mobile):
  - Dashboard (KPI cards, `fl_chart` weekly/monthly collection trend, top customers, recent entries, live refresh)
  - Customers (list, search, add/edit/delete, reset password, view summary/passbook)
  - Milk Entries (list, today stats, add/edit/delete manual entry, CSV/PDF export)
  - Payments & Advances (record/edit/delete payments & advances, customer balances)
  - AMCU Status (live SSE events, serial status, logs, simulate entry)
  - Reports (daily/customer passbook report, PDF export & print via `printing`)
  - Settings (dairy settings, rate cards CRUD, password reset requests)
- **Customer Features** (mobile-first bottom navigation):
  - Home Dashboard (today's collection, Fat/SNF quality cards, 7-day `fl_chart` trend, recent payments, auto-saved thermal milk slips, offline banner + cached fallback)
  - Passbook (balance summary, `All`/`Milk`/`Payments` filter, ledger list, PDF export & share)
  - Slip Manager (horizontal paging thermal-receipt milk slip cards in Hindi/English + PDF save/share)
  - Alerts (notifications list, mark read / mark all read, unread badge)
  - Profile & Settings (customer details, English/Hindi `en`/`hi` language switcher, Light/Dark/System theme switcher, News, About, Latest Payments, Logout)

---

## 4. Verification & Cutover
- `dart analyze` and `dart test` pass on `backend/`.
- `flutter analyze`, `flutter test`, `flutter build web`, and `flutter build apk --release` pass on the Flutter app.
- Remove old `frontend/`, `mobile/`, and Node `backend/` artifacts (root `package.json` / `.expo`) once verified.
