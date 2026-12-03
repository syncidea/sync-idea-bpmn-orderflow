# Повторная обработка в Camunda 8

Таймаут job, квитанции и retry backoff

В этой части вы исследуете разрыв между корреляцией сообщения и завершением job. На OrderFlow проверите, почему HTTP 404 приходит и до открытия подписки, и после приёма сообщения. Затем проследите повторную активацию job и восстановите результат отправки по квитанции получателя.

Для REL-001 запустите Camunda 8.9.30 и приложение OrderFlow. В REL-002–005 интеграционные тесты сами запускают Java-клиенты и подключаются к локальному кластеру. [Подготовка в Windows](../part-02/README.md#подготовка-в-windows) · [Подготовка к лабораторным Part 03](README.md#перед-началом)

<!-- page -->

## 1. Два случая HTTP 404

Payment повторно отправляет подтверждение, а Camunda отвечает HTTP 404. Подписка могла ещё не открыться или уже принять сообщение. Чтобы разобраться, в REL-001 мы отправим один и тот же запрос в три разных момента.

При входе в `Intermediate Message Catch Event` Camunda открывает подписку на `PaymentConfirmed` с ключом из `= orderId`. Команда `POST /v2/messages/correlation` ищет открытую подписку и не буферизует сообщение. [Correlate message](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/correlate-message/)

![Payment передаёт подтверждение ожидающему процессу OrderFlow](../../src/main/resources/bpmn/orderflow-payment-correlation.bpmn)

*Рисунок 1.1 — OrderFlow принимает сообщение только при открытой подписке на событии ожидания.* [Исходник BPMN](../../src/main/resources/bpmn/orderflow-payment-correlation.bpmn)

Из корня репозитория запустите в PowerShell 7. [Сценарий REL-001](../../scripts/verify_orderflow_payment_replay.ps1)

```powershell
./scripts/verify_orderflow_payment_replay.ps1
```

| Момент | HTTP | Что видно в истории |
| --- | --- | --- |
| До старта | 404 | После старта подписка открыта. |
| При открытой подписке | 200 | Camunda возвращает `messageKey`, заказ завершается. |
| После завершения | 404 | В истории одна корреляция с исходным `messageKey`. |

**Твой ход.** Как по истории отличить раннюю отправку от повтора после доставки? [Полный разбор REL-001](README.md)

<!-- page -->

## 2. Таймаут активации job

Теперь сместим точку отказа к отправителю. Первый Worker успел получить HTTP 200, а OrderFlow дошёл до конечного события. Сам Payment всё ещё ждёт на `Event_ThrowPaymentConfirmed`. Что будет с активированной job после ухода первого Worker?

Корреляция и `Complete Job` — отдельные команды. Когда job остаётся активированной до дедлайна, Camunda снова выдаёт её Worker с тем же `jobKey`. Число оставшихся retries при истечении таймаута сохраняется. [Таймаут активации](https://docs.camunda.io/docs/8.9/components/concepts/job-workers/#timeouts) · [Исходник Worker](../../src/main/java/idea/sync/orderflow/PaymentConfirmationWorker.java)

### Посмотрите на обе активации

Оставьте локальный кластер запущенным. Тест сам зарегистрирует двух Java Workers и создаст экземпляры из копии модели. Из корня репозитория выполните команду в PowerShell.

```powershell
mvn "-Dtest=PaymentRedeliveryLabTest" "-Dorderflow.runRedeliveryLab=true" test
```

1. Первый Worker получает job, отправляет `PaymentConfirmed` и возвращается из обработчика. Команду `Complete Job` тест опускает, моделируя сбой после доставки.
2. Тест закрывает первого Worker и ждёт `Event_OrderPaymentConfirmed` у получателя. У отправителя в этот момент активен `Event_ThrowPaymentConfirmed`.
3. После восьмисекундного таймаута второй Worker получает ту же job. Повтор корреляции встречает закрытую подписку и возвращает HTTP 404. [Java-тест](../../src/test/java/idea/sync/orderflow/PaymentRedeliveryLabTest.java)

В строке журнала REL-002 ищите `retries=3->3` и `correlation=200->404`. Тест сравнивает `jobKey` и ключ экземпляра Payment у обеих активаций. Он подтверждает, что дедлайн первой активации истёк до второй. [Проверка REL-002](job-redelivery-lab.md)

Тест закрывает первого Worker до запуска второго. В работающей системе первый обработчик может продолжать работу после дедлайна, пока второй уже получил эту job. Поэтому внешний эффект обработки должен сохранять корректный результат и при повторном вызове. [Повторная доставка job](https://docs.camunda.io/docs/8.9/components/concepts/job-workers/#timeouts)

**Твой ход.** Второй Worker видит HTTP 404 и прежний `jobKey`. Какое подтверждение у получателя понадобилось бы, чтобы безопасно отправить `Complete Job`? В следующей главе привяжем это подтверждение к идентификатору события оплаты.

<!-- page -->

## 3. Квитанция получателя

Два подтверждения оплаты одного заказа вернули HTTP 404. Первое повторяет исходное событие. Второе сообщает об отдельном событии. Как отправителю понять, какую job можно завершить?

В лабораторных REL-003–005 источник один раз назначает `paymentEventId`. Отправитель сохраняет его при повторах и передаёт в `PaymentConfirmed` объект `paymentReceipt` с `orderId` и `paymentEventId`. Camunda переносит объект в область OrderFlow при приёме сообщения. Ключ `expectedReceiverKey` задан заранее и используется при поиске квитанции. Корреляция по-прежнему идёт по `orderId` и имени сообщения. [Контракт квитанции](../adr/0005-payment-confirmation-receipt.md) · [Переменные сообщения](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/message-events/#variable-mappings)

### Проверьте, какое событие принято

После HTTP 404 ищите переменную `paymentReceipt` по `processInstanceKey` и `scopeKey`. Оба ключа указывают на корневую область ожидаемого экземпляра. Затем сравните `orderId` и `paymentEventId` с исходящим событием. В REL-003 новый Java Client читает сохранённую квитанцию и различает два события одного заказа. [Чтение квитанции](../../src/test/java/idea/sync/orderflow/PaymentReceipt.java) · [Поиск переменных](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/search-variables/)

```powershell
mvn "-Dtest=PaymentReceiptLabTest" "-Dorderflow.runReceiptLab=true" test
```

### Завершите исходную job

В REL-004 после таймаута второй Worker получает исходный `jobKey`. При совпадении квитанции он выполняет `Complete Job` для этого ключа и сохраняет `matchedProcessInstanceKey` у Payment. В истории получателя остаётся одна успешная корреляция. При другом `paymentEventId` контрольный Payment остаётся на `Event_ThrowPaymentConfirmed` до очистки тестом. [Сценарий REL-004](receipt-recovery-lab.md) · [Complete Job](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/complete-job/)

```powershell
mvn "-Dtest=PaymentRedeliveryLabTest" `
    "-Dorderflow.runReceiptRecoveryLab=true" test
```

**Твой ход.** В двух job один `orderId`, а в истории одна квитанция. Какие поля нужно сопоставить, чтобы определить, какой `jobKey` завершить? [REL-003](payment-receipt-lab.md)

<!-- page -->

## 4. Отложенный повтор

Заказ уже завершился, а поиск `paymentReceipt` пока пуст. Поисковый API читает асинхронно обновляемую историю, поэтому пустой ответ оставляет результат отправки неизвестным. Как дать истории время обновиться и ограничить число попыток? [Поиск переменных](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/search-variables/)

В REL-005 Worker после HTTP 404 и пустого чтения отправляет `Fail Job`. Он передаёт `job.getRetries() - 1` и задаёт `retryBackoff = PT2S`, то есть паузу в две секунды. Следующая активация приносит тот же `jobKey`. Worker снова читает квитанцию и при совпадении завершает Payment. При нуле retries Camunda создаёт incident. [Job Workers](https://docs.camunda.io/docs/8.9/components/concepts/job-workers/#completing-or-failing-jobs)

```powershell
mvn "-Dtest=PaymentRedeliveryLabTest" `
    "-Dorderflow.runDeferredReceiptLab=true" test
```

Тест заранее убеждается, что история содержит квитанцию, и подставляет пустой ответ при первом чтении. После `Fail Job` второй Worker сразу начинает запрашивать job, а после активации читает историю через API Camunda. Тест сравнивает исходный `jobKey` и проверяет, что от первого чтения до новой активации прошло не меньше двух секунд. [Сценарий REL-005](deferred-receipt-lab.md) · [Java-тест](../../src/test/java/idea/sync/orderflow/PaymentRedeliveryLabTest.java)

| Причина активации | Retries | Что изменилось |
| --- | --- | --- |
| Истёк таймаут job | `3 → 3` | Дедлайн первой активации истёк. |
| Worker отправил `Fail Job` | `3 → 2` | Worker уменьшил retries и задал паузу. |

### Практика по трём наблюдениям

**Твой ход.** Уровень Middle. После HTTP 404 для `order-7` и события `pay-21` Worker ищет квитанцию в ожидаемом экземпляре. A — квитанция `order-7 / pay-21`. B — `order-7 / pay-22`. C — пустой ответ. Для каждого варианта укажите, что известно о приёме `pay-21`, отправит ли Worker команду после чтения и что произойдёт с исходной job и retries. Сверьте решение с [REL-004](receipt-recovery-lab.md) и [REL-005](deferred-receipt-lab.md).
