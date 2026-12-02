# WORKER-002 — retries и восстановление OrderFlow

Почему токен остаётся на `Service Task`, если Java Worker уже трижды обработал job?

В `OrderFlow_StockCheck` запас попыток задан в `zeebe:taskDefinition retries="3"`. При `quantity: 0` Worker выбрасывает `IllegalArgumentException`. Стандартный обработчик исключений Camunda Java Client отправляет `Fail Job` и уменьшает оставшиеся retries на единицу без задержки между попытками. Счётчик проходит `3 → 2 → 1 → 0`. При нуле Camunda создаёт `JOB_NO_RETRIES`, а `Task_CheckStock` остаётся активной. Следующий `Exclusive Gateway` ещё не выполнен. Retries и incident в этом примере относятся к исполнению в Camunda 8.9. [BPMN](../../src/main/resources/bpmn/orderflow-stock-check.bpmn) · [Диаграмма](../../src/main/resources/bpmn/orderflow-stock-check.svg) · [Поведение Spring Boot Starter](https://docs.camunda.io/docs/8.9/apis-tools/camunda-spring-boot-starter/configuration/#implicitly-failing-jobs)

Для заказа на четыре экземпляра при остатке в три Worker успешно завершает job с `stockAvailable=false`. Шлюз выбирает ветку «Нет». При ошибочном количестве Worker не возвращает результат наличия, и выполнение останавливается у задачи до вмешательства оператора. [Штатные ветки OrderFlow](README.md#проверка-двух-веток)

## Запуск и проверка

Оставьте локальный кластер Camunda и Worker запущенными после [первой лабораторной](README.md#подготовка-в-windows). Из корня репозитория в PowerShell 7 выполните [сценарий проверки](../../scripts/verify_orderflow_incident.ps1).

```powershell
./scripts/verify_orderflow_incident.ps1
```

Сценарий создаёт новый учебный заказ с нулевым количеством `BOOK` и получает `processInstanceKey` сразу. Затем он опрашивает историю по этому ключу. По `jobKey` из результата можно найти три записи `failed to handle job` в журнале Worker. Ключи меняются при каждом запуске.

По ТЗ вход валидируется до запуска процесса. В лабораторной заказ запускается через REST API кластера напрямую, чтобы воспроизвести нарушение контракта на стороне Worker. Вариант `./scripts/verify_orderflow_incident.ps1 -InvalidQuantity 3.5` проверяет отклонение дробного JSON-числа на этапе маппинга переменных в DTO. После исправления на 2 тот же экземпляр завершится штатно. [Контракт заказа](../02-orderflow-spec.md) · [Контрольные сценарии](technical-review.md)

| Этап | Что проверяется |
| --- | --- |
| До восстановления | Incident `ACTIVE`, тип `JOB_NO_RETRIES`, retries равны 0. Процесс `ACTIVE` на `Task_CheckStock`, шлюз ещё не выполнялся. |
| После восстановления | Incident `RESOLVED`, тот же экземпляр `COMPLETED`, `stockAvailable=true`, завершено `Event_StockAvailable`. |

## Порядок восстановления

1. Исправить `items` в области процесса через `PUT /v2/element-instances/{processInstanceKey}/variables`. Сценарий заменяет количество `BOOK` с 0 на 2.
2. Вернуть одну попытку конкретной job через `PATCH /v2/jobs/{jobKey}` с телом `{"changeset":{"retries":1}}`.
3. Разрешить incident через `POST /v2/incidents/{incidentKey}/resolution`. Подключённый Worker снова получает job и обрабатывает исправленный заказ.

Порядок и ответы API проверены 27 ноября 2026 года на Camunda 8.9.30 с H2 и PowerShell 7.6.9. После восстановления у процесса сохранился исходный `processInstanceKey`. [Incidents в Camunda 8.9](https://docs.camunda.io/docs/8.9/components/concepts/incidents/) · [Update job](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/update-job/)

## Твой ход

Измените в блоке восстановления количество с 2 на 4. Предскажите состояние incident, значение `stockAvailable` и конечное событие. Перед запуском обновите ожидаемый результат в проверке и сверьте его с историей процесса.
