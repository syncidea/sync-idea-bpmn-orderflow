# Part 03 — Повторная обработка в Camunda 8

[Главная](../../README.md) · [Навигатор](../README.md) · [Гайд](guide.md) · [Скачать выпуск](https://github.com/syncidea/sync-idea-bpmn-orderflow/releases/tag/v1.0.1-part-03)

Почему один и тот же ответ HTTP 404 может означать, что подтверждение оплаты отправили слишком рано или что заказ уже его получил?

## Перед началом

1. Если ещё не проходили [WORKER-003](../part-02/payment-correlation-lab.md), проверьте, как `PaymentConfirmed` находит заказ по `orderId`.
2. Для REL-001 запустите [кластер и приложение](../part-02/README.md#подготовка-в-windows). REL-002–005 используют локальный кластер и Java-клиенты из интеграционных тестов. Запускайте их отдельными командами Maven со страниц лабораторных.
3. Идите по порядку от REL-001 к REL-005. Сначала научитесь отличать два случая HTTP 404, затем сравните `jobKey`, retries и квитанцию при повторной обработке.

## REL-001 — повтор синхронной корреляции

В [part-02](../part-02/payment-correlation-lab.md) Worker отправляет `PaymentConfirmed` в Camunda, получает ключ экземпляра OrderFlow, а затем завершает свою job. При сбое между этими командами OrderFlow может уже продолжить выполнение, пока job отправителя остаётся незавершённой. В этой лабораторной повтор команды исследуется через REST API синхронной корреляции. [Java Worker](../../src/main/java/idea/sync/orderflow/PaymentConfirmationWorker.java) · [Correlate message](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/correlate-message/)

Стенд использует [модель оплаты](../../src/main/resources/bpmn/orderflow-payment-correlation.bpmn) и [стек part-02](../adr/0004-part-02-runtime.md). Запустите кластер и приложение по [инструкции](../part-02/README.md#подготовка-в-windows), затем выполните в PowerShell 7 из корня проекта.

```powershell
./scripts/verify_orderflow_payment_replay.ps1
```

Сценарий генерирует уникальный `orderId`. Он трижды отправляет одну команду `POST /v2/messages/correlation` с `PaymentConfirmed` и тем же ключом. Между первым и вторым запросом запускается `OrderFlow_AwaitPaymentConfirmation`. Перед вторым запросом проверяется открытая подписка, перед третьим — завершение экземпляра. [Скрипт проверки](../../scripts/verify_orderflow_payment_replay.ps1)

| Момент отправки | Ответ Camunda | Наблюдение |
| --- | --- | --- |
| До старта экземпляра | HTTP 404 | Подписка ещё отсутствует. Старт с тем же `orderId` доходит до открытой подписки. |
| После открытия подписки | HTTP 200 | В ответе есть ключ исходного экземпляра и `messageKey`. Заказ достигает `Event_OrderPaymentConfirmed`. |
| После завершения экземпляра | HTTP 404 | Подписка уже потреблена. В истории есть одна успешная корреляция с исходным `messageKey` и ключом экземпляра. |

Результат воспроизведён на Camunda 8.9.30 с H2. Синхронная команда работает с открытыми подписками и не буферизует сообщение. История корреляций обновляется асинхронно. Скрипт ждёт запись и сверяет `messageKey`, `processInstanceKey` и `Event_CatchPaymentConfirmed`. [Correlate message](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/correlate-message/) · [Поиск корреляций](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/search-correlated-message-subscriptions/)

**Твой ход.** Представьте, что отправитель получил только последний HTTP 404. Назовите два возможных состояния получателя и укажите, каким наблюдением из лабораторной их различить. Запустите сценарий повторно и сверьте ответы по новому `orderId`.

## REL-002 — повторная активация job

Java Worker успешно коррелирует сообщение и оставляет job незавершённой. После таймаута второй Worker получает тот же `jobKey` с прежними retries. Повтор корреляции возвращает HTTP 404, а OrderFlow уже завершился. [Воспроизведение на Java Worker](job-redelivery-lab.md)

## REL-003 — квитанция получателя

OrderFlow сохраняет `paymentReceipt` при приёме сообщения. Новый клиент отправителя может подтвердить приём по совпадению `orderId` и `paymentEventId` в области исходного экземпляра. [Лабораторная](payment-receipt-lab.md) · [Контракт квитанции](../adr/0005-payment-confirmation-receipt.md)

## REL-004 — завершение исходной job

После повторной активации Worker сверяет квитанцию и завершает исходную job при совпадении события. Отдельное событие для того же заказа остаётся на шаге отправки. [Воспроизведение и проверка](receipt-recovery-lab.md)

## REL-005 — отложенный повтор

При пустом чтении Worker отправляет `Fail Job` с backoff. Следующая активация той же job получает совпавшую квитанцию и завершает Payment. [Проверка отложенного повтора](deferred-receipt-lab.md)

## Самопроверка

По результатам REL-001–005 объясните, в каких случаях после HTTP 404 вы сверяете историю, завершаете исходную job по квитанции или планируете отложенный повтор. В обосновании укажите ключ экземпляра, `jobKey` и идентификатор события. [Практика по трём наблюдениям](guide.md#практика-по-трём-наблюдениям)

[Комплект выпуска](release-notes.md) · [Совместимость](compatibility.md) · [Предыдущая часть — Java Workers](../part-02/README.md) · [Следующая часть — DMN и FEEL](../part-04/README.md)
