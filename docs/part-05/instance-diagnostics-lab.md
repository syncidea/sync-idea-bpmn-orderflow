# OPS-003 — диагностика заказа по ключу экземпляра

После выкладки поддержка передаёт три сообщения: заказ ждёт оплату, заказ завершился без маршрута, заказ остановился при вычислении решения. Как подтвердить каждое наблюдение и выяснить, какую версию модели получил конкретный экземпляр?

## Снимите показания

Из корня репозитория передайте ключ экземпляра в PowerShell 7. Команда обращается к локальной Camunda 8.9.30. Она читает запись экземпляра, активные BPMN-элементы, завершённые End Events, подписку, инциденты, вычисления DMN и только переменную `fulfillmentRoute` из области процесса. Запросы `POST .../search` выполняют поиск. [Скрипт диагностики](../../scripts/inspect_orderflow_fulfillment.ps1) · [Чтение экземпляра](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/get-process-instance/)

```powershell
./scripts/inspect_orderflow_fulfillment.ps1 -ProcessInstanceKey $key |
    ConvertTo-Json -Depth 6
```

Сначала найдите `ProcessDefinitionKey` и `ProcessDefinitionVersion`. Когда вычисление уже видно, сверьте `decisionDefinitionKey` из `DecisionEvaluations` с ключом DMN из ответа на развёртывание нужной пары. Номера версий BPMN и DMN принадлежат отдельным определениям. Совпадение номеров само по себе не подтверждает их связь. [Поиск вычислений DMN](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/search-decision-instances/) · [Сценарий с двумя версиями](rollout-lab.md)

| Наблюдение | Что его подтверждает |
| --- | --- |
| Заказ ждёт оплату | `ACTIVE`, открытая подписка `PaymentConfirmed` со статусом `CREATED` на `Event_FulfillmentPaymentConfirmed`. |
| Заказ готов к передаче | `COMPLETED` и `Event_FulfillmentReady`. В примере OPS-001 это маршрут `LOCAL_COURIER`. |
| Заказ требует ручной проверки | `COMPLETED`, `MANUAL_REVIEW` и `Event_FulfillmentReviewRequired`. |
| Для заказа нет маршрута | `COMPLETED`, `RouteVariableObserved=true`, значение `null` и `Event_FulfillmentRouteMissing`. |
| Вычисление остановилось | Активный `DECISION_EVALUATION_ERROR` на `Task_DetermineFulfillmentRoute`, вычисление DMN в состоянии `FAILED`. У диагностируемого экземпляра ещё нет End Event. |

`RouteVariableObserved=false` означает, что поиск пока не вернул переменную. Значение `null` при `RouteVariableObserved=true` означает, что запись есть и в ней сохранено пустое значение. История обновляется асинхронно, а скрипт выполняет несколько чтений. При свежем переходе и неполных данных повторите чтение по тому же ключу. Сразу после создания экземпляра чтение может вернуть HTTP 404. Если ответ повторяется, проверьте ключ и учебный кластер. [Согласованность чтения Camunda](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/orchestration-cluster-api-rest-data-fetching/)

Скрипт выводит первую страницу каждого поиска. Для учебных сценариев ниже этого достаточно. При разборе длинной истории используйте пагинацию API. [Поиск и пагинация](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/orchestration-cluster-api-rest-data-fetching/)

## Получите учебные экземпляры

Запустите [локальный кластер](../part-02/README.md#подготовка-в-windows) до шага сборки Java Worker. Для готовых исходов используйте ключи, которые вернут три знакомые лабораторные. `WaitingV1` в выводе OPS-001 уже оплачен к моменту проверки. Для наблюдения открытой подписки запустите отдельный экземпляр. [OPS-001](rollout-lab.md) · [DMN-002](../part-04/fulfillment-process-lab.md) · [LAB-401](../../exercises/part-04-diagnostics/README.md)

```powershell
$rollout = @(./scripts/verify_orderflow_rollout.ps1)
$fulfillment = @(./scripts/verify_orderflow_fulfillment_process.ps1)
$incident = ./exercises/part-04-diagnostics/reproduce-incident.ps1
```

Создайте заказ с `deliveryZone="LOCAL"`, дождитесь открытой подписки и передайте `$key` в команду диагностики.

```powershell
$api = 'http://127.0.0.1:8080/v2'
$pair = Get-Item 'decisions/part-04/fulfillment-after-payment.bpmn',
    'decisions/part-04/fulfillment-route.dmn'
$deploy = Invoke-RestMethod -Method Post -Uri "$api/deployments" -Form @{ resources = $pair } -TimeoutSec 15
$body = @{
    processDefinitionKey = $deploy.deployments.processDefinition.processDefinitionKey
    variables = @{ orderId = ('ops-003-' + [guid]::NewGuid()); pickupRequested = $false; deliveryZone = 'LOCAL' }
} | ConvertTo-Json -Depth 4
$waiting = Invoke-RestMethod -Method Post -Uri "$api/process-instances" -ContentType 'application/json' -Body $body -TimeoutSec 8
$key = $waiting.processInstanceKey
$query = @{
    filter = @{ processInstanceKey = $key; messageName = 'PaymentConfirmed'; messageSubscriptionState = 'CREATED' }
} | ConvertTo-Json -Depth 4
$deadline = [datetime]::UtcNow.AddSeconds(20)
do {
    $subscriptions = (Invoke-RestMethod -Method Post -Uri "$api/message-subscriptions/search" `
        -ContentType 'application/json' -Body $query -TimeoutSec 8).items
    if ($subscriptions) { break }
    Start-Sleep -Milliseconds 400
} while ([datetime]::UtcNow -lt $deadline)
if (!$subscriptions) { throw "Payment subscription is not visible for $key" }
```

**Твой ход.** Уровень Middle+. Сравните отчёты для `WaitingV1`, `AfterRolloutById` и `Missing zone`. Выпишите два поля, которые объясняют разницу между завершёнными заказами. Затем сравните отдельный ожидающий экземпляр и экземпляр с incident. Запишите для каждого ключ BPMN, следующий шаг расследования и запись, на которую вы ссылаетесь.

## Результат проверки

30 ноября 2026 года команды гайда проверены на Camunda 8.9.30 с H2. Получены пять отчётов с признаками из таблицы. У двух заказов OPS-001 ключи BPMN и DMN совпали с ключами своих развёртываний. Для `Missing zone` подтверждена запись `fulfillmentRoute=null`. Для incident подтверждено состояние вычисления `FAILED` при отсутствии записи маршрута. Отдельная проверка с неизвестным ключом вернула диагностику HTTP 404.
