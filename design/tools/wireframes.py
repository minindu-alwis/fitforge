"""Low-fidelity wireframes (grey boxes) for the main FitForge screens, drawn before the UI was built."""
from pathlib import Path
from html import escape

OUT = Path(__file__).resolve().parent.parent / "wireframes"
OUT.mkdir(parents=True, exist_ok=True)
W, H = 380, 780
FONT = "Segoe UI, Helvetica, Arial, sans-serif"


class Phone:
    def __init__(self, title):
        self.p = []
        self.title = title
        self.p.append(f'<rect x="10" y="10" width="{W-20}" height="{H-20}" rx="34" fill="#fff" stroke="#333" stroke-width="3"/>')
        self.p.append(f'<rect x="150" y="22" width="80" height="8" rx="4" fill="#bbb"/>')

    def box(self, x, y, w, h, label="", fill="#E5E7EB", rx=8, stroke="#9CA3AF", size=12, bold=False, color="#374151", dash=False):
        d = ' stroke-dasharray="5 4"' if dash else ""
        self.p.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}" stroke="{stroke}"{d}/>')
        if label:
            for i, line in enumerate(label.split("\n")):
                n = len(label.split("\n"))
                yy = y + h / 2 + 4 + (i - (n - 1) / 2) * (size + 3)
                self.p.append(f'<text x="{x + w/2}" y="{yy}" font-family="{FONT}" font-size="{size}" font-weight="{"bold" if bold else "normal"}" fill="{color}" text-anchor="middle">{escape(line)}</text>')

    def text(self, x, y, s, size=13, bold=False, anchor="start", color="#111"):
        self.p.append(f'<text x="{x}" y="{y}" font-family="{FONT}" font-size="{size}" font-weight="{"bold" if bold else "normal"}" fill="{color}" text-anchor="{anchor}">{escape(s)}</text>')

    def line(self, x1, y1, x2, y2):
        self.p.append(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="#9CA3AF" stroke-width="2"/>')

    def circle(self, x, y, r, fill="#E5E7EB"):
        self.p.append(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" stroke="#9CA3AF"/>')

    def appbar(self, title, right=None):
        self.text(30, 72, title, 19, True)
        if right:
            self.box(W - 30 - len(right) * 8 - 16, 52, len(right) * 8 + 16, 28, right, "#F3F4F6", rx=14, size=11)

    def navbar(self, active):
        self.box(10, H - 84, W - 20, 64, "", "#F9FAFB", rx=0, stroke="#E5E7EB")
        labels = ["Today", "Plans", "AI", "History", "Library"]
        for i, l in enumerate(labels):
            x = 45 + i * 72
            self.circle(x, H - 62, 10, "#9CA3AF" if l == active else "#E5E7EB")
            self.text(x, H - 36, l, 10, l == active, "middle")

    def save(self, name):
        svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H+40}" viewBox="0 0 {W} {H+40}">'
               f'<rect width="100%" height="100%" fill="white"/>' + "".join(self.p) +
               f'<text x="{W/2}" y="{H+28}" font-family="{FONT}" font-size="14" font-weight="bold" fill="#111" text-anchor="middle">{escape(self.title)}</text></svg>')
        (OUT / f"{name}.svg").write_text(svg, encoding="utf-8")


def login():
    p = Phone("Wireframe 1 – Login")
    p.box(30, 90, 56, 56, "logo", rx=14)
    p.text(30, 190, "Welcome back", 22, True)
    p.box(30, 205, 260, 12, "", "#F3F4F6", stroke="#F3F4F6")
    p.box(30, 250, W - 60, 52, "Email", "#F3F4F6")
    p.box(30, 316, W - 60, 52, "Password               (show)", "#F3F4F6")
    p.box(30, 384, W - 60, 40, "error banner (server message)", "#FEE2E2", stroke="#FCA5A5", dash=True)
    p.box(30, 444, W - 60, 52, "LOG IN", "#9CA3AF", color="#fff", bold=True)
    p.box(30, 508, W - 60, 48, "Create an account", "#fff")
    p.text(W / 2, 600, "Server settings", 12, False, "middle", "#6B7280")
    p.save("01-login")


