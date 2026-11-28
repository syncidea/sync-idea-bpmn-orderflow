# OrderFlow v3 — граница между OrderFlow и Inventory

В v2 «Проверить наличие» было одной задачей. Что меняется, если остатками управляет отдельная система и результат приходит позже? В v3 OrderFlow посылает запрос, а затем останавливает свой путь на `Receive Task` до ответа Inventory.

![OrderFlow и Inventory в двух pools. Запрос и результат соединяют участников через Message Flow.](orderflow-v3.svg)

*Рисунок 3.1 — OrderFlow ждёт ответ Inventory, прежде чем выбрать ветку наличия.* [BPMN](orderflow-v3.bpmn) · [SVG](orderflow-v3.svg)

1. Токен проходит `Send Task` «Запросить наличие». Исходящее сообщение `StockCheckRequested` содержит `orderId` и позиции заказа.
2. `Receive Task` «Получить результат» ждёт `StockCheckResult` для этого заказа. Результат содержит `orderId` и `stockAvailable`. Inventory показан как закрытый pool. Он отвечает за проверку остатков, а его внутренние действия остаются за границей модели.
3. Токен идёт по `Sequence Flow` к `Exclusive Gateway`. `true` приводит к учебному завершению «Товар доступен», `false` — к исходу `OUT_OF_STOCK`.

`Sequence Flow` определяет порядок действий внутри OrderFlow. `Message Flow` показывает обмен между pools. `Lane` можно использовать для разделения ответственности внутри одного участника. [OMG BPMN 2.0.2, §7.6 и §9.4](https://www.omg.org/spec/BPMN/2.0.2/PDF)

**Твой ход.** Ответ `StockCheckResult` содержит `orderId` другого заказа. Укажи, где остаётся токен и какое сопоставление должен выполнить адаптер в исполняемой версии.

## Совместимость и проверка

Рисунок экспортирован из `.bpmn` через `bpmn-to-image` 0.10.0. Модель учебная (`isExecutable="false"`). В Camunda 8.9 `Send Task` требует настройки job, а `Receive Task` использует подписку на сообщение с настроенной корреляцией. Показанный обмен описывает бизнес-контракт. [Send tasks](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/send-tasks/) · [Receive tasks](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/receive-tasks/)
