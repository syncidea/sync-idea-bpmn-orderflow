# ADR 0004 — стек первой лабораторной part-02

**Статус — принято для локальной лабораторной.**

## Решение

| Компонент | Закреплённая версия |
| --- | --- |
| Camunda 8 Self-Managed Orchestration Cluster | 8.9.30 |
| Camunda Spring Boot Starter | 8.9.29 |
| Spring Boot | 4.0.10 |
| Temurin JDK | 21.0.13.1+2 |
| Apache Maven | 3.9.16 |
| Apache HttpClient / HttpCore | 5.6.5 / 5.4.4 |

Кластер и Worker запускаются отдельными Java-процессами. Для Windows используем официальный архив ядра и H2 как локальное вторичное хранилище кластера. REST и gRPC доступны по loopback. Для сборки Worker используется Maven Central. Проверка доступности артефактов 27 ноября 2026 года показала, что Starter 8.9.29 разрешается, а Starter 8.9.30 отсутствует. Обе версии в линии 8.9. [Camunda 8.9.30](https://github.com/camunda/camunda/releases/tag/8.9.30) · [Starter 8.9.29](https://repo.maven.apache.org/maven2/io/camunda/camunda-spring-boot-starter/8.9.29/camunda-spring-boot-starter-8.9.29.pom) · [Spring Boot 4.0.10](https://repo.maven.apache.org/maven2/org/springframework/boot/spring-boot-starter-parent/4.0.10/spring-boot-starter-parent-4.0.10.pom)

При старте Java Client 8.9.29 вызывает `disableContentCompression()` из Apache HttpClient. HttpClient 5.5.2 из BOM Spring Boot 4.0.10 не содержит этого метода, поэтому в `pom.xml` закреплены HttpClient и HttpCore из POM Java Client. [Java Client 8.9.29](https://repo.maven.apache.org/maven2/io/camunda/camunda-client-java/8.9.29/camunda-client-java-8.9.29.pom) · [BOM Spring Boot 4.0.10](https://repo.maven.apache.org/maven2/org/springframework/boot/spring-boot-dependencies/4.0.10/spring-boot-dependencies-4.0.10.pom)

Первый сценарий повторяет развилку [OrderFlow v2](../../diagrams/chapter-02/README.md). Java Worker читает список позиций `items`, проверяет наличие по фиксированным остаткам и возвращает Boolean `stockAvailable`. Входной контракт — хотя бы одна позиция, непустая JSON-строка `sku` и положительное целое JSON-число `quantity` в диапазоне Java `int`. При повторении SKU сравнивается его суммарное количество. Запись резерва и статуса заказа относится к последующим сценариям. [ТЗ OrderFlow](../02-orderflow-spec.md)

## Источники

- [Совместимость Spring Boot Starter для Camunda 8.9](https://docs.camunda.io/docs/8.9/apis-tools/camunda-spring-boot-starter/getting-started/)
- [RDBMS для локальной установки Camunda 8.9](https://docs.camunda.io/docs/8.9/self-managed/deployment/manual/rdbms/configuration/)
- [Temurin 21.0.13.1+2](https://github.com/adoptium/temurin21-binaries/releases/tag/jdk-21.0.13.1%2B2) · [Maven 3.9.16](https://maven.apache.org/docs/history.html)
