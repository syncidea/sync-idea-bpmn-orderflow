# DMN и FEEL

Таблица решений для OrderFlow

После оплаты OrderFlow должен выбрать маршрут заказа. Вы проверите правила самовывоза и доставки на Camunda 8.9.30, разберёте пересечение правил, свяжете версию таблицы с версией BPMN и диагностируете четыре заказа по истории процесса.

Для лабораторных запустите локальный кластер Camunda 8.9.30 с H2 и откройте PowerShell 7. Команды вызывают REST API напрямую, а таблицу вычисляет кластер. [Запуск кластера](../part-02/README.md#запуск-кластера) · [Порядок лабораторных Part 04](README.md#порядок-работы)

<!-- page -->

## 1. Маршрут исполнения заказа

Один покупатель выбрал самовывоз, второй ждёт курьера. У третьего адрес за пределами учебного покрытия. Как явно записать эти правила и проверить, какое из них сработало?

OrderFlow вычисляет решение после `PaymentConfirmed`. `Business Rule Task` получает результат таблицы, затем XOR выбирает дальнейший путь. В этой главе проверим таблицу отдельно. [Лабораторная BPMN](fulfillment-process-lab.md)

![После подтверждения оплаты OrderFlow вычисляет маршрут, затем выбирает один из трёх исходов](../../decisions/part-04/fulfillment-after-payment.svg)

*Рисунок 1.1 — после оплаты задача вычисляет маршрут, а XOR выбирает путь по результату.* [Исходник BPMN](../../decisions/part-04/fulfillment-after-payment.bpmn)

В таблице `OrderFlow_FulfillmentRoute` входы — `pickupRequested` и `deliveryZone`. Строка подходит, если оба условия FEEL истинны. `true` и `false` — значения Boolean, `"LOCAL"` — строка, а `-` пропускает любое значение зоны. [Исходник DMN](../../decisions/part-04/fulfillment-route.dmn) · [FEEL unary tests](https://docs.camunda.io/docs/8.9/components/modeler/feel/language-guide/feel-unary-tests/)

| Самовывоз | Зона | Маршрут |
| --- | --- | --- |
| `true` | `-` | `PICKUP` |
| `false` | `"LOCAL"` | `LOCAL_COURIER` |
| `false` | `"REMOTE"` | `STANDARD_SHIPMENT` |
| `false` | `"OUTSIDE"` | `MANUAL_REVIEW` |

Можно выбрать `PICKUP` без зоны доставки. Для заказа с `pickupRequested=false` и неизвестной зоной подходящей строки нет. Запустите проверку из корня репозитория и сопоставьте маршрут с `MatchedRule`. [Скрипт](../../scripts/verify_orderflow_fulfillment_route.ps1) · [Контракт](../adr/0006-part-04-fulfillment-route.md)

```powershell
./scripts/verify_orderflow_fulfillment_route.ps1
```

<!-- page -->

## 2. Пересечение правил

Таблицу меняют перед подключением к новому району. После правки один запрос на доставку подходит сразу двум строкам. Что произойдёт с вычислением, если таблица использует `UNIQUE`?

`UNIQUE` допускает максимум одну совпавшую строку. При отсутствии совпадений разбор JSON из поля `output` даёт `null`. Если подходят две строки, вычисление завершается ошибкой. При прямом вызове проверьте `failedDecisionDefinitionId` и `failureMessage`. [Hit policy](https://docs.camunda.io/docs/8.9/components/modeler/dmn/decision-table-hit-policy/) · [Evaluate decision](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/evaluate-decision/)

### Проверьте правку на одном заказе

1. Откройте исходник в Modeler и найдите строку `Rule_ManualReview`. Представьте, что условие `"OUTSIDE"` заменили на `-`, а в столбце самовывоза сохранили `false`. [Модель DMN](../../decisions/part-04/fulfillment-route.dmn)
2. Для `pickupRequested=false` и `deliveryZone="LOCAL"` выпишите ID всех подходящих правил. Предскажите результат вычисления.
3. Сверьте прогноз на локальном стенде. Скрипт вносит правку во временную копию, развёртывает её под отдельным ID и вычисляет по ключу версии. [Проверка пересечения правил](overlap-lab.md)

**Твой ход.** Уровень Middle. Исправьте условие так, чтобы `LOCAL` снова давал местного курьера, а адрес `OUTSIDE` уходил на ручную проверку. Объясните, какое условие обеспечило непересечение строк.

Пустой результат можно обработать в процессе. В OrderFlow `null` ведёт к конечному событию `Event_FulfillmentRouteMissing`. Если правила пересеклись при вызове из BPMN, Camunda создаёт incident на `Business Rule Task`. Токен остаётся в задаче. [Business Rule Task в Camunda 8.9](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/business-rule-tasks/)

<!-- page -->

## 3. Какая версия DMN обслужит заказ?

Заказ уже ждёт оплату. Пока покупатель платит, команда выкатывает новую таблицу с тем же ID. Какую версию вызовет процесс после `PaymentConfirmed`?

### Связь BPMN и DMN

На рисунке 1.1 `Business Rule Task` стоит между получением сообщения и XOR. В OrderFlow Camunda вычисляет DMN на входе в задачу. Решению доступны переменные `pickupRequested` и `deliveryZone`, а результат попадает в `fulfillmentRoute`. Связь задаёт расширение Camunda в исходнике BPMN. [Исходник BPMN](../../decisions/part-04/fulfillment-after-payment.bpmn) · [Business Rule Task в Camunda 8.9](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/business-rule-tasks/)

```xml
<zeebe:calledDecision
    decisionId="OrderFlow_FulfillmentRoute"
    bindingType="deployment"
    resultVariable="fulfillmentRoute" />
```

При `deployment` движок выбирает версию DMN, развёрнутую вместе с версией BPMN этого экземпляра. Отдельное развёртывание новой DMN сохраняет эту связь. При `latest` выбор делается на входе в задачу, поэтому даже уже запущенный экземпляр, который ещё ждёт оплату, может получить новую версию. [Привязка версий в Camunda 8.9](https://docs.camunda.io/docs/8.9/components/best-practices/modeling/choosing-the-resource-binding-type/)

### Что увидим в истории

XOR проверяет `fulfillmentRoute` после завершения задачи. Поток по умолчанию срабатывает, если ни одно условие не истинно. [Exclusive Gateway в Camunda 8.9](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/exclusive-gateways/)

| Результат DMN | Ветка XOR | Конечное событие |
| --- | --- | --- |
| `PICKUP`, `LOCAL_COURIER`, `STANDARD_SHIPMENT` | Готов к передаче | `Event_FulfillmentReady` |
| `MANUAL_REVIEW` | Нужна ручная проверка | `Event_FulfillmentReviewRequired` |
| `null` | По умолчанию | `Event_FulfillmentRouteMissing` |

Запустите проверку из корня репозитория. Скрипт проверяет, что задача ещё не началась до оплаты, а затем сверяет `DecisionDefinitionKey` с ключом из совместного развёртывания и проверяет конечное событие. [Лабораторная DMN-002](fulfillment-process-lab.md)

```powershell
./scripts/verify_orderflow_fulfillment_process.ps1
```

**Твой ход.** Уровень Middle. Сравните строки `Outside` и `Missing zone` в выводе. Выпишите `FulfillmentRoute` и `EndEvent` для каждой. Какое поле вы добавите в операционный отчёт рядом с `state=COMPLETED`, чтобы различать эти исходы?

<!-- page -->

## 4. Диагностика после оплаты

**Итоговая практика.** Уровень Middle+. Поддержка видит четыре заказа, для которых оплата уже подтверждена. Определите, что произошло в каждом случае, и приложите запись истории или ответ API, подтверждающий диагноз.

### Разберите четыре заказа

Во всех случаях `pickupRequested=false`. В A и B использованы исходные BPMN и DMN.

**A.** Зона `OUTSIDE`. Экземпляр завершён. Какое решение приняла таблица и чем закончился процесс?

**B.** Зона отсутствует. Какая запись в истории отличает этот исход от A?

**C.** Зона `LOCAL`. В копии DMN для `Rule_ManualReview` допустили любую зону, заменив `"OUTSIDE"` на `-`. Назовите два совпавших правила и элемент BPMN с incident. Как исправить условие, сохранив `UNIQUE`?

**D.** Зона `LOCAL`. Пока процесс ждал оплату, отдельно развернули DMN с тем же ID и результатом `VERSION_PROBE` для этой зоны. Сравните ответы прямого вызова по ID и `Business Rule Task` с `bindingType="deployment"`. Сверьте ключи версий.

### Проверьте выводы

На локальной Camunda скрипт DMN-002 покажет исходы A и B, а скрипт практики воспроизведёт C и вернёт поля incident. Для D используйте контрольный прогон из лабораторной.

```powershell
./scripts/verify_orderflow_fulfillment_process.ps1
./exercises/part-04-diagnostics/reproduce-incident.ps1
```

Сопоставьте свой разбор с ключом после выполнения задания.

[Задание и критерии](../../exercises/part-04-diagnostics/README.md) · [Самопроверка](diagnostics-key.md) · [Прогон с двумя версиями](fulfillment-process-lab.md)
