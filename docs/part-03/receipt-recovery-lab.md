# REL-004 — завершение job по квитанции

Отправитель получил HTTP 404 при второй активации. Получатель уже дошёл до конца процесса. Как завершить исходную job, если результат первой команды correlation потерян для отправителя?

## Как работает восстановление

1. Job Payment содержит `orderId`, `paymentEventId` и `expectedReceiverKey`. В лабораторной ключ получателя передаётся при старте Payment и сохраняется в переменных этого экземпляра.
2. Первый Worker отправляет `PaymentConfirmed` с `paymentReceipt`. OrderFlow принимает сообщение и сохраняет квитанцию. Тест завершает работу первого Worker до команды `Complete Job`.
3. После таймаута второй Worker получает тот же `jobKey`. Повтор корреляции возвращает HTTP 404. Worker читает квитанцию из корневой области `expectedReceiverKey`.
4. При совпадении `orderId` и `paymentEventId` Worker отправляет `Complete Job` для исходного `jobKey` и сохраняет `matchedProcessInstanceKey` в процессе Payment. [Контракт квитанции](../adr/0005-payment-confirmation-receipt.md) · [Complete job](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/complete-job/)

Квитанция с другим идентификатором относится к другому событию, и job остаётся незавершённой. В этом тесте второй Worker открывается после проверки видимости исходной квитанции. Отдельный сценарий показывает, как отложить job при пустом чтении истории. [REL-005](deferred-receipt-lab.md)

## Воспроизведение

Запустите локальный кластер по [инструкции part-02](../part-02/README.md#подготовка-в-windows). Из корня репозитория в PowerShell выполните команду.

```powershell
mvn "-Dtest=PaymentRedeliveryLabTest#completesRedeliveredJobOnlyForAMatchingPaymentReceipt" "-Dorderflow.runReceiptRecoveryLab=true" test
```

Тест разворачивает лабораторную копию BPMN и использует уникальный для запуска тип job. Два Java Workers поднимаются в тесте. [Сценарий проверки](../../src/test/java/idea/sync/orderflow/PaymentRedeliveryLabTest.java) · [Запись и чтение квитанции](../../src/test/java/idea/sync/orderflow/PaymentReceipt.java)

| Случай | Фактический результат на Camunda 8.9.30 |
| --- | --- |
| Повтор исходного события | Сохранились `jobKey` и retries. Payment дошёл до `Event_PaymentConfirmationSent`. В истории OrderFlow осталась одна успешная корреляция. |
| Новый `paymentEventId` для того же заказа | Payment остался на `Event_ThrowPaymentConfirmed`. У получателя сохранилась квитанция исходного события. |

После проверки тест отменяет контрольный экземпляр Payment для нового события. Поведение готового приложения part-02 сохраняет исходный контракт. Механика восстановления реализована в интеграционной лабораторной.

**Твой ход.** Укажите, какие данные из job отправителя и истории OrderFlow нужны, чтобы объяснить, почему первый экземпляр Payment завершился, а второй остался активным.
