"""Draws the FitForge report diagrams as SVG into design/diagrams/."""
from pathlib import Path

from svg import Svg, MUTED, INK, PALETTE

OUT = Path(__file__).resolve().parent.parent / "diagrams"
OUT.mkdir(parents=True, exist_ok=True)


def architecture():
    s = Svg(1240, 1060, "FitForge architecture: Flutter MVVM client, Node/Express REST API, MongoDB Atlas, Gemini")
    # ---------------- client ----------------
    s.rect(30, 60, 640, 970, "plain", rx=16, dash=True)
    s.text(350, 88, "Flutter app (Dart) · lib/", 16, "bold")
    s.box(60, 105, 580, 120, "View layer  ·  features/*/view, core/widgets", [
        "Screens: Login, Register, Today, Plans, Plan detail, Plan editor, Live workout,",
        "History, Session detail, AI Coach, Exercise library, Profile & settings",
        "Custom widgets: RestTimerRing · MuscleHeatMap · SetLoggerRow · SyncStatusChip",
    ], "ui")
    s.arrow(350, 225, 350, 262, "context.watch / read (Provider)", label_dx=110, label_dy=6)
    s.box(60, 265, 580, 105, "ViewModel layer  ·  features/*/view_model", [
        "ChangeNotifier view-models (BaseViewModel: loading, error, guard, reloadOn)",
        "AuthViewModel · DashboardViewModel · PlanEditorViewModel · LiveWorkoutViewModel …",
    ], "vm")
    s.arrow(350, 370, 350, 405, "async calls", label_dx=50, label_dy=6)
    s.box(60, 408, 580, 105, "Repository layer  ·  features/*/data", [
        "PlanRepository · SessionRepository · ExerciseRepository (read SQLite, write via store)",
        "AuthRepository · AiCoachRepository (online-only calls)",
    ], "repo")
    s.arrow(200, 513, 200, 555)
    s.arrow(500, 513, 500, 555)
    s.box(60, 558, 280, 150, "SyncableStore", [
        "one SQLite transaction:",
        "• write the row",
        "• queue the change in outbox",
        "then notify + requestSync()",
    ], "data")
    s.box(360, 558, 280, 150, "SyncService", [
        "push outbox → PUT / DELETE",
        "pull GET /sync?since=cursor",
        "409 → keep newer server copy",
        "triggers: start, reconnect, edit, 3 min",
    ], "data")
    s.arrow(340, 633, 360, 633, both=True)
    s.box(60, 735, 280, 165, "AppDatabase (sqflite)", [
        "exercises · plans · sessions",
        "outbox (pending changes)",
        "meta (cursor, user, draft)",
        "source of truth for the UI",
        "changes stream → reloadOn",
    ], "db")
    s.arrow(200, 708, 200, 735)
    s.arrow(450, 708, 300, 760, dash=True)
    s.box(360, 735, 280, 165, "ApiClient (package:http)", [
        "base URL + JWT bearer header",
        "20 s timeout (100 s for AI)",
        "→ ApiException: offline, timeout,",
        "client 4xx, server 5xx, invalid JSON",
        "ConnectivityService (connectivity_plus)",
    ], "net")
    s.arrow(500, 708, 500, 735)
    s.box(60, 925, 580, 85, "Composition root  ·  app/dependencies.dart + app/app.dart", [
        "builds every service once, exposes them with MultiProvider; AuthGate → Login or HomeShell",
    ], "plain")

    # ---------------- network ----------------
    s.arrow(640, 818, 735, 818, "HTTPS · JSON", label_dy=-10)
    s.text(688, 845, "REST /api/v1", 12, color=MUTED)

    # ---------------- server ----------------
    s.rect(735, 60, 475, 760, "plain", rx=16, dash=True)
    s.text(972, 88, "FitForge API (Node.js · Express 5) · Vercel", 16, "bold")
    s.box(760, 105, 425, 95, "Middleware", ["helmet · cors · express.json · morgan · rate limit", "requireAuth (JWT) · validate (Zod)"], "server")
    s.arrow(972, 200, 972, 225)
    s.box(760, 228, 425, 95, "Routes → Controllers", ["auth · exercises · plans · sessions (generic CRUD)", "sync (pull) · ai (plan draft)"], "server")
    s.arrow(900, 323, 900, 350)
    s.arrow(1100, 323, 1100, 350)
    s.box(760, 352, 250, 120, "syncableRepository", ["put = upsert + last-write-wins", "remove = soft delete", "changesSince(syncedAt)"], "repo")
    s.box(1025, 352, 160, 120, "aiCoach service", ["prompt + library", "Zod-check reply", "map to exercise ids"], "net")
    s.arrow(885, 472, 885, 500)
    s.box(760, 502, 425, 85, "Mongoose models", ["User · Exercise · Plan (embedded days) · Session (embedded sets)"], "server")
    s.arrow(972, 587, 972, 640)
    s.box(760, 642, 425, 70, "errorHandler", ["every error → { error: { code, message, details } }"], "plain")
    s.arrow(1105, 472, 1105, 500, dash=True)

    s.box(820, 870, 300, 80, "MongoDB Atlas (M0)", ["users · exercises · plans · sessions"], "db")
    s.arrow(900, 712, 900, 870, "mongoose", label_dx=-35)
    s.box(820, 965, 300, 70, "Google Gemini API", ["generateContent · JSON mode · key on server only"], "net")
    s.path("M1185 412 C 1230 412, 1230 1000, 1120 1000", dash=True)
    return s


