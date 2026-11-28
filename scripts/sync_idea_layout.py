"""Shared Word layout for the Sync IDEA BPMN and Camunda series."""

from dataclasses import dataclass
from pathlib import Path
from uuid import NAMESPACE_URL, uuid5

from docx.enum.section import WD_ORIENT, WD_SECTION_START
from docx.enum.style import WD_STYLE_TYPE
from docx.enum.table import WD_CELL_VERTICAL_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.opc.constants import RELATIONSHIP_TYPE as RT
from docx.opc.packuri import PackURI
from docx.opc.part import Part
from docx.oxml import OxmlElement, parse_xml
from docx.oxml.ns import qn
from docx.shared import Mm, Pt, RGBColor
from lxml import etree


BRAND_MARK = Path(__file__).resolve().parents[1] / 'docs' / 'assets' / 'sync-idea-logo.png'
SERIES = 'BPMN & CAMUNDA ENGINEERING SERIES'
CONTENTS_ANCHOR = 'SeriesContents'
GREEN = RGBColor.from_string('236F55')
INK = RGBColor.from_string('43291F')
IVORY = RGBColor.from_string('FFFDF3')
CREAM = 'F3F0BB'
PAPER = 'FAF8E9'
EDGE = 'DBD4AD'
MINT = 'EAF2EA'


@dataclass(frozen=True)
class Edition:
    number: int | None
    title: str
    subtitle: str
    audience: str
    project: str
    status: str = ''
    title_size: int | None = None

    @property
    def label(self):
        return 'PART-XX' if self.number is None else f'PART-{self.number:02d}'


def oxml(tag, **attrs):
    element = OxmlElement(tag)
    for key, value in attrs.items():
        element.set(qn(key.replace('_', ':', 1)), str(value))
    return element


def table_borders(table, sides, color, size):
    borders = oxml('w:tblBorders')
    for side in sides:
        borders.append(oxml(f'w:{side}', w_val='single', w_sz=size, w_color=color))
    table._tbl.tblPr.insert_element_before(borders, 'w:shd', 'w:tblLayout', 'w:tblCellMar', 'w:tblLook')


def set_cell_surface(cell, width, fill, padding=None):
    cell.width = width
    props = cell._tc.get_or_add_tcPr()
    props.append(oxml('w:shd', w_fill=fill, w_val='clear'))
    if padding is not None:
        margins = oxml('w:tcMar')
        for side, value in zip(('top', 'left', 'bottom', 'right'), padding, strict=True):
            margins.append(oxml(f'w:{side}', w_w=value, w_type='dxa'))
        props.append(margins)


def hyperlink(paragraph, label, target, internal=False):
    if internal:
        link = oxml('w:hyperlink', w_anchor=target, w_history=1)
    else:
        rid = paragraph.part.relate_to(target, RT.HYPERLINK, is_external=True)
        link = oxml('w:hyperlink', r_id=rid, w_history=1)
    run = oxml('w:r')
    props = oxml('w:rPr')
    props.append(oxml('w:color', w_val=str(GREEN)))
    props.append(oxml('w:u', w_val='single'))
    run.append(props)
    word = oxml('w:t')
    word.text = label
    run.append(word)
    link.append(run)
    paragraph._p.append(link)


def configure_page(section, landscape=False):
    section.orientation = WD_ORIENT.LANDSCAPE if landscape else WD_ORIENT.PORTRAIT
    section.page_width = Mm(297 if landscape else 210)
    section.page_height = Mm(210 if landscape else 297)
    section.top_margin = Mm(15 if landscape else 18)
    section.bottom_margin = Mm(16 if landscape else 18)
    section.left_margin = section.right_margin = Mm(17)
    section.header_distance = Mm(6)
    section.footer_distance = Mm(6)


def _cell_text(cell, text, style='Normal', color=None, bold=False):
    p = cell.paragraphs[0]
    p.style = style
    p.paragraph_format.space_after = Pt(0)
    p.paragraph_format.space_before = Pt(0)
    run = p.add_run(text)
    run.bold = bold
    if color is not None:
        run.font.color.rgb = color
    return p


