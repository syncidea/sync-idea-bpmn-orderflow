# ADR 0006 — выбор маршрута исполнения

**Статус — учебный контракт DMN-001.**

## Точка применения

В сценарии S01 OrderFlow получает `PaymentConfirmed` и передаёт запрос в Delivery. В part-04 выбор маршрута расположен между подтверждением оплаты и этим запросом. [DMN-001](../part-04/README.md) вычисляет таблицу через API. [DMN-002](../part-04/fulfillment-process-lab.md) показывает вызов через `Business Rule Task` и заканчивается на классификации результата до интеграции с Delivery. [Учебное ТЗ](../02-orderflow-spec.md) · [Сценарий S01](../../diagrams/final/README.md)

## Контракт решения

| Поле | Тип | Значение |
| --- | --- | --- |
| `pickupRequested` | Boolean | Явный выбор самовывоза. При `true` зона доставки не влияет на результат. |
| `deliveryZone` | String | При `pickupRequested=false` используется `LOCAL`, `REMOTE` или `OUTSIDE`. Зону определяет входной контракт учебного сценария. |
| `fulfillmentRoute` | String | `PICKUP`, `LOCAL_COURIER`, `STANDARD_SHIPMENT` или `MANUAL_REVIEW` при совпадении с одним правилом. |

`OUTSIDE` означает известный адрес вне учебного покрытия. Для него предусмотрена ручная обработка. Если зона при доставке отсутствует или не распознана, совпадений нет. Отсутствие `pickupRequested` тоже оставляет решение без маршрута. Потребитель должен отличать пустой результат от `MANUAL_REVIEW` при подключении к BPMN. [Таблица](../../decisions/part-04/fulfillment-route.dmn)

Используем hit policy `UNIQUE`. На допустимых входах совпадает одно правило. Если при вычислении подходят две строки, движок сообщает об ошибке. Нотация — OMG DMN 1.3. Целевой движок лабораторной — Camunda 8.9.30 с локальным стеком OrderFlow. [DMN 1.3](https://www.omg.org/spec/DMN/1.3) · [Hit policy](https://docs.camunda.io/docs/8.9/components/modeler/dmn/decision-table-hit-policy/) · [Стек](0004-part-02-runtime.md)

## Исходы BPMN

`Business Rule Task` сохраняет результат в `fulfillmentRoute`. Три маршрута ведут к исходу готовности к передаче. `MANUAL_REVIEW` даёт исход ручной проверки. При `null` отдельный исход фиксирует отсутствие маршрута, чтобы потребитель истории мог отличить неполные данные от штатной ручной обработки. BPMN и DMN поставляются парой, связанной через `bindingType="deployment"`. [Модель BPMN](../../decisions/part-04/fulfillment-after-payment.bpmn)