def sync_flow():
    s = Svg(1240, 1000, "Online / offline data synchronisation")
    lanes = [("User / UI", 110), ("Repository +\nSyncableStore", 330), ("SQLite\n(rows + outbox)", 550), ("SyncService", 770), ("REST API", 960), ("MongoDB", 1140)]
    for name, x in lanes:
        lines = name.split("\n")
        s.rect(x - 85, 55, 170, 54, "plain", rx=10)
        for i, l in enumerate(lines):
            s.text(x, 78 + i * 18 - (9 if len(lines) == 1 else 0) + (9 if len(lines) == 1 else 0), l, 14, "bold")
        s.line(x, 109, x, 975, dash=True)

    def msg(y, a, b, label, dash=False, color="#4B5563"):
        xa, xb = lanes[a][1], lanes[b][1]
        s.arrow(xa, y, xb + (-4 if xb > xa else 4), y, label, dash=dash, color=color, size=12)

    def band(y, h, text, kind):
        f, st = PALETTE[kind]
        s.raw(f'<rect x="20" y="{y}" width="1200" height="{h}" rx="8" fill="{f}" fill-opacity="0.55" stroke="{st}" stroke-width="1"/>')
        s.text(30, y + 18, text, 13, "bold", anchor="start")

    band(122, 230, "1  Offline edit (no connection, e.g. in the gym basement)", "vm")
    msg(165, 0, 1, "save plan / finish workout")
    msg(195, 1, 2, "BEGIN · INSERT OR REPLACE row")
    msg(222, 1, 2, "outbox: delete older entry for id, insert {op: put, payload}")
    msg(249, 1, 2, "COMMIT")
    msg(279, 2, 0, "changes stream → view-model reloads, UI updated instantly", dash=True)
    msg(306, 1, 3, "requestSync()  (debounced 0.8 s)")
    s.text(770, 336, "isOnline = false → state: offline, chip shows “Offline · 1”", 12, color=MUTED)

    band(362, 330, "2  Connection returns → PUSH outbox in order", "repo")
    s.text(770, 400, "connectivity_plus event → syncNow()", 12, color=MUTED)
    msg(432, 3, 4, "PUT /api/v1/plans/:id  {…, updatedAt}  (Bearer JWT)")
    msg(459, 4, 5, "findOne(_id) → compare updatedAt")
    s.text(1050, 489, "server copy older or missing:", 12, color=MUTED)
    msg(512, 4, 5, "replaceOne(upsert) · syncedAt = now")
    msg(539, 4, 3, "200 / 201 { item }", dash=True)
    msg(566, 3, 2, "outbox.complete(seq) · write server item", dash=True)
    s.text(1050, 596, "server copy newer (edited elsewhere):", 12, color=MUTED)
    msg(619, 4, 3, "409 CONFLICT { details.current }", dash=True, color="#C0392B")
    msg(646, 3, 2, "drop outbox entry · keep newer server copy (last write wins)", dash=True, color="#C0392B")
    s.text(770, 676, "network / 5xx error → markFailed, stop, keep order, retry later", 12, color=MUTED)

    band(702, 210, "3  PULL changes from other devices", "data")
    msg(745, 3, 4, "GET /api/v1/sync?since=<cursor>")
    msg(772, 4, 5, "find({ ownerId, syncedAt > since })  incl. deletedAt tombstones")
    msg(799, 4, 3, "200 { serverTime, exercises[], plans[], sessions[] }", dash=True)
    msg(826, 3, 2, "one transaction: upsert rows · delete tombstones · skip ids still in outbox")
    msg(853, 3, 2, "meta.sync_cursor = serverTime")
    msg(880, 2, 0, "changes stream → screens refresh; chip shows “Synced”", dash=True)
    s.text(620, 950, "Key rule: the phone writes to SQLite first and the server catches up later, so every CRUD screen works the same online and offline.", 13, "bold", color=INK)
    return s


