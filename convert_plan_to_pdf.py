"""Convert the MediMe testing plan markdown to PDF using reportlab."""
import re
from pathlib import Path
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib.units import cm
from reportlab.lib import colors
from reportlab.platypus import (
    SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle,
    HRFlowable, KeepTogether
)
from reportlab.lib.enums import TA_LEFT, TA_CENTER

INPUT = Path(r"C:\Users\moham\.claude\plans\you-are-acting-as-melodic-kazoo.md")
OUTPUT = Path(r"C:\Users\moham\.gemini\antigravity\scratch\medime\MediMe_Testing_Plan.pdf")

# ── colour palette ────────────────────────────────────────────────────────────
BLUE   = colors.HexColor("#1a73e8")
LBLUE  = colors.HexColor("#e8f0fe")
TEAL   = colors.HexColor("#00897b")
LTEAL  = colors.HexColor("#e0f2f1")
GREY   = colors.HexColor("#5f6368")
LGREY  = colors.HexColor("#f8f9fa")
DKGREY = colors.HexColor("#3c4043")
WHITE  = colors.white
BLACK  = colors.black
BORDER = colors.HexColor("#dadce0")

def make_styles():
    base = getSampleStyleSheet()

    def ps(name, **kw):
        return ParagraphStyle(name, **kw)

    return {
        "h1": ps("H1", fontSize=22, leading=28, textColor=BLUE,
                  fontName="Helvetica-Bold", spaceAfter=6, spaceBefore=18),
        "h2": ps("H2", fontSize=15, leading=20, textColor=TEAL,
                  fontName="Helvetica-Bold", spaceAfter=4, spaceBefore=14),
        "h3": ps("H3", fontSize=12, leading=16, textColor=DKGREY,
                  fontName="Helvetica-Bold", spaceAfter=3, spaceBefore=10),
        "body": ps("Body", fontSize=9.5, leading=14, textColor=DKGREY,
                    fontName="Helvetica", spaceAfter=4),
        "code": ps("Code", fontSize=8.5, leading=13, textColor=colors.HexColor("#c7254e"),
                    fontName="Courier", backColor=LGREY, spaceAfter=4,
                    leftIndent=6, rightIndent=6, borderPadding=4),
        "codeblock": ps("CodeBlock", fontSize=8, leading=12, textColor=colors.HexColor("#24292e"),
                         fontName="Courier", backColor=colors.HexColor("#f6f8fa"),
                         spaceAfter=6, spaceBefore=4,
                         leftIndent=10, rightIndent=10, borderPadding=6),
        "bullet": ps("Bullet", fontSize=9.5, leading=14, textColor=DKGREY,
                      fontName="Helvetica", leftIndent=16, bulletIndent=6,
                      spaceAfter=2),
        "caption": ps("Caption", fontSize=8, leading=11, textColor=GREY,
                       fontName="Helvetica-Oblique", spaceBefore=2, spaceAfter=6),
    }


def esc(text: str) -> str:
    """Escape XML special chars for reportlab Paragraph."""
    return (text.replace("&", "&amp;")
                .replace("<", "&lt;")
                .replace(">", "&gt;"))


def inline_fmt(text: str) -> str:
    """Convert inline markdown (bold, italic, backtick) to reportlab XML."""
    text = esc(text)
    # Bold+italic ***
    text = re.sub(r'\*\*\*(.+?)\*\*\*', r'<b><i>\1</i></b>', text)
    # Bold **
    text = re.sub(r'\*\*(.+?)\*\*', r'<b>\1</b>', text)
    # Italic *
    text = re.sub(r'\*(.+?)\*', r'<i>\1</i>', text)
    # Inline code `...`
    text = re.sub(r'`([^`]+)`',
                  r'<font name="Courier" color="#c7254e" backColor="#f6f8fa"> \1 </font>',
                  text)
    return text


# ── table helpers ─────────────────────────────────────────────────────────────
TBL_HDR = TableStyle([
    ("BACKGROUND",  (0, 0), (-1, 0), BLUE),
    ("TEXTCOLOR",   (0, 0), (-1, 0), WHITE),
    ("FONTNAME",    (0, 0), (-1, 0), "Helvetica-Bold"),
    ("FONTSIZE",    (0, 0), (-1, 0), 8.5),
    ("ALIGN",       (0, 0), (-1, 0), "CENTER"),
    ("TOPPADDING",  (0, 0), (-1, 0), 5),
    ("BOTTOMPADDING", (0, 0), (-1, 0), 5),
    ("GRID",        (0, 0), (-1, -1), 0.4, BORDER),
    ("FONTNAME",    (0, 1), (-1, -1), "Helvetica"),
    ("FONTSIZE",    (0, 1), (-1, -1), 8),
    ("ALIGN",       (0, 1), (-1, -1), "LEFT"),
    ("VALIGN",      (0, 0), (-1, -1), "MIDDLE"),
    ("TOPPADDING",  (0, 1), (-1, -1), 3),
    ("BOTTOMPADDING", (0, 1), (-1, -1), 3),
    ("LEFTPADDING", (0, 0), (-1, -1), 5),
    ("RIGHTPADDING", (0, 0), (-1, -1), 5),
    ("ROWBACKGROUNDS", (0, 1), (-1, -1), [WHITE, LGREY]),
])


