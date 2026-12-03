# BPMN-002 — решение по наличию в OrderFlow

[Карта моделей](../README.md) · [Маршрут Part 01](../../docs/part-01/README.md) · [Упражнение BPMN-002](../../exercises/BPMN-002/README.md)

Покупатель заказал две позиции. Одной хватает, второй — нет. Как сделать так, чтобы токен закончил этот путь с `OUT_OF_STOCK`? В [OrderFlow v1](../chapter-01/README.md) процесс заканчивался после проверки. В v2 результат проверки определяет, какое конечное событие получит токен.

![Проверка наличия ведёт в Exclusive Gateway с исходами «Товар доступен» и «Товар недоступен»](orderflow-v2.svg)

*Рисунок 2.1 — результат проверки определяет одну из двух веток.* [Редактируемый BPMN](orderflow-v2.bpmn) · [SVG](orderflow-v2.svg)

## Что произойдёт?

Один токен стартует с валидированным заказом и проходит `Task_CheckStock`. К моменту входа в `Gateway_StockAvailable` считаем, что проверка успешно вернула булево значение `stockAvailable`. Для `true` все позиции должны быть доступны в запрошенных количествах.

| Результат проверки | Условие на `Sequence Flow` | Куда приходит токен |
|---|---|---|
| `true` | `= stockAvailable = true` | «Товар доступен». На этом учебный фрагмент заканчивается. |
| `false` | `= stockAvailable = false` | «Товар недоступен». Это исход `OUT_OF_STOCK` по сценарию S02. |

На каждом допустимом входе ровно одно условие истинно. `Exclusive Gateway` направляет токен в соответствующую ветку. Конечное событие завершает путь, активных токенов больше нет. Названия событий показывают итог пути на диаграмме. [OMG BPMN 2.0.2, §13.4.1](https://www.omg.org/spec/BPMN/2.0.2/PDF)

**Твой ход.** Представь, что в заказе три единицы товара, а на складе две. Определи значение `stockAvailable`, назови выбранный `Sequence Flow` и объясни, почему для этой модели хватит одного токена.

## Как разобрать модель

1. Откройте свойства обоих исходящих потоков `Gateway_StockAvailable` и найдите их FEEL-условия.
2. Пройдите модель дважды с `true` и `false`. Для каждого входа запишите выбранный поток и конечное событие.
3. Сравните с [моделями AND и OR](gateways.md). Укажите, сколько токенов пойдёт дальше после каждого шлюза и что будет ждать схождение.

## Совместимость и проверка

Обе ветки имеют условие, `default flow` не задан. Если проверка не вернула `boolean`, входной контракт v2 нарушен. Бизнес-исход `OUT_OF_STOCK` соответствует явному `false`.

В Camunda 8.9 `Exclusive Gateway` оценивает условия в порядке `Sequence Flow` в XML. Выражения записаны на FEEL. В учебном файле `isExecutable="false"`. Обычный `Task` здесь обозначает проверку наличия. В исполняемой модели Camunda 8.9 обычный `Task` проходит без вызова Inventory. Источники сверены 27.11.2026. [Exclusive gateway](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/exclusive-gateways/) · [FEEL Boolean expressions](https://docs.camunda.io/docs/8.9/components/modeler/feel/language-guide/feel-boolean-expressions/) · [Undefined tasks](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/undefined-tasks/)

Для повторного экспорта SVG в Windows запусти команду из каталога модели. Исходный файл обрабатывает [bpmn-to-image 0.10.0](https://github.com/bpmn-io/bpmn-to-image/tree/v0.10.0).

```powershell
npx.cmd --yes bpmn-to-image@0.10.0 --min-dimensions=0x0 --no-footer --no-title 'orderflow-v2.bpmn;orderflow-v2.svg'
```

Из корня проекта запусти `python scripts/check_repo.py`. Для ручного прогона подставь оба значения из таблицы и проследи каждый путь до его `None End Event`.

При проверке BPMN-002 модель прошла XSD BPMN 2.0.2 и открылась в Desktop Modeler 5.53.0. Единственное замечание в `Problems` касалось намеренного `isExecutable="false"`. Оба маршрута сверены с XML. SVG визуально проверен и содержит те же пять узлов, четыре потока и семь подписей.

[Дальше — обмен между OrderFlow и Inventory](../chapter-03/README.md)
