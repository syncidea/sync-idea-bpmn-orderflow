$ErrorActionPreference = 'Stop'
$api = 'http://127.0.0.1:8080/v2'

function Invoke-OrderFlowPost($path, $body) {
    $json = ConvertTo-Json -InputObject $body -Depth 5 -Compress
    Invoke-RestMethod -Uri "$api/$path" -Method Post -ContentType 'application/json' -Body $json -TimeoutSec 5
}

function Wait-ForOrderFlowRecord($description, [scriptblock] $read) {
    $deadline = [DateTime]::UtcNow.AddSeconds(20)
    do {
        $items = & $read
        if ($items) { return $items }
        Start-Sleep -Milliseconds 500
    } while ([DateTime]::UtcNow -lt $deadline)
    throw "Timed out waiting for $description"
}

$orderId = 'replay-' + [Guid]::NewGuid().ToString('N')
$messageName = 'PaymentConfirmed'
$message = @{
    name = $messageName
    correlationKey = $orderId
    variables = @{ paymentConfirmed = $true }
} | ConvertTo-Json -Depth 4 -Compress
$correlation = @{
    Uri = "$api/messages/correlation"
    Method = 'Post'
    ContentType = 'application/json'
    Body = $message
    TimeoutSec = 5
    SkipHttpErrorCheck = $true
}

$early = Invoke-WebRequest @correlation
if ($early.StatusCode -ne 404) {
    throw "Expected HTTP 404 before the subscription, got $($early.StatusCode)"
}

$process = Invoke-OrderFlowPost 'process-instances' @{
    processDefinitionId = 'OrderFlow_AwaitPaymentConfirmation'
    variables = @{ orderId = $orderId }
}
$processKey = $process.processInstanceKey

$null = Wait-ForOrderFlowRecord "an open subscription for $orderId" {
    (Invoke-OrderFlowPost 'message-subscriptions/search' @{
        filter = @{
            processInstanceKey = $processKey
            messageName = $messageName
            correlationKey = $orderId
            messageSubscriptionState = 'CREATED'
        }
    }).items
}

$sent = Invoke-WebRequest @correlation
if ($sent.StatusCode -ne 200) {
    throw "Expected HTTP 200 with an open subscription, got $($sent.StatusCode)"
}
$accepted = $sent.Content | ConvertFrom-Json
if ($accepted.processInstanceKey -cne $processKey -or -not $accepted.messageKey) {
    throw "The correlation response does not identify the original process $processKey"
}

$end = @(Wait-ForOrderFlowRecord "completion of the receiver $processKey" {
    (Invoke-OrderFlowPost 'element-instances/search' @{
        filter = @{
            processInstanceKey = $processKey
            elementId = 'Event_OrderPaymentConfirmed'
            state = 'COMPLETED'
        }
    }).items
})
if ($end.Count -ne 1) {
    throw "Expected a single completed payment end event for $processKey"
}

$replay = Invoke-WebRequest @correlation
if ($replay.StatusCode -ne 404) {
    throw "Expected HTTP 404 after the subscription was consumed, got $($replay.StatusCode)"
}

$receipts = @(Wait-ForOrderFlowRecord "the correlation history for $orderId" {
    (Invoke-OrderFlowPost 'correlated-message-subscriptions/search' @{
        filter = @{ messageName = $messageName; correlationKey = $orderId }
    }).items
})
if ($receipts.Count -ne 1 -or $receipts[0].messageKey -cne $accepted.messageKey -or
    $receipts[0].processInstanceKey -cne $processKey -or
    $receipts[0].elementId -ne 'Event_CatchPaymentConfirmed') {
    throw "Expected one correlation with the original message and process keys"
}

[pscustomobject]@{
    OrderId = $orderId
    ProcessInstanceKey = $processKey
    BeforeSubscription = [int] $early.StatusCode
    WithSubscription = [int] $sent.StatusCode
    ReplayAfterCompletion = [int] $replay.StatusCode
    CorrelationsObserved = $receipts.Count
    MessageKey = $accepted.messageKey
    EndEvent = $end[0].elementId
}
