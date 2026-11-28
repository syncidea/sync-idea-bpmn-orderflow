# WORKER-003 — корреляция подтверждения оплаты

Два заказа одновременно ждут оплату. Как Camunda определяет, какой из них продолжить при получении `PaymentConfirmed`?

![Процессы Payment и OrderFlow с Message Flow для PaymentConfirmed](../../src/main/resources/bpmn/orderflow-payment-correlation.svg)

**Схема лабораторной.** Верхний пул отправляет подтверждение, нижний ждёт его. В каждом пуле токен движется по своим `Sequence Flow`. Пунктирный `Message Flow` показывает обмен между участниками. [Редактируемая BPMN-модель](../../src/main/resources/bpmn/orderflow-payment-correlation.bpmn)

## Как связываются процессы

1. `OrderFlow_AwaitPaymentConfirmation` получает строковый `orderId` при запуске. На `Intermediate Message Catch Event` Camunda открывает подписку с именем `PaymentConfirmed` и ключом, вычисленным из FEEL-выражения `= orderId`. Токен ждёт на событии.
2. `Payment_ConfirmOrder` получает тот же `orderId`. На `Intermediate Message Throw Event` Camunda создаёт job типа `orderflow-send-payment-confirmed`. [Java Worker](../../src/main/java/idea/sync/orderflow/PaymentConfirmationWorker.java) вызывает `newCorrelateMessageCommand()` с именем сообщения и ключом заказа.
3. Camunda находит открытую подписку, передаёт заказу `paymentConfirmed=true` и возвращает Worker ключ экземпляра-получателя. Этот ключ сохраняется в экземпляре Payment как `matchedProcessInstanceKey`. Корреляцию в Camunda выполняет команда Worker. Стрелка в модели описывает ожидаемый обмен. [Message events](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/message-events/) · [Correlate message](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/correlate-message/)

Синхронная корреляция сразу возвращает результат и требует открытой подписки. В этой лабораторной Worker ждёт ответ Camunda в своём потоке. Успешная корреляция и завершение job отправителя — две отдельные команды. Повторная доставка после сбоя между ними требует отдельного решения об идемпотентности. [Messages](https://docs.camunda.io/docs/8.9/components/concepts/messages/)

## Воспроизведение в локальном кластере

Соберите приложение и запустите его по [инструкции первой лабораторной](README.md#подготовка-в-windows). В журнале приложения должны появиться обе новые модели и Worker `paymentConfirmationWorker#confirmPayment`. Из корня репозитория в PowerShell 7 выполните [сценарий проверки](../../scripts/verify_orderflow_correlation.ps1).

```powershell
./scripts/verify_orderflow_correlation.ps1
```

Сценарий создаёт два заказа с уникальными ключами и ждёт обе подписки в `message-subscriptions/search`. Затем запускает экземпляр `Payment_ConfirmOrder` для каждого ключа и сверяет получателя по `matchedProcessInstanceKey`, переменной и конечному событию. [Search message subscriptions](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/search-message-subscriptions/)

| Шаг | Заказ A | Заказ B |
| --- | --- | --- |
| Обе подписки открыты | Ждёт `PaymentConfirmed` с ключом A | Ждёт `PaymentConfirmed` с ключом B |
| Payment отправил ключ A | Завершён, `paymentConfirmed=true` | Активен, подписка открыта |
| Payment отправил ключ B | Завершён | Завершён, `paymentConfirmed=true` |

Оба заказа дошли до `Event_OrderPaymentConfirmed` при проверке 27 ноября 2026 года на Camunda 8.9.30 с H2. Для учебного запуска используется только подтверждение оплаты. Отказ, таймаут и освобождение резерва описаны в [модели OrderFlow v4](../../diagrams/chapter-04/README.md).

## Твой ход

Поменяйте в сценарии порядок подтверждений, сохранив оба `orderId`. Предскажите, какая подписка останется открытой после первого сообщения, и обновите проверку промежуточного состояния перед запуском.
