# Sync IDEA — BPMN & Camunda Engineering Series

Практическая серия для Java Middle/Middle+. На примере **OrderFlow** моделируем обработку заказа, исполняем отдельные сценарии в Camunda 8 и разбираем повторы, решения DMN и выкладку версий.

**[Как начать](#как-начать)** · [Навигатор](docs/README.md) · [Выпуски](#выпуски) · [Практика](#практика) · [Sync IDEA в Telegram](https://t.me/sync_idea_java)

![BPMN и Camunda. Практика на OrderFlow](docs/assets/bpmn-series/series.jpg)

## Как начать

В OrderFlow интернет-магазин проверяет наличие товара, ждёт оплату и решает, можно ли передать заказ на доставку. В первой части вы разберёте эти шаги на диаграмме. Во второй запустите проверку наличия в Camunda и увидите результат работы Java-обработчика.

1. **Посмотрите первую модель в браузере.** Найдите старт, проверку наличия и конец. Попробуйте объяснить, что завершилось к моменту последнего события. [OrderFlow v1](diagrams/chapter-01/README.md)
2. **Откройте редактируемую модель и сделайте свою.** Для Part 01 достаточно Camunda Desktop Modeler. Порядок установки, путь к файлу и первая задача собраны в навигаторе. [Первые шаги](docs/README.md#как-начать)
3. **Запустите первую Java-лабораторную.** Когда будете готовы к исполнению, подготовьте PowerShell 7, JDK 21, Maven и локальный кластер Camunda. В WORKER-001 вы проверите два заказа и сравните их конечные события. [Подготовка в Windows](docs/part-02/README.md#подготовка-в-windows)

## Выпуски

По ссылке **Маршрут** открывается порядок чтения и практики. По ссылке **Скачать** — страница релиза с PDF, DOCX и учебным ZIP.

| Выпуск | Что отработаете |
| --- | --- |
| <a href="https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0-part-01"><img src="docs/assets/bpmn-series/part-01.jpg" width="160" alt="Part 01 — Основы BPMN"></a> | **01 · Основы BPMN 2.0**<br>Пройдите процесс от проверки наличия до исходов ожидания оплаты.<br>[Маршрут](docs/part-01/README.md) · [Гайд](docs/part-01/guide.md) · [Скачать](https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0-part-01) |
| <a href="https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0-part-02"><img src="docs/assets/bpmn-series/part-02.jpg" width="160" alt="Part 02 — Camunda 8 и Java Workers"></a> | **02 · Camunda 8 и Java Workers**<br>Подключите Worker к Service Task, восстановите экземпляр после incident и свяжите подтверждение оплаты с заказом по `orderId`.<br>[Маршрут](docs/part-02/README.md) · [Гайд](docs/part-02/guide.md) · [Скачать](https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0-part-02) |
| <a href="https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0.1-part-03"><img src="docs/assets/bpmn-series/part-03.jpg" width="160" alt="Part 03 — Повторная обработка в Camunda 8"></a> | **03 · Повторная обработка в Camunda 8**<br>Воспроизведите повторную активацию job и решите, когда сверить квитанцию, завершить job или отложить повтор.<br>[Маршрут](docs/part-03/README.md) · [Гайд](docs/part-03/guide.md) · [Скачать](https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0.1-part-03) |
| <a href="https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0.1-part-04"><img src="docs/assets/bpmn-series/part-04.jpg" width="160" alt="Part 04 — DMN и FEEL"></a> | **04 · DMN и FEEL**<br>Вынесите выбор маршрута в таблицу решений, подключите её через Business Rule Task и разберите пустой результат и ошибку вычисления.<br>[Маршрут](docs/part-04/README.md) · [Гайд](docs/part-04/guide.md) · [Скачать](https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0.1-part-04) |
| <a href="https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0.1-part-05"><img src="docs/assets/bpmn-series/part-05.jpg" width="160" alt="Part 05 — Эксплуатация OrderFlow"></a> | **05 · Эксплуатация OrderFlow**<br>Выложите новую пару BPMN и DMN, найдите бизнес-регрессию по истории экземпляра и проверьте переключение новых стартов.<br>[Маршрут](docs/part-05/README.md) · [Гайд](docs/part-05/guide.md) · [Скачать](https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0.1-part-05) |

Для офлайн-практики скачайте файл `Sync-IDEA-BPMN-part-XX-v*.zip` из раздела **Assets** выбранного релиза. Распакуйте архив целиком и откройте гайд в `output/part-XX`. [Как выбрать комплект и где запускать команды](docs/README.md#открыть-материалы)

## Практика

- [Каталог упражнений и лабораторных](exercises/README.md) с заданиями для всех пяти частей.
- [Запуск локального стенда в Windows](docs/part-02/README.md#подготовка-в-windows) для исполняемых примеров.
- [Что проверить при затруднении](docs/README.md#если-что-то-не-получается) при открытии моделей, запуске команд и проверке результата.

### Модели Part 01

[Карта моделей v1–v5 и примеры шлюзов](diagrams/README.md) ведёт к редактируемым BPMN, SVG и разбору путей токена.

<details>
<summary>Показать итоговую модель OrderFlow</summary>

![OrderFlow v5. Итоговая модель с проверкой наличия и ожиданием оплаты](diagrams/final/orderflow-v5.svg)

[Открыть исходник и сценарии S01–S04](diagrams/final/README.md)

</details>

## Документация

- [Карта репозитория](docs/README.md#карта-репозитория) · [Как устроен OrderFlow](docs/02-orderflow-spec.md)
- [Правила моделирования BPMN](docs/04-bpmn-guidelines.md) · [Шпаргалка по BPMN](docs/11-part-01-reference.md)
- [Источники и закреплённые версии](docs/09-sources-and-versions.md) · [Контракты и технические решения](docs/adr/)

## Лицензия

Исходный код, скрипты, конфигурация сборки и редактируемые модели BPMN и DMN доступны по [MIT](LICENSE). Тексты гайдов, иллюстрации и оформление © Sync IDEA. Все права защищены.
