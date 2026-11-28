$ErrorActionPreference = 'Stop'
$api = 'http://127.0.0.1:8080/v2'

function Invoke-CamundaPost($path, $body, [int] $timeout = 5) {
    $jsonBody = ConvertTo-Json -InputObject $body -Depth 4 -Compress
    Invoke-RestMethod -Uri "$api/$path" -Method Post -ContentType 'application/json' -Body $jsonBody -TimeoutSec $timeout
}

function Start-OrderFlowProcess($definition, $orderId, [bool] $awaitCompletion) {
    Invoke-CamundaPost 'process-instances' @{
        processDefinitionId = $definition
        awaitCompletion = $awaitCompletion
        variables = @{ orderId = $orderId }
    } 20
}

function Wait-ForOrderFlowRecord($description, [scriptblock] $read) {
    $deadline = [DateTime]::UtcNow.AddSeconds(20)
    do {
        $result = & $read
        if ($null -ne $result) { return $result }
        Start-Sleep -Milliseconds 500
    } while ([DateTime]::UtcNow -lt $deadline)
    throw "Timed out waiting for $description"
}

function Wait-ForPaymentSubscription($processKey, $orderId) {
    Wait-ForOrderFlowRecord "PaymentConfirmed subscription for order $orderId" {
        (Invoke-CamundaPost 'message-subscriptions/search' @{
            filter = @{
                processInstanceKey = $processKey
                elementId = 'Event_CatchPaymentConfirmed'
                messageSubscriptionState = 'CREATED'
                messageName = 'PaymentConfirmed'
                correlationKey = $orderId
            }
        }).items | Select-Object -First 1
    }
}

function Confirm-OrderPayment($processKey, $orderId) {
    $payment = Start-OrderFlowProcess 'Payment_ConfirmOrder' $orderId $true
    if ($payment.variables.matchedProcessInstanceKey -cne $processKey) {
        throw "Payment for $orderId matched $($payment.variables.matchedProcessInstanceKey), expected $processKey"
    }
    $null = Wait-ForOrderFlowRecord "completed end event for order $orderId" {
        (Invoke-CamundaPost 'element-instances/search' @{
            filter = @{
                processInstanceKey = $processKey
                elementId = 'Event_OrderPaymentConfirmed'
                state = 'COMPLETED'
            }
        }).items | Select-Object -First 1
    }
    $confirmed = (Invoke-CamundaPost 'variables/search' @{
        filter = @{ processInstanceKey = $processKey; name = 'paymentConfirmed' }
    }).items | Select-Object -First 1
    if ($confirmed.value -cne 'true') {
        throw "Order $orderId completed without paymentConfirmed=true"
    }
}

$runId = [Guid]::NewGuid().ToString('N')
$orderA = "order-$runId-a"
$orderB = "order-$runId-b"
$keyA = (Start-OrderFlowProcess 'OrderFlow_AwaitPaymentConfirmation' $orderA $false).processInstanceKey
$keyB = (Start-OrderFlowProcess 'OrderFlow_AwaitPaymentConfirmation' $orderB $false).processInstanceKey
$null = Wait-ForPaymentSubscription $keyA $orderA
$null = Wait-ForPaymentSubscription $keyB $orderB

Confirm-OrderPayment $keyA $orderA
$stateB = Invoke-RestMethod -Uri "$api/process-instances/$keyB" -TimeoutSec 5
if ($stateB.state -ne 'ACTIVE' -or $stateB.hasIncident) {
    throw "Expected order $orderB to keep waiting after payment for $orderA"
}
$null = Wait-ForPaymentSubscription $keyB $orderB
Confirm-OrderPayment $keyB $orderB

[pscustomobject]@{
    FirstOrder = $orderA
    FirstRecipient = $keyA
    SecondOrder = $orderB
    SecondStateAfterFirstMessage = $stateB.state
    SecondRecipient = $keyB
    EndEvent = 'Event_OrderPaymentConfirmed'
}
