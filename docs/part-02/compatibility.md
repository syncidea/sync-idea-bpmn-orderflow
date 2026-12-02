# Совместимость part-02

| Компонент | Проверенная версия |
| --- | --- |
| Обозначения и XML | OMG BPMN 2.0.2 |
| Движок | Camunda 8 Self-Managed Orchestration Cluster 8.9.30 |
| Вторичное хранилище | H2 2.4.240 из архива Camunda |
| Клиент и интеграция | Camunda Java Client и Spring Boot Starter 8.9.29, Spring Boot 4.0.10 |
| HTTP-библиотеки | Apache HttpClient 5.6.5 и HttpCore 5.4.4 |
| Java и сборка | Temurin 21.0.13.1+2 и Maven 3.9.16 |
| Среда лабораторных | Windows 11 и PowerShell 7.6.9 |

Учебный стенд использует два локальных Java-процесса. Кластер слушает REST на порту 8080 и gRPC на порту 26500. История в H2 обновляется асинхронно, поэтому скрипты ждут записи с ограничением по времени. При подготовке чистого стенда используйте новый каталог брокера вместе с новым файлом H2. [Команды запуска](README.md#подготовка-в-windows) · [ADR о стеке](../adr/0004-part-02-runtime.md) · [Настройка H2 в Camunda 8.9](https://docs.camunda.io/docs/8.9/self-managed/deployment/manual/rdbms/configuration/)

Выпуск включает проверку фиксированных остатков, восстановление после технического incident и синхронную корреляцию с открытой подпиской. Модели запускаются в Camunda 8.9.30. Создание job для Message Throw Event и обработка retries относятся к реализации Camunda. [Модель оплаты](../../src/main/resources/bpmn/orderflow-payment-correlation.bpmn) · [Message events](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/message-events/) · [Проверенные сценарии](technical-review.md)
