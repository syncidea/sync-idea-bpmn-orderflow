"""Build an editable Sync IDEA guide from Markdown and rendered BPMN figures."""

import argparse
from io import BytesIO
import json
from os.path import relpath
from pathlib import Path
import re
from zipfile import ZipFile

from docx import Document
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.shared import Emu, Mm, Pt, RGBColor
from lxml import etree
from PIL import Image

from sync_idea_layout import (
    CREAM, EDGE, GREEN, INK, MINT, PAPER, Edition, add_bookmarked_heading,
    add_contents, add_title_page, embed_fonts, hyperlink, oxml, set_cell_surface,
    setup_styles, start_reading_section, table_borders,
)


ROOT = Path(__file__).resolve().parents[1]
GUIDE = ROOT / 'docs' / 'part-01' / 'guide.md'
CALLOUTS = {
    '**Твой ход.**': (PAPER, str(GREEN)),
    '**Найди ошибку.**': (CREAM, str(INK)),
    '**Вопрос на ревью.**': (PAPER, str(GREEN)),
    '**Под капотом.**': (MINT, str(GREEN)),
    '**На собеседовании.**': (MINT, str(GREEN)),
}
INLINE = re.compile(r'\[([^\]]+)\]\(([^)]+)\)|`([^`]+)`|\*\*([^*]+)\*\*|\*([^*]+)\*')
FIGURE = re.compile(r'!\[([^\]]+)]\(([^)]+)\)')
REGIONS = {'payment': (535, 0, 1680, 525), 'stock': (0, 55, 674, 414)}
CROP_EDGES = {'payment': [(0, 0, 29, 170), (0, 187, 29, 248)], 'stock': [(665, 226, 674, 359)]}


def paragraph_panel(paragraph, fill, sides, color, size=8, gap=4):
    props = paragraph._p.get_or_add_pPr()
    borders = oxml('w:pBdr')
    for side in sides:
        borders.append(oxml(f'w:{side}', w_val='single', w_sz=size, w_space=gap, w_color=color))
    props.insert_element_before(borders, 'w:shd', 'w:tabs', 'w:spacing', 'w:ind', 'w:jc')
    if fill:
        props.insert_element_before(oxml('w:shd', w_fill=fill, w_val='clear'), 'w:tabs', 'w:spacing', 'w:ind', 'w:jc')


def inline(paragraph, text, output, guide):
    cursor = 0
    for match in INLINE.finditer(text):
        paragraph.add_run(text[cursor:match.start()])
        label, target, code, bold, italic = match.groups()
        if label is not None:
            if not target.startswith(('https://', 'http://')):
                file = (guide.parent / target).resolve()
                relative = Path(relpath(file, output.parent)).as_posix()
                if file.suffix == '.bpmn':
                    label = file.name
                target = relative
            hyperlink(paragraph, label, target)
        elif code is not None:
            run = paragraph.add_run(code)
            run.font.name = 'DejaVu Sans Mono'
            run.font.size = Pt(9.3)
        else:
            run = paragraph.add_run(bold or italic)
            run.bold = bold is not None
            run.italic = italic is not None
        cursor = match.end()
    paragraph.add_run(text[cursor:])


