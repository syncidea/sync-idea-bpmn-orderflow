# BPMN 2.0

Процессы, события и логика выполнения

<!-- page -->

## Зачем моделировать OrderFlow

У интернет-магазина есть Java-сервис заказа, Inventory и Payment. Какая ветка закрывает заказ, если Payment молчит, а резерв уже удерживает товар? Этот вопрос должен иметь проверяемый ответ ещё до интеграции с движком. В OrderFlow мы начнём с проверки наличия и будем добавлять по одному правилу, пока результат каждого сценария не станет виден на диаграмме.

**BPM** охватывает управление бизнес-процессами. **BPMN** задаёт нотацию и семантику модели. **Движок** исполняет поддерживаемые модели, когда для них заданы настройки и реализация задач. В этом выпуске мы разбираем модели по OMG BPMN 2.0.2 и отдельно проверяем покрытие Camunda 8.9. [OMG BPMN 2.0.2](https://www.omg.org/spec/BPMN/2.0.2) · [Camunda 8.9 BPMN coverage](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/bpmn-coverage/)

## Анатомия процесса

На входе есть уже валидированный заказ с `orderId` и непустым списком позиций. Что именно закончится после проверки наличия? В первой итерации результат ограничен этим шагом.

![Линейный путь от валидированного заказа до завершения проверки](../../diagrams/chapter-01/orderflow-v1.svg)

*Рисунок 1.1 — один токен проходит проверку наличия.* [Исходник BPMN](../../diagrams/chapter-01/orderflow-v1.bpmn)

1. `None Start Event` задаёт начало. Валидация заказа произошла на входе в модель.
2. `Sequence Flow` ведёт в `Task`. В ручном прогоне считаем, что проверка закончилась, и переводим токен по выходящему потоку.
3. `None End Event` завершает этот путь. Активных путей больше нет, поэтому экземпляр учебной модели завершён.

Имя конечного события описывает завершённую работу. Запись бизнес-статуса потребует отдельного контракта. Обычный `Task` может описывать работу в BPMN. При исполнении Camunda 8.9 проходит такой элемент без вызова Inventory. [Undefined tasks](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/undefined-tasks/)

**Твой ход.** Назови место, в котором появится решение о результате проверки. [Упражнение BPMN-001](../../exercises/BPMN-001/README.md)

<!-- page -->

## Решение после проверки наличия

Покупатель заказал две позиции. Одной хватает, второй нет. Проверка возвращает булев `stockAvailable`. Для `true` все позиции должны быть доступны в запрошенном количестве. Следующий шаг — выбрать путь по этому значению.

![Exclusive Gateway направляет токен к одному из двух исходов проверки](../../diagrams/chapter-02/orderflow-v2.svg)

*Рисунок 2.1 — условие на потоке выбирает исход проверки.* [Исходник BPMN](../../diagrams/chapter-02/orderflow-v2.bpmn)

| Вход | Условие FEEL | Исход |
|---|---|---|
| `true` | `= stockAvailable = true` | «Товар доступен» |
| `false` | `= stockAvailable = false` | `OUT_OF_STOCK` |

`Exclusive Gateway` направляет токен по одному пути. Для каждого допустимого входа выполняется ровно одно из условий. Camunda 8.9 оценивает исходящие условия в порядке XML и выбирает первое истинное. Если ни одно из них не истинно, используется настроенный `default flow`. Здесь обе булевы ветки явные. Отсутствие результата проверки нарушает входной контракт. [Camunda 8.9 — Exclusive gateway](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/exclusive-gateways/)

**Найди ошибку.** На обоих выходах XOR поставили условие `= stockAvailable = true`. Проследи заказ с `stockAvailable=false`. [Упражнение BPMN-002](../../exercises/BPMN-002/README.md)

<!-- page -->

## Параллельные и условные ветки

Складу нужны два черновика, которые можно подготовить независимо. `Parallel Gateway` на разветвлении отправляет токены на обе задачи. Если одна заканчивается первой, её токен ждёт на схождении. Сходящийся AND выпускает один токен, когда обе ветки дошли до него.

![Parallel Gateway открывает два пути и синхронизирует их после задач](../../diagrams/chapter-02/parallel-preparation.svg)

*Рисунок 2.2 — AND ждёт оба черновика.* [Исходник BPMN](../../diagrams/chapter-02/parallel-preparation.bpmn)

Для необязательных дополнений подходит `Inclusive Gateway`. Когда нужны и вкладыш, и записка, открываются обе ветки. Когда нужно только одно, выполняется одна. Если оба условия ложны, `default flow` ведёт сразу к схождению.

![Inclusive Gateway открывает выбранные ветки либо ведёт по потоку по умолчанию](../../diagrams/chapter-02/optional-preparation.svg)

*Рисунок 2.3 — OR открывает все подходящие ветки.* [Исходник BPMN](../../diagrams/chapter-02/optional-preparation.bpmn)

**Вопрос на ревью.** Что произойдёт, если в примере OR заменить только схождение на AND? Проследи случай, когда нужен один вкладыш. [Camunda 8.9 — Parallel gateway](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/parallel-gateways/) · [Inclusive gateway](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/inclusive-gateways/)

<!-- page -->

## Границы участников

Inventory управляет остатками, а OrderFlow маршрутизирует заказ. Если Inventory отвечает асинхронно, у OrderFlow появляются два разных шага — отправить запрос и дождаться ответа.

![OrderFlow отправляет запрос в Inventory и получает результат через Message Flow](../../diagrams/chapter-03/orderflow-v3.svg)

*Рисунок 3.1 — обмен пересекает границу pools, а токен движется внутри OrderFlow.* [Исходник BPMN](../../diagrams/chapter-03/orderflow-v3.bpmn)

`Send Task` обозначает отправку `StockCheckRequested`. `Receive Task` ждёт `StockCheckResult` с `orderId` и `stockAvailable`. `Message Flow` фиксирует направление сообщения между pools. `Sequence Flow` связывает шаги текущего участника. Lane делит ответственность внутри одного процесса. [OMG BPMN 2.0.2, §7.6 и §9.4](https://www.omg.org/spec/BPMN/2.0.2/PDF)

В Camunda 8.9 `Receive Task` создаёт подписку на сообщение при активации. Для `Send Task` или `Service Task` нужны конфигурация и обработчик работы, а `User Task` представляет работу человека через интерфейс задач. [Camunda 8.9 — Receive tasks](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/receive-tasks/) · [Send tasks](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/send-tasks/) · [User tasks](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/user-tasks/)

**Твой ход.** В ответе указан чужой `orderId`. Назови, какой экземпляр должен продолжить путь и где токен текущего заказа останется ждать.

`Boundary Event` привязывает событие к активности. Прерывающий таймер завершает её и запускает свой путь, а непрерывающий добавляет путь параллельно. BPMN Error моделирует ситуацию, которую должен обработать модельный путь. Технические повторы относятся к исполняемой интеграции. [Camunda 8.9 — Timer events](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/timer-events/) · [Error events](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/error-events/)

<!-- landscape -->

## События оплаты и таймаут

Товар зарезервирован. Теперь OrderFlow ждёт подтверждение, отказ или таймер. `Event-Based Gateway` выбирает ветку по первому сработавшему событию. Успешная оплата ведёт к запросу на подготовку к доставке. Отказ и таймаут сходятся через XOR перед освобождением резерва.

![Фрагмент v4 с ожиданием, обработкой трёх событий и отменой](../../diagrams/chapter-04/orderflow-v4.svg#payment)

*Рисунок 4.1 — справа от резерва видны три возможных исхода ожидания.* [Полная модель BPMN](../../diagrams/chapter-04/orderflow-v4.bpmn)

`PaymentConfirmed` и `PaymentDeclined` относятся к заказу по `orderId`. Таймер отсчитывается от входа в ожидание. Длительность задаёт `paymentTimeout`, например `PT15M`. [Camunda 8.9 — Event-based gateway](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/event-based-gateways/) · [Timer events](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/timer-events/)

```feel
= duration(paymentTimeout)
```

**Твой ход.** Сначала сработал таймер, затем пришло подтверждение. Проследи путь токена до `CANCELLED`. [Практика](../../exercises/BPMN-003/README.md)

<!-- portrait -->

## Токены и граница подпроцесса

OrderFlow v5 группирует разговор с Inventory во встроенном подпроцессе. Внешняя модель показывает, куда идёт заказ после проверки. Внутри остаются запрос и приём результата.

![Подпроцесс проверки наличия с внутренними событиями и обменом с Inventory](../../diagrams/final/orderflow-v5.svg#stock)

*Рисунок 6.1 — проверка внутри подпроцесса, решение по наличию снаружи.* [Полная модель BPMN](../../diagrams/final/orderflow-v5.bpmn)

1. Внешний токен входит в `Embedded Subprocess`. Его внутренний `None Start Event` открывает путь проверки.
2. После ответа `Receive Task` заканчивается. Внутренний токен проходит к `None End Event`.
3. Активных путей внутри больше нет. Внешний `Sequence Flow` ведёт к XOR, где нужен булев `stockAvailable`.

Проверяй области потока. `Sequence Flow` остаётся на своём уровне, а `Message Flow` связывает действия внутри подпроцесса с Inventory. `Call Activity` используют, если вызывается отдельное определение процесса. В исполняемой версии для него понадобится согласованный контракт входа, выхода и версии. [Camunda 8.9 — Embedded subprocess](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/embedded-subprocesses/) · [Call activities](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/call-activities/)

**Под капотом.** Когда отказ и таймаут взаимоисключающие, сходящийся XOR пропускает единственный токен. AND на его месте ждал бы второй вход, который уже не активируется.

<!-- landscape -->

## Итоговая модель OrderFlow

Проверь три инварианта. Без товара заказ заканчивается до резерва и оплаты. Запрос в Delivery выходит только из пути подтверждения оплаты. Отказ и таймаут освобождают резерв перед `CANCELLED`.

![Обзор OrderFlow v5 с Inventory, Payment и Delivery и четырьмя маршрутами](../../diagrams/final/orderflow-v5.svg)

*Рисунок 8.1 — полный обзор. Крупные фрагменты показаны на рисунках 4.1 и 6.1.* [Исходник BPMN](../../diagrams/final/orderflow-v5.bpmn) · [SVG](../../diagrams/final/orderflow-v5.svg)

| ID | Условие или событие | Итог |
|---|---|---|
| S01 | Резерв и `PaymentConfirmed`, затем запрос в Delivery | `FULFILLMENT_REQUESTED` |
| S02 | `stockAvailable=false` | `OUT_OF_STOCK` |
| S03 | `PaymentDeclined`, затем освобождение резерва | `CANCELLED` |
| S04 | Таймер, затем освобождение резерва | `CANCELLED` |

Все учебные модели помечены `isExecutable="false"`. Сценарии здесь проверяются по структуре и путям токена. Для запуска понадобится конфигурация Camunda и реализация интеграций. [ТЗ OrderFlow](../02-orderflow-spec.md) · [Контракт оплаты](../adr/0003-part-01-payment-wait.md)

<!-- portrait -->

## Ревью и практика

Возьми одну модель и используй отдельную копию для каждого изменения. Выпиши входные данные, ожидаемый путь и первое место, где наблюдаемое поведение расходится с ожидаемым. После исправления повтори затронутые сценарии.

| Изменение | Сценарий для проверки |
|---|---|
| На двух выходах XOR стоит одинаковое условие `stockAvailable=true`. | Недоступна одна позиция. |
| Ответ Inventory проведён как `Sequence Flow`. | Сообщение приходит из другого pool. |
| Схождение отказа и таймаута заменено на AND. | Получен `PaymentDeclined`. |
| Таймаут ведёт сразу в `CANCELLED`. | Таймер сработал после успешного резерва. |
| Запрос в Delivery перенесён перед ожиданием. | Оплата ещё не подтверждена. |

В репозитории есть отдельные входные данные и критерии для BPMN-001, BPMN-002 и BPMN-003. [Практика part-01](../../exercises/README.md) · [Задание на ревью](../../exercises/orderflow-review/README.md)

Локальная команда проверяет обязательные файлы, Markdown-ссылки и базовую целостность XML семи моделей.

```text
python scripts/check_repo.py
```

При техническом ревью отдельно пройди токеном каждый сценарий и сверь использованные элементы с покрытием целевого движка.

## Шпаргалка и источники

**Токен** обозначает активный путь. **Корреляция** связывает сообщение с ожидающим экземпляром. **Coverage** перечисляет конструкции и варианты, поддержанные конкретной версией Camunda.

**На собеседовании.** Как выбрать между XOR и `Event-Based Gateway`? XOR оценивает данные в точке решения. `Event-Based Gateway` ждёт событие, которое определит продолжение. Как проверить модель перед запуском? Начать с XML, затем разобрать сценарии, проверить coverage и только после этого подтвердить настройки и поведение в среде исполнения.

Источники и версия платформы сверены для `part-01`. [OMG BPMN 2.0.2](https://www.omg.org/spec/BPMN/2.0.2) · [Camunda 8.9 BPMN coverage](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/bpmn-coverage/) · [Версии инструментов](../09-sources-and-versions.md)
