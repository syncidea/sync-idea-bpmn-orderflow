$ErrorActionPreference = 'Stop'
$api = 'http://127.0.0.1:8080/v2'
$decisionId = 'OrderFlow_FulfillmentRoute'
$model = Get-Item -LiteralPath (Join-Path $PSScriptRoot '../decisions/part-04/fulfillment-route.dmn')

$deployment = Invoke-RestMethod -Uri "$api/deployments" -Method Post -Form @{ resources = $model } -TimeoutSec 15
$definitions = @($deployment.deployments.decisionDefinition |
    Where-Object decisionDefinitionId -CEQ $decisionId)
if ($definitions.Count -ne 1 -or !$definitions[0].decisionDefinitionKey) {
    throw "Expected exactly one deployed decision $decisionId"
}
$decisionKey = $definitions[0].decisionDefinitionKey

$cases = @(
    @{
        Name = 'Pickup outside delivery coverage'
        Variables = @{ pickupRequested = $true; deliveryZone = 'OUTSIDE' }
        Route = 'PICKUP'
        Rule = 'Rule_Pickup'
    }
    @{
        Name = 'Pickup without a delivery zone'
        Variables = @{ pickupRequested = $true }
        Route = 'PICKUP'
        Rule = 'Rule_Pickup'
    }
    @{
        Name = 'Local delivery'
        Variables = @{ pickupRequested = $false; deliveryZone = 'LOCAL' }
        Route = 'LOCAL_COURIER'
        Rule = 'Rule_LocalCourier'
    }
    @{
        Name = 'Remote delivery'
        Variables = @{ pickupRequested = $false; deliveryZone = 'REMOTE' }
        Route = 'STANDARD_SHIPMENT'
        Rule = 'Rule_StandardShipment'
    }
    @{
        Name = 'Outside delivery coverage'
        Variables = @{ pickupRequested = $false; deliveryZone = 'OUTSIDE' }
        Route = 'MANUAL_REVIEW'
        Rule = 'Rule_ManualReview'
    }
    @{
        Name = 'Missing delivery zone'
        Variables = @{ pickupRequested = $false }
        Route = $null
        Rule = $null
    }
    @{
        Name = 'Unrecognized delivery zone'
        Variables = @{ pickupRequested = $false; deliveryZone = 'local' }
        Route = $null
        Rule = $null
    }
    @{
        Name = 'Missing pickup preference'
        Variables = @{ deliveryZone = 'LOCAL' }
        Route = $null
        Rule = $null
    }
)

foreach ($case in $cases) {
    $body = @{ decisionDefinitionKey = $decisionKey; variables = $case.Variables } | ConvertTo-Json -Depth 4
    $result = Invoke-RestMethod -Uri "$api/decision-definitions/evaluation" -Method Post `
        -ContentType 'application/json' -Body $body -TimeoutSec 10
    if ($result.failedDecisionDefinitionId -or $result.failureMessage) {
        throw "Decision evaluation failed for $($case.Name): $($result.failureMessage)"
    }
    $evaluated = @($result.evaluatedDecisions | Where-Object decisionDefinitionKey -CEQ $decisionKey)
    if ($evaluated.Count -ne 1 -or $result.decisionDefinitionKey -cne $decisionKey) {
        throw "Unexpected decision returned for $($case.Name)"
    }
    $route = ConvertFrom-Json -InputObject $result.output -NoEnumerate
    $matches = @($evaluated[0].matchedRules)
    $expectedMatches = if ($null -eq $case.Rule) { 0 } else { 1 }
    if ($case.Route -cne $route -or $matches.Count -ne $expectedMatches -or
        ($expectedMatches -eq 1 -and $matches[0].ruleId -cne $case.Rule)) {
        throw "Unexpected result for $($case.Name): output=$($result.output), rules=$($matches.Count)"
    }
    [pscustomobject]@{
        Case = $case.Name
        DecisionKey = $decisionKey
        FulfillmentRoute = $route
        MatchedRule = $case.Rule
    }
}
