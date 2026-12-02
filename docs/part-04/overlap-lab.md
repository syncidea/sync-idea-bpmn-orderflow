# Практика UNIQUE в таблице маршрутов

Сначала предскажите, какие строки подходят при `pickupRequested=false` и `deliveryZone="LOCAL"`, если в строке `Rule_ManualReview` заменить `"OUTSIDE"` на `-`. Затем запустите контрольную проверку. [Разбор таблицы](guide.md) · [Исходник DMN](../../decisions/part-04/fulfillment-route.dmn)

## Контрольное вычисление

Запустите [локальный кластер](../part-02/README.md#подготовка-в-windows). Этот блок рассчитан на PowerShell 7 и запуск из корня репозитория. Он создаёт временный файл с отдельным ID, развёртывает его и обращается к версии, которую только что получил из deployment. [Evaluate decision](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/evaluate-decision/)

```powershell
$ErrorActionPreference = 'Stop'
$api = 'http://127.0.0.1:8080/v2'
$id = 'OrderFlow_FulfillmentRouteOverlap'
$source = 'decisions/part-04/fulfillment-route.dmn'
$work = New-Item -ItemType Directory -Path (Join-Path $env:TEMP ('orderflow-overlap-' + [guid]::NewGuid()))
$probe = Join-Path $work.FullName 'fulfillment-route-overlap.dmn'
$dmn = Get-Content -Raw -Encoding UTF8 -LiteralPath $source
$dmn = $dmn.Replace('OrderFlow_FulfillmentRoute', $id)
$dmn = $dmn.Replace('<dmn:text>"OUTSIDE"</dmn:text>', '<dmn:text>-</dmn:text>')
Set-Content -LiteralPath $probe -Value $dmn -Encoding UTF8

$deployment = Invoke-RestMethod -Uri "$api/deployments" -Method Post `
    -Form @{ resources = (Get-Item -LiteralPath $probe) } -TimeoutSec 15
$definition = $deployment.deployments.decisionDefinition |
    Where-Object decisionDefinitionId -CEQ $id
$body = @{
    decisionDefinitionKey = $definition.decisionDefinitionKey
    variables = @{ pickupRequested = $false; deliveryZone = 'LOCAL' }
} | ConvertTo-Json -Depth 4
$result = Invoke-RestMethod -Uri "$api/decision-definitions/evaluation" `
    -Method Post -ContentType 'application/json' -Body $body -TimeoutSec 10
if ($result.failedDecisionDefinitionId -cne $id -or $result.failureMessage -notmatch 'UNIQUE') {
    throw 'Expected a UNIQUE hit-policy failure'
}
$result | Select-Object failedDecisionDefinitionId, failureMessage
```

## Самопроверка

Подходят `Rule_LocalCourier` и `Rule_ManualReview`. Пустой результат соответствует нулю совпадений. Здесь совпадений два, поэтому Camunda заполняет `failedDecisionDefinitionId` и `failureMessage`. Условие `"OUTSIDE"` ограничивает ручную проверку этой зоной и устраняет пересечение. [Политика UNIQUE](https://docs.camunda.io/docs/8.9/components/modeler/dmn/decision-table-hit-policy/)
