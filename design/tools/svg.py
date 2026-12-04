"""Tiny SVG helper used to draw the FitForge report diagrams with one consistent style."""
from html import escape

FONT = "Segoe UI, Helvetica, Arial, sans-serif"
INK = "#1F2937"
MUTED = "#6B7280"
LINE = "#9CA3AF"

PALETTE = {
    "ui": ("#FDE7DF", "#E8572A"),        # presentation
    "vm": ("#FFF1D6", "#D9822B"),        # view-models / state
    "repo": ("#E3F2E9", "#2E9D5B"),      # repositories / domain
    "data": ("#E1EDFA", "#2F7DD1"),      # local data
    "net": ("#EDE7FB", "#6C4CE0"),       # network / AI
    "server": ("#E6F4F1", "#16A085"),    # backend
    "db": ("#F1F5F9", "#475569"),        # databases
    "plain": ("#FFFFFF", "#9CA3AF"),
}


class Svg:
    def __init__(self, width, height, title=""):
        self.w, self.h = width, height
        self.parts = []
        self.title = title

    def rect(self, x, y, w, h, kind="plain", rx=10, dash=False, stroke_w=1.6, fill=None):
        f, s = PALETTE[kind]
        d = ' stroke-dasharray="6 4"' if dash else ""
        self.parts.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill or f}" stroke="{s}" stroke-width="{stroke_w}"{d}/>')

    def text(self, x, y, s, size=14, weight="normal", color=INK, anchor="middle", italic=False):
        style = ' font-style="italic"' if italic else ""
        self.parts.append(
            f'<text x="{x}" y="{y}" font-family="{FONT}" font-size="{size}" font-weight="{weight}" fill="{color}" '
            f'text-anchor="{anchor}"{style}>{escape(s)}</text>')

    def box(self, x, y, w, h, title, lines=(), kind="plain", title_size=15, line_size=12, dash=False, align="middle"):
        """A rounded box with a bold title and smaller lines underneath."""
        self.rect(x, y, w, h, kind, dash=dash)
        total = 20 + len(lines) * (line_size + 5)
        ty = y + (h - total) / 2 + 16
        tx = x + w / 2 if align == "middle" else x + 12
        self.text(tx, ty, title, title_size, "bold", anchor=align)
        for i, line in enumerate(lines):
            self.text(tx, ty + 8 + (i + 1) * (line_size + 5) - 4, line, line_size, color=MUTED if not line.startswith("•") else INK, anchor=align)

    def arrow(self, x1, y1, x2, y2, label=None, color=LINE, dash=False, both=False, label_dx=0, label_dy=-6, size=12):
        d = ' stroke-dasharray="6 4"' if dash else ""
        start = ' marker-start="url(#arrowS)"' if both else ""
        self.parts.append(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{color}" stroke-width="1.8" marker-end="url(#arrow)"{start}{d}/>')
        if label:
            self.text((x1 + x2) / 2 + label_dx, (y1 + y2) / 2 + label_dy, label, size, color=INK)

    def path(self, d, color=LINE, dash=False, arrow=True):
        da = ' stroke-dasharray="6 4"' if dash else ""
        m = ' marker-end="url(#arrow)"' if arrow else ""
        self.parts.append(f'<path d="{d}" fill="none" stroke="{color}" stroke-width="1.8"{m}{da}/>')

    def line(self, x1, y1, x2, y2, color=LINE, dash=False, width=1.4):
        d = ' stroke-dasharray="5 5"' if dash else ""
        self.parts.append(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{color}" stroke-width="{width}"{d}/>')

    def raw(self, s):
        self.parts.append(s)

    def save(self, path):
        head = (
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{self.w}" height="{self.h}" viewBox="0 0 {self.w} {self.h}">'
            '<defs>'
            '<marker id="arrow" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="8" markerHeight="8" orient="auto-start-reverse">'
            f'<path d="M0,0 L10,5 L0,10 z" fill="{LINE}"/></marker>'
            '<marker id="arrowS" viewBox="0 0 10 10" refX="1" refY="5" markerWidth="8" markerHeight="8" orient="auto-start-reverse">'
            f'<path d="M10,0 L0,5 L10,10 z" fill="{LINE}"/></marker>'
            '</defs>'
            f'<rect width="100%" height="100%" fill="white"/>'
        )
        if self.title:
            head += f'<text x="{self.w/2}" y="34" font-family="{FONT}" font-size="20" font-weight="bold" fill="{INK}" text-anchor="middle">{escape(self.title)}</text>'
        with open(path, "w", encoding="utf-8") as f:
            f.write(head + "".join(self.parts) + "</svg>")
