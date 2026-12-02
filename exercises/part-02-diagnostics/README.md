# LAB-201 — диагностика трёх экземпляров OrderFlow

[Все упражнения](../README.md) · [Маршрут Part 02](../../docs/part-02/README.md) · [Глава о диагностике](../../docs/part-02/guide.md#5-практика-диагностики-orderflow)

**Уровень — Middle/Middle+.** У вас три ключа процессов, а в журнале задач нет готового диагноза. Найдите штатный отказ по наличию, остановку после исчерпания retries и ожидание подтверждения оплаты.

## Подготовка

Запустите локальную Camunda и OrderFlow по [инструкции Part 02](../../docs/part-02/README.md#подготовка-в-windows). Перед диагностикой проверьте, что различаете [исчерпание retries](../../docs/part-02/incident-lab.md) и [открытую подписку на оплату](../../docs/part-02/payment-correlation-lab.md). В PowerShell 7 из корня репозитория подготовьте три случая.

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

## Что сдать

Для A, B и C запишите `processInstanceKey`, диагноз, два подтверждающих признака и следующий шаг. После самопроверки доведите оба активных экземпляра до конца по сценариям восстановления и подтверждения. По исходным ключам зафиксируйте их конечные события.

[Ключ для самопроверки](../../docs/part-02/diagnostics-key.md) · [Дальше — повторы обработки оплаты](../../docs/part-03/README.md)
