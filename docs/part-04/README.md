# Part 04 — DMN и FEEL в OrderFlow

[Исходник гайда](guide.md) · [Итоговая практика LAB-401](../../exercises/part-04-diagnostics/README.md)

[Учебный комплект](release-notes.md) · [Совместимость](compatibility.md)

## DMN-001 — маршрут исполнения заказа

Заказ оплачен. Покупатель мог выбрать самовывоз, а для доставки OrderFlow знает зону. Как получить один маршрут и заметить вход, для которого маршрут ещё не определён?

Откройте исходник DMN в Camunda Desktop Modeler и выберите решение `OrderFlow_FulfillmentRoute`. Таблица использует `UNIQUE`. Столбцы входа содержат FEEL unary tests. Символ `-` в строке самовывоза допускает любое значение `deliveryZone`, включая отсутствие зоны. Остальные строки применяются при `pickupRequested=false`. [Исходник DMN](../../decisions/part-04/fulfillment-route.dmn) · [Контракт](../adr/0006-part-04-fulfillment-route.md) · [Условия FEEL](https://docs.camunda.io/docs/8.9/components/modeler/feel/language-guide/feel-unary-tests/)

| `pickupRequested` | `deliveryZone` | `fulfillmentRoute` |
| --- | --- | --- |
| `true` | `-` | `PICKUP` |
| `false` | `"LOCAL"` | `LOCAL_COURIER` |
| `false` | `"REMOTE"` | `STANDARD_SHIPMENT` |
| `false` | `"OUTSIDE"` | `MANUAL_REVIEW` |

### Запуск проверки

Поднимите локальный кластер по [инструкции part-02](../part-02/README.md#подготовка-в-windows). Скрипт развёртывает таблицу и проверяет её через REST API Camunda по ключу полученной версии. Для проверки нужен кластер. Таблица вычисляется без Java Worker. [Evaluate decision](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/evaluate-decision/) · [Код проверки](../../scripts/verify_orderflow_fulfillment_route.ps1)

```powershell
./scripts/verify_orderflow_fulfillment_route.ps1
```

Критерий приёмки — все четыре маршрута подтверждаются ожидаемым `ruleId`. Оба примера самовывоза выбирают одну строку. При недостающем `pickupRequested`, отсутствующей зоне для доставки или зоне `local` совпадений нет. Тест сверяет и результат, и число совпавших строк.

28 ноября 2026 года XML прошёл проверку по официальному XSD DMN 1.3. Все восемь сценариев прошли на Camunda 8.9.30 с H2 и HTTP Basic. После разбора JSON из поля `output` пять вычислений вернули маршрут, а три вернули `null` с пустым списком `matchedRules`. В контрольной копии таблицы пересечение строк вернуло идентификатор решения в `failedDecisionDefinitionId` и ошибку политики `UNIQUE` в `failureMessage`. [XSD и спецификация DMN 1.3](https://www.omg.org/spec/DMN/1.3)

**Твой ход.** Уровень Middle. В отдельной копии замените `"OUTSIDE"` в последней строке на `-`. Предскажите результат для `pickupRequested=false` и `deliveryZone="LOCAL"`. Обоснуйте ответ числом подходящих правил и политикой `UNIQUE`. Верните условие `"OUTSIDE"` и проверьте исходную таблицу скриптом.

## DMN-002 — вызов из BPMN

Модель после `PaymentConfirmed` вычисляет ту же таблицу через `Business Rule Task`. XOR различает готовность к передаче, ручную проверку и отсутствие маршрута. [Лабораторная DMN-002](fulfillment-process-lab.md)
