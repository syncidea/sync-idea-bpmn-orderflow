$ErrorActionPreference = 'Stop'
$api = 'http://127.0.0.1:8080/v2'

function Invoke-OrderFlowPost($path, $body) {
    $jsonBody = ConvertTo-Json -InputObject $body -Depth 6 -Compress
    Invoke-RestMethod -Uri "$api/$path" -Method Post -ContentType 'application/json' -Body $jsonBody -TimeoutSec 5
}

$fixtures = @(
    @{
        Definition = 'OrderFlow_StockCheck'
        Variables = @{ items = @(@{ sku = 'BOOK'; quantity = 4 }) }
        VerifyAt = 'element-instances/search'
        Evidence = @{ elementId = 'Event_OutOfStock'; state = 'COMPLETED' }
    }
    @{
        Definition = 'OrderFlow_StockCheck'
        Variables = @{ items = @(@{ sku = 'BOOK'; quantity = 0 }) }
        VerifyAt = 'incidents/search'
        Evidence = @{ elementId = 'Task_CheckStock'; errorType = 'JOB_NO_RETRIES'; state = 'ACTIVE' }
    }
    @{
        Definition = 'OrderFlow_AwaitPaymentConfirmation'
        Variables = @{ orderId = 'diagnostics-' + [Guid]::NewGuid().ToString('N') }
        VerifyAt = 'message-subscriptions/search'
        Evidence = @{ messageName = 'PaymentConfirmed'; messageSubscriptionState = 'CREATED' }
    }
) | Get-Random -Shuffle

for ($i = 0; $i -lt $fixtures.Count; $i++) {
    $label = @('A', 'B', 'C')[$i]
    $fixture = $fixtures[$i]
    $instance = Invoke-OrderFlowPost 'process-instances' @{
        processDefinitionId = $fixture.Definition
        variables = $fixture.Variables
    }
    $key = $instance.processInstanceKey
    $fixture.Evidence.processInstanceKey = $key

    $deadline = [DateTime]::UtcNow.AddSeconds(20)
    do {
        $history = Invoke-OrderFlowPost $fixture.VerifyAt @{ filter = $fixture.Evidence }
        if ($history.items.Count -gt 0) { break }
        Start-Sleep -Milliseconds 500
    } while ([DateTime]::UtcNow -lt $deadline)
    if ($history.items.Count -eq 0) {
        throw "Case $label with process key $key did not reach its expected state"
    }
    [pscustomobject]@{ Case = $label; ProcessInstanceKey = $key }
}
