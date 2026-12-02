# DMN-002 — маршрут заказа после оплаты

Заказ получил `PaymentConfirmed`. Для одного заказа таблица вернула `MANUAL_REVIEW`, для другого ни одна строка не подошла. Как сохранить причину завершения в BPMN-истории, если оба заказа пока нельзя передать в Delivery?

![После оплаты Business Rule Task вычисляет маршрут, а XOR выбирает один из трёх исходов](../../decisions/part-04/fulfillment-after-payment.svg)

*Рисунок 2.1 — `MANUAL_REVIEW` и пустой результат ведут к разным End Events.* [Исходник BPMN](../../decisions/part-04/fulfillment-after-payment.bpmn) · [SVG](../../decisions/part-04/fulfillment-after-payment.svg)

## Что связывает BPMN и DMN

Процесс `OrderFlow_FulfillmentAfterPayment` принимает `pickupRequested` и `deliveryZone` при старте и ждёт `PaymentConfirmed` с ключом корреляции `orderId`. После сообщения токен входит в `Business Rule Task`. Camunda вычисляет `OrderFlow_FulfillmentRoute` по переменным из области задачи и сохраняет результат в `fulfillmentRoute`. `bindingType="deployment"` привязывает задачу к DMN из того же deployment. В этой лабораторной `PaymentConfirmed` отправляет скрипт. [Таблица DMN](../../decisions/part-04/fulfillment-route.dmn) · [Business Rule Task в Camunda 8.9](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/business-rule-tasks/)

| Результат DMN | Условие в XOR | Конечное событие |
| --- | --- | --- |
| `PICKUP`, `LOCAL_COURIER`, `STANDARD_SHIPMENT` | Явное сравнение с разрешёнными маршрутами | `Event_FulfillmentReady` |
| `MANUAL_REVIEW` | Отдельное сравнение | `Event_FulfillmentReviewRequired` |
| `null` | Поток по умолчанию | `Event_FulfillmentRouteMissing` |

На первом исходе учебный процесс фиксирует готовность заказа к передаче в Delivery. Два других конечных события показывают причину, по которой передача ещё невозможна. Обе условные ветки XOR проверяют конкретные строковые значения. Если ни одна не подходит, Camunda выбирает поток, указанный в `default`. Ошибка при вычислении решения, например нарушение `UNIQUE`, возникает в задаче. [Exclusive Gateway в Camunda 8.9](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/exclusive-gateways/) · [Контракт маршрута](../adr/0006-part-04-fulfillment-route.md)

## Воспроизведение

Запустите локальный кластер по [инструкции part-02](../part-02/README.md#подготовка-в-windows). Из корня репозитория выполните в PowerShell 7. [Скрипт проверки](../../scripts/verify_orderflow_fulfillment_process.ps1)

```powershell
./scripts/verify_orderflow_fulfillment_process.ps1
```

Скрипт развёртывает BPMN и DMN одним запросом. До оплаты он проверяет созданную подписку и отсутствие записей о задаче выбора маршрута. Затем отправляет сообщение и сверяет ключ получателя, ключ версии DMN, значение `fulfillmentRoute`, завершение задачи и единственное ожидаемое End Event. Проверка истории ждёт появления записей в пределах заданного времени.

29 ноября 2026 года на Camunda 8.9.30 с H2 прошли шесть сценариев. Три маршрута дали `Event_FulfillmentReady`, `OUTSIDE` дал `Event_FulfillmentReviewRequired`, отсутствующая и нераспознанная зоны дали `Event_FulfillmentRouteMissing`. XML проверен по схемам BPMN из Camunda BPMN Model 8.9.29, SVG экспортирован через `bpmn-to-image` 0.10.0.

### Смена версии, пока заказ ждёт оплату

1. На отдельном локальном стенде развернули исходные BPMN и DMN одним запросом в `POST /v2/deployments` и запустили экземпляр по ключу этой версии процесса с `pickupRequested=false` и `deliveryZone="LOCAL"`.
2. После появления подписки `PaymentConfirmed` развернули только копию DMN с тем же ID и заменой `"LOCAL_COURIER"` на `"VERSION_PROBE"`. Прямое вычисление по ID с теми же входами вернуло `VERSION_PROBE` и ключ новой версии. [Вычисление решения по ID](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/evaluate-decision/)
3. Передали `PaymentConfirmed` ожидающему экземпляру. Получили `LOCAL_COURIER` и `Event_FulfillmentReady`. В `decision-instances/search` ключ DMN совпал с ключом совместного развёртывания. Контрольная сумма исходной DMN сохранилась. [Привязка версий в Camunda 8.9](https://docs.camunda.io/docs/8.9/components/best-practices/modeling/choosing-the-resource-binding-type/)

Контрольный прогон выполнен 29 ноября 2026 года на Camunda 8.9.30. Для повторения используйте запросы развёртывания, старта процесса, поиска подписки и корреляции из скрипта DMN-002. Между поиском подписки и корреляцией добавьте отдельное развёртывание копии DMN и прямое вычисление по ID. [Скрипт DMN-002](../../scripts/verify_orderflow_fulfillment_process.ps1)

**Твой ход.** Уровень Middle. Для одного оплаченного заказа `pickupRequested=false` и `deliveryZone="OUTSIDE"`. Для другого зона отсутствует. Найдите в истории `fulfillmentRoute` и конечное событие каждого экземпляра. Объясните, почему поля `state=COMPLETED` недостаточно для операционной диагностики. [Как интерпретировать историю](../part-02/diagnostics-key.md)
