# REL-005 — retry backoff при задержке квитанции

OrderFlow уже принял оплату, но поисковый API ещё может вернуть пустой результат. Как отложить повтор, сохранив связь с исходной job и ограничив число попыток?

## Решение в лабораторной

После HTTP 404 Worker читает `paymentReceipt` в ожидаемом экземпляре. Совпавшая квитанция позволяет завершить job. Если запись пока отсутствует, Worker отправляет `Fail Job` с `retries = job.getRetries() - 1` и `retryBackoff = PT2S`. При следующей активации обработчик заново проверяет квитанцию по тому же событию. Camunda создаёт incident, если оставшиеся retries достигают нуля. [Контракт квитанции](../adr/0005-payment-confirmation-receipt.md) · [Fail Job и backoff](https://docs.camunda.io/docs/8.9/components/concepts/job-workers/#completing-or-failing-jobs)

Величина паузы выбрана для локальной лабораторной. При настройке рабочего процесса задержку и лимит попыток нужно связать со сроком обработки подтверждения и временем обновления истории. [Поиск переменных](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/search-variables/)

## Воспроизведение

Запустите [локальный кластер](../part-02/README.md#подготовка-в-windows) и выполните команду из корня проекта в PowerShell.

```powershell
mvn "-Dtest=PaymentRedeliveryLabTest#defersTheSameJobUntilTheReceiptIsVisible" "-Dorderflow.runDeferredReceiptLab=true" test
```

Тест доставляет подтверждение в реальный процесс OrderFlow и заранее ждёт появления квитанции. При первом чтении обработчик получает смоделированный пустой ответ. Сразу после `Fail Job` тест открывает второго Worker, который запрашивает ту же job и при активации читает квитанцию из Camunda. Так ожидание истории в тесте не может подменить паузу между активациями. [Java-тест](../../src/test/java/idea/sync/orderflow/PaymentRedeliveryLabTest.java)

| Этап | Проверенный результат |
| --- | --- |
| Первое чтение после HTTP 404 | Смоделирован пустой ответ. Worker отправил `Fail Job` для job на `Event_ThrowPaymentConfirmed`. |
| Следующая активация | Тот же `jobKey` после паузы не короче заданных двух секунд. Число retries уменьшилось с 3 до 2. |
| Чтение совпавшей квитанции | Worker завершил job. Исходный Payment дошёл до `Event_PaymentConfirmationSent`. |

Сценарий подтверждён на Camunda 8.9.30 с H2. Интервал до повторной активации может быть больше заданной паузы, поскольку Worker ещё должен получить job из кластера.

**Твой ход.** Сравните с [REL-002](job-redelivery-lab.md). В обоих случаях Camunda повторно выдаёт одну job. Объясните, почему при истечении таймаута число retries сохранялось, а после `Fail Job` уменьшилось.
