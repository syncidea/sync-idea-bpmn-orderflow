# 09. Источники и версии

## Приоритетные первоисточники

- OMG BPMN 2.0.2: https://www.omg.org/spec/BPMN/2.0.2
- Camunda 8 docs: https://docs.camunda.io/
- Camunda BPMN modeling: https://docs.camunda.io/docs/components/modeler/bpmn/
- Camunda BPMN coverage для part-01: https://docs.camunda.io/docs/8.9/components/modeler/bpmn/bpmn-coverage/
- Camunda Spring Boot Starter: https://docs.camunda.io/docs/apis-tools/camunda-spring-boot-starter/getting-started/
- Camunda Job Workers: https://docs.camunda.io/docs/components/concepts/job-workers/

## Стратегия версии

- BPMN spec: **2.0.2**.
- Camunda **8.9** — целевая версия для проверки покрытия в `part-01`.
- Для лабораторной `part-02` закреплены Orchestration Cluster **8.9.30**, Camunda Spring Boot Starter **8.9.29**, Spring Boot **4.0.10**, Temurin **21.0.13.1+2** и Maven **3.9.16**. [ADR 0004](adr/0004-part-02-runtime.md)
- Desktop Modeler **5.53.0** — редактор моделей `part-01`. SVG экспортируем из редактора или через `bpmn-to-image` **0.10.0**. [ADR 0002](adr/0002-part-01-modeling-versions.md)
- Docker images: pin версии/digests, не `latest`.

## Проверка утверждений

Для каждой технической главы: источник + версия продукта + дата проверки. Отдельно обозначить «согласно BPMN 2.0.2» и «в Camunda 8 версии X поддержано/не поддержано». Подтверждать реальные CLI/API вызовы запуском или точной версионной документацией; не переносить API Camunda 7 как будто это Camunda 8.
