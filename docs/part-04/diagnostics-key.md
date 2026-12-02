# LAB-401 — ключ для самопроверки

[Задание](../../exercises/part-04-diagnostics/README.md)

| Заказ | Диагноз | Подтверждение |
| --- | --- | --- |
| A | Зона известна, заказ требует ручной проверки. | `fulfillmentRoute=MANUAL_REVIEW`, `Event_FulfillmentReviewRequired`. |
| B | При отсутствии зоны в таблице нет подходящей строки. Шлюз выбирает поток по умолчанию. | `fulfillmentRoute=null`, `Event_FulfillmentRouteMissing`. |
| C | Подходят `Rule_LocalCourier` и `Rule_ManualReview`. Вычисление прерывается в задаче. | Активный `DECISION_EVALUATION_ERROR` на `Task_DetermineFulfillmentRoute`. В `errorMessage` указан `UNIQUE`. В истории этого экземпляра отсутствуют XOR и End Event. |
| D | Прямое вычисление по ID использует новую версию и возвращает `VERSION_PROBE`. BPMN вычисляет версию из совместного развёртывания и получает `LOCAL_COURIER`. | `decisionDefinitionKey` из `decision-instances/search` для экземпляра совпадает с ключом DMN из ответа на совместное развёртывание. Прямой вызов возвращает другой ключ. |

Для C верните `"OUTSIDE"` в `Rule_ManualReview`. При `pickupRequested=false` и зоне `LOCAL` останется только `Rule_LocalCourier`, а `OUTSIDE` по-прежнему пойдёт на ручную проверку. Скрипт DMN-001 сверяет оба случая по результату и `ruleId`. [Сценарии DMN-001](README.md#запуск-проверки)

После исправления проверьте новый экземпляр на новой совместно развёрнутой паре BPMN и DMN. Экземпляр C связан с версией процесса и DMN из своего развёртывания. Новое развёртывание само по себе не меняет эту привязку. [Привязка версий в Camunda 8.9](https://docs.camunda.io/docs/8.9/components/best-practices/modeling/choosing-the-resource-binding-type/)