def add_table(doc, raw, output, guide):
    rows = [line.strip('|').split('|') for line in raw]
    body = [rows[0], *rows[2:]]
    table = doc.add_table(rows=0, cols=len(rows[0]))
    table.autofit = False
    section = doc.sections[-1]
    available = section.page_width - section.left_margin - section.right_margin
    weights = {'ID': (0.12, 0.56, 0.32), 'Вход': (0.17, 0.47, 0.36),
               'Изменение': (0.55, 0.45), 'Заказ': (0.24, 0.29, 0.47),
               'Момент': (0.29, 0.18, 0.53), 'Причина активации': (0.30, 0.16, 0.54)}
    widths = [Emu(int(available * share)) for share in weights[rows[0][0].strip()]]
    for column, width in zip(table.columns, widths, strict=True):
        column.width = width
    table_borders(table, ('top', 'left', 'bottom', 'right', 'insideH', 'insideV'), EDGE, 5)
    table._tbl.tblPr.append(oxml('w:tblInd', w_w=108, w_type='dxa'))
    for index, values in enumerate(body):
        row = table.add_row()
        row._tr.get_or_add_trPr().append(oxml('w:cantSplit'))
        if index == 0:
            row._tr.get_or_add_trPr().append(oxml('w:tblHeader'))
        for cell, value, width in zip(row.cells, values, widths, strict=True):
            fill = str(GREEN) if index == 0 else (PAPER if index % 2 == 0 else 'FFFFFF')
            set_cell_surface(cell, width, fill)
            paragraph = cell.paragraphs[0]
            paragraph.paragraph_format.space_before = Pt(4)
            paragraph.paragraph_format.space_after = Pt(4)
            inline(paragraph, value.strip(), output, guide)
            if index == 0:
                for run in paragraph.runs:
                    run.bold = True
                    run.font.color.rgb = RGBColor.from_string('FFFDF3')


def add_figure(doc, label, uri, figures, landscape):
    file, _, region = uri.partition('#')
    image_path = figures / (Path(file).stem + '.png')
    with Image.open(image_path) as image:
        if region:
            crop = tuple(3 * edge for edge in REGIONS[region])
            clipped = image.crop(crop)
            for edge in CROP_EDGES[region]:
                clipped.paste('white', tuple(3 * coordinate for coordinate in edge))
        else:
            clipped = image.copy()
    image_data = BytesIO()
    clipped.save(image_data, format='PNG')
    image_data.seek(0)
    paragraph = doc.add_paragraph()
    paragraph.alignment = WD_ALIGN_PARAGRAPH.CENTER
    paragraph.paragraph_format.keep_with_next = True
    paragraph.paragraph_format.space_after = Pt(0)
    paragraph.paragraph_format.left_indent = Mm(1.5)
    paragraph.paragraph_format.right_indent = Mm(1.5)
    paragraph_panel(paragraph, None, ('top', 'left', 'bottom', 'right'), EDGE, size=4, gap=4)
    if landscape:
        width = 220 if region else 252
    else:
        width = min(172, clipped.width / 3 * 0.29)
    shape = paragraph.add_run().add_picture(image_data, width=Mm(width))
    shape._inline.docPr.set('descr', label)


