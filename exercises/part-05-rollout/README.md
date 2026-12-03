# LAB-501 — регрессия при зелёном CI

[Все упражнения](../README.md) · [Маршрут Part 05](../../docs/part-05/README.md) · [Глава о практике LAB-501](../../docs/part-05/guide.md#5-практика-lab-501)

Уровень Middle+. Для заказов с `pickupRequested=false` и `deliveryZone="LOCAL"` согласован маршрут `LOCAL_COURIER`. В очереди выкладки два изменения. Кандидат A переключает привязку задачи на `latest`. Кандидат B сохраняет `deployment`, но в новой версии DMN правило для `LOCAL` возвращает `MANUAL_REVIEW`.

Для A и B предскажите результат статического шага и решите, можно ли продвигать пару дальше. Затем разберите, что увидит поддержка после контрольной выкладки B, и обоснуйте переключение новых стартов. [Контракт маршрута](../../docs/adr/0006-part-04-fulfillment-route.md) · [Проверка CI](../../docs/part-05/ci-contract-lab.md)

## Перед началом

В первой части задания понадобятся Python и PowerShell 7. Для сценария по истории заказов запустите [учебный кластер](../../docs/part-02/README.md#запуск-кластера) и найдите в [OPS-001](../../docs/part-05/rollout-lab.md), как запуск по ID отличается от запуска по ключу определения процесса. Для проверки доступа используйте [отдельный профиль OPS-004](../../docs/part-05/access-and-recovery-lab.md#проверка-на-отдельном-стенде).

## Проверьте кандидатов

Из корня репозитория выполните блок в PowerShell 7 с доступным Python. Он проверяет временные копии пары. Строка `exit` в выводе относится к проверке конкретного кандидата.

```powershell
@'
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

source = Path("decisions/part-04")
bpmn_name = "fulfillment-after-payment.bpmn"
dmn_name = "fulfillment-route.dmn"
bpmn = (source / bpmn_name).read_text(encoding="utf-8")
dmn = (source / dmn_name).read_text(encoding="utf-8")
binding = 'bindingType="deployment"'
process_name = 'name="OrderFlow — маршрут после оплаты"'
route = '<dmn:text>"LOCAL_COURIER"</dmn:text>'
assert bpmn.count(binding) == bpmn.count(process_name) == dmn.count(route) == 1

with TemporaryDirectory(prefix="orderflow-lab501-") as work:
    for label, candidate_bpmn, candidate_dmn in (
        ("A", bpmn.replace(binding, 'bindingType="latest"'), dmn),
        ("B", bpmn.replace(process_name, 'name="OrderFlow — маршрут после оплаты (rollout v2)"'),
         dmn.replace(route, '<dmn:text>"MANUAL_REVIEW"</dmn:text>')),
    ):
        pair = Path(work) / label
        pair.mkdir()
        (pair / bpmn_name).write_text(candidate_bpmn, encoding="utf-8")
        (pair / dmn_name).write_text(candidate_dmn, encoding="utf-8")
        result = subprocess.run(
            [sys.executable, "scripts/check_fulfillment_contract.py", "--model-directory", str(pair)],
            capture_output=True, text=True,
        )
        print(f"{label} exit={result.returncode}: {(result.stdout or result.stderr).strip()}")
'@ | python -
```

## Сопоставьте историю заказов

На [локальном учебном стенде Camunda 8.9.30](../../docs/part-02/README.md#подготовка-в-windows) сценарий OPS-001 разворачивает исходную пару и изменение B с отдельными учебными ID. Скрипт выдаёт ключи трёх оплаченных заказов. Для каждого соберите отчёт по ключу экземпляра.

```powershell
$rollout = @(./scripts/verify_orderflow_rollout.ps1)
foreach ($order in $rollout) {
    $key = $order.ProcessInstanceKey
    ./scripts/inspect_orderflow_fulfillment.ps1 -ProcessInstanceKey $key |
        ConvertTo-Json -Depth 6
}
```

## Что сдать

1. Для A и B запишите код статической проверки и решение о продвижении. Укажите дополнительную проверку, которая подтверждает согласованный маршрут для `LOCAL`.
2. Для `WaitingV1`, `AfterRolloutById` и `AfterRolloutByV1Key` сопоставьте ключи BPMN и DMN, `fulfillmentRoute` и End Event. Назовите запись, которая показывает бизнес-регрессию после старта по ID.
3. Объясните, кто из профилей стенда может прочитать этот экземпляр и почему попытка развёртывания с теми же правами возвращает HTTP 403. Составьте сообщение команде выкладки. Укажите, какой селектор применить для новых стартов, чем подтвердить переключение и что сделать с уже созданными экземплярами v2. [Профили и порядок действий](../../docs/part-05/access-and-recovery-lab.md)

Работа принята, если для каждого вывода приведены конкретный код проверки, поле отчёта или статус доступа. В записи о переключении должны быть проверяемый ключ BPMN, ожидаемый ключ DMN и бизнес-исход контрольного заказа.

[Ключ для самопроверки](../../docs/part-05/rollout-practice-key.md) · [Вернуться к каталогу практики](../README.md)
