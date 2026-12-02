# LAB-501 — ключ для самопроверки

[Задание](../../exercises/part-05-rollout/README.md)

## Решение по кандидатам

- **A** получает код 1 на `Task_DetermineFulfillmentRoute.bindingType`. Продвижение останавливается на проверке контракта. Согласованная привязка — `deployment`.
- **B** получает код 0. `MANUAL_REVIEW` входит в допустимое множество маршрутов. Для выкладки нужен ещё сценарий с оплатой, `pickupRequested=false` и `deliveryZone="LOCAL"`. Он должен подтвердить `LOCAL_COURIER` и `Event_FulfillmentReady`. В контрольном прогоне B этот критерий нарушен. [Границы статической проверки](ci-contract-lab.md)

## Что подтверждает историю

| Сценарий | Пара ключей из deployment | Результат и конечное событие |
| --- | --- | --- |
| `WaitingV1` | BPMN v1 и DMN v1 | `LOCAL_COURIER`, `Event_FulfillmentReady`. |
| `AfterRolloutById` | BPMN v2 и DMN v2 | `MANUAL_REVIEW`, `Event_FulfillmentReviewRequired`. |
| `AfterRolloutByV1Key` | BPMN v1 и DMN v1 | `LOCAL_COURIER`, `Event_FulfillmentReady`. |

Числовые ключи зависят от прогона. Сверяются `ProcessDefinitionKey` и `DecisionEvaluations[].decisionDefinitionKey`. Все три заказа завершены. У `AfterRolloutById` завершённый End Event и маршрут подтверждают нарушение согласованного сценария.

## Запись для команды выкладки

`ops-read` читает историю при наличии прав на ID этого BPMN и DMN. Запрос на развёртывание требует `RESOURCE/CREATE`. Учётная запись диагностики этого права не имеет, поэтому в учебном стенде получает HTTP 403. [Проверенные права OPS-004](access-and-recovery-lab.md)

Приостановите продвижение B. Если согласованный BPMN v1 доступен и входы совместимы, запускающий клиент передаёт сохранённый `processDefinitionKey` v1 для новых стартов. Контрольный заказ должен использовать оба ключа из deployment v1, получить `LOCAL_COURIER` и завершиться `Event_FulfillmentReady`. По уже созданным экземплярам v2 соберите состояние, маршрут и выполненные внешние действия по исходным ключам. Дальнейшее восстановление зависит от этих наблюдений. [Контрольный прогон](rollout-lab.md)
