$ErrorActionPreference = 'Stop'
$api = 'http://127.0.0.1:8080/v2'

function Invoke-OrderFlowPost($path, $body) {
    $json = ConvertTo-Json -InputObject $body -Depth 6 -Compress
    Invoke-RestMethod -Uri "$api/$path" -Method Post -ContentType 'application/json' -Body $json -TimeoutSec 8
}

function Wait-ForOrderFlowRecord($description, [scriptblock] $read) {
    $deadline = [DateTime]::UtcNow.AddSeconds(20)
    do {
        $record = & $read
        if ($null -ne $record) { return $record }
        Start-Sleep -Milliseconds 400
    } while ([DateTime]::UtcNow -lt $deadline)
    throw "Timed out waiting for $description"
}

$modelDirectory = Join-Path $PSScriptRoot '../../decisions/part-04'
$processId = 'OrderFlow_FulfillmentAfterPaymentPractice'
$decisionId = 'OrderFlow_FulfillmentRoutePractice'
$taskId = 'Task_DetermineFulfillmentRoute'
$bpmn = Get-Content -Raw -Encoding utf8 -LiteralPath (Join-Path $modelDirectory 'fulfillment-after-payment.bpmn')
$bpmn = $bpmn.Replace('OrderFlow_FulfillmentAfterPayment', $processId).Replace('OrderFlow_FulfillmentRoute', $decisionId)
$dmn = Get-Content -Raw -Encoding utf8 -LiteralPath (Join-Path $modelDirectory 'fulfillment-route.dmn')
$overlap = $dmn.Replace('<dmn:text>"OUTSIDE"</dmn:text>', '<dmn:text>-</dmn:text>')
if ($overlap -ceq $dmn) { throw 'Expected OUTSIDE condition in the source decision' }
$overlap = $overlap.Replace('OrderFlow_FulfillmentRoute', $decisionId)

$work = New-Item -ItemType Directory -Path (Join-Path $env:TEMP ('orderflow-dmn-practice-' + [guid]::NewGuid()))
$bpmnPath = Join-Path $work.FullName 'fulfillment-practice.bpmn'
$dmnPath = Join-Path $work.FullName 'fulfillment-practice.dmn'
try {
    Set-Content -LiteralPath $bpmnPath -Value $bpmn -Encoding utf8
    Set-Content -LiteralPath $dmnPath -Value $overlap -Encoding utf8
    $resources = Get-Item -LiteralPath $bpmnPath, $dmnPath
    $deployment = Invoke-RestMethod -Uri "$api/deployments" -Method Post -Form @{ resources = $resources } -TimeoutSec 15
} finally {
    Remove-Item -LiteralPath $bpmnPath, $dmnPath -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $work.FullName
}
$process = $deployment.deployments.processDefinition | Where-Object processDefinitionId -CEQ $processId
if (!$process.processDefinitionKey) { throw 'Expected the practice process definition' }

$orderId = 'dmn-practice-' + [guid]::NewGuid().ToString('N')
$instance = Invoke-OrderFlowPost 'process-instances' @{
    processDefinitionKey = $process.processDefinitionKey
    variables = @{ orderId = $orderId; pickupRequested = $false; deliveryZone = 'LOCAL' }
}
$key = $instance.processInstanceKey
$filter = @{ processInstanceKey = $key }
$null = Wait-ForOrderFlowRecord "the payment subscription for $key" {
    (Invoke-OrderFlowPost 'message-subscriptions/search' @{
        filter = $filter + @{ messageName = 'PaymentConfirmed'; correlationKey = $orderId; messageSubscriptionState = 'CREATED' }
    }).items | Select-Object -First 1
}
$correlated = Invoke-OrderFlowPost 'messages/correlation' @{ name = 'PaymentConfirmed'; correlationKey = $orderId }
if ($correlated.processInstanceKey -cne $key) { throw 'Payment correlated to an unexpected process instance' }

$incident = Wait-ForOrderFlowRecord "an active incident for $key" {
    (Invoke-OrderFlowPost 'incidents/search' @{ filter = $filter }).items |
        Where-Object state -EQ 'ACTIVE' | Select-Object -First 1
}
$history = Wait-ForOrderFlowRecord "the active decision task for $key" {
    $elements = (Invoke-OrderFlowPost 'element-instances/search' @{ filter = $filter }).items
    if ($elements | Where-Object { $_.elementId -eq $taskId -and $_.state -eq 'ACTIVE' }) { $elements }
}
if ($incident.elementId -cne $taskId -or $incident.errorType -ne 'DECISION_EVALUATION_ERROR' -or
    $incident.errorMessage -notmatch 'UNIQUE' -or
    ($history | Where-Object { $_.elementId -eq 'Gateway_FulfillmentRoute' -or $_.type -eq 'END_EVENT' })) {
    throw "Unexpected incident or flow for process instance $key"
}

[pscustomobject]@{
    ProcessInstanceKey = $key
    IncidentElement = $incident.elementId
    IncidentType = $incident.errorType
    IncidentState = $incident.state
    ErrorMessage = $incident.errorMessage
}
