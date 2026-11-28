# Сборка черновика part-01 в Windows

Исходник текста — [guide.md](guide.md). Иллюстрации строятся из BPMN. Шрифты DejaVu Sans 2.37 встраиваются в DOCX. Версии исходных моделей и редактора описаны в [ADR 0002](../adr/0002-part-01-modeling-versions.md).

Титульник использует [логотип Sync IDEA](../assets/sync-idea-logo.png) и параметры [выпуска](publication.json). Оглавление, титульник и колонтитулы формируются общим модулем. [Шаблон оформления серии](../14-publication-design.md)

Для сборки нужны Python с `python-docx` и Pillow, Node.js с npm, [DejaVu 2.37](https://github.com/dejavu-fonts/dejavu-fonts/releases/tag/version_2_37) и Microsoft Word для экспорта PDF. `bpmn-to-image` закреплён на 0.10.0. PowerShell-команды ниже запускаются из корня проекта.

```powershell
$draftWork = Join-Path ([IO.Path]::GetTempPath()) 'sync-idea-part01-draft'
$figureDir = Join-Path $draftWork 'figures'
New-Item -ItemType Directory -Path $figureDir -Force | Out-Null

$fontArchive = Join-Path $draftWork 'dejavu-fonts-ttf-2.37.zip'
curl.exe -fL --retry 2 -o $fontArchive 'https://github.com/dejavu-fonts/dejavu-fonts/releases/download/version_2_37/dejavu-fonts-ttf-2.37.zip'
if ($LASTEXITCODE -ne 0) { throw 'Не удалось получить DejaVu 2.37' }
tar.exe -xf $fontArchive -C $draftWork
if ($LASTEXITCODE -ne 0) { throw 'Не удалось распаковать DejaVu 2.37' }

$models = @(
    'diagrams/chapter-01/orderflow-v1',
    'diagrams/chapter-02/orderflow-v2',
    'diagrams/chapter-02/parallel-preparation',
    'diagrams/chapter-02/optional-preparation',
    'diagrams/chapter-03/orderflow-v3',
    'diagrams/chapter-04/orderflow-v4',
    'diagrams/final/orderflow-v5'
)
$jobs = @(foreach ($model in $models) {
    $model + '.bpmn;' + (Join-Path $figureDir ((Split-Path $model -Leaf) + '.png'))
})
npx.cmd --yes bpmn-to-image@0.10.0 --min-dimensions=0x0 --scale=3 --no-footer --no-title @jobs
if ($LASTEXITCODE -ne 0) { throw 'Не удалось экспортировать диаграммы' }

$docPython = Join-Path $env:USERPROFILE '.cache/codex-runtimes/codex-primary-runtime/dependencies/python/python.exe'
$docx = 'output/part-01/Sync-IDEA-BPMN-part-01-draft.docx'
$wordTemplate = 'docs/assets/Sync-IDEA-BPMN-series.dotx'
& $docPython scripts/build_part01.py --figures $figureDir --fonts (Join-Path $draftWork 'dejavu-fonts-ttf-2.37') --out $docx --word-template $wordTemplate
if ($LASTEXITCODE -ne 0) { throw 'Не удалось собрать DOCX' }
./scripts/export_part01_pdf.ps1 -Docx $docx
```

PDF экспортируется из того же DOCX. Ссылки на модели и упражнения относительны к `output/part-01`. В опубликованной копии пути должны разрешаться внутри дерева материалов соответствующего выпуска.
