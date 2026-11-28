#!/usr/bin/env python3
"""Dependency-free, intentionally limited docs and BPMN XML smoke checks."""
from __future__ import annotations

import pathlib
import re
import sys
import xml.etree.ElementTree as ET
from urllib.parse import unquote

ROOT = pathlib.Path(__file__).resolve().parents[1]
REQUIRED = [
    'README.md', 'AGENTS.md', 'docs/00-project-context.md',
    'docs/01-part-01-outline.md', 'docs/02-orderflow-spec.md',
    'docs/03-editorial-standard.md', 'docs/04-bpmn-guidelines.md',
    'docs/05-repository-and-branching.md', 'docs/06-codex-workflow.md',
    'docs/07-pipeline.md', 'docs/08-roadmap.md',
    'docs/09-sources-and-versions.md', 'docs/10-quality-gates.md',
]
ERRORS: list[str] = []


def check_markdown() -> None:
    link = re.compile(r'(?<!!)\[[^\]]+\]\(([^)]+)\)')
    for md in ROOT.rglob('*.md'):
        if '.git' in md.parts:
            continue
        content = md.read_text(encoding='utf-8')
        for raw in link.findall(content):
            dest = raw.split('#', 1)[0].split('?', 1)[0].strip().strip('<>')
            if not dest or dest.startswith(('http:', 'https:', 'mailto:', 'data:')):
                continue
            target = (md.parent / unquote(dest)).resolve()
            if not target.is_relative_to(ROOT.resolve()) or not target.exists():
                ERRORS.append(f'{md.relative_to(ROOT)}: missing local link: {raw}')


def check_bpmn() -> int:
    count = 0
    for file in ROOT.rglob('*.bpmn'):
        if ROOT / 'target' in file.parents:
            continue
        count += 1
        try:
            tree = ET.parse(file)
        except ET.ParseError as exc:
            ERRORS.append(f'{file.relative_to(ROOT)}: invalid XML: {exc}')
            continue
        root = tree.getroot()
        if root.tag.rsplit('}', 1)[-1] != 'definitions':
            ERRORS.append(f'{file.relative_to(ROOT)}: BPMN root should be definitions')
        ids = {element.attrib['id'] for element in root.iter() if 'id' in element.attrib}
        for element in root.iter():
            if element.tag.rsplit('}', 1)[-1] == 'sequenceFlow':
                for key in ('sourceRef', 'targetRef'):
                    if element.attrib.get(key) not in ids:
                        ERRORS.append(f'{file.relative_to(ROOT)}: {element.attrib.get("id", "sequenceFlow")}: invalid {key}')
    return count


def main() -> int:
    for name in REQUIRED:
        if not (ROOT / name).is_file():
            ERRORS.append(f'Missing required file: {name}')
    check_markdown()
    bpmn_count = check_bpmn()
    if ERRORS:
        print('FAIL')
        for error in ERRORS:
            print(' -', error)
        return 1
    print(f'PASS: required files, Markdown local links, {bpmn_count} BPMN XML file(s) (basic checks only)')
    return 0


if __name__ == '__main__':
    sys.exit(main())
