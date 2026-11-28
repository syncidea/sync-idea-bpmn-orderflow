# Sync IDEA — BPMN & Camunda Engineering Series

Образовательная серия для Java Middle/Middle+ с гибридной подачей: инженерная проблема → теория → визуализация → решение → практика.

**Старт для Codex:** прочитать [`AGENTS.md`](AGENTS.md), затем [`docs/00-project-context.md`](docs/00-project-context.md) и [`docs/06-codex-workflow.md`](docs/06-codex-workflow.md).

Первый выпуск: **BPMN 2.0 — процессы, события и логика выполнения**. Работа ведётся итеративно, без фиксированного числа страниц. Основной учебный проект — **OrderFlow**. Каждый выпуск получает контрольную ветку `part-01`, `part-02`, … и неизменяемый тег релиза `vX.Y-part-XX`.

## Документация

- [Контекст и видение](docs/00-project-context.md)
- [Содержание первой части](docs/01-part-01-outline.md)
- [OrderFlow: учебное ТЗ](docs/02-orderflow-spec.md)
- [Редакционный стандарт](docs/03-editorial-standard.md)
- [Стандарт BPMN](docs/04-bpmn-guidelines.md)
- [Архитектура репозитория](docs/05-repository-and-branching.md)
- [Workflow Codex](docs/06-codex-workflow.md)
- [CI/CD pipeline и проверки](docs/07-pipeline.md)
- [Roadmap и backlog](docs/08-roadmap.md)
- [Источники и версии](docs/09-sources-and-versions.md)
- [Definition of Done](docs/10-quality-gates.md)
- [Шпаргалка part-01](docs/11-part-01-reference.md)
- [Product Brief part-01](docs/12-part-01-product-brief.md)
- [Техническое ревью part-01](docs/13-part-01-technical-review.md)
- [Исходник черновика part-01](docs/part-01/guide.md) и [сборка DOCX/PDF](docs/part-01/build.md)
- [Заметки к выпуску и совместимость part-01](docs/part-01/release-notes.md)
- [Комплект к согласованию part-03](docs/part-03/release-notes.md) · [Совместимость](docs/part-03/compatibility.md)
- [Оформление титульника и шаблон серии Word](docs/14-publication-design.md)
- Черновик для ревью. [DOCX](output/part-01/Sync-IDEA-BPMN-part-01-draft.docx) · [PDF](output/part-01/Sync-IDEA-BPMN-part-01-draft.pdf)
- [ADR 0001](docs/adr/0001-series-and-branching.md)
- [ADR 0002 — версии моделирования](docs/adr/0002-part-01-modeling-versions.md)
- [ADR 0003 — ожидание оплаты](docs/adr/0003-part-01-payment-wait.md)

## Модели part-01

- [BPMN-001 — проверка наличия в OrderFlow](diagrams/chapter-01/README.md)
- [BPMN-002 — решение по наличию через Exclusive Gateway](diagrams/chapter-02/README.md)
- [Сравнение XOR, AND и OR](diagrams/chapter-02/gateways.md)
- [OrderFlow v3 — участники и обмен с Inventory](diagrams/chapter-03/README.md)
- [BPMN-003 — ожидание оплаты в OrderFlow v4](diagrams/chapter-04/README.md)
- [OrderFlow v5 — итоговая модель и сценарии S01–S04](diagrams/final/README.md)
- [Практика и ревью part-01](exercises/README.md)

## Статус

В репозитории доступны учебные модели OrderFlow v1–v5, упражнения и базовая CI-проверка Markdown и BPMN XML. Для моделей `part-01` покрытие проверяется по документации Camunda 8.9. [Первая лабораторная part-02](docs/part-02/README.md) показывает исполнение `Service Task` с Java Worker в локальном кластере.
