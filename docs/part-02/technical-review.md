# Техническое ревью part-02

**Статус — техническое ревью черновика пройдено.** Проверка от 27 ноября 2026 года выполнена в Windows на Camunda 8.9.30 с H2. Версии Java, Maven и клиента закреплены в ADR. [Стек лабораторных](../adr/0004-part-02-runtime.md)

## Сценарии приёмки

| Сценарий | Фактический результат | Воспроизведение |
| --- | --- | --- |
| WORKER-001 · `BOOK × 2` и `BOOK × 4` | Первый экземпляр дошёл до `Event_StockAvailable` с `true`, второй до `Event_OutOfStock` с `false`. | [Команды проверки](README.md#проверка-двух-веток) |
| WORKER-002 · `quantity: 0` | После трёх ошибок retries исчерпались. `JOB_NO_RETRIES` удерживал токен на `Task_CheckStock`. После исправления тот же экземпляр завершился на `Event_StockAvailable`. | [Проверка incident и восстановления](incident-lab.md) |
| WORKER-002 · `quantity: 3.5` | Маппинг отклонил вход, возник `JOB_NO_RETRIES`. Исправление до двух экземпляров товара и разрешение incident завершили тот же процесс с `stockAvailable=true`. | `./scripts/verify_orderflow_incident.ps1 -InvalidQuantity 3.5` |
| WORKER-003 · два разных `orderId` | Первое подтверждение завершило только заказ A. Заказ B оставался активным с открытой подпиской до сообщения со своим ключом. Оба дошли до `Event_OrderPaymentConfirmed`. | [Проверка корреляции](payment-correlation-lab.md) |
| WORKER-003 · ключ без открытой подписки | Прямой запрос `POST /v2/messages/correlation` вернул HTTP 404 для `PaymentConfirmed` с новым ключом. | [Correlate message](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/correlate-message/) |
| LAB-201 · три ключа | Запросы задания вернули три разных исхода. У экземпляра с incident завершилось `Event_StockAvailable` после восстановления. Ожидавший оплаты экземпляр завершился в `Event_OrderPaymentConfirmed` после запуска Payment с его ключом заказа. | [Подготовка и запросы](../../exercises/part-02-diagnostics/README.md) · [Ключ](diagnostics-key.md) |

## Исправление по результатам ревью

С исходным маппингом при остатке в три экземпляра запрос с `quantity: 3.5` получал `stockAvailable=true`. При преобразовании в `int` терялась дробная часть. DTO теперь проверяет тип JSON и диапазон до преобразования. Штатные целые количества обрабатываются по прежним правилам. Добавлены проверки дробного, строкового, слишком большого и отсутствующего `quantity`, а также числового `sku`. [DTO](../../src/main/java/idea/sync/orderflow/StockCheckWorker.java) · [Тесты](../../src/test/java/idea/sync/orderflow/StockCheckWorkerTest.java)

## Граница проверенного поведения

- Модели проверяют фрагменты OrderFlow. Остатки фиксированы, состояние резерва и доставка остаются в ТЗ полного процесса.
- Для подтверждения оплаты применяется синхронная корреляция с открытой подпиской. Повторная обработка между доставкой сообщения и завершением job требует отдельного разбора. [Лабораторная по корреляции](payment-correlation-lab.md)
- Разница между BPMN-семантикой и реализацией Camunda показана на `Message Flow`, job для отправляющего события и техническом incident.

## Проверки сборки

`mvn verify` прошёл, 10 тестов без ошибок. Два исполняемых файла прошли BPMN XSD, а `python scripts/check_repo.py` проверил ссылки и структуру 9 BPMN-файлов. GitHub CI в текущем репозитории запускает проверку Markdown и BPMN XML. Запуски в Camunda выполнены локально. [План черновика](outline.md)