def parse_table(lines: list[str], page_w: float) -> Table:
    rows = []
    for line in lines:
        if re.match(r"^\|[-| :]+\|$", line.strip()):
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        rows.append(cells)

    if not rows:
        return None

    ncols = max(len(r) for r in rows)
    # pad short rows
    rows = [r + [""] * (ncols - len(r)) for r in rows]

    usable = page_w - 3 * cm
    col_w = [usable / ncols] * ncols

    tbl_data = []
    for i, row in enumerate(rows):
        style = ParagraphStyle("TC", fontSize=8, leading=11,
                                fontName="Helvetica-Bold" if i == 0 else "Helvetica",
                                textColor=WHITE if i == 0 else DKGREY)
        tbl_data.append([Paragraph(inline_fmt(c), style) for c in row])

    tbl = Table(tbl_data, colWidths=col_w, repeatRows=1)
    tbl.setStyle(TBL_HDR)
    return tbl


# ── main parser ───────────────────────────────────────────────────────────────
def md_to_flowables(md_text: str, styles: dict, page_w: float):
    flowables = []
    lines = md_text.splitlines()
    i = 0

    while i < len(lines):
        line = lines[i]

        # fenced code block
        if line.strip().startswith("```"):
            i += 1
            code_lines = []
            while i < len(lines) and not lines[i].strip().startswith("```"):
                code_lines.append(esc(lines[i]))
                i += 1
            i += 1
            code_text = "<br/>".join(code_lines) if code_lines else "&nbsp;"
            flowables.append(Paragraph(code_text, styles["codeblock"]))
            flowables.append(Spacer(1, 4))
            continue

        # table
        if line.startswith("|"):
            tbl_lines = []
            while i < len(lines) and lines[i].startswith("|"):
                tbl_lines.append(lines[i])
                i += 1
            tbl = parse_table(tbl_lines, page_w)
            if tbl:
                flowables.append(tbl)
                flowables.append(Spacer(1, 6))
            continue

        # headings
        m = re.match(r"^(#{1,4})\s+(.*)", line)
        if m:
            level = len(m.group(1))
            text  = inline_fmt(m.group(2))
            if level == 1:
                flowables.append(HRFlowable(width="100%", thickness=2,
                                             color=BLUE, spaceAfter=4))
                flowables.append(Paragraph(text, styles["h1"]))
                flowables.append(HRFlowable(width="100%", thickness=1,
                                             color=LBLUE, spaceAfter=6))
            elif level == 2:
                flowables.append(Paragraph(text, styles["h2"]))
                flowables.append(HRFlowable(width="40%", thickness=1,
                                             color=LTEAL, spaceAfter=4))
            elif level == 3:
                flowables.append(Paragraph(text, styles["h3"]))
            else:
                flowables.append(Paragraph(f"<b>{text}</b>", styles["body"]))
            i += 1
            continue

        # horizontal rule
        if re.match(r"^[-*_]{3,}$", line.strip()):
            flowables.append(HRFlowable(width="100%", thickness=0.5,
                                         color=BORDER, spaceAfter=6))
            i += 1
            continue

        # bullet list
        m = re.match(r"^(\s*)[-*+]\s+(.*)", line)
        if m:
            indent = len(m.group(1))
            text   = inline_fmt(m.group(2))
            bullet_char = "•" if indent == 0 else "◦"
            p = Paragraph(f"{bullet_char}&nbsp;&nbsp;{text}",
                           ParagraphStyle("BL", parent=styles["bullet"],
                                          leftIndent=16 + indent * 8))
            flowables.append(p)
            i += 1
            continue

        # numbered list
        m = re.match(r"^(\s*)\d+[.)]\s+(.*)", line)
        if m:
            indent = len(m.group(1))
            text   = inline_fmt(m.group(2))
            num    = re.match(r"\d+", line.strip()).group()
            p = Paragraph(f"{num}.&nbsp;&nbsp;{text}",
                           ParagraphStyle("NL", parent=styles["bullet"],
                                          leftIndent=16 + indent * 8))
            flowables.append(p)
            i += 1
            continue

        # blank line
        if not line.strip():
            flowables.append(Spacer(1, 4))
            i += 1
            continue

        # normal paragraph
        flowables.append(Paragraph(inline_fmt(line), styles["body"]))
        i += 1

    return flowables


def build_pdf(input_path: Path, output_path: Path):
    md_text = input_path.read_text(encoding="utf-8")

    doc = SimpleDocTemplate(
        str(output_path),
        pagesize=A4,
        leftMargin=2.0 * cm,
        rightMargin=2.0 * cm,
        topMargin=2.2 * cm,
        bottomMargin=2.0 * cm,
        title="MediMe — Testing & Debugging Plan",
        author="MediMe Team",
    )

    styles = make_styles()
    page_w = A4[0]

    story = md_to_flowables(md_text, styles, page_w)

    doc.build(story)
    print(f"PDF written: {output_path}")
    print(f"Size: {output_path.stat().st_size / 1024:.1f} KB")


if __name__ == "__main__":
    build_pdf(INPUT, OUTPUT)
