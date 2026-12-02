# OPS-001 — две версии OrderFlow во время выкладки

Местный курьер временно недоступен. Для новых заказов из зоны `LOCAL` команда вводит ручную проверку. Один заказ уже ждёт оплату. Как проверить, какое правило получит этот заказ и какой маршрут будет у заказа, созданного после выкладки?

![После подтверждения оплаты BPMN вычисляет маршрут и выбирает одно из трёх конечных событий](../../decisions/part-04/fulfillment-after-payment.svg)

*Рисунок 1.1 — исходный процесс выбора маршрута. Путь к задаче и XOR сохраняется в обеих версиях.* [Исходник BPMN](../../decisions/part-04/fulfillment-after-payment.bpmn)

## Что разворачиваем

Скрипт создаёт временные копии исходных BPMN и DMN. Для каждого прогона используются отдельные ID процесса и решения. В пределах одного прогона ID одинаковы в обеих версиях. В паре v2 меняется имя процесса, чтобы в deployment был изменённый BPMN-ресурс, и выход правила `Rule_LocalCourier` меняется на `MANUAL_REVIEW`. Выход остаётся в существующем контракте `fulfillmentRoute`. Обе версии сохраняют `bindingType="deployment"`. [Исходный DMN](../../decisions/part-04/fulfillment-route.dmn) · [Привязка решений в Camunda 8.9](https://docs.camunda.io/docs/8.9/components/best-practices/modeling/choosing-the-resource-binding-type/)

Запуск по `processDefinitionId` без номера версии выбирает последнюю активную версию BPMN. Запуск по `processDefinitionKey` выбирает конкретное определение. Когда экземпляр доходит до `Business Rule Task`, привязка `deployment` выбирает DMN из развёртывания его версии BPMN. Для проверки сопоставьте ключ процесса из ответа на старт и ключ DMN из истории вычисления с ключами из каждого deployment. [Создание экземпляра процесса](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/create-process-instance/)

## Проверка на учебном кластере

Запустите [Camunda 8.9.30 на loopback](../part-02/README.md#подготовка-в-windows) до шага сборки Java Worker. Из корня репозитория выполните команду в PowerShell 7. [Скрипт OPS-001](../../scripts/verify_orderflow_rollout.ps1)

```powershell
./scripts/verify_orderflow_rollout.ps1 | Format-List
```

Для всех трёх экземпляров `pickupRequested=false` и `deliveryZone="LOCAL"`. Скрипт сначала дожидается подписки первого экземпляра, затем разворачивает v2, запускает ещё два экземпляра и отправляет каждому `PaymentConfirmed` по своему `orderId`.

| Сценарий | Ожидаемая пара ключей | Маршрут | Конечное событие |
| --- | --- | --- | --- |
| `WaitingV1` — подписка открыта до выкладки v2 | BPMN v1 и DMN v1 | `LOCAL_COURIER` | `Event_FulfillmentReady` |
| `AfterRolloutById` — запуск по ID после выкладки v2 | BPMN v2 и DMN v2 | `MANUAL_REVIEW` | `Event_FulfillmentReviewRequired` |
| `AfterRolloutByV1Key` — запуск по ключу v1 после выкладки v2 | BPMN v1 и DMN v1 | `LOCAL_COURIER` | `Event_FulfillmentReady` |

Проверка считается успешной, если развёртывания вернули разные ключи BPMN и DMN, каждый старт выбрал ожидаемый BPMN, оплата попала в тот же экземпляр, а наблюдаемые ключ DMN, маршрут и конечное событие совпали с таблицей.

## Результат проверки

30 ноября 2026 года все три сценария прошли на Camunda 8.9.30 с H2 и повторились на том же кластере с новыми ID. Контрольные суммы исходных BPMN и DMN совпали до и после повторных прогонов.

В отдельной копии учебного дерева поменяли `bindingType="deployment"` на `bindingType="latest"` в исходном BPMN и запустили тот же скрипт. `WaitingV1` вычислил новую DMN. Проверка ключа остановила скрипт с кодом 1. [Варианты привязки Camunda 8.9](https://docs.camunda.io/docs/8.9/components/best-practices/modeling/choosing-the-resource-binding-type/)

**Твой ход.** Уровень Middle+. Команда хочет после выкладки временно направить часть новых заказов в v1. Какое поле отправить при старте и какой ключ взять из предыдущего deployment? Укажите, какие записи процесса и решения подтвердят переключение, и что произойдёт с уже созданным экземпляром v2.

Прогон показывает управление версиями при старте заказа. Миграция уже запущенного экземпляра и переключение реального трафика требуют отдельной процедуры.
