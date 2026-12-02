# OPS-002 — проверка контракта BPMN и DMN в CI

В PR меняется одно слово: `bindingType="deployment"` становится `bindingType="latest"`. BPMN по-прежнему читается, а ссылки потоков указывают на существующие элементы. После выкладки новой DMN заказ, который уже ждёт оплату, может получить другую версию решения. Этот случай воспроизведён на Camunda 8.9.30 в OPS-001. [Прогон на движке](rollout-lab.md) · [Business Rule Task в Camunda 8.9](https://docs.camunda.io/docs/8.9/components/modeler/bpmn/business-rule-tasks/)

## Что проверяет CI

В workflow после проверки ссылок и BPMN XML запускается проверка контракта пары из `decisions/part-04`. Она читает оба файла через стандартную библиотеку Python. При нарушении контрактного условия команда возвращает код 1 и указывает поле с расхождением. [Workflow](../../.github/workflows/quality.yml) · [Скрипт](../../scripts/check_fulfillment_contract.py)

| Уровень | Что сверяем |
| --- | --- |
| BPMN → DMN | `Task_DetermineFulfillmentRoute` вызывает `OrderFlow_FulfillmentRoute` с привязкой `deployment` и записывает результат в `fulfillmentRoute`. |
| Таблица DMN | Политика `UNIQUE`, в том числе значение по умолчанию при отсутствующем атрибуте. Входы `pickupRequested:boolean` и `deliveryZone:string`. |
| Значение на выходе | Один выход `fulfillmentRoute:string`. Каждая строка возвращает строковый FEEL-литерал из контракта маршрута. |

[Контракт маршрута](../adr/0006-part-04-fulfillment-route.md) · [Политики DMN в Camunda 8.9](https://docs.camunda.io/docs/8.9/components/modeler/dmn/decision-table-hit-policy/)

Статический шаг проверяет форму контракта. Например, перевод зоны `LOCAL` на разрешённый `MANUAL_REVIEW` проходит эту проверку. Влияние изменения на старые и новые заказы проверяет OPS-001. Сценарии DMN-001 и DMN-002 проверяют совпадения правил и исходы BPMN на движке. [Проверки part-04](../part-04/README.md)

## Воспроизведите регрессию

Из корня репозитория выполните обе команды, которые запускаются в CI.

```powershell
python scripts/check_repo.py
python scripts/check_fulfillment_contract.py
```

Перед следующим прогоном предскажите, на каком уровне обнаружится смена привязки. Блок создаёт временную папку, меняет только копию BPMN и запускает тот же скрипт на копии пары.

```powershell
@'
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

models = Path("decisions/part-04")
with TemporaryDirectory(prefix="orderflow-contract-") as folder:
    probe = Path(folder)
    bpmn = models / "fulfillment-after-payment.bpmn"
    original = bpmn.read_text(encoding="utf-8")
    expected = 'bindingType="deployment"'
    assert original.count(expected) == 1
    (probe / bpmn.name).write_text(original.replace(expected, 'bindingType="latest"'), encoding="utf-8")
    shutil.copyfile(models / "fulfillment-route.dmn", probe / "fulfillment-route.dmn")
    result = subprocess.run(
        [sys.executable, "scripts/check_fulfillment_contract.py", "--model-directory", str(probe)],
        text=True,
        capture_output=True,
    )
    assert result.returncode == 1 and "Task_DetermineFulfillmentRoute.bindingType" in result.stderr
    print(result.stderr, end="")
'@ | python -
```

Ожидаемая диагностика указывает `Task_DetermineFulfillmentRoute.bindingType` и значения `deployment` и `latest`. Код 1 возвращает проверка контракта, а внешний блок завершится успешно, если подтвердил именно это отклонение.

## Результат проверки

30 ноября 2026 года обе команды из workflow прошли локально на Python 3.12.14. `actionlint` 1.7.11 проверил файл workflow. Копия с `latest` прошла существующую проверку XML и ссылок потоков, а проверка контракта остановилась на `Task_DetermineFulfillmentRoute.bindingType` с кодом 1. Замена выхода правила `LOCAL` на разрешённый `MANUAL_REVIEW` прошла проверку контракта. Для этого изменения остаются проверки поведения на Camunda из OPS-001.

**Твой ход.** Уровень Middle+. Удалите `bindingType` в отдельной копии. Предскажите, какое значение подставляет Camunda, и объясните, почему контракт требует явной привязки. Затем предложите проверку для случая, когда два правила `UNIQUE` подходят одному заказу. [Контроль пересечения правил](../part-04/overlap-lab.md)
