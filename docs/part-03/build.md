# Сборка гайда part-03

Текст хранится в [guide.md](guide.md), параметры титульника в [publication.json](publication.json). Для заголовка этого выпуска задано 35 pt, чтобы сохранить читаемый двухстрочный перенос. Титул, оглавление и колонтитулы собираются общим модулем Sync IDEA. [Стандарт оформления](../14-publication-design.md)

## Команды сборки

Из корня репозитория в PowerShell. Используйте Python с `python-docx` и Pillow из рабочей среды Codex. Распакуйте [DejaVu 2.37](https://github.com/dejavu-fonts/dejavu-fonts/releases/tag/version_2_37) в каталог, указанный в `$fonts`. Если Puppeteer не находит Chrome, укажите путь к установленному `chrome.exe` в `PUPPETEER_EXECUTABLE_PATH`. Экспорт PDF выполняет установленный Microsoft Word.

```powershell
$work = Join-Path $env:TEMP 'sync-idea-part03-v1.0.1'
$figures = Join-Path $work 'figures'
New-Item -ItemType Directory -Path $figures -Force | Out-Null
$fonts = Join-Path $work 'dejavu-fonts-ttf-2.37'
$python = Join-Path $env:USERPROFILE '.cache/codex-runtimes/codex-primary-runtime/dependencies/python/python.exe'

$model = 'src/main/resources/bpmn/orderflow-payment-correlation.bpmn'
$figure = Join-Path $figures 'orderflow-payment-correlation.png'
npx.cmd --yes bpmn-to-image@0.10.0 --min-dimensions=0x0 --scale=3 --no-footer --no-title "$model;$figure"
if ($LASTEXITCODE -ne 0) { throw 'BPMN export failed' }

$docx = 'output/part-03/Sync-IDEA-BPMN-part-03-v1.0.1.docx'
$options = @('--guide', 'docs/part-03/guide.md', '--figures', $figures, '--fonts', $fonts, '--out', $docx)
& $python scripts/build_part01.py @options
if ($LASTEXITCODE -ne 0) { throw 'DOCX build failed' }
./scripts/export_part01_pdf.ps1 -Docx $docx
```

## Проверка

Для лабораторных используйте согласованную пару хранилищ кластера. Если нужен чистый стенд, перед запуском Camunda задайте новый каталог через `CAMUNDA_DATA_PRIMARYSTORAGE_DIRECTORY` и новый файл H2 через `CAMUNDA_DATA_SECONDARYSTORAGE_RDBMS_URL`. Оба хранилища должны начинать с чистого состояния. Иначе возможно расхождение позиции экспортера и поисковый API перестанет видеть новые записи. [Запуск кластера](../part-02/README.md#подготовка-в-windows) · [Конфигурация брокера Camunda 8.9](https://docs.camunda.io/docs/8.9/self-managed/components/orchestration-cluster/zeebe/configuration/broker-config/)

Для проверки гайда запустите REL-001–005 на Camunda 8.9.30 с H2. Обычный `mvn verify` запускает базовые тесты, а лабораторные включаются флагами из гайда. Результаты повторного прогона и проверку сценария без backoff см. в техническом ревью. [Лабораторные](README.md) · [Результаты ревью](technical-review.md)

После экспорта из Word визуально проверены титул, оглавление, диаграмма, команды, таблицы, упражнение и колонтитулы. Сверены переходы из оглавления, возврат к содержанию, закладки PDF и относительные ссылки на материалы репозитория.

[DOCX](../../output/part-03/Sync-IDEA-BPMN-part-03-v1.0.1.docx) · [PDF](../../output/part-03/Sync-IDEA-BPMN-part-03-v1.0.1.pdf)