def add_title_page(doc, edition):
    section = doc.sections[-1]
    configure_page(section)
    width = section.page_width - section.left_margin - section.right_margin
    cover = doc.add_table(rows=4, cols=1)
    cover.autofit = False
    cover.columns[0].width = width
    cover._tbl.tblPr.insert_element_before(oxml('w:tblInd', w_w=460, w_type='dxa'), 'w:tblLook')
    for row, height, color in zip(cover.rows, (18, 102, 77, 24), (str(GREEN), CREAM, CREAM, PAPER), strict=True):
        row.height = Mm(height)
        row._tr.get_or_add_trPr().append(oxml('w:cantSplit'))
        cell = row.cells[0]
        set_cell_surface(cell, width, color, (70, 460, 70, 460))
        cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER

    band, art, body, imprint = [row.cells[0] for row in cover.rows]
    band_p = _cell_text(band, f'SYNC IDEA  /  {SERIES}', style='Header', color=IVORY, bold=True)
    band_p.runs[0].font.size = Pt(9)

    logo = art.paragraphs[0]
    logo.alignment = WD_ALIGN_PARAGRAPH.CENTER
    logo.paragraph_format.space_after = Pt(0)
    picture = logo.add_run().add_picture(str(BRAND_MARK), width=Mm(92))
    picture._inline.docPr.set('descr', 'Логотип Sync IDEA')

    kicker = _cell_text(body, edition.label, style='Header', color=GREEN, bold=True)
    kicker.paragraph_format.space_after = Pt(10)
    title = body.add_paragraph(edition.title, style='Title')
    title.paragraph_format.space_after = Pt(7)
    if edition.title_size is not None:
        title.runs[0].font.size = Pt(edition.title_size)
    deck = body.add_paragraph(edition.subtitle, style='Subtitle')
    deck.paragraph_format.space_after = Pt(0)
    deck.runs[0].italic = False

    details = _cell_text(imprint, f'{edition.audience}  /  {edition.project}', bold=True, color=INK)
    details.runs[0].font.size = Pt(10)
    if edition.status:
        status = imprint.add_paragraph(edition.status)
        status.paragraph_format.space_before = Pt(5)
        status.paragraph_format.space_after = Pt(0)
        status.runs[0].font.size = Pt(8.5)
        status.runs[0].font.color.rgb = GREEN


def _running_cells(container, content_width, badge_width, border):
    container.is_linked_to_previous = False
    empty = container.paragraphs[0]
    empty.paragraph_format.line_spacing = Pt(1)
    empty.paragraph_format.space_after = Pt(0)
    table = container.add_table(rows=1, cols=2, width=content_width)
    table._tbl.addnext(empty._p)
    table.autofit = False
    widths = (content_width - badge_width, badge_width)
    for column, width in zip(table.columns, widths, strict=True):
        column.width = width
    table_borders(table, (border,), EDGE, 6)
    table._tbl.tblPr.insert_element_before(oxml('w:tblInd', w_w=108, w_type='dxa'), 'w:tblBorders')
    left, right = table.rows[0].cells
    set_cell_surface(left, widths[0], 'FFFFFF', (58, 108, 58, 90))
    set_cell_surface(right, widths[1], CREAM if border == 'bottom' else str(GREEN), (58, 100, 58, 100))
    left.vertical_alignment = right.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
    return left, right


def start_reading_section(doc, edition, landscape=False):
    section = doc.add_section(WD_SECTION_START.NEW_PAGE)
    configure_page(section, landscape)
    section.different_first_page_header_footer = False
    width = section.page_width - section.left_margin - section.right_margin

    name, volume = _running_cells(section.header, width, Mm(27), 'bottom')
    left = _cell_text(name, 'SYNC IDEA', style='Header', color=GREEN, bold=True)
    run = left.add_run(f'   /   {SERIES}')
    run.bold = False
    right = _cell_text(volume, edition.label, style='Header', color=GREEN, bold=True)
    right.alignment = WD_ALIGN_PARAGRAPH.CENTER

    navigation, folio = _running_cells(section.footer, width, Mm(15), 'top')
    left = _cell_text(navigation, f'{edition.project}   /   ', style='Footer', color=INK)
    hyperlink(left, 'К содержанию', CONTENTS_ANCHOR, internal=True)
    right = _cell_text(folio, '', style='Series Folio')
    right.alignment = WD_ALIGN_PARAGRAPH.CENTER
    field = oxml('w:fldSimple', w_instr=' PAGE \\# "00" \\* MERGEFORMAT ')
    run = oxml('w:r')
    style = oxml('w:rPr')
    style.append(oxml('w:b'))
    style.append(oxml('w:color', w_val=str(IVORY)))
    run.append(style)
    text = oxml('w:t')
    text.text = '00'
    run.append(text)
    field.append(run)
    right._p.append(field)


def mark_contents(paragraph):
    paragraph._p.insert_element_before(oxml('w:bookmarkStart', w_id=999, w_name=CONTENTS_ANCHOR), 'w:r')
    paragraph._p.append(oxml('w:bookmarkEnd', w_id=999))


def font(style, name='DejaVu Sans', size=11, color=INK, bold=False):
    style.font.name = name
    style.font.size = Pt(size)
    style.font.color.rgb = color
    style.font.bold = bold
    fonts = style._element.get_or_add_rPr().rFonts
    for key in ['ascii', 'hAnsi', 'eastAsia', 'cs']:
        fonts.set(qn(f'w:{key}'), name)
    for key in ['asciiTheme', 'hAnsiTheme', 'eastAsiaTheme', 'cstheme']:
        fonts.attrib.pop(qn(f'w:{key}'), None)