def data_model():
    s = Svg(1240, 900, "Data model: MongoDB documents (server) and SQLite tables (phone)")

    def table(x, y, w, title, fields, kind):
        h = 38 + len(fields) * 21
        s.rect(x, y, w, h, kind, rx=8)
        s.raw(f'<rect x="{x}" y="{y}" width="{w}" height="32" rx="8" fill="#00000010"/>')
        s.text(x + w / 2, y + 22, title, 14, "bold")
        for i, (name, typ) in enumerate(fields):
            s.text(x + 12, y + 54 + i * 21, name, 12, "bold" if name.startswith("_id") or name.startswith("id") or name == "seq" else "normal", anchor="start")
            s.text(x + w - 12, y + 54 + i * 21, typ, 12, color=MUTED, anchor="end")
        return h

    s.text(330, 70, "MongoDB Atlas (fitforge database)", 16, "bold")
    table(30, 85, 290, "users", [("_id", "ObjectId"), ("email", "string, unique"), ("passwordHash", "bcrypt"), ("name", "string"),
                                 ("profile.goal", "enum"), ("profile.experience", "enum"), ("profile.weeklyTarget", "1–7"),
                                 ("profile.units", "kg | lb"), ("profile.equipment", "enum[]"), ("createdAt / updatedAt", "Date")], "server")
    table(340, 85, 290, "exercises", [("_id", "string (ex-… or UUID)"), ("ownerId", "user id | null=built-in"), ("name", "string ≤80"),
                                      ("muscle", "enum (12)"), ("equipment", "enum (8)"), ("instructions", "string"), ("isCustom", "bool"),
                                      ("updatedAt", "client clock (LWW)"), ("syncedAt", "server clock (cursor)"), ("deletedAt", "tombstone | null")], "server")
    table(30, 330, 290, "plans", [("_id", "UUID from phone"), ("ownerId", "user id"), ("name, goal, notes", "string / enum"), ("source", "manual | ai"),
                                  ("isActive", "bool"), ("days[]", "embedded"), ("  days.id, name, focus", "string"), ("  days.exercises[]", "embedded"),
                                  ("    exerciseId, sets", "ref, 1–10"), ("    repsMin/Max, rest", "int"), ("createdAt, updatedAt", "Date"), ("syncedAt, deletedAt", "Date")], "server")
    table(340, 330, 290, "sessions", [("_id", "UUID from phone"), ("ownerId", "user id"), ("title", "string ≤60"), ("planId, planDayId", "optional refs"),
                                      ("startedAt, endedAt", "Date"), ("effort", "1–10 | null"), ("notes", "string"), ("sets[]", "embedded"),
                                      ("  exerciseId, muscle", "ref, enum"), ("  reps, weightKg", "int, number"), ("  order, completed", "int, bool"),
                                      ("updatedAt, syncedAt, deletedAt", "Date")], "server")
    s.arrow(320, 160, 340, 160, both=False)
    s.text(475, 620, "plans.days.exercises.exerciseId and sessions.sets.exerciseId → exercises._id", 12, color=MUTED)
    s.text(475, 640, "every document has ownerId → users._id (except built-in exercises)", 12, color=MUTED)

    s.line(650, 70, 650, 880, dash=True)
    s.text(945, 70, "SQLite on the phone (fitforge.db)", 16, "bold")
    table(670, 85, 270, "exercises", [("id", "TEXT PK"), ("name", "TEXT"), ("muscle", "TEXT (index)"), ("equipment", "TEXT"), ("instructions", "TEXT"),
                                      ("is_custom", "INTEGER 0/1"), ("updated_at", "TEXT ISO-8601")], "data")
    table(955, 85, 270, "plans", [("id", "TEXT PK"), ("name, goal, notes", "TEXT"), ("source", "TEXT"), ("is_active", "INTEGER"),
                                  ("days_json", "TEXT (JSON)"), ("created_at", "TEXT"), ("updated_at", "TEXT")], "data")
    table(670, 300, 270, "sessions", [("id", "TEXT PK"), ("title", "TEXT"), ("plan_id, plan_day_id", "TEXT null"), ("started_at", "TEXT (index)"),
                                      ("ended_at", "TEXT null"), ("effort", "INTEGER null"), ("notes", "TEXT"), ("sets_json", "TEXT (JSON)"), ("updated_at", "TEXT")], "data")
    table(955, 300, 270, "outbox", [("seq", "INTEGER PK AUTOINC"), ("entity", "exercises|plans|sessions"), ("entity_id", "TEXT (index)"),
                                    ("op", "put | delete"), ("payload", "TEXT (JSON body)"), ("created_at", "TEXT"), ("attempts", "INTEGER"), ("last_error", "TEXT null")], "data")
    table(955, 540, 270, "meta", [("key", "TEXT PK"), ("value", "TEXT")], "data")
    s.text(1090, 650, "sync_cursor · last_synced_at", 12, color=MUTED)
    s.text(1090, 668, "cached_user · active_workout (draft)", 12, color=MUTED)
    s.text(945, 740, "Nested days/sets are stored as JSON columns because a plan or a workout", 12, color=INK)
    s.text(945, 758, "is always read and written as one unit, exactly like its MongoDB document.", 12, color=INK)
    s.text(945, 776, "The JWT is not in SQLite: it is kept in the Android Keystore / iOS Keychain.", 12, color=INK)
    return s


