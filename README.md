# FitForge – AI Workout Planner and Offline Gym Log

CI6330 Mobile Application Development · Coursework 2 · Kingston University / ESOFT · Health and Fitness

FitForge is a Flutter app with a Node.js/Express REST API and MongoDB Atlas. An AI coach (Google
Gemini, called from the server) drafts a weekly gym plan from your goal and equipment; you edit
and save it, then log workouts with a rest timer, even with no signal. Everything is stored on the
phone first (SQLite + outbox) and synchronised with the server when a connection is available.

| Folder | What it contains |
|---|---|
| `fitforge_flutter/` | Flutter app (Dart): MVVM with Provider, sqflite, offline-first sync engine, custom widgets, tests |
| `fitforge_backend/` | REST API: Express 5, Mongoose, JWT, Zod, Gemini AI coach, 27 tests |
| `design/` | Diagram and wireframe generators, rendered PNGs, app screenshots |

## Quick start

```bash
# 1. API with an in-memory database (no accounts needed)
cd fitforge_backend
npm install
npm run dev:memory          # http://localhost:3000/health

# 2. App on an Android emulator, pointed at the local API
cd ../fitforge_flutter
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

## Tests

```bash
cd fitforge_backend && npm test          # 27 API + AI tests
cd fitforge_flutter && flutter test      # 29 unit, sync and widget tests
# end-to-end on a running emulator, with screenshots saved to fitforge_flutter/screenshots/
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/app_flow_test.dart \
  --dart-define=API_BASE_URL=http://10.0.2.2:3000
```

## Release build

```bash
cd fitforge_flutter
flutter build apk --release --dart-define=API_BASE_URL=https://<your-render-service>.onrender.com
```

Release signing reads `android/key.properties` (not committed). Without it the build uses the debug key.
See `fitforge_backend/README.md` for the API endpoints and deployment to Render + MongoDB Atlas.
