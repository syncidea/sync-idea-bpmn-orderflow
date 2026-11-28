# ADR 0002 — Версии моделирования для part-01

**Статус:** принято 24.11.2026.

## Контекст

Первый выпуск содержит редактируемые модели и публикационные экспорты. Для воспроизводимости нужен закреплённый редактор, а для утверждений о покрытии — документация конкретной версии Camunda.

## Решение

- Семантику проверяем по [OMG BPMN 2.0.2](https://www.omg.org/spec/BPMN/2.0.2).
- Модели открываем и редактируем в [Camunda Desktop Modeler 5.53.0](https://github.com/camunda/camunda-modeler/releases/tag/v5.53.0). Для SVG используем экспорт Desktop Modeler или [bpmn-to-image 0.10.0](https://www.npmjs.com/package/bpmn-to-image/v/0.10.0). Инструмент и способ экспорта указываем рядом с моделью.
- Покрытие проверяем по документации [Camunda 8.9](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/bpmn-coverage/). Эта линия входит в период сопровождения на дату решения. [График сопровождения](https://docs.camunda.io/docs/8.9/reference/announcements-release-notes/overview/#release-schedule)

## Последствия

Для каждой модели фиксируем результат импорта, ручного прохода сценариев и проверки покрытия. Конкретную версию runtime, Java, Spring Boot и образы окружения закрепим в ADR перед разработкой исполняемой части.
