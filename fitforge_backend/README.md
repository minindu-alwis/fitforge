# FitForge API

REST backend for the FitForge Flutter app (CI6330 Mobile Application Development, Coursework 2).
Node.js + Express 5, MongoDB Atlas through Mongoose, JWT authentication, Zod validation, and an
AI workout-plan generator that calls Google Gemini from the server.

## Run locally

```bash
npm install
npm run dev:memory      # in-memory MongoDB, no setup needed -> http://localhost:3000
# or, with a real database:
cp .env.example .env    # fill in MONGODB_URI and JWT_SECRET (and GEMINI_API_KEY if you have one)
npm run dev
npm test                # 27 API and AI tests (node:test + supertest + mongodb-memory-server)
```

Without `GEMINI_API_KEY` the AI coach runs in **mock mode** (a rule-based generator), so the
app still works end to end.

## Endpoints (`/api/v1`)

| Method | Path | Purpose | Success |
|---|---|---|---|
| POST | `/auth/register` | Create account, returns JWT | 201 |
| POST | `/auth/login` | Log in, returns JWT | 200 |
| GET | `/auth/me` | Current user and profile | 200 |
| PUT | `/auth/me` | Update name / training profile | 200 |
| DELETE | `/auth/me` | Delete account and all data | 204 |
| GET | `/exercises?q=&muscle=&equipment=` | Built-in + custom exercises | 200 |
| GET / POST / PUT / DELETE | `/exercises[/:id]` | Custom exercise CRUD (built-ins are read-only, 403) | 200/201/204 |
| GET | `/plans?q=` | List plans | 200 |
| GET / POST / PUT / DELETE | `/plans[/:id]` | Plan CRUD | 200/201/204 |
| GET | `/sessions?from=&to=&limit=` | List workouts in a date range | 200 |
| GET / POST / PUT / DELETE | `/sessions[/:id]` | Workout CRUD | 200/201/204 |
| GET | `/sync?since=<serverTime>` | Everything changed since the cursor, including deletions | 200 |
| POST | `/ai/plan` | Draft a weekly plan with Gemini (not saved) | 200 |
| GET | `/health` | Health check (database + AI mode) | 200 |

Errors always use `{ "error": { "code", "message", "details?" } }`. Notable codes:
`VALIDATION_ERROR` (400, with per-field details), `UNAUTHORIZED` (401), `FORBIDDEN` (403),
`NOT_FOUND` (404), `CONFLICT` (409, with the newer server copy in `details.current`),
`RATE_LIMITED` (429), `AI_UNAVAILABLE` / `AI_BUSY` (503), `AI_BAD_RESPONSE` (502).

### Sync rules
* Ids are UUIDs created on the phone, so `PUT /plans/:id` creates or replaces (idempotent retries).
* Last write wins on the client's `updatedAt`; an older write gets **409** with the current copy.
* Deletes are soft (`deletedAt`), so other devices receive them through `GET /sync`.
* `syncedAt` is the server clock and is the pull cursor, so phone clock errors cannot hide changes.

## Deploy (Vercel + MongoDB Atlas)
The API runs on Vercel's free Hobby plan as one serverless function: `api/index.js` connects to
MongoDB once per instance and passes every request to the same Express app used locally, and
`vercel.json` routes all paths to it and allows 120 s per request (for the AI coach).

1. Create a free M0 cluster on MongoDB Atlas, a database user, and allow access from `0.0.0.0/0`
   (Vercel has no fixed outgoing IP addresses).
2. On Vercel, "Add New > Project", import the GitHub repository and set **Root Directory** to
   `fitforge_backend`. Framework preset: Other. No build command is needed.
3. Add the environment variables: `MONGODB_URI`, `JWT_SECRET` (a long random string),
   `JWT_EXPIRES_IN=30d`, and for the AI coach `GEMINI_API_KEY`, `GEMINI_MODEL` and
   `GEMINI_FALLBACK_MODELS` (see `.env.example`).
4. Deploy, then check `https://<project>.vercel.app/health` shows `"database":"connected"`.
