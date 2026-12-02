# XOR, AND и OR — сколько путей получит токен

После проверки наличия OrderFlow принимает одно решение. В отдельном сценарии подготовки черновиков складу нужны два результата, а в другом — только выбранные дополнения. Для каждой задачи сначала определим, сколько путей должно начаться и какие из них нужно дождаться.

| Gateway | Разветвление | Схождение |
|---|---|---|
| `Exclusive Gateway` (XOR) | Один путь по условию или `default flow`. | Пропускает каждый прибывший токен без синхронизации. |
| `Parallel Gateway` (AND) | Все исходящие пути. | Ждёт токены на всех входящих путях. |
| `Inclusive Gateway` (OR) | Все ветки с истинным условием. `default flow` используется, если таких веток нет. | Синхронизирует пути, по которым токены ещё могут прибыть в этой модели. |

XOR показан в [OrderFlow v2](README.md). [OMG BPMN 2.0.2, §13.4](https://www.omg.org/spec/BPMN/2.0.2/PDF) · [Camunda 8.9 — XOR](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/exclusive-gateways/) · [AND](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/parallel-gateways/) · [OR](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/inclusive-gateways/)

## AND — подготовить два черновика

![Parallel Gateway открывает две задачи. Второй Parallel Gateway ожидает обе.](parallel-preparation.svg)

*Рисунок 2.2 — подготовка завершается после обоих черновиков.* [BPMN](parallel-preparation.bpmn) · [SVG](parallel-preparation.svg)

Первый AND превращает один входящий токен в два. Когда одна задача заканчивается раньше, её токен ждёт на join. После прихода второго токена join выпускает один токен к `End Event`. Задачи только подготавливают документы и памятку. Они не отправляют заказ в Delivery.

## OR — подготовить выбранные дополнения

![Inclusive Gateway активирует задачи по условиям или пропускает их по default flow.](optional-preparation.svg)

*Рисунок 2.3 — OR открывает каждую подходящую ветку.* [BPMN](optional-preparation.bpmn) · [SVG](optional-preparation.svg)

При `insertNeeded=true` и `noteNeeded=true` выполняются обе работы. При одной истинной переменной выполняется одна работа. При двух `false` токен идёт напрямую по `default flow`. В каждом случае join выпускает один токен к завершению. Обе переменные обязательны и имеют тип `boolean`.

**Твой ход.** Предскажи, что случится, если на рисунке 2.3 заменить только сходящийся OR на AND, а `noteNeeded` равно `false`.

Оба примера учебные (`isExecutable="false"`). SVG экспортированы через `bpmn-to-image` 0.10.0.
