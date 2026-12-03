# OPS-004 — доступы и действия при сбое выкладки

Новая версия OrderFlow развёрнута, но контрольный заказ получил неверный маршрут. Оператору нужно прочитать экземпляр и версию решения. Команде выкладки нужно остановить запуск новых заказов на проблемной версии. Какие права нужны каждой стороне и как подтвердить, что переключение сработало?

## Два профиля доступа

| Учётная запись | Ресурс | ID ресурса | Разрешение |
| --- | --- | --- | --- |
| `ops-deploy` | `RESOURCE` | `*` | `CREATE` |
| `ops-read` | `PROCESS_DEFINITION` | `OrderFlow_FulfillmentAfterPayment` | `READ_PROCESS_INSTANCE` |
| `ops-read` | `DECISION_DEFINITION` | `OrderFlow_FulfillmentRoute` | `READ_DECISION_INSTANCE` |

В Camunda 8.9 право `RESOURCE/CREATE` выдаётся с ID `*`. Профиль выкладки получает широкое право на загрузку ресурсов в пределах своего контекста кластера. Ограничивайте, кто запускает выкладку и какие артефакты она принимает. Чтение в диагностическом профиле привязано к конкретным ID BPMN и DMN. Учётные данные выкладки храните в хранилище секретов CI. [Ресурсы и разрешения Camunda 8.9](https://docs.camunda.io/docs/8.9/components/concepts/access-control/authorizations/)

## Проверка на отдельном стенде

Остановите кластер предыдущих лабораторных, чтобы освободить учебные порты. Для OPS-004 распакуйте Camunda в отдельную папку с собственным каталогом данных и откройте в ней новое окно PowerShell. Возьмите настройки адресов и H2 из Part 02. В том же блоке перед запуском `camunda.bat` замените настройки аутентификации и разрешений на значения ниже. [Запуск кластера](../part-02/README.md#запуск-кластера) · [Защита API в Self-Managed](https://docs.camunda.io/docs/8.9/self-managed/components/orchestration-cluster/admin/overview/)

```powershell
$env:CAMUNDA_SECURITY_AUTHENTICATION_METHOD = 'basic'
$env:CAMUNDA_SECURITY_AUTHENTICATION_UNPROTECTEDAPI = 'false'
$env:CAMUNDA_SECURITY_AUTHORIZATIONS_ENABLED = 'true'
```

Создайте первого администратора `ops-admin` в Camunda Admin на чистом стенде. Создайте пользователей `ops-deploy` и `ops-read` со своими учебными паролями. Через Authorizations назначьте им три разрешения из таблицы с `Owner Type = User`. Роль администратора нужна для подготовки стенда и создания контрольных заказов. Basic по HTTP в командах ниже используется только на `127.0.0.1`. [Создание пользователей](https://docs.camunda.io/docs/8.9/components/admin/user/) · [Создание разрешений](https://docs.camunda.io/docs/8.9/components/admin/authorization/)

В PowerShell 7 из корня репозитория введите учётные данные в диалогах и подготовьте известный завершённый заказ.

```powershell
$admin = Get-Credential -UserName 'ops-admin' -Message 'Camunda lab administrator'
$deployer = Get-Credential -UserName 'ops-deploy' -Message 'Camunda lab deployment account'
$reader = Get-Credential -UserName 'ops-read' -Message 'Camunda lab diagnostic account'
$fixtures = @(& {
    $PSDefaultParameterValues = @{
        'Invoke-RestMethod:Authentication' = 'Basic'
        'Invoke-RestMethod:Credential' = $admin
        'Invoke-RestMethod:AllowUnencryptedAuthentication' = $true
    }
    ./scripts/verify_orderflow_fulfillment_process.ps1
})
$key = ($fixtures | Where-Object Case -eq 'Local').ProcessInstanceKey
```

Под профилем выкладки один запрос разворачивает BPMN и DMN. Под тем же профилем чтение известного заказа возвращает отказ. Профиль диагностики читает маршрут и ключ версии DMN. Попытка развёртывания с диагностическими правами должна вернуть отказ.

```powershell
$api = 'http://127.0.0.1:8080/v2'
$deployAuth = @{ Authentication = 'Basic'; Credential = $deployer; AllowUnencryptedAuthentication = $true }
$readAuth = @{ Authentication = 'Basic'; Credential = $reader; AllowUnencryptedAuthentication = $true }
$pair = Get-Item 'decisions/part-04/fulfillment-after-payment.bpmn',
    'decisions/part-04/fulfillment-route.dmn'
$request = @{ Method = 'Post'; Uri = "$api/deployments"; Form = @{ resources = $pair }; TimeoutSec = 15; SkipHttpErrorCheck = $true }
$deployment = Invoke-WebRequest @request @deployAuth
$deployerRead = Invoke-WebRequest -Uri "$api/process-instances/$key" -TimeoutSec 8 -SkipHttpErrorCheck @deployAuth
$evidence = ./scripts/inspect_orderflow_fulfillment.ps1 -ProcessInstanceKey $key -Credential $reader
$readerDeploy = Invoke-WebRequest @request @readAuth
[pscustomobject]@{
    DeployerDeployStatus = $deployment.StatusCode
    DeployerReadStatus = $deployerRead.StatusCode
    ReaderDeployStatus = $readerDeploy.StatusCode
    ReaderRoute = $evidence.FulfillmentRoute
    ReaderDecisionKey = $evidence.DecisionEvaluations[0].decisionDefinitionKey
}
```

Критерий приёмки — статусы `200`, `403`, `403`. Читатель получает `LOCAL_COURIER` и ключ DMN. [Скрипт диагностики](../../scripts/inspect_orderflow_fulfillment.ps1) · [Чтение признаков экземпляра](instance-diagnostics-lab.md)

## Если проверка выкладки сорвалась

1. **Остановите продвижение версии.** Сохраните ответ deployment, ключи BPMN и DMN предыдущей рабочей пары и ключ контрольного экземпляра. При HTTP-таймауте сначала выясните, появилось ли новое развёртывание. [Deploy resources](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/create-deployment/)
2. **Зафиксируйте симптом.** Прочитайте исходный `processInstanceKey` с диагностическими правами. Сверьте обе версии, incident или конечное событие и ожидаемый бизнес-маршрут. Код `403` проверяйте по профилю доступа и ожидаемому праву для операции.
3. **Переключите новые старты после проверки.** Если согласованный предыдущий BPMN ещё доступен и совместим с входами, направьте новые заказы на сохранённый `processDefinitionKey` v1. В OPS-001 это сценарий `AfterRolloutByV1Key`. Проверьте отдельный контрольный заказ по ключу BPMN, ключу DMN и конечному событию. [Старт по ключу определения](https://docs.camunda.io/docs/8.9/apis-tools/orchestration-cluster-api-rest/specifications/create-process-instance/) · [Проверка на двух версиях](rollout-lab.md)
4. **Разберите уже созданные заказы v2 по их ключам.** Зафиксируйте их состояние и подтверждённые побочные эффекты перед решением о восстановлении или миграции. Повторный старт с тем же бизнес-заказом создаёт отдельный экземпляр. Проверенное переключение из шага 3 применяется к новым стартам.

**Твой ход.** Уровень Middle+. Контрольный заказ создан по ID после выкладки и записал `MANUAL_REVIEW`, хотя ожидался `LOCAL_COURIER`. Укажите, какой профиль соберёт доказательства, какие два ключа подтвердят нежелательную версию и по какому признаку команда проверит переключение следующего заказа.

## Результат проверки

30 ноября 2026 года команды лабораторной выполнены на Camunda 8.9.30 с H2, Basic authentication и включёнными authorizations. Подтверждены три статуса из критерия и чтение версии DMN диагностическим профилем. Дополнительно запрос без учётных данных вернул `401`, а чтение экземпляра с другим ID процесса под `ops-read` — `403`. В контрольном прогоне OPS-001 новый заказ по сохранённому ключу BPMN v1 использовал связанное решение v1.