def build(figures, fonts, output, guide=GUIDE):
    lines = guide.read_text(encoding='utf-8').splitlines()
    headings = [line[3:] for line in lines if line.startswith('## ')]
    subtitle_index = next(index for index, line in enumerate(lines[1:], start=1) if line)
    edition = Edition(title=lines[0][2:], subtitle=lines[subtitle_index],
                      **json.loads(guide.with_name('publication.json').read_text(encoding='utf-8')))
    doc = Document()
    doc.core_properties.title = edition.title
    doc.core_properties.author = 'Sync IDEA'
    setup_styles(doc)
    add_title_page(doc, edition)
    start_reading_section(doc, edition)
    add_contents(doc, headings)

    cursor = lines.index('<!-- page -->')
    for paragraph_text in lines[subtitle_index + 1:cursor]:
        if paragraph_text:
            paragraph = doc.add_paragraph()
            paragraph.paragraph_format.space_before = Pt(10)
            inline(paragraph, paragraph_text, output, guide)
    heading_number = 0
    landscape = False
    after_table = False
    while cursor < len(lines):
        line = lines[cursor]
        cursor += 1
        if not line:
            continue
        if line == '<!-- page -->':
            doc.add_page_break()
        elif line in ('<!-- landscape -->', '<!-- portrait -->'):
            landscape = line == '<!-- landscape -->'
            start_reading_section(doc, edition, landscape)
        elif line.startswith('## '):
            heading_number += 1
            add_bookmarked_heading(doc, line[3:], heading_number)
        elif line.startswith('### '):
            doc.add_heading(line[4:], level=2)
        elif match := FIGURE.fullmatch(line):
            add_figure(doc, *match.groups(), figures, landscape)
        elif line.startswith('|'):
            table_lines = [line]
            while cursor < len(lines) and lines[cursor].startswith('|'):
                table_lines.append(lines[cursor])
                cursor += 1
            add_table(doc, table_lines, output, guide)
            after_table = True
        elif line.startswith('```'):
            paragraph = doc.add_paragraph()
            paragraph.paragraph_format.left_indent = Mm(4)
            paragraph.paragraph_format.right_indent = Mm(4)
            paragraph_panel(paragraph, MINT, ('left',), str(GREEN), size=12)
            while not lines[cursor].startswith('```'):
                run = paragraph.add_run(lines[cursor])
                run.font.name, run.font.size = 'DejaVu Sans Mono', Pt(10)
                cursor += 1
                if not lines[cursor].startswith('```'):
                    run.add_break()
            cursor += 1
        else:
            caption = line.startswith('*Рисунок')
            paragraph = doc.add_paragraph(style='Caption' if caption else None)
            if after_table:
                paragraph.paragraph_format.space_before = Pt(7)
                after_table = False
            if re.match(r'^\d+\. ', line):
                paragraph.paragraph_format.left_indent = Mm(5)
                paragraph.paragraph_format.first_line_indent = Mm(-5)
            inline(paragraph, line, output, guide)
            if caption:
                paragraph_panel(paragraph, PAPER, ('left',), EDGE, size=8)
            callout = next((visual for prefix, visual in CALLOUTS.items() if line.startswith(prefix)), None)
            if callout:
                fill, stroke = callout
                paragraph.paragraph_format.left_indent = Mm(4)
                paragraph.paragraph_format.right_indent = Mm(3)
                paragraph.paragraph_format.keep_together = True
                paragraph_panel(paragraph, fill, ('left',), stroke, size=12)
    embed_fonts(doc, fonts)
    output.parent.mkdir(parents=True, exist_ok=True)
    doc.save(output)


def write_word_template(fonts, output):
    doc = Document()
    doc.core_properties.title = 'Шаблон выпуска Sync IDEA'
    doc.core_properties.author = 'Sync IDEA'
    setup_styles(doc)
    edition = Edition(None, 'Название выпуска', 'Подзаголовок выпуска', 'Аудитория', 'Учебный проект')
    headings = ['Введение', 'Учебная модель', 'Практика', 'Источники']
    add_title_page(doc, edition)
    start_reading_section(doc, edition)
    add_contents(doc, headings)
    doc.add_page_break()
    for index, title in enumerate(headings, start=1):
        add_bookmarked_heading(doc, title, index)
        doc.add_paragraph('Добавьте текст раздела.')
    embed_fonts(doc, fonts)
    package = BytesIO()
    doc.save(package)

    output.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(package) as source, ZipFile(output, 'w') as destination:
        for member in source.infolist():
            data = source.read(member)
            if member.filename == '[Content_Types].xml':
                types = etree.fromstring(data)
                main_part = next(item for item in types if item.get('PartName') == '/word/document.xml')
                main_part.set('ContentType', 'application/vnd.openxmlformats-officedocument.wordprocessingml.template.main+xml')
                data = etree.tostring(types, encoding='UTF-8', xml_declaration=True)
            destination.writestr(member, data)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--figures', required=True, type=Path, help='Directory with 3x PNG exports from bpmn-to-image')
    parser.add_argument('--fonts', required=True, type=Path, help='Extracted DejaVu 2.37 distribution')
    parser.add_argument('--out', required=True, type=Path, help='Output DOCX')
    parser.add_argument('--guide', default=GUIDE, type=Path, help='Guide Markdown with an adjacent publication.json')
    parser.add_argument('--word-template', type=Path, help='Optional shared Word template output (.dotx)')
    args = parser.parse_args()
    build(args.figures, args.fonts, args.out.resolve(), args.guide.resolve())
    if args.word_template:
        write_word_template(args.fonts, args.word_template.resolve())
