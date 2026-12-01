# Sync IDEA — BPMN & Camunda Engineering Series

![BPMN и Camunda. Практика на OrderFlow](docs/assets/bpmn-series/series.jpg)

Практическая серия для Java Middle/Middle+. На примере **OrderFlow** моделируем обработку заказа, запускаем её в Camunda 8 и разбираем, что происходит при повторной доставке, смене бизнес-правил и выкладке новой версии.

[Выпуски](#выпуски) · [Практика](#практика) · [Документация](#документация) · [Лицензия](#лицензия) · [Sync IDEA в Telegram](https://t.me/sync_idea_java)

**Впервые работаете с BPMN?** Начните с [первого выпуска](https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0-part-01). В нём можно пройти весь путь заказа по диаграмме и открыть исходную `.bpmn` в Modeler.

## Выпуски

В каждом релизе есть PDF, DOCX и ZIP с учебными материалами. Ссылки на гайды и лабораторные ведут к версии соответствующего выпуска.

| Выпуск | Что отработаете |
| --- | --- |
| <a href="https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0-part-01"><img src="docs/assets/bpmn-series/part-01.jpg" width="180" alt="Скачать Основы BPMN, Part 01"></a> | **01 · Основы BPMN 2.0**<br>Пройдите процесс от проверки наличия до исходов ожидания оплаты. Разберите шлюзы, границы участников и поведение токена.<br>[Гайд](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0-part-01/docs/part-01/guide.md) · [Модели](https://github.com/syncidea/sync-idea-bpmn-orderflow/tree/v1.0-part-01/diagrams) · [Релиз](https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0-part-01) |
| <a href="https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0-part-02"><img src="docs/assets/bpmn-series/part-02.jpg" width="180" alt="Скачать Java Workers, Part 02"></a> | **02 · Camunda 8 и Java Workers**<br>Подключите Worker к Service Task, восстановите экземпляр после incident и свяжите подтверждение оплаты с заказом по `orderId`.<br>[Гайд](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0-part-02/docs/part-02/guide.md) · [Лабораторные](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0-part-02/docs/part-02/README.md) · [Релиз](https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0-part-02) |
| <a href="https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0.1-part-03"><img src="docs/assets/bpmn-series/part-03.jpg" width="180" alt="Скачать События и сбои, Part 03"></a> | **03 · Повторная обработка в Camunda 8**<br>Воспроизведите повторную активацию job и решите, когда сверить квитанцию, завершить job или отложить повтор.<br>[Гайд](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0.1-part-03/docs/part-03/guide.md) · [Лабораторные](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0.1-part-03/docs/part-03/README.md) · [Релиз](https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0.1-part-03) |
| <a href="https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0.1-part-04"><img src="docs/assets/bpmn-series/part-04.jpg" width="180" alt="Скачать DMN и FEEL, Part 04"></a> | **04 · DMN и FEEL**<br>Вынесите выбор маршрута в таблицу решений, подключите её через Business Rule Task и разберите пустой результат и ошибку вычисления.<br>[Гайд](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0.1-part-04/docs/part-04/guide.md) · [Лабораторные](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0.1-part-04/docs/part-04/README.md) · [Релиз](https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0.1-part-04) |
| <a href="https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0.1-part-05"><img src="docs/assets/bpmn-series/part-05.jpg" width="180" alt="Скачать Эксплуатация, Part 05"></a> | **05 · Эксплуатация OrderFlow**<br>Выложите новую пару BPMN и DMN, найдите бизнес-регрессию по истории экземпляра и проверьте переключение новых стартов.<br>[Гайд](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0.1-part-05/docs/part-05/guide.md) · [Лабораторные](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0.1-part-05/docs/part-05/README.md) · [Релиз](https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0.1-part-05) |

## Практика

Начните с [BPMN-001](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0-part-01/exercises/BPMN-001/README.md), если хотите проверить, как читаете модель. Part 01 проходит в редакторе диаграмм. Команды для лабораторных Part 02–05 проверены на Windows и PowerShell 7. [Подготовка Java и Camunda 8](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0-part-02/docs/part-02/README.md#подготовка-в-windows)

1. [BPMN-001–003 и ревью модели](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0-part-01/exercises/README.md) · пройдите путь от первой проверки наличия до итоговой модели.
2. [LAB-201](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0-part-02/exercises/part-02-diagnostics/README.md) · выясните по истории Camunda, где остановился заказ.
3. [REL-001–005](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0.1-part-03/docs/part-03/README.md) · воспроизведите повторную обработку оплаты.
4. [LAB-401](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0.1-part-04/exercises/part-04-diagnostics/README.md) · объясните исходы четырёх заказов по данным процесса и решения.
5. [LAB-501](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0.1-part-05/exercises/part-05-rollout/README.md) · сравните два кандидата выкладки и проверьте бизнес-исход.

Для офлайн-практики скачайте файл `Sync-IDEA-BPMN-part-XX-v*.zip` из раздела **Assets** нужного релиза. Распакуйте архив целиком и откройте гайд из каталога `output/part-XX` внутри распакованного проекта. Так сохранятся относительные ссылки на исходники и упражнения.

<details>
<summary>Диаграмма OrderFlow и модели Part 01</summary>

![OrderFlow v5. Итоговая модель с проверкой наличия и ожиданием оплаты](diagrams/final/orderflow-v5.svg)

- [BPMN-001 — проверка наличия в OrderFlow](diagrams/chapter-01/README.md)
- [BPMN-002 — решение по наличию через Exclusive Gateway](diagrams/chapter-02/README.md)
- [Сравнение XOR, AND и OR](diagrams/chapter-02/gateways.md)
- [OrderFlow v3 — участники и обмен с Inventory](diagrams/chapter-03/README.md)
- [BPMN-003 — ожидание оплаты в OrderFlow v4](diagrams/chapter-04/README.md)
- [OrderFlow v5 — итоговая модель и сценарии S01–S04](diagrams/final/README.md)

</details>

## Документация

- [Как устроен OrderFlow](docs/02-orderflow-spec.md)
- [Контекст серии](docs/00-project-context.md) · [Дорожная карта](docs/08-roadmap.md)
- [Правила моделирования BPMN](docs/04-bpmn-guidelines.md) · [Источники и версии](docs/09-sources-and-versions.md)
- [Технические решения (ADR)](docs/adr/) · [Шпаргалка по BPMN](docs/11-part-01-reference.md)

<details>
<summary>Для авторов и редакторов Sync IDEA</summary>

- [AGENTS.md](AGENTS.md) · [Рабочий процесс Codex](docs/06-codex-workflow.md)
- [Редакционный стандарт](docs/03-editorial-standard.md) · [Титульник, колонтитулы и шаблон Word](docs/14-publication-design.md)
- [Структура репозитория и ветки](docs/05-repository-and-branching.md) · [Сборка и выпуск](docs/07-pipeline.md) · [Критерии готовности](docs/10-quality-gates.md)
- [Структура Part 01](docs/01-part-01-outline.md) · [Product Brief](docs/12-part-01-product-brief.md) · [Техническое ревью](docs/13-part-01-technical-review.md) · [Сборка гайда](docs/part-01/build.md)
- Заметки к выпускам. [Part 01](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0-part-01/docs/part-01/release-notes.md) · [Part 02](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0-part-02/docs/part-02/release-notes.md) · [Part 03](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0.1-part-03/docs/part-03/release-notes.md) · [Part 04](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0.1-part-04/docs/part-04/release-notes.md) · [Part 05](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0.1-part-05/docs/part-05/release-notes.md)
- [Совместимость Part 03](https://github.com/syncidea/sync-idea-bpmn-orderflow/blob/v1.0.1-part-03/docs/part-03/compatibility.md)

</details>

## Лицензия

Исходный код, скрипты, конфигурация сборки и редактируемые модели BPMN и DMN доступны по [MIT](LICENSE). Тексты гайдов, иллюстрации и оформление © Sync IDEA. Все права защищены.
