# Сборка черновика part-02

Текст хранится в [guide.md](guide.md), параметры титула в [publication.json](publication.json). Общий сборщик сохраняет оформление Sync IDEA и использует исходник выпуска, указанный в `--guide`. [Стандарт оформления](../14-publication-design.md)

## Команды сборки

Из корня репозитория в PowerShell. Используйте Python с `python-docx` и Pillow из рабочей среды Codex. Скачайте и распакуйте [DejaVu 2.37](https://github.com/dejavu-fonts/dejavu-fonts/releases/tag/version_2_37). Экспорт PDF выполняет установленный Microsoft Word.

```powershell
$work = Join-Path $env:TEMP 'sync-idea-part02-draft'
$figures = Join-Path $work 'figures'
New-Item -ItemType Directory -Path $figures -Force | Out-Null
$fonts = Join-Path $work 'dejavu-fonts-ttf-2.37'
$python = Join-Path $env:USERPROFILE '.cache/codex-runtimes/codex-primary-runtime/dependencies/python/python.exe'

$models = 'orderflow-stock-check', 'orderflow-payment-correlation'
$jobs = foreach ($name in $models) {
    $model = "src/main/resources/bpmn/$name.bpmn"
    $figure = Join-Path $figures "$name.png"
    "$model;$figure"
}
npx.cmd --yes bpmn-to-image@0.10.0 --min-dimensions=0x0 --scale=3 --no-footer --no-title @jobs
if ($LASTEXITCODE -ne 0) { throw 'BPMN export failed' }

$docx = 'output/part-02/Sync-IDEA-BPMN-part-02-draft.docx'
$options = @('--guide', 'docs/part-02/guide.md', '--figures', $figures, '--fonts', $fonts, '--out', $docx)
& $python scripts/build_part01.py @options
if ($LASTEXITCODE -ne 0) { throw 'DOCX build failed' }
./scripts/export_part01_pdf.ps1 -Docx $docx
```

## Проверка

Титул, содержание, четыре главы и заключительная практика проверены по отрисовке PDF из Word. Проверены ссылки оглавления, переход «К содержанию», номера страниц и относительные ссылки на исходники. На Camunda 8.9.30 проверены три лабораторные и подготовка, диагностика и завершение экземпляров LAB-201. [Техническое ревью](technical-review.md) · [Редакционное ревью](editorial-review.md)

[Текущий DOCX](../../output/part-02/Sync-IDEA-BPMN-part-02-draft.docx) · [Текущий PDF](../../output/part-02/Sync-IDEA-BPMN-part-02-draft.pdf)

Первый фрагмент сохранён как снимок разделов 1–2. [DOCX](../../output/part-02/Sync-IDEA-BPMN-part-02-first-fragment.docx) · [PDF](../../output/part-02/Sync-IDEA-BPMN-part-02-first-fragment.pdf)