def navigation():
    s = Svg(1240, 760, "Navigation flow")
    s.box(40, 80, 200, 70, "Login", ["email + password"], "ui")
    s.box(40, 200, 200, 70, "Register", ["profile: goal, target"], "ui")
    s.arrow(140, 150, 140, 200, "Create account", label_dx=55)
    s.arrow(240, 115, 330, 120, "JWT stored", label_dy=-8)
    s.arrow(240, 235, 330, 160)
    s.text(140, 310, "AuthGate decides", 12, color=MUTED)
    s.text(140, 326, "(cached token → straight in)", 12, color=MUTED)

    s.rect(330, 70, 870, 120, "plain", rx=14, dash=True)
    s.text(765, 95, "HomeShell · NavigationBar (IndexedStack keeps each tab's state)", 14, "bold")
    tabs = [("Today", "dashboard"), ("Plans", "list + search"), ("AI Coach", "Gemini draft"), ("History", "filters"), ("Library", "exercises")]
    for i, (t, sub) in enumerate(tabs):
        s.box(345 + i * 170, 110, 155, 65, t, [sub], "vm")

    y = 300
    s.box(345, y, 155, 70, "Profile & settings", ["avatar on Today"], "repo")
    s.box(345, y + 110, 155, 70, "Live workout", ["full-screen"], "repo")
    s.box(515, y, 155, 70, "Plan detail", ["start a day"], "repo")
    s.box(515, y + 110, 155, 70, "Plan editor", ["full-screen dialog"], "repo")
    s.box(685, y + 110, 155, 70, "Review AI plan", ["= Plan editor"], "repo")
    s.box(855, y, 155, 70, "Session detail", ["view / edit"], "repo")
    s.box(1025, y, 155, 70, "Exercise form", ["bottom sheet"], "repo")
    s.box(600, y + 230, 240, 70, "Exercise picker", ["library in pick mode"], "repo")
    s.box(345, y + 230, 155, 70, "Rest timer", ["bottom sheet"], "repo")
    s.box(855, y + 230, 155, 70, "Sync details", ["bottom sheet"], "repo")

    s.arrow(420, 175, 420, 300)            # today -> profile
    s.path("M 400 175 C 300 260, 300 400, 345 445")  # today -> live
    s.arrow(590, 175, 590, 300)            # plans -> detail
    s.arrow(560, 175, 560, 410)            # plans -> editor
    s.arrow(515, 335, 500, 445)            # detail -> live
    s.arrow(760, 175, 760, 410)            # ai -> review
    s.arrow(930, 175, 930, 300)            # history -> detail
    s.arrow(1100, 175, 1100, 300)          # library -> form
    s.arrow(600, 480, 680, 530)            # editor -> picker
    s.arrow(420, 480, 420, 530)            # live -> rest
    s.path("M 460 480 C 520 560, 560 565, 600 565")   # live -> picker
    s.arrow(930, 370, 930, 530, "sync chip (any tab)", label_dx=65)
    s.text(620, 700, "Back / system back returns one level. Leaving the live workout asks to keep it (resume later) or discard;", 13)
    s.text(620, 722, "leaving an editor with unsaved changes asks for confirmation (PopScope).", 13)
    return s


