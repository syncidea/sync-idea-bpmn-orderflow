# Camunda 8 и Java Workers

От Service Task до корреляции оплаты

Выпуск проведёт вас от развёртывания BPMN из Spring Boot до отладки исполняемого процесса. В OrderFlow вы проверите две ветки наличия, восстановите заказ после incident и доставите подтверждение оплаты нужному экземпляру. Все лабораторные используют локальный кластер Camunda и одно Java-приложение.

Перед первым запуском пройдите [подготовку в Windows](README.md#подготовка-в-windows). Там указаны дистрибутивы, порядок запуска в трёх окнах PowerShell и признаки готовности стенда. В конце выпуска вы получите три ключа экземпляров и по наблюдениям поставите диагноз каждому.

<!-- page -->

## 1. От модели к исполнению

На схеме из первой части токен проходит через «Проверить наличие товара» и подходит к развилке. В Camunda такой переход требует конкретного результата. Откуда движок получит его и как узнает, что работу выполнил нужный обработчик?

В модели `OrderFlow_StockCheck` шаг проверки стал `Service Task`, а процесс помечен `isExecutable="true"`. В расширении Camunda тип job связывает задачу с обработчиком по строке `orderflow-check-stock`. В Spring Boot аннотация `@Deployment` разворачивает BPMN из classpath, а `@JobWorker` регистрирует обработчик для этого типа. [Модель v2](../../diagrams/chapter-02/orderflow-v2.bpmn) · [Исполняемая модель](../../src/main/resources/bpmn/orderflow-stock-check.bpmn) · [Запуск приложения](../../src/main/java/idea/sync/orderflow/OrderFlowApplication.java)

### Поднимите локальный кластер

Используйте Temurin 21.0.13.1+2, Maven 3.9.16 и архив Camunda 8.9.30. Worker собирается со Spring Boot 4.0.10 и Camunda Spring Boot Starter 8.9.29. Укажите JDK в `JAVA_HOME` и проверьте его через `mvn -v`. [Подготовка в Windows](README.md#подготовка-в-windows) · [Версии зависимостей](../adr/0004-part-02-runtime.md)

В PowerShell из каталога распакованной Camunda задайте адреса loopback и H2 для истории исполнения.

```powershell
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
$env:SERVER_ADDRESS = '127.0.0.1'
$env:MANAGEMENT_SERVER_ADDRESS = '127.0.0.1'
$env:CAMUNDA_API_GRPC_ADDRESS = '127.0.0.1'
$env:ZEEBE_BROKER_NETWORK_HOST = '127.0.0.1'
$env:CAMUNDA_SECURITY_AUTHENTICATION_UNPROTECTEDAPI = 'true'
$env:CAMUNDA_SECURITY_AUTHORIZATIONS_ENABLED = 'false'
$env:CAMUNDA_DATA_SECONDARYSTORAGE_TYPE = 'rdbms'
$env:CAMUNDA_DATA_SECONDARYSTORAGE_RDBMS_URL =
    'jdbc:h2:file:./data/orderflow-h2'
$env:CAMUNDA_DATA_SECONDARYSTORAGE_RDBMS_USERNAME = 'sa'
& .\bin\camunda.bat
```

Запрос `GET http://127.0.0.1:8080/v2/topology` должен вернуть сведения о брокере. Оставьте кластер запущенным. Во втором PowerShell из корня репозитория выполните сборку и запуск.

```powershell
mvn verify
& "$env:JAVA_HOME\bin\java.exe" -jar target/orderflow-0.1.0-SNAPSHOT.jar
```

В журнале найдите `Deployed Processes` с `OrderFlow_StockCheck` и сообщение о запуске `stockCheckWorker#checkStock`.

<!-- page -->

## 2. Job и переменные процесса

На входе в `Service Task` Camunda создаёт job. Worker суммирует количества из `items` по SKU, проверяет остатки и возвращает Boolean `stockAvailable`. Spring Boot Starter передаёт переменную при завершении job. На выходах `Exclusive Gateway` заданы FEEL-условия `= stockAvailable = true` и `= stockAvailable = false`. [Исходник Worker](../../src/main/java/idea/sync/orderflow/StockCheckWorker.java) · [Поведение Job Worker](https://docs.camunda.io/docs/8.9/apis-tools/camunda-spring-boot-starter/configuration/)

![Проверка наличия в OrderFlow с двумя выходами из Exclusive Gateway](../../src/main/resources/bpmn/orderflow-stock-check.bpmn)

*Рисунок 2.1 — Worker заполняет переменную, а шлюз направляет токен по одному из двух потоков.* [Исходник BPMN](../../src/main/resources/bpmn/orderflow-stock-check.bpmn)

### Запустите два заказа

В каждом запросе передайте `items` как массив позиций с непустой строкой `sku` и положительным целым JSON-числом `quantity` в диапазоне Java `int`. На учебном складе три экземпляра `BOOK`. Выполните команды в отдельном PowerShell.

```powershell
$api = 'http://127.0.0.1:8080/v2'
foreach ($quantity in 2, 4) {
    $body = @{
        processDefinitionId = 'OrderFlow_StockCheck'
        awaitCompletion = $true
        variables = @{ items = @(@{ sku = 'BOOK'; quantity = $quantity }) }
    } | ConvertTo-Json -Depth 5
    $result = Invoke-RestMethod -Uri "$api/process-instances" -Method Post `
        -ContentType 'application/json' -Body $body -TimeoutSec 20
    $result | Select-Object processInstanceKey, variables
}
```

| Заказ | `stockAvailable` | Конечное событие |
| --- | --- | --- |
| 2 × `BOOK` | `true` | `Event_StockAvailable` |
| 4 × `BOOK` | `false` | `Event_OutOfStock` |

По `processInstanceKey` найдите конечное событие в истории исполнения. Значение `false` означает штатное завершение job с переходом по ветке «Нет». [Команды проверки истории](README.md)

**Твой ход.** Передайте две позиции `BOOK` по два экземпляра. Предскажите результат до запуска и объясните, почему проверка отдельных строк дала бы другой ответ.

## 3. Retries и incident

Заказ с нулевым количеством не дошёл до развилки. В журнале один и тот же `jobKey` встретился трижды, а экземпляр остался активным. В какой точке остановился токен и что нужно исправить, чтобы продолжить этот же экземпляр?

В `zeebe:taskDefinition` задано `retries="3"`. При исключении стандартный обработчик Camunda Java Client отправляет `Fail Job` с числом оставшихся попыток на единицу меньше. После третьей ошибки счётчик доходит до нуля, Camunda создаёт `JOB_NO_RETRIES` и удерживает токен на `Task_CheckStock`. При штатном `stockAvailable=false` job завершается и токен уходит в ветку «Нет». [Поведение Spring Boot Starter](https://docs.camunda.io/docs/8.9/apis-tools/camunda-spring-boot-starter/configuration/#implicitly-failing-jobs) · [Incidents](https://docs.camunda.io/docs/8.9/components/concepts/incidents/)

### Воспроизведите ошибку

В PowerShell 7 из корня репозитория запустите оба варианта. Запрос напрямую к кластеру позволяет передать данные, которые штатная валидация заказа отсеяла бы до старта. Каждый запуск создаёт новый экземпляр и восстанавливает его после проверки. [Сценарий WORKER-002](../../scripts/verify_orderflow_incident.ps1)

```powershell
./scripts/verify_orderflow_incident.ps1
./scripts/verify_orderflow_incident.ps1 -InvalidQuantity 3.5
```

| Вход | Где отклоняется заказ | Состояние перед исправлением |
| --- | --- | --- |
| `0` | Worker проверяет положительное количество | `JOB_NO_RETRIES` |
| `3.5` | DTO отклоняет дробное JSON-число | `JOB_NO_RETRIES` |

### Восстановите тот же экземпляр

1. По `processInstanceKey` исправьте `items` в области процесса. В лабораторной количество меняется на 2.
2. По `jobKey` установите `changeset.retries=1` через `PATCH /v2/jobs/{jobKey}`.
3. По `incidentKey` разрешите incident. Worker снова получит job и обработает исправленный заказ. [API и команды восстановления](incident-lab.md)

По тому же `processInstanceKey` проверьте три результата. Incident стал `RESOLVED`, процесс стал `COMPLETED`, завершилось `Event_StockAvailable`. По `jobKey` в журнале видны три ошибки до восстановления.

**Твой ход.** Что изменится в истории экземпляра, если при восстановлении указать количество 4? Сначала предскажите конечное событие и значение `stockAvailable`, затем проверьте их в Camunda.

<!-- page -->

## 4. Корреляция подтверждения оплаты

Два экземпляра OrderFlow одновременно ждут оплату. Они подписаны на одно имя `PaymentConfirmed`. Что позволяет Camunda продолжить заказ A, оставив заказ B в ожидании?

![Payment отправляет сообщение, OrderFlow ждёт подтверждение оплаты](../../src/main/resources/bpmn/orderflow-payment-correlation.bpmn)

*Рисунок 4.1 — каждый токен остаётся в своём пуле. Message Flow обозначает обмен подтверждением.* [Исходник BPMN](../../src/main/resources/bpmn/orderflow-payment-correlation.bpmn)

### Как Camunda выбирает получателя

1. На `Intermediate Message Catch Event` OrderFlow открывает подписку. В ней хранится имя `PaymentConfirmed` и ключ из FEEL-выражения `= orderId`, вычисленный при входе в событие.
2. На `Intermediate Message Throw Event` процесс Payment создаёт job. Worker вызывает `newCorrelateMessageCommand()`, передаёт имя сообщения, `orderId` и переменную `paymentConfirmed=true`.
3. Camunda находит совпавшую подписку и возвращает ключ экземпляра заказа. Worker сохраняет ответ в экземпляре Payment как `matchedProcessInstanceKey`. [Исходник Worker](../../src/main/java/idea/sync/orderflow/PaymentConfirmationWorker.java) · [Message events](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/message-events/)

<!-- page -->

### Проверьте оба заказа

В PowerShell 7 запустите сценарий из корня репозитория. Он дожидается двух открытых подписок и подтверждает оплату сначала для ключа A, затем для B. [Сценарий WORKER-003](../../scripts/verify_orderflow_correlation.ps1)

```powershell
./scripts/verify_orderflow_correlation.ps1
```

Проверьте, что `FirstRecipient` и `SecondRecipient` содержат разные ключи экземпляров OrderFlow. Сценарий сверяет состояние заказов с историей после каждого подтверждения. [Проверка корреляции](payment-correlation-lab.md)

| Вход | Заказ A | Заказ B |
| --- | --- | --- |
| Ключ A | Завершён в `Event_OrderPaymentConfirmed` | `ACTIVE`, подписка открыта |
| Ключ B | Уже завершён | Завершён в `Event_OrderPaymentConfirmed` |

Синхронная команда требует открытой подписки. При обращении к ключу без подписки API возвращает HTTP 404. Корреляция сообщения и завершение job отправителя — отдельные команды. Повторная обработка после сбоя между ними требует идемпотентности. [Correlate message](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/correlate-message/)

**Твой ход.** Поменяйте порядок подтверждений. Проверьте, какой заказ завершится первым и какая подписка будет открыта до второго сообщения.

<!-- page -->

## 5. Практика диагностики OrderFlow

Вам передали три ключа экземпляров OrderFlow. У всех своя история. Как отличить штатный отказ по наличию от incident и обычного ожидания оплаты, если в двух случаях кластер возвращает `ACTIVE`?

### Подготовьте три экземпляра

Оставьте Camunda и приложение из первой лабораторной запущенными. Из корня репозитория выполните команды в PowerShell 7. [Условия задания LAB-201](../../exercises/part-02-diagnostics/README.md)

```powershell
$cases = ./exercises/part-02-diagnostics/start-cases.ps1
$cases | Format-Table
```

Сохраните три `processInstanceKey`. Для каждого ключа проверьте состояние экземпляра и историю элементов. Если процесс активен, найдите текущую задачу или событие, затем проверьте связанные incidents и подписки. Запросы для чтения есть в задании.

### Обоснуйте следующий шаг

1. Для каждого ключа запишите диагноз и два наблюдаемых признака. Укажите идентификатор BPMN-элемента, на котором основан вывод.
2. Для каждого активного экземпляра объясните, какие данные или какое событие позволят продолжить выполнение. Укажите, какой ключ нужен для следующей команды.
3. Проверьте, что после действия продолжается исходный экземпляр. Сопоставьте его ключ с конечным событием в истории.

**Критерий готовности.** У вас три диагноза, по два признака для каждого и проверенный результат действий с обоими активными экземплярами. [Ключ для самопроверки](diagnostics-key.md)

После выполнения остановите Worker и Camunda через Ctrl+C в их консолях. Три лабораторные и эта практика составляют локальный учебный маршрут. В следующей части разберём повторы при сбоях между сервисами и гарантии обработки. [Журнал проверок](technical-review.md)
