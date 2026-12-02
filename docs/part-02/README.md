# Part 02 — Camunda 8 и Java Workers

[Главная](../../README.md) · [Навигатор](../README.md) · [Гайд](guide.md) · [Скачать выпуск](https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0-part-02)

Что происходит между входом токена в `Service Task` и выбором ветки `Exclusive Gateway`?

В `OrderFlow_StockCheck` движок создаёт job типа `orderflow-check-stock`. Java Worker читает `items` и завершает job, передавая Boolean `stockAvailable`. Только после завершения задачи движок вычисляет условия исходящих веток шлюза. `false` означает штатный бизнес-результат, при котором процесс завершается по ветке «Нет». [Модель BPMN](../../src/main/resources/bpmn/orderflow-stock-check.bpmn) · [SVG](../../src/main/resources/bpmn/orderflow-stock-check.svg) · [Код Worker](../../src/main/java/idea/sync/orderflow/StockCheckWorker.java)

## Порядок работы

Сначала подготовьте локальный стенд и запустите приложение. Затем выполните три лабораторные и попробуйте поставить диагноз по истории незнакомых экземпляров.

| Задание | Что сделать | Что искать в результате |
| --- | --- | --- |
| [WORKER-001 — проверка остатков](#проверка-двух-веток) | Запустить два заказа с разным количеством одного товара. | Boolean `stockAvailable` и разные ID конечных событий. |
| [WORKER-002 — восстановление после incident](incident-lab.md) | Исчерпать retries на ошибочном входе и восстановить выполнение. | `JOB_NO_RETRIES` на задаче. После исправления завершается экземпляр с исходным ключом. |
| [WORKER-003 — корреляция оплаты](payment-correlation-lab.md) | Отправить подтверждения двум ожидающим заказам с разными `orderId`. | Первое сообщение завершает нужный экземпляр. У второго до своего сообщения остаётся подписка. |
| [LAB-201 — самостоятельная диагностика](../../exercises/part-02-diagnostics/README.md) | Разобрать три экземпляра по их ключам. | У каждого вывода есть два подтверждения из истории или состояния Camunda. |

[Контрольные сценарии](technical-review.md) · [Комплект выпуска](release-notes.md) · [Версии стека](../adr/0004-part-02-runtime.md)

## Подготовка в Windows

Для кластера понадобятся Temurin JDK 21.0.13.1+2 и распакованный `camunda-zeebe-8.9.30.zip`. Для сборки приложения также нужен Maven 3.9.16. Укажите JDK 21 в `JAVA_HOME` и перед сборкой убедитесь, что `mvn -v` использует его. Версии приложения и параметры локального кластера зафиксированы в ADR. [Temurin](https://github.com/adoptium/temurin21-binaries/releases/tag/jdk-21.0.13.1%2B2) · [Maven 3.9.16](https://archive.apache.org/dist/maven/maven-3/3.9.16/binaries/) · [Архив Camunda](https://github.com/camunda/camunda/releases/tag/8.9.30) · [Версии](../adr/0004-part-02-runtime.md)

### Запуск кластера

В PowerShell 7 из каталога распакованной Camunda запустите кластер. H2 использует каталог `data` этой установки. Порты 8080, 9600 и 26500–26502 должны быть свободны.

```powershell
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
$env:SERVER_ADDRESS = '127.0.0.1'
$env:MANAGEMENT_SERVER_ADDRESS = '127.0.0.1'
$env:CAMUNDA_API_GRPC_ADDRESS = '127.0.0.1'
$env:ZEEBE_BROKER_NETWORK_HOST = '127.0.0.1'
$env:CAMUNDA_SECURITY_AUTHENTICATION_UNPROTECTEDAPI = 'true'
$env:CAMUNDA_SECURITY_AUTHORIZATIONS_ENABLED = 'false'
$env:CAMUNDA_DATA_SECONDARYSTORAGE_TYPE = 'rdbms'
$env:CAMUNDA_DATA_SECONDARYSTORAGE_RDBMS_URL = 'jdbc:h2:file:./data/orderflow-h2'
$env:CAMUNDA_DATA_SECONDARYSTORAGE_RDBMS_USERNAME = 'sa'
& .\bin\camunda.bat
```

После запуска кластера `GET http://127.0.0.1:8080/v2/topology` должен вернуть сведения о брокере. Оставьте кластер запущенным. [Ручная установка](https://docs.camunda.io/docs/8.9/self-managed/deployment/manual/install/) · [Настройка RDBMS](https://docs.camunda.io/docs/8.9/self-managed/deployment/manual/rdbms/configuration/)

Если лабораторная использует кластер напрямую через REST, переходите к её командам после проверки топологии.

### Запуск приложения и Worker

Во втором PowerShell из корня репозитория соберите и запустите Worker. Приложение развернёт BPMN через `@Deployment` и зарегистрирует обработчик через `@JobWorker`.

```powershell
mvn verify
& "$env:JAVA_HOME\bin\java.exe" -jar target/orderflow-0.1.0-SNAPSHOT.jar
```

Дождитесь сообщения `Deployed Processes` с моделью `OrderFlow_StockCheck` и сообщения о запуске Worker `stockCheckWorker#checkStock`.

## Проверка двух веток

На складе 3 экземпляра `BOOK` и 1 экземпляр `CABLE`. Отправьте два заказа в отдельном PowerShell после развёртывания модели. Запрос с `awaitCompletion` возвращает переменные после завершения процесса. История исполнения обновляется асинхронно, поэтому проверка конечного события опрашивает её с ограничением по времени. [Create process instance](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/create-process-instance/) · [Search element instances](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/search-element-instances/)

```powershell
$ErrorActionPreference = 'Stop'
$api = 'http://127.0.0.1:8080/v2'
foreach ($quantity in 2, 4) {
    $body = @{
        processDefinitionId = 'OrderFlow_StockCheck'
        awaitCompletion = $true
        variables = @{ items = @(@{ sku = 'BOOK'; quantity = $quantity }) }
    } | ConvertTo-Json -Depth 5

    $result = Invoke-RestMethod -Method Post -ContentType 'application/json' `
        -Uri "$api/process-instances" -Body $body -TimeoutSec 20
    $expected = $quantity -eq 2
    if ($result.variables.stockAvailable -isnot [bool] -or
        $result.variables.stockAvailable -ne $expected) {
        throw "Unexpected result for quantity $quantity"
    }

    $expectedEnd = if ($expected) { 'Event_StockAvailable' } else { 'Event_OutOfStock' }
    $filter = @{ filter = @{ processInstanceKey = $result.processInstanceKey } } |
        ConvertTo-Json -Depth 3
    for ($attempt = 0; $attempt -lt 16; $attempt++) {
        $history = Invoke-RestMethod -Method Post -ContentType 'application/json' `
            -Uri "$api/element-instances/search" -Body $filter -TimeoutSec 5
        $endIds = @($history.items | Where-Object {
            $_.type -eq 'END_EVENT' -and $_.state -eq 'COMPLETED'
        } | ForEach-Object elementId)
        if ($endIds.Count -gt 0) { break }
        Start-Sleep -Milliseconds 500
    }
    if ($endIds.Count -ne 1 -or $endIds[0] -ne $expectedEnd) {
        throw "Unexpected end event for process $($result.processInstanceKey)"
    }
    [pscustomobject]@{
        Quantity = $quantity
        StockAvailable = $result.variables.stockAvailable
        EndEvent = $endIds[0]
        ProcessInstanceKey = $result.processInstanceKey
    }
}
```

Результат локальной проверки 27 ноября 2026 года на Camunda 8.9.30 и H2.

| Количество `BOOK` | `stockAvailable` | Завершённое событие |
| --- | --- | --- |
| 2 | `true` | `Event_StockAvailable` |
| 4 | `false` | `Event_OutOfStock` |

`mvn verify` прошёл на Temurin 21.0.13.1+2 и Maven 3.9.16, десять тестов без ошибок. Проверка входного контракта отклоняет дробные значения и строки в `quantity`. [Контрольные сценарии](technical-review.md)

Попробуйте передать две строки `BOOK` по 2 экземпляра и предскажите результат. Проверка суммирует количества одинаковых SKU. Запуск Worker и повторные вызовы читают фиксированные остатки. Резервирование будет отдельным сценарием.

Оставьте Worker и кластер запущенными для WORKER-002, WORKER-003 и LAB-201. Когда закончите работу со стендом, остановите оба процесса через Ctrl+C в их консолях.

[Предыдущая часть — основы BPMN](../part-01/README.md) · [Следующая часть — повторная обработка](../part-03/README.md)
