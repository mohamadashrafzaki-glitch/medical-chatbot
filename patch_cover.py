"""
Rebuild title page to match university template + MediMe logo.
Layout:
  [SIM placeholder]          [Alex Uni placeholder]   ← top row
  (vertical space)
  [MediMe logo — centered]
  Faculty of Science, Alexandria University
  Software Industry and Multimedia (SIM)
  Supervised by: Dr Ahmed Mustafa
  [student table — Arabic names + IDs]
"""
from docx import Document
from docx.shared import Inches, Pt, RGBColor, Cm
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.oxml.ns import qn
from docx.oxml import OxmlElement

DOC   = r"C:\Users\moham\.gemini\antigravity\scratch\medime\Project 1.docx"
LOGO  = r"C:\Users\moham\.gemini\antigravity\scratch\medime\assets\branding\MediMe_logo.png"
SIM   = r"C:\Users\moham\Downloads\SIM Logo.jpg"
ALEXU = r"C:\Users\moham\Downloads\University-of-Alexandria.png"

TEAL_R  = RGBColor(0x0D, 0x94, 0x88)
DARK_R  = RGBColor(0x11, 0x18, 0x27)
GRAY_R  = RGBColor(0x6B, 0x72, 0x80)

doc = Document(DOC)
body = doc.element.body

# ── 1. Remove existing title page (all paragraphs before the first page break) ──
paras = body.findall(qn('w:p'))
page_break_idx = None
for i, p_el in enumerate(paras):
    # Look for <w:br w:type="page"/> inside this paragraph
    for br in p_el.findall('.//' + qn('w:br')):
        if br.get(qn('w:type')) == 'page':
            page_break_idx = i
            break
    if page_break_idx is not None:
        break

if page_break_idx is None:
    # fallback: remove first 12 paragraphs
    page_break_idx = 12

# Remove all body children (p or tbl) before the page-break paragraph
children = list(body)
pb_el = paras[page_break_idx]
pb_pos = children.index(pb_el)

for child in children[:pb_pos]:
    body.remove(child)

# ── helpers ─────────────────────────────────────────────────────────────────
def insert_before_pb(el):
    """Insert element just before the page-break paragraph."""
    pb = body.find('.//' + qn('w:br') + '/..') or body.findall(qn('w:p'))[0]
    # Find actual page break para in body children
    for i, child in enumerate(list(body)):
        if child.tag == qn('w:p'):
            for br in child.findall('.//' + qn('w:br')):
                if br.get(qn('w:type')) == 'page':
                    body.insert(i, el)
                    return
    body.insert(0, el)

def new_para(text='', bold=False, size=11, align=WD_ALIGN_PARAGRAPH.LEFT,
             color=None, italic=False, rtl=False):
    from docx.text.paragraph import Paragraph
    p = OxmlElement('w:p')
    pPr = OxmlElement('w:pPr')
    # alignment
    jc = OxmlElement('w:jc')
    jc_map = {WD_ALIGN_PARAGRAPH.CENTER:'center',
               WD_ALIGN_PARAGRAPH.LEFT:'left',
               WD_ALIGN_PARAGRAPH.RIGHT:'right'}
    jc.set(qn('w:val'), jc_map.get(align, 'left'))
    pPr.append(jc)
    # spacing
    sp = OxmlElement('w:spacing')
    sp.set(qn('w:before'), '0')
    sp.set(qn('w:after'),  '80')
    pPr.append(sp)
    if rtl:
        bidi = OxmlElement('w:bidi')
        pPr.append(bidi)
    p.append(pPr)
    if text:
        r = OxmlElement('w:r')
        rPr = OxmlElement('w:rPr')
        sz = OxmlElement('w:sz')
        sz.set(qn('w:val'), str(int(size * 2)))
        szCs = OxmlElement('w:szCs')
        szCs.set(qn('w:val'), str(int(size * 2)))
        rPr.append(sz); rPr.append(szCs)
        if bold:
            rPr.append(OxmlElement('w:b'))
            rPr.append(OxmlElement('w:bCs'))
        if italic:
            rPr.append(OxmlElement('w:i'))
        if color:
            cl = OxmlElement('w:color')
            cl.set(qn('w:val'), f'{color.rgb[0]:02X}{color.rgb[1]:02X}{color.rgb[2]:02X}'
                   if hasattr(color, 'rgb') else color)
            rPr.append(cl)
        if rtl:
            rtl_el = OxmlElement('w:rtl')
            rPr.append(rtl_el)
        r.append(rPr)
        t = OxmlElement('w:t')
        t.text = text
        t.set('{http://www.w3.org/XML/1998/namespace}space', 'preserve')
        r.append(t)
        p.append(r)
    return p

