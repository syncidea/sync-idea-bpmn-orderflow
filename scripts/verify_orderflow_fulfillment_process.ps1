$ErrorActionPreference = 'Stop'
$api = 'http://127.0.0.1:8080/v2'
$processId = 'OrderFlow_FulfillmentAfterPayment'
$taskId = 'Task_DetermineFulfillmentRoute'
$decisionId = 'OrderFlow_FulfillmentRoute'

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

$modelDirectory = Join-Path $PSScriptRoot '../decisions/part-04'
$resources = Get-Item -LiteralPath (Join-Path $modelDirectory 'fulfillment-after-payment.bpmn'),
    (Join-Path $modelDirectory 'fulfillment-route.dmn')
$deployment = Invoke-RestMethod -Uri "$api/deployments" -Method Post -Form @{ resources = $resources } -TimeoutSec 15
$process = @($deployment.deployments.processDefinition | Where-Object processDefinitionId -CEQ $processId)
$decision = @($deployment.deployments.decisionDefinition | Where-Object decisionDefinitionId -CEQ $decisionId)
if ($process.Count -ne 1 -or $decision.Count -ne 1 -or !$process[0].processDefinitionKey -or !$decision[0].decisionDefinitionKey) {
    throw 'Expected BPMN and DMN definitions in the same deployment'
}

$ready = 'Event_FulfillmentReady'
$review = 'Event_FulfillmentReviewRequired'
$missing = 'Event_FulfillmentRouteMissing'
$cases = @(
    @{ Name = 'Pickup'; Inputs = @{ pickupRequested = $true }; Route = 'PICKUP'; End = $ready }
    @{ Name = 'Local'; Inputs = @{ pickupRequested = $false; deliveryZone = 'LOCAL' }; Route = 'LOCAL_COURIER'; End = $ready }
    @{ Name = 'Remote'; Inputs = @{ pickupRequested = $false; deliveryZone = 'REMOTE' }; Route = 'STANDARD_SHIPMENT'; End = $ready }
    @{ Name = 'Outside'; Inputs = @{ pickupRequested = $false; deliveryZone = 'OUTSIDE' }; Route = 'MANUAL_REVIEW'; End = $review }
    @{ Name = 'Missing zone'; Inputs = @{ pickupRequested = $false }; Route = $null; End = $missing }
    @{ Name = 'Unrecognized zone'; Inputs = @{ pickupRequested = $false; deliveryZone = 'local' }; Route = $null; End = $missing }
)

foreach ($case in $cases) {
    $orderId = 'dmn-002-' + [Guid]::NewGuid().ToString('N')
    $instance = Invoke-OrderFlowPost 'process-instances' @{
        processDefinitionKey = $process[0].processDefinitionKey
        variables = @{ orderId = $orderId } + $case.Inputs
    }
    $key = $instance.processInstanceKey
    $filter = @{ processInstanceKey = $key }
    $null = Wait-ForOrderFlowRecord "the payment subscription for $key" {
        (Invoke-OrderFlowPost 'message-subscriptions/search' @{
            filter = $filter + @{
                elementId = 'Event_FulfillmentPaymentConfirmed'
                messageName = 'PaymentConfirmed'
                correlationKey = $orderId
                messageSubscriptionState = 'CREATED'
            }
        }).items | Select-Object -First 1
    }
    $beforePayment = (Invoke-OrderFlowPost 'element-instances/search' @{ filter = $filter }).items
    if ($beforePayment | Where-Object { $_.elementId -ceq $taskId -or $_.type -eq 'END_EVENT' }) {
        throw "Instance $key progressed to routing before payment"
    }

    $correlated = Invoke-OrderFlowPost 'messages/correlation' @{
        name = 'PaymentConfirmed'
        correlationKey = $orderId
    }
    if ($correlated.processInstanceKey -cne $key) { throw "Payment went to a different instance for $orderId" }

    $end = Wait-ForOrderFlowRecord "the end event for $key" {
        (Invoke-OrderFlowPost 'element-instances/search' @{
            filter = $filter + @{ type = 'END_EVENT'; state = 'COMPLETED' }
        }).items | Select-Object -First 1
    }
    $routeVariable = Wait-ForOrderFlowRecord "fulfillmentRoute for $key" {
        (Invoke-OrderFlowPost 'variables/search' @{
            filter = $filter + @{ scopeKey = $key; name = 'fulfillmentRoute' }
        }).items | Select-Object -First 1
    }
    $route = ConvertFrom-Json -InputObject $routeVariable.value -NoEnumerate
    $evaluation = Wait-ForOrderFlowRecord "the decision instance for $key" {
        (Invoke-OrderFlowPost 'decision-instances/search' @{ filter = $filter }).items |
            Select-Object -First 1
    }
    if ($evaluation.decisionDefinitionKey -cne $decision[0].decisionDefinitionKey) {
        throw "Unexpected DMN version for instance $key"
    }
    $history = (Invoke-OrderFlowPost 'element-instances/search' @{ filter = $filter }).items
    $completedTask = @($history | Where-Object { $_.elementId -ceq $taskId -and $_.state -eq 'COMPLETED' })
    $completedEnds = @($history | Where-Object { $_.type -eq 'END_EVENT' -and $_.state -eq 'COMPLETED' })
    if ($completedTask.Count -ne 1 -or $completedEnds.Count -ne 1 -or
        $end.elementId -cne $case.End -or $route -cne $case.Route) {
        throw "Unexpected outcome for $($case.Name): fulfillmentRoute=$($routeVariable.value), end=$($end.elementId)"
    }

    [pscustomobject]@{
        Case = $case.Name
        ProcessInstanceKey = $key
        DecisionDefinitionKey = $evaluation.decisionDefinitionKey
        FulfillmentRoute = $route
        EndEvent = $end.elementId
    }
}
