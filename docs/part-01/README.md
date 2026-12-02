# Part 01 — Основы BPMN 2.0

[Главная](../../README.md) · [Навигатор](../README.md) · [Гайд](guide.md) · [Скачать выпуск](https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0-part-01)

У заказа может не хватить товара, оплата может не прийти, а резерв нужно вовремя освободить. Проследите, как каждое из этих требований меняет BPMN, от одной задачи до итоговой модели.

## Маршрут

| Шаг | Что открыть | Что проверить |
| --- | --- | --- |
| 1. Основной путь | [Анатомия процесса](guide.md#анатомия-процесса) · [OrderFlow v1](../../diagrams/chapter-01/README.md) · [BPMN-001](../../exercises/BPMN-001/README.md) | Отследите один токен от старта через проверку наличия до конца. |
| 2. Условия и шлюзы | [OrderFlow v2](../../diagrams/chapter-02/README.md) · [XOR, AND и OR](../../diagrams/chapter-02/gateways.md) · [BPMN-002](../../exercises/BPMN-002/README.md) | Выведите обе ветки по `stockAvailable` и различите выбор одной ветви и параллельный запуск. |
| 3. Границы участников | [OrderFlow v3](../../diagrams/chapter-03/README.md) | Найдите, где OrderFlow ждёт Inventory и какие данные несут сообщения. |
| 4. Конкуренция событий | [OrderFlow v4](../../diagrams/chapter-04/README.md) · [BPMN-003](../../exercises/BPMN-003/README.md) | Для подтверждения, отказа и таймаута укажите сработавшее событие и исход резерва. |
| 5. Чтение и ревью модели | [OrderFlow v5 и сценарии S01–S04](../../diagrams/final/README.md) · [Задание на ревью](../../exercises/orderflow-review/README.md) | Объясните, когда заказ дойдёт до запроса в Delivery и что приводит к отмене. |

## Как проходить

1. Откройте SVG на странице модели, чтобы прочитать её целиком. Затем откройте исходный `.bpmn` в Camunda Desktop Modeler **5.53.0**. [Скачать редактор](https://github.com/camunda/camunda-modeler/releases/tag/v5.53.0) · [Закреплённые версии](../09-sources-and-versions.md#версии-инструментов)
2. Проходите модель вручную. Для каждого сценария запишите входные данные, элементы пути по порядку и конечное событие. Для ожидания оплаты отдельно укажите, какое событие сработало первым.
3. Сохраняйте свои варианты отдельно. После самостоятельного решения сверяйте ход токена со страницей модели и [бизнес-правилами OrderFlow](../02-orderflow-spec.md).

Для этих заданий достаточно Modeler. Диаграммы Part 01 имеют `isExecutable="false"`. Практика с развёртыванием и Job Workers начинается в [Part 02](../part-02/README.md).

[PDF и DOCX](release-notes.md#учебные-материалы) · [Шпаргалка по BPMN](../11-part-01-reference.md) · [Следующая часть — Camunda 8 и Java Workers](../part-02/README.md)
