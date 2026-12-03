# Источники и версии

## Приоритетные первоисточники

- OMG BPMN 2.0.2: https://www.omg.org/spec/BPMN/2.0.2
- OMG DMN 1.3: https://www.omg.org/spec/DMN/1.3
- Camunda 8 docs: https://docs.camunda.io/
- Camunda BPMN modeling: https://docs.camunda.io/docs/components/modeler/bpmn/
- Camunda BPMN coverage для part-01: https://docs.camunda.io/docs/8.9/components/modeler/bpmn/bpmn-coverage/
- Camunda Spring Boot Starter: https://docs.camunda.io/docs/apis-tools/camunda-spring-boot-starter/getting-started/
- Camunda Job Workers: https://docs.camunda.io/docs/components/concepts/job-workers/

## Версии инструментов

- BPMN spec: **2.0.2**.
- Camunda **8.9** — целевая версия для проверки покрытия в `part-01`.
- Для лабораторной `part-02` закреплены Orchestration Cluster **8.9.30**, Camunda Spring Boot Starter **8.9.29**, Spring Boot **4.0.10**, Temurin **21.0.13.1+2** и Maven **3.9.16**. [ADR 0004](adr/0004-part-02-runtime.md)
- Для `DMN-001` используем DMN **1.3**, FEEL и локальный Orchestration Cluster **8.9.30**. [Контракт и границы](adr/0006-part-04-fulfillment-route.md)
- Desktop Modeler **5.53.0** — редактор моделей `part-01`. SVG экспортируем из редактора или через `bpmn-to-image` **0.10.0**. [Установка Desktop Modeler 5.53.0](https://github.com/camunda/camunda-modeler/releases/tag/v5.53.0)
- Docker images: pin версии/digests, не `latest`.