def dashboard():
    p = Phone("Wireframe 2 – Today (dashboard)")
    p.appbar("Good morning, Name", "Synced")
    p.box(30, 100, W - 60, 140, "UP NEXT · plan name\nDay name (big)\n5 exercises · 18 sets\n[ Start ]", "#D1D5DB", rx=18, size=13)
    p.text(30, 270, "This week", 15, True)
    p.box(30, 282, W - 60, 92, "", "#F3F4F6")
    p.text(44, 304, "2 of 3 workouts", 12, True)
    p.box(44, 314, W - 88, 8, "", "#D1D5DB", stroke="#D1D5DB")
    for i in range(7):
        p.circle(56 + i * 44, 350, 13, "#9CA3AF" if i in (0, 2) else "#E5E7EB")
    for i, l in enumerate(["Volume", "Sets", "Time", "Streak"]):
        x = 30 + (i % 2) * 165
        y = 388 + (i // 2) * 78
        p.box(x, y, 155, 68, f"{l}\n(big number)", "#F3F4F6", size=11)
    p.text(30, 562, "Muscles worked · last 7 days", 15, True)
    p.box(30, 574, W - 60, 110, "front / back body heat map\n(tap a muscle)", "#F3F4F6")
    p.navbar("Today")
    p.save("02-dashboard")


def plan_editor():
    p = Phone("Wireframe 3 – Plan editor")
    p.text(30, 72, "×   New plan", 18, True)
    p.box(W - 100, 52, 70, 30, "SAVE", "#9CA3AF", rx=10, color="#fff", bold=True)
    p.box(30, 100, W - 60, 50, "Plan name", "#F3F4F6")
    p.box(30, 162, W - 60, 50, "Goal ▾", "#F3F4F6")
    p.box(30, 224, W - 60, 40, "Notes (optional)", "#F3F4F6")
    p.box(30, 276, W - 60, 34, "Use as my active plan            ( o)", "#fff")
    p.text(30, 336, "Training days (2/7)", 14, True)
    p.text(W - 30, 336, "+ Add day", 12, False, "end")
    p.box(30, 348, W - 60, 220, "", "#F9FAFB")
    p.text(44, 372, "Day 1 · Push  ✎", 13, True)
    p.text(W - 44, 372, "↑ ↓ 🗑", 12, False, "end")
    for i in range(3):
        p.box(44, 386 + i * 48, W - 88, 40, f"≡  Exercise {i+1}   4 × 8–12 · rest 90s   ⊖", "#fff", size=11)
    p.text(44, 548, "+ Add exercises", 12, False)
    p.box(30, 580, W - 60, 120, "Day 2 …\n(red outline + message if a day has no exercises)", "#F9FAFB", dash=True, size=11)
    p.save("03-plan-editor")


def live_workout():
    p = Phone("Wireframe 4 – Live workout")
    p.text(30, 66, "×  Push day", 18, True)
    p.text(30, 86, "12:34 (elapsed)", 12)
    p.box(W - 100, 52, 70, 30, "FINISH", "#9CA3AF", rx=10, color="#fff", bold=True)
    p.box(30, 104, W - 60, 56, "Sets 3/12   ·   Volume 1,240 kg   ·   Exercises 4", "#F3F4F6", size=11)
    p.box(30, 172, W - 60, 230, "", "#F9FAFB")
    p.text(44, 196, "Bench Press              [Chest]", 13, True)
    p.text(44, 214, "Target 4 × 8–12 · rest 90s", 11)
    for i in range(4):
        done = i < 2
        y = 228 + i * 36
        p.circle(56, y + 14, 11, "#9CA3AF" if done else "#E5E7EB")
        p.text(76, y + 18, "last 60×10", 10)
        p.box(160, y, 60, 28, "kg", "#fff", size=11)
        p.text(232, y + 18, "×", 12)
        p.box(246, y, 50, 28, "reps", "#fff", size=11)
        p.circle(322, y + 14, 12, "#9CA3AF" if done else "#fff")
    p.text(44, 390, "+ Add set", 12)
    p.box(60, 430, W - 120, 220, "REST TIMER (bottom sheet)\n\n( ring 01:15 )\n\n[ +15 s ]  [ Skip ]", "#E5E7EB", rx=20, dash=True)
    p.box(W - 180, 680, 150, 44, "+ Add exercise", "#D1D5DB", rx=16)
    p.save("04-live-workout")


def ai_coach():
    p = Phone("Wireframe 5 – AI Coach")
    p.appbar("✦ AI Coach")
    p.box(30, 92, W - 60, 40, "offline banner (only when offline)", "#E5E7EB", dash=True, size=11)
    p.text(30, 158, "Goal", 14, True)
    for i, l in enumerate(["Strength", "Muscle", "Fat loss", "Endurance"]):
        p.box(30 + i * 82, 168, 76, 30, l, "#9CA3AF" if i == 1 else "#F3F4F6", rx=8, size=11, color="#fff" if i == 1 else "#374151")
    p.text(30, 226, "Experience", 14, True)
    p.box(30, 236, W - 60, 36, "Beginner | Intermediate | Advanced", "#F3F4F6", rx=18, size=11)
    p.text(30, 300, "Days per week: 3", 14, True)
    p.line(40, 318, W - 40, 318)
    p.circle(150, 318, 9, "#9CA3AF")
    p.text(30, 352, "Minutes per session: 45", 14, True)
    p.line(40, 370, W - 40, 370)
    p.circle(130, 370, 9, "#9CA3AF")
    p.text(30, 404, "Equipment", 14, True)
    for i, l in enumerate(["Barbell", "Dumbbell", "Machine", "Cable", "Bodyweight", "Band"]):
        p.box(30 + (i % 3) * 108, 414 + (i // 3) * 38, 100, 30, l, "#F3F4F6", rx=8, size=11)
    p.box(30, 500, W - 60, 46, "Focus (optional)", "#F3F4F6")
    p.box(30, 556, W - 60, 46, "Injuries / limits (optional)", "#F3F4F6")
    p.box(30, 616, W - 60, 50, "✦ GENERATE MY PLAN", "#9CA3AF", color="#fff", bold=True)
    p.navbar("AI")
    p.save("05-ai-coach")


def history():
    p = Phone("Wireframe 6 – History")
    p.appbar("History", "3 to sync")
    p.box(30, 96, W - 60, 46, "🔍 Search workouts", "#F3F4F6", rx=23)
    for i, l in enumerate(["All", "This week", "This month", "Pick dates"]):
        p.box(30 + i * 82, 154, 76, 30, l, "#9CA3AF" if i == 0 else "#F3F4F6", rx=8, size=11, color="#fff" if i == 0 else "#374151")
    p.text(30, 210, "12 workouts · 18.4 t lifted", 12)
    y = 228
    for day in ["Today", "Wednesday"]:
        p.text(30, y + 14, day, 13, True)
        y += 24
        for _ in range(2):
            p.box(30, y, W - 60, 76, "Upper A               effort 7\n18:00 · 55m · 12 sets · 3,450 kg\n[Chest] [Back] [Shoulders]", "#F3F4F6", size=11)
            y += 86
    p.text(W / 2, y + 10, "← swipe a card to delete (with confirm + Undo)", 11, False, "middle", "#6B7280")
    p.navbar("History")
    p.save("06-history")


if __name__ == "__main__":
    for f in (login, dashboard, plan_editor, live_workout, ai_coach, history):
        f()
    print("wireframes written")
