# LAB-201 — диагностика трёх экземпляров OrderFlow

**Уровень — Middle/Middle+.** У вас три ключа процессов, а в журнале задач нет готового диагноза. Найдите штатный отказ по наличию, остановку после исчерпания retries и ожидание подтверждения оплаты.

## Подготовка

Запустите локальную Camunda и OrderFlow по [инструкции part-02](../../docs/part-02/README.md#подготовка-в-windows). В PowerShell 7 из корня репозитория подготовьте три случая.

```powershell
$cases = ./exercises/part-02-diagnostics/start-cases.ps1
$cases | Format-Table
```

Скрипт перемешивает сценарии и выводит A, B и C с их `processInstanceKey`. Зафиксируйте эти три ключа для всей практики.

## Диагноз

1. Определите состояние каждого экземпляра и его последний существенный BPMN-элемент.
2. Запишите для каждого диагноза два признака из API или Operate. Например, состояние экземпляра и конкретное конечное событие, тип incident или открытую подписку.
3. Для двух активных экземпляров объясните, что должно произойти дальше. Обоснуйте, почему одного поля `state` мало для диагноза.

Запросы ниже читают состояние и историю одного случая. Поменяйте `A` на `B` и `C` для остальных.

```powershell
$api = 'http://127.0.0.1:8080/v2'
$key = ($cases | Where-Object Case -eq 'A').ProcessInstanceKey
Invoke-RestMethod -Uri "$api/process-instances/$key" -TimeoutSec 5

$query = @{ filter = @{ processInstanceKey = $key } } | ConvertTo-Json
foreach ($endpoint in 'element-instances', 'incidents', 'message-subscriptions', 'variables') {
    $request = @{
        Uri = "$api/$endpoint/search"
        Method = 'Post'
        ContentType = 'application/json'
        Body = $query
        TimeoutSec = 5
    }
    [pscustomobject]@{ Resource = $endpoint; Items = (Invoke-RestMethod @request).items }
}
```

Критерий готовности — три диагноза с двумя признаками каждый. После самопроверки доведите оба активных экземпляра до конца по знакомым сценариям восстановления и подтверждения. По исходным ключам проверьте их конечные события.
