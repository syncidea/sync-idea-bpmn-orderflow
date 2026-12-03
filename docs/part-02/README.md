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

Для WORKER-001 у вас будут три окна PowerShell. В первом работает кластер Camunda. Во втором вы проверяете его готовность и отправляете запросы. В третьем запускаете Java-приложение с Worker. Проект и дистрибутив Camunda распаковываются в разные папки.

### Что скачать

| Компонент | Что выбрать |
| --- | --- |
| Учебный проект | В **Assets** скачайте `Sync-IDEA-BPMN-part-02-v1.0.zip` и распакуйте целиком. Если работаете через Git, откройте корень клона с `pom.xml`. [Релиз Part 02](https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0-part-02) |
| PowerShell | Запустите PowerShell **7** (`pwsh`). [Установка PowerShell](https://learn.microsoft.com/en-us/powershell/scripting/install/installing-powershell-on-windows) |
| Java | Temurin JDK **21.0.13.1+2**. Для Windows x64 выберите архив JDK `OpenJDK21U-jdk_x64_windows_hotspot_21.0.13.1_2.zip`. [Дистрибутив Temurin](https://github.com/adoptium/temurin21-binaries/releases/tag/jdk-21.0.13.1%2B2) |
| Maven | Архив `apache-maven-3.9.16-bin.zip` для сборки приложения. [Maven 3.9.16](https://archive.apache.org/dist/maven/maven-3/3.9.16/binaries/) |
| Camunda | Архив `camunda-zeebe-8.9.30.zip`. После распаковки найдите папку с `bin/camunda.bat`. H2 входит в дистрибутив. [Camunda 8.9.30](https://github.com/camunda/camunda/releases/tag/8.9.30) |

[Зависимости приложения и параметры стенда](../adr/0004-part-02-runtime.md)

### Проверка Java и Maven

Подставьте свой путь к JDK. В `JAVA_HOME` укажите каталог, в котором есть `bin/java.exe`. Настройки из команд действуют в текущем окне. Выполните блок в окнах кластера и приложения.

```powershell
$env:JAVA_HOME = 'C:\orderflow-tools\jdk-21.0.13.1+2'
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
$PSVersionTable.PSVersion
java -version
```

Ожидаются PowerShell с основной версией 7 и Java 21. В окне приложения добавьте Maven, указав путь к своей распакованной версии.

```powershell
$env:Path = "C:\orderflow-tools\apache-maven-3.9.16\bin;$env:Path"
mvn -v
```

В выводе ищите `Apache Maven 3.9.16` и `Java version: 21`.

### Запуск кластера

**Окно 1 · кластер.** После проверки JDK перейдите в каталог распакованной Camunda, где находится `bin/camunda.bat`. Порты 8080, 9600 и 26500–26502 должны быть свободны. Конфигурация ниже запускает учебный профиль на `127.0.0.1`. H2 хранит историю в каталоге `data` этой установки.

```powershell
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

**Окно 2 · проверка и запросы.** Проверьте, что REST API отвечает. При первом запуске дождитесь инициализации кластера, затем повторите запрос, если он ещё не подключается.

```powershell
Invoke-RestMethod -Uri 'http://127.0.0.1:8080/v2/topology' -TimeoutSec 5 |
    ConvertTo-Json -Depth 6
```

В ответе проверьте `gatewayVersion` со значением `8.9.30`. В списке `brokers` должна быть партиция с `role: leader` и `health: healthy`. Оставьте окно 1 открытым. Для лабораторных, которые обращаются к Camunda напрямую, здесь можно переходить к их REST-командам. [Ручная установка](https://docs.camunda.io/docs/8.9/self-managed/deployment/manual/install/) · [Настройка RDBMS](https://docs.camunda.io/docs/8.9/self-managed/deployment/manual/rdbms/configuration/)

### Запуск приложения и Worker

**Окно 3 · приложение.** После проверки JDK и Maven перейдите в корень проекта с `pom.xml`. При первой сборке Maven скачает зависимости. Приложение развернёт BPMN через `@Deployment` и зарегистрирует обработчик через `@JobWorker`.

```powershell
mvn verify
if ($LASTEXITCODE -ne 0) { throw 'Сборка OrderFlow не прошла' }
& "$env:JAVA_HOME\bin\java.exe" -jar .\target\orderflow-0.1.0-SNAPSHOT.jar
```

При успешной сборке Maven выведет `BUILD SUCCESS`. В журнале приложения дождитесь сообщения `Deployed Processes` с моделью `OrderFlow_StockCheck` и сообщения о запуске Worker `stockCheckWorker#checkStock`.

## Проверка двух веток

На складе 3 экземпляра `BOOK` и 1 экземпляр `CABLE`. Когда в окне приложения появятся сообщения о развёртывании модели и запуске Worker, вернитесь в окно 2 и отправьте два заказа. Запрос с `awaitCompletion` возвращает переменные после завершения процесса. История исполнения обновляется асинхронно, поэтому проверка конечного события опрашивает её с ограничением по времени. [Create process instance](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/create-process-instance/) · [Search element instances](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/search-element-instances/)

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

Начальная настройка завершена, когда видны оба конечных события из таблицы и у каждого заказа есть свой `processInstanceKey`. Оставьте Worker и кластер запущенными для WORKER-002, WORKER-003 и LAB-201. Когда закончите, остановите через Ctrl+C приложение, а затем кластер в соответствующих окнах.

## Если стенд не запустился

| Симптом | Что проверить |
| --- | --- |
| `java -version` показывает Java 8 или 17 | В этом же окне задайте `JAVA_HOME` и добавьте его `bin` в начало `Path`. Повторите проверку Java. |
| `mvn` не найден или использует другую Java | Добавьте `bin` Maven в `Path` окна приложения. Проверьте версию Maven и строку `Java version` командой `mvn -v`. |
| Не найден `pom.xml` или `bin/camunda.bat` | Для сборки откройте папку проекта с `pom.xml`. Для запуска кластера откройте каталог дистрибутива Camunda с `bin/camunda.bat`. |
| `/v2/topology` не отвечает или Camunda сообщает о занятом порте | Посмотрите журнал окна 1. Проверьте, закончил ли кластер старт и свободны ли указанные порты перед запуском. |
| Топология отвечает, а заказ не завершается | Убедитесь, что окно 3 открыто и в журнале есть сообщения о развёртывании модели и регистрации Worker. Затем проверьте историю по ключу экземпляра. [Диагностика](../../exercises/part-02-diagnostics/README.md) |

[Предыдущая часть — основы BPMN](../part-01/README.md) · [Следующая часть — повторная обработка](../part-03/README.md)