def para_with_image(img_path, width_in):
    """Return a <w:p> element containing an inline image."""
    from docx.oxml.ns import nsmap
    import zipfile, os
    # Use a temp doc to get the relationship machinery
    tmp = Document()
    p = tmp.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    pPr = p._p.get_or_add_pPr()
    jc = OxmlElement('w:jc'); jc.set(qn('w:val'), 'center')
    pPr.append(jc)
    run = p.add_run()
    run.add_picture(img_path, width=Inches(width_in))
    # transplant the picture run's XML drawing into a fresh para
    drawing_el = p._p.findall('.//' + qn('w:drawing'))[0]
    new_p = OxmlElement('w:p')
    new_pPr = OxmlElement('w:pPr')
    jc2 = OxmlElement('w:jc'); jc2.set(qn('w:val'), 'center')
    new_pPr.append(jc2)
    new_p.append(new_pPr)
    # We'll add the image the proper way: add to doc, get its run
    return tmp, p._p   # return temp doc (keeps rels alive) + the para XML

def blank(after=120):
    p = OxmlElement('w:p')
    pPr = OxmlElement('w:pPr')
    sp = OxmlElement('w:spacing')
    sp.set(qn('w:before'), '0')
    sp.set(qn('w:after'), str(after))
    pPr.append(sp)
    p.append(pPr)
    return p

# ── 2. Build the title page using a fresh temp Document ───────────────────
# Strategy: build in a temp doc, then copy body children into main doc
tmp = Document()
for sec in tmp.sections:
    sec.page_width  = Cm(21)
    sec.page_height = Cm(29.7)
    sec.top_margin    = Cm(2.0)
    sec.bottom_margin = Cm(2.0)
    sec.left_margin   = Cm(2.0)
    sec.right_margin  = Cm(2.0)

def set_cell_bg(cell, hex_col):
    tc = cell._tc; pr = tc.get_or_add_tcPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), hex_col)
    pr.append(shd)

# ── 2a. Top header: SIM logo (left) | spacer | Alex Uni logo (right) ──────
hdr_tbl = tmp.add_table(rows=1, cols=3)
hdr_tbl.alignment = WD_TABLE_ALIGNMENT.CENTER
# Remove all borders on the header table
from docx.oxml import OxmlElement as OE
tblPr = hdr_tbl._tbl.tblPr
tblBorders = OE('w:tblBorders')
for side in ['top','left','bottom','right','insideH','insideV']:
    el = OE(f'w:{side}')
    el.set(qn('w:val'), 'none')
    el.set(qn('w:sz'), '0')
    tblBorders.append(el)
tblPr.append(tblBorders)

# Column widths: 4cm | stretch | 5cm
hdr_tbl.columns[0].width = Cm(4.5)
hdr_tbl.columns[1].width = Cm(8.0)
hdr_tbl.columns[2].width = Cm(5.5)

# Left cell: SIM logo
left_cell = hdr_tbl.cell(0, 0)
left_cell.text = ''
p_sim = left_cell.paragraphs[0]
p_sim.alignment = WD_ALIGN_PARAGRAPH.LEFT
p_sim.add_run().add_picture(SIM, height=Inches(1.0))

# Middle cell: empty
mid_cell = hdr_tbl.cell(0, 1)
mid_cell.text = ''

# Right cell: Alexandria University logo
right_cell = hdr_tbl.cell(0, 2)
right_cell.text = ''
p_au = right_cell.paragraphs[0]
p_au.alignment = WD_ALIGN_PARAGRAPH.RIGHT
p_au.add_run().add_picture(ALEXU, height=Inches(1.0))

# ── 2b. Vertical spacers ───────────────────────────────────────────────────
for _ in range(10):
    p = tmp.add_paragraph()
    p.paragraph_format.space_before = Pt(0)
    p.paragraph_format.space_after  = Pt(6)

# ── 2c. MediMe logo centered ───────────────────────────────────────────────
lp = tmp.add_paragraph()
lp.alignment = WD_ALIGN_PARAGRAPH.CENTER
lp.add_run().add_picture(LOGO, width=Inches(2.8))

# Blank
tmp.add_paragraph()
tmp.add_paragraph()

# ── 2d. University name ────────────────────────────────────────────────────
p_fac = tmp.add_paragraph()
p_fac.alignment = WD_ALIGN_PARAGRAPH.CENTER
r_fac = p_fac.add_run('Faculty of Science, Alexandria University')
r_fac.font.size = Pt(20)
r_fac.font.bold = True
r_fac.font.color.rgb = DARK_R
p_fac.paragraph_format.space_after = Pt(6)

p_dept = tmp.add_paragraph()
p_dept.alignment = WD_ALIGN_PARAGRAPH.CENTER
r_dept = p_dept.add_run('Software Industry and Multimedia (SIM)')
r_dept.font.size = Pt(14)
r_dept.font.color.rgb = TEAL_R
p_dept.paragraph_format.space_after = Pt(6)

