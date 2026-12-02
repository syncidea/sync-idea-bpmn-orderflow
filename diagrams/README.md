# Карта моделей BPMN

[Главная](../README.md) · [Маршрут Part 01](../docs/part-01/README.md) · [Практика](../exercises/README.md)

Модели показывают, как OrderFlow меняется от проверки наличия до ожидания оплаты и передачи заказа в Delivery. Откройте SVG для обзора, `.bpmn` для работы в Modeler, а разбор рядом с каждой моделью используйте для проверки пути токена.

| Модель | Инженерный вопрос | Файлы |
| --- | --- | --- |
| [v1 — линейный путь](chapter-01/README.md) | Что именно закончилось, когда выполнена проверка наличия? | [BPMN](chapter-01/orderflow-v1.bpmn) · [SVG](chapter-01/orderflow-v1.svg) |
| [v2 — решение по наличию](chapter-02/README.md) | Какая из веток XOR откроется по значению `stockAvailable`? | [BPMN](chapter-02/orderflow-v2.bpmn) · [SVG](chapter-02/orderflow-v2.svg) |
| [v3 — граница Inventory](chapter-03/README.md) | Где токен ждёт ответ, если остатки проверяет другой участник? | [BPMN](chapter-03/orderflow-v3.bpmn) · [SVG](chapter-03/orderflow-v3.svg) |
| [v4 — ожидание оплаты](chapter-04/README.md) | Что происходит с резервом при подтверждении, отказе и таймауте? | [BPMN](chapter-04/orderflow-v4.bpmn) · [SVG](chapter-04/orderflow-v4.svg) |
| [v5 — итоговый OrderFlow](final/README.md) | Как выделить границу подпроцесса и проверить все четыре сценария? | [BPMN](final/orderflow-v5.bpmn) · [SVG](final/orderflow-v5.svg) |

## Дополнительные примеры шлюзов

[Сравнение XOR, AND и OR](chapter-02/gateways.md) показывает, сколько токенов стартует и когда их нужно дождаться. К нему приложены [пример AND](chapter-02/parallel-preparation.bpmn) и [пример OR](chapter-02/optional-preparation.bpmn).

Модели в этом каталоге предназначены для ручного разбора в Camunda Desktop Modeler 5.53.0. Для проверки исполнения начните с [модели проверки остатков и Java Worker](../docs/part-02/README.md). Модели выбора маршрута после оплаты разобраны в [Part 04](../docs/part-04/README.md).
