# BPMN-003 — три исхода ожидания оплаты

Товар уже зарезервирован, а ответа Payment ещё нет. Как закрыть ожидание, если результат не пришёл, и сохранить резерв для заказа, который успел оплатить покупатель?

![OrderFlow ждёт подтверждение, отказ или таймер. Отказ и таймер сходятся перед освобождением резерва.](orderflow-v4.svg)

*Рисунок 4.1 — одно сработавшее событие выбирает один путь из ожидания оплаты.* [BPMN](orderflow-v4.bpmn) · [SVG](orderflow-v4.svg)

После успешного резерва токен доходит до `Event-Based Gateway`. За ним расположены два `Intermediate Message Catch Event` и один `Intermediate Timer Catch Event`. Ветку определяет первое сработавшее событие. Длительность задана параметром `paymentTimeout`. Корреляция, таймаут и границы обработки поздних результатов описаны в [ADR 0003](../../docs/adr/0003-part-01-payment-wait.md).

| Сценарий | Что завершает ожидание | Что делает процесс |
|---|---|---|
| S01 | `PaymentConfirmed` | Передаёт запрос на подготовку к доставке и завершает путь с `FULFILLMENT_REQUESTED`. |
| S02 | `stockAvailable=false` до резерва | Завершает путь с `OUT_OF_STOCK`. Ожидание оплаты не открывалось. |
| S03 | `PaymentDeclined` | Освобождает резерв и завершает путь с `CANCELLED`. |
| S04 | Таймер | Освобождает резерв и завершает путь с `CANCELLED`. |

В S03 и S04 `Exclusive Gateway` на схождении пропускает токен из выбранного пути. `Parallel Gateway` в этой точке ждал бы токен из второй ветки, которая после выбора события уже не активируется. Конечные события показывают исходы на диаграмме. Контракт хранения бизнес-статуса относится к исполняемой части.

**Твой ход.** Сначала сработал таймер, затем пришло `PaymentConfirmed` для того же заказа. Проследи путь токена и объясни, почему исход этого ожидания сохраняется.

## Совместимость и проверка

XML содержит BPMN-события и FEEL-выражение `= duration(paymentTimeout)`. Для запуска в Camunda 8.9 потребуются настройки корреляции, задачи отправки с обработчиками и источник переменных `stockAvailable` и `paymentTimeout`. Модель учебная (`isExecutable="false"`). SVG экспортирован через `bpmn-to-image` 0.10.0. [Event-based gateway](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/event-based-gateways/) · [Message events](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/message-events/) · [Timer events](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/timer-events/)
