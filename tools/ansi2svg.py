#!/usr/bin/env python3
"""Convert ANSI-coloured terminal text into a self-contained SVG "screenshot".

Used to render the lab's real coloured output for the README without needing a
screen capture:

    STACKFLOW_COLOR=1 ./bin/stackflow_lab < input | \
        python tools/ansi2svg.py --title "StackFlow Security Lab" -o docs/demo.svg

Only the small set of SGR codes the lab emits is handled (reset, bold, dim,
bright fg colours 90-96).
"""
import argparse
import html
import re
import sys

SGR = re.compile(r"\x1b\[([0-9;]*)m")
COLORS = {
    "90": "#768390", "91": "#ff7b72", "92": "#56d364",
    "93": "#e3b341", "94": "#6cb6ff", "96": "#56d4dd",
}
FONT = "ui-monospace, 'Cascadia Code', 'DejaVu Sans Mono', Menlo, Consolas, monospace"
FONT_SIZE = 15
CHAR_W = 9.0
LINE_H = 20.0
PAD = 18.0
TITLE_H = 34.0
DEFAULT_FG = "#cdd9e5"
BG = "#0d1117"
TITLE_BG = "#161b22"


def tokenize(line):
    """Yield (text, fg, bold, dim) runs for one line, tracking SGR state."""
    fg, bold, dim = None, False, False
    pos = 0
    for m in SGR.finditer(line):
        if m.start() > pos:
            yield line[pos:m.start()], fg, bold, dim
        for code in (m.group(1) or "0").split(";"):
            if code in ("", "0"):
                fg, bold, dim = None, False, False
            elif code == "1":
                bold = True
            elif code == "2":
                dim = True
            elif code == "22":
                bold = dim = False
            elif code in COLORS:
                fg = COLORS[code]
        pos = m.end()
    if pos < len(line):
        yield line[pos:], fg, bold, dim


def visible_len(line):
    return len(SGR.sub("", line))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("-o", "--out", default="-")
    ap.add_argument("--title", default="stackflow")
    ap.add_argument("infile", nargs="?", default="-")
    args = ap.parse_args()

    data = sys.stdin.read() if args.infile == "-" else open(args.infile, encoding="utf-8").read()
    lines = data.replace("\r\n", "\n").rstrip("\n").split("\n")

    cols = max((visible_len(l) for l in lines), default=1)
    width = PAD * 2 + cols * CHAR_W
    height = TITLE_H + PAD + len(lines) * LINE_H + PAD

    out = []
    out.append(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width:.0f}" '
        f'height="{height:.0f}" viewBox="0 0 {width:.0f} {height:.0f}" '
        f'font-family="{FONT}" font-size="{FONT_SIZE}">'
    )
    out.append(f'<rect width="{width:.0f}" height="{height:.0f}" rx="8" fill="{BG}"/>')
    out.append(f'<rect width="{width:.0f}" height="{TITLE_H:.0f}" rx="8" fill="{TITLE_BG}"/>')
    out.append(f'<rect y="{TITLE_H-8:.0f}" width="{width:.0f}" height="8" fill="{TITLE_BG}"/>')
    for i, (c) in enumerate(("#ff5f56", "#ffbd2e", "#27c93f")):
        out.append(f'<circle cx="{18+i*18}" cy="{TITLE_H/2:.0f}" r="6" fill="{c}"/>')
    out.append(
        f'<text x="{width/2:.0f}" y="{TITLE_H/2+4:.0f}" text-anchor="middle" '
        f'fill="#768390" font-size="12">{html.escape(args.title)}</text>'
    )

    y = TITLE_H + PAD + FONT_SIZE
    for line in lines:
        spans = []
        for text, fg, bold, dim in tokenize(line):
            if not text:
                continue
            esc = html.escape(text)
            attrs = f'fill="{fg or DEFAULT_FG}"'
            if bold:
                attrs += ' font-weight="700"'
            if dim:
                attrs += ' opacity="0.55"'
            spans.append(f"<tspan {attrs}>{esc}</tspan>")
        out.append(
            f'<text x="{PAD:.0f}" y="{y:.0f}" xml:space="preserve">{"".join(spans)}</text>'
        )
        y += LINE_H
    out.append("</svg>")

    svg = "\n".join(out) + "\n"
    if args.out == "-":
        sys.stdout.write(svg)
    else:
        open(args.out, "w", encoding="utf-8").write(svg)
        sys.stderr.write(f"wrote {args.out} ({width:.0f}x{height:.0f}, {len(lines)} lines)\n")


if __name__ == "__main__":
    main()
