$ErrorActionPreference = 'Stop'
$api = 'http://127.0.0.1:8080/v2'
$runId = [guid]::NewGuid().ToString('N')
$processId = "OrderFlow_FulfillmentRollout_$runId"
$decisionId = "OrderFlow_FulfillmentRouteRollout_$runId"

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

function Publish-OrderFlowBundle($bpmn, $dmn) {
    Set-Content -LiteralPath $bpmnPath -Value $bpmn -Encoding utf8
    Set-Content -LiteralPath $dmnPath -Value $dmn -Encoding utf8
    $resources = Get-Item -LiteralPath $bpmnPath, $dmnPath
    $deployment = Invoke-RestMethod -Uri "$api/deployments" -Method Post -Form @{ resources = $resources } -TimeoutSec 15
    $process = $deployment.deployments.processDefinition | Where-Object processDefinitionId -CEQ $processId
    $decision = $deployment.deployments.decisionDefinition | Where-Object decisionDefinitionId -CEQ $decisionId
    if (!$process.processDefinitionKey -or !$decision.decisionDefinitionKey) {
        throw 'Expected BPMN and DMN definitions in one deployment'
    }
    [pscustomobject]@{
        ProcessKey = $process.processDefinitionKey
        DecisionKey = $decision.decisionDefinitionKey
    }
}

function Start-OrderFlowOrder($name, $selector, $bundle) {
    $orderId = "ops-001-$runId-$name"
    $instance = Invoke-OrderFlowPost 'process-instances' ($selector + @{
        variables = @{ orderId = $orderId; pickupRequested = $false; deliveryZone = 'LOCAL' }
    })
    $key = $instance.processInstanceKey
    if ($instance.processDefinitionKey -cne $bundle.ProcessKey) {
        throw "${name}: started BPMN $($instance.processDefinitionKey), expected $($bundle.ProcessKey)"
    }
    $null = Wait-ForOrderFlowRecord "the payment subscription for $name" {
        (Invoke-OrderFlowPost 'message-subscriptions/search' @{
            filter = @{
                processInstanceKey = $key
                elementId = 'Event_FulfillmentPaymentConfirmed'
                messageName = 'PaymentConfirmed'
                correlationKey = $orderId
                messageSubscriptionState = 'CREATED'
            }
        }).items | Select-Object -First 1
    }
    [pscustomobject]@{
        Name = $name
        OrderId = $orderId
        InstanceKey = $key
        ProcessKey = $instance.processDefinitionKey
        DecisionKey = $bundle.DecisionKey
    }
}

function Complete-OrderFlowOrder($order, $expectedRoute, $expectedEnd) {
    $key = $order.InstanceKey
    $filter = @{ processInstanceKey = $key }
    $correlated = Invoke-OrderFlowPost 'messages/correlation' @{ name = 'PaymentConfirmed'; correlationKey = $order.OrderId }
    if ($correlated.processInstanceKey -cne $key) { throw "Payment correlated to a different instance for $($order.Name)" }
    $evaluation = Wait-ForOrderFlowRecord "the decision for $($order.Name)" {
        (Invoke-OrderFlowPost 'decision-instances/search' @{ filter = $filter }).items | Select-Object -First 1
    }
    if ($evaluation.decisionDefinitionKey -cne $order.DecisionKey) {
        throw "$($order.Name): used DMN $($evaluation.decisionDefinitionKey), expected $($order.DecisionKey)"
    }
    $variable = Wait-ForOrderFlowRecord "the route for $($order.Name)" {
        (Invoke-OrderFlowPost 'variables/search' @{
            filter = $filter + @{ scopeKey = $key; name = 'fulfillmentRoute' }
        }).items | Select-Object -First 1
    }
    $route = ConvertFrom-Json -InputObject $variable.value -NoEnumerate
    $end = Wait-ForOrderFlowRecord "the end event for $($order.Name)" {
        (Invoke-OrderFlowPost 'element-instances/search' @{
            filter = $filter + @{ type = 'END_EVENT'; state = 'COMPLETED' }
        }).items | Select-Object -First 1
    }
    if ($route -cne $expectedRoute -or $end.elementId -cne $expectedEnd) {
        throw "$($order.Name): unexpected route $route or end event $($end.elementId)"
    }
    [pscustomobject]@{
        Case = $order.Name
        ProcessDefinitionKey = $order.ProcessKey
        DecisionDefinitionKey = $evaluation.decisionDefinitionKey
        ProcessInstanceKey = $key
        FulfillmentRoute = $route
        EndEvent = $end.elementId
    }
}

$modelDirectory = Join-Path $PSScriptRoot '../decisions/part-04'
$bpmnV1 = Get-Content -Raw -Encoding utf8 -LiteralPath (Join-Path $modelDirectory 'fulfillment-after-payment.bpmn')
$bpmnV1 = $bpmnV1.Replace('OrderFlow_FulfillmentAfterPayment', $processId).Replace('OrderFlow_FulfillmentRoute', $decisionId)
$dmnV1 = Get-Content -Raw -Encoding utf8 -LiteralPath (Join-Path $modelDirectory 'fulfillment-route.dmn')
$dmnV1 = $dmnV1.Replace('OrderFlow_FulfillmentRoute', $decisionId)
$bpmnV2 = $bpmnV1.Replace('name="OrderFlow — маршрут после оплаты"', 'name="OrderFlow — маршрут после оплаты (rollout v2)"')
$dmnV2 = $dmnV1.Replace('<dmn:text>"LOCAL_COURIER"</dmn:text>', '<dmn:text>"MANUAL_REVIEW"</dmn:text>')
if ($bpmnV2 -ceq $bpmnV1 -or $dmnV2 -ceq $dmnV1) {
    throw 'The rollout fixture must change both the BPMN and the DMN'
}

$work = New-Item -ItemType Directory -Path (Join-Path $env:TEMP "orderflow-rollout-$runId")
$bpmnPath = Join-Path $work.FullName 'fulfillment-rollout.bpmn'
$dmnPath = Join-Path $work.FullName 'fulfillment-rollout.dmn'
try {
    $v1 = Publish-OrderFlowBundle $bpmnV1 $dmnV1
    $waiting = Start-OrderFlowOrder 'WaitingV1' @{ processDefinitionKey = $v1.ProcessKey } $v1

    $v2 = Publish-OrderFlowBundle $bpmnV2 $dmnV2
    if ($v2.ProcessKey -ceq $v1.ProcessKey -or $v2.DecisionKey -ceq $v1.DecisionKey) {
        throw 'The second deployment must supply different BPMN and DMN keys'
    }
    $new = Start-OrderFlowOrder 'AfterRolloutById' @{ processDefinitionId = $processId } $v2
    $pinned = Start-OrderFlowOrder 'AfterRolloutByV1Key' @{ processDefinitionKey = $v1.ProcessKey } $v1

    $results = @(
        Complete-OrderFlowOrder $waiting 'LOCAL_COURIER' 'Event_FulfillmentReady'
        Complete-OrderFlowOrder $new 'MANUAL_REVIEW' 'Event_FulfillmentReviewRequired'
        Complete-OrderFlowOrder $pinned 'LOCAL_COURIER' 'Event_FulfillmentReady'
    )
    $results
} finally {
    Remove-Item -LiteralPath $bpmnPath, $dmnPath -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $work.FullName
}
