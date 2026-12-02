# Совместимость part-01

| Компонент | Версия и назначение |
| --- | --- |
| Нотация и XML Schema | OMG BPMN 2.0.2 |
| Редактор | Camunda Desktop Modeler 5.53.0 |
| Покрытие элементов | Документация Camunda 8.9 |
| Экспорт диаграмм | bpmn-to-image 0.10.0 |

Все семь моделей используют isExecutable="false". В этом выпуске сценарии проверяются по графу процесса и путям токенов. Вызовы Inventory, Payment и Delivery описаны в моделях. Настройки подписок и обработчики интеграций входят в исполняемую часть серии. [Версии инструментов](../09-sources-and-versions.md) · [Модель OrderFlow v5](../../diagrams/final/README.md)

Покрытие версии Camunda и соответствие XML стандарту проверяются отдельно. Таблица путей S01–S04 показывает результат проверки учебной модели. [Спецификация и XSD BPMN 2.0.2](https://www.omg.org/spec/BPMN/2.0.2) · [Camunda 8.9 BPMN coverage](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/bpmn-coverage/)