p_sup = tmp.add_paragraph()
p_sup.alignment = WD_ALIGN_PARAGRAPH.CENTER
r_sup = p_sup.add_run('Supervised by: Dr Ahmed Mustafa')
r_sup.font.size = Pt(13)
r_sup.font.bold = True
r_sup.font.color.rgb = DARK_R
p_sup.paragraph_format.space_after = Pt(14)

# ── 2e. Student table ──────────────────────────────────────────────────────
students = [
    ('محمد احمد محمد موسى عبد الهادي', '223117'),
    ('محمد اشرف محمد سعيد زكي', '223120'),
    ('يوسف اشرف عبد الرازق', '230231903'),
    ('يوسف عواد مسعود حنا تكا', '223176'),
]

tbl = tmp.add_table(rows=len(students)+1, cols=2)
tbl.style = 'Table Grid'
tbl.alignment = WD_TABLE_ALIGNMENT.CENTER

# Header
hdr_cells = tbl.rows[0].cells
for cell in hdr_cells:
    set_cell_bg(cell, 'F0F4F8')

# Right col header: الرقم الجامعي
hdr_cells[0].text = 'الرقم الجامعي'
p0 = hdr_cells[0].paragraphs[0]
p0.alignment = WD_ALIGN_PARAGRAPH.CENTER
for r in p0.runs:
    r.font.bold = True; r.font.size = Pt(11)
    pPr = p0._p.get_or_add_pPr()
    bidi = OxmlElement('w:bidi'); pPr.append(bidi)

# Left col header: اسم الطالب
hdr_cells[1].text = 'اسم الطالب'
p1 = hdr_cells[1].paragraphs[0]
p1.alignment = WD_ALIGN_PARAGRAPH.CENTER
for r in p1.runs:
    r.font.bold = True; r.font.size = Pt(11)
    pPr = p1._p.get_or_add_pPr()
    bidi = OxmlElement('w:bidi'); pPr.append(bidi)

# Column widths: ID (narrow) | Name (wide)
tbl.cell(0,0).width = Cm(5)
tbl.cell(0,1).width = Cm(11)

# Data rows
for i, (name, sid) in enumerate(students):
    row = tbl.rows[i+1]
    bg = 'FFFFFF' if i % 2 == 0 else 'F9FAFB'

    # ID cell (left in visual, index 0)
    id_cell = row.cells[0]
    id_cell.text = sid
    pid = id_cell.paragraphs[0]
    pid.alignment = WD_ALIGN_PARAGRAPH.CENTER
    for r in pid.runs: r.font.size = Pt(11)
    set_cell_bg(id_cell, bg)

    # Name cell (right in visual, index 1)
    nm_cell = row.cells[1]
    nm_cell.text = name
    pnm = nm_cell.paragraphs[0]
    pnm.alignment = WD_ALIGN_PARAGRAPH.CENTER
    for r in pnm.runs: r.font.size = Pt(11)
    pPr = pnm._p.get_or_add_pPr()
    bidi = OxmlElement('w:bidi'); pPr.append(bidi)
    rtl_el = OxmlElement('w:jc')
    rtl_el.set(qn('w:val'), 'center')
    # ensure runs have rtl
    for r in pnm.runs:
        rPr = r._r.get_or_add_rPr()
        rtl_r = OxmlElement('w:rtl'); rPr.append(rtl_r)
    set_cell_bg(nm_cell, bg)

# ── 3. Transplant tmp body children into main doc (before the page break) ──
# Find page-break position in main doc body
main_children = list(doc.element.body)
pb_pos = None
for i, child in enumerate(main_children):
    if child.tag == qn('w:p'):
        for br in child.findall('.//' + qn('w:br')):
            if br.get(qn('w:type')) == 'page':
                pb_pos = i
                break
    if pb_pos is not None:
        break

if pb_pos is None:
    pb_pos = 0

# Get tmp body children (exclude the final empty para Word adds)
tmp_children = list(tmp.element.body)
# Filter out sectPr
tmp_children = [c for c in tmp_children if c.tag != qn('w:sectPr')]

# Copy image relationships from tmp to main doc
import copy
for rId, rel in tmp.part._rels.items():
    if 'image' in rel.reltype:
        # Add relationship to main doc part
        main_rId = doc.part.relate_to(rel.target_part, rel.reltype)
        # Update all r:embed references in the copied XML
        for child in tmp_children:
            for blip in child.findall('.//' + qn('a:blip')):
                old = blip.get(qn('r:embed'))
                if old == rId:
                    blip.set(qn('r:embed'), main_rId)
            pass  # blip handled above

# Deep copy and insert tmp children before page break
for j, elem in enumerate(tmp_children):
    doc.element.body.insert(pb_pos + j, copy.deepcopy(elem))

TMP_OUT = DOC.replace('.docx', '_new.docx')
doc.save(TMP_OUT)
print(f"Saved to: {TMP_OUT}")
print("Close Project 1.docx in Word, then rename _new.docx to replace it.")