def ai_sequence():
    s = Svg(1240, 640, "AI Coach: from answers to a saved plan")
    lanes = [("AI Coach screen", 120), ("ApiClient", 330), ("Express /ai/plan", 560), ("aiCoach service", 790), ("Gemini API", 1010), ("Plan editor", 1160)]
    for name, x in lanes:
        s.rect(x - 75, 55, 150, 40, "plain", rx=10)
        s.text(x, 80, name, 13, "bold")
        s.line(x, 95, x, 615, dash=True)

    def msg(y, a, b, label, dash=False, color="#4B5563"):
        xa, xb = lanes[a][1], lanes[b][1]
        s.arrow(xa, y, xb + (-4 if xb > xa else 4), y, label, dash=dash, color=color, size=12)

    s.text(120, 125, "online? equipment chosen?", 12, color=MUTED)
    msg(160, 0, 1, "generate(goal, days, minutes, equipment, focus, limits)")
    msg(190, 1, 2, "POST /api/v1/ai/plan  (JWT, 45 s timeout)")
    s.text(560, 215, "requireAuth · rate limit 15/h · Zod", 12, color=MUTED)
    msg(250, 2, 3, "generatePlan(input, user's exercise library)")
    msg(280, 3, 4, "generateContent: system rules + prompt listing allowed exercises (JSON mode)")
    msg(310, 4, 3, "candidates[0].content.parts[].text", dash=True)
    s.text(790, 340, "JSON.parse → Zod schema → map names to library ids", 12, color=MUTED)
    s.text(790, 356, "unknown names dropped with a warning", 12, color=MUTED)
    msg(385, 3, 2, "{ plan (not saved), meta: { mode, model, warnings } }", dash=True)
    msg(410, 2, 1, "200 JSON", dash=True)
    msg(435, 1, 0, "AiPlanDraft shown with days, warnings, ‘Gemini’ badge", dash=True)
    msg(470, 0, 5, "Review and save → user edits names, sets, reps, days")
    msg(500, 5, 0, "PlanRepository.save → SQLite + outbox → synced like any plan", dash=True)
    s.rect(380, 530, 520, 70, "net", rx=10)
    s.text(640, 556, "Errors: 429 → 503 AI_BUSY · timeout/network → 503 AI_UNAVAILABLE", 12)
    s.text(640, 576, "bad JSON/shape → 502 AI_BAD_RESPONSE · no key → mock mode (rule-based)", 12)
    return s


if __name__ == "__main__":
    for name, fn in [("architecture", architecture), ("sync-flow", sync_flow), ("data-model", data_model),
                     ("navigation-flow", navigation), ("ai-sequence", ai_sequence)]:
        fn().save(OUT / f"{name}.svg")
        print("wrote", name)