def embed_fonts(doc, folder):
    font_table = doc.part.part_related_by(RT.FONT_TABLE)
    tree = parse_xml(font_table.blob)
    fonts = {
        'DejaVu Sans': {'embedRegular': 'DejaVuSans', 'embedBold': 'DejaVuSans-Bold',
                        'embedItalic': 'DejaVuSans-Oblique'},
        'DejaVu Sans Mono': {'embedRegular': 'DejaVuSansMono'},
    }
    for family, variants in fonts.items():
        element = oxml('w:font', w_name=family)
        for style, filename in variants.items():
            key = uuid5(NAMESPACE_URL, f'https://dejavu-fonts.github.io/2.37/{filename}')
            blob = bytearray((folder / 'ttf' / f'{filename}.ttf').read_bytes())
            for index, byte in enumerate(key.bytes[::-1] * 2):
                blob[index] ^= byte
            part = Part(PackURI(f'/word/fonts/{filename}.odttf'),
                        'application/vnd.openxmlformats-officedocument.obfuscatedFont', bytes(blob), doc.part.package)
            rid = font_table.relate_to(part, RT.FONT)
            element.append(oxml(f'w:{style}', r_id=rid, w_fontKey='{' + str(key).upper() + '}'))
        tree.append(element)
    font_table._blob = etree.tostring(tree, encoding='UTF-8', xml_declaration=True)
    doc.settings.element.append(oxml('w:embedTrueTypeFonts'))
    license_xml = etree.Element('fontLicense', family='DejaVu 2.37')
    license_xml.text = (folder / 'LICENSE').read_text(encoding='utf-8')
    part = Part(PackURI('/customXml/DejaVuLicense.xml'), 'application/xml', etree.tostring(license_xml), doc.part.package)
    doc.part.relate_to(part, RT.CUSTOM_XML)


def setup_styles(doc):
    doc.styles.add_style('Series Folio', WD_STYLE_TYPE.PARAGRAPH)
    config = [('Normal', 11, INK, False), ('Title', 41, RGBColor(0, 0, 0), True),
              ('Subtitle', 19, INK, False), ('Heading 1', 21, GREEN, True),
              ('Heading 2', 15, GREEN, True), ('Caption', 9, INK, False),
              ('Header', 8, GREEN, True), ('Footer', 8, GREEN, False), ('Series Folio', 8, IVORY, True)]
    for name, size, color, bold in config:
        style = doc.styles[name]
        font(style, size=size, color=color, bold=bold)
        style.paragraph_format.line_spacing = 1.12
    normal = doc.styles['Normal'].paragraph_format
    normal.space_after = Pt(8)
    normal.widow_control = True
    doc.styles['Normal']._element.get_or_add_rPr().append(oxml('w:lang', w_val='ru-RU'))
    for key in ('Heading 1', 'Heading 2'):
        heading = doc.styles[key].paragraph_format
        heading.space_before = Pt(5)
        heading.space_after = Pt(9)
        heading.keep_with_next = True
    doc.styles['Caption'].paragraph_format.space_after = Pt(11)
    doc.styles['Caption'].paragraph_format.space_before = Pt(4)
    doc.styles['Caption'].paragraph_format.left_indent = Mm(3)
    props = doc.styles['Title']._element.get_or_add_pPr()
    border = props.find(qn('w:pBdr'))
    if border is not None:
        props.remove(border)


def add_contents(doc, headings):
    heading = doc.add_paragraph('Содержание', style='Heading 2')
    heading.paragraph_format.space_after = Pt(18)
    mark_contents(heading)
    contents = doc.add_table(rows=0, cols=1)
    contents.autofit = False
    contents.columns[0].width = Mm(176)
    contents._tbl.tblPr.insert_element_before(oxml('w:tblInd', w_w=250, w_type='dxa'), 'w:tblLook')
    table_borders(contents, ('top', 'insideH', 'bottom'), EDGE, 5)
    for index, title in enumerate(headings, start=1):
        row = contents.add_row()
        row.height = Mm(13)
        cell = row.cells[0]
        cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
        set_cell_surface(cell, Mm(176), PAPER if index % 2 else 'FFFDF3', (110, 250, 110, 220))
        paragraph = cell.paragraphs[0]
        paragraph.paragraph_format.space_after = Pt(0)
        hyperlink(paragraph, title, f'SectionHeading{index}', internal=True)


def add_bookmarked_heading(doc, title, index):
    paragraph = doc.add_heading(title, level=1)
    paragraph._p.insert(1, oxml('w:bookmarkStart', w_id=index, w_name=f'SectionHeading{index}'))
    paragraph._p.append(oxml('w:bookmarkEnd', w_id=index))
