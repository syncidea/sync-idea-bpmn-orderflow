[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[1-9][0-9]{0,18}$')]
    [string] $ProcessInstanceKey,

    [pscredential] $Credential
)

$ErrorActionPreference = 'Stop'
$api = 'http://127.0.0.1:8080/v2'
$authentication = @{}
if ($Credential) {
    $authentication = @{ Authentication = 'Basic'; Credential = $Credential; AllowUnencryptedAuthentication = $true }
}

function Search-OrderFlowHistory($resource, $additionalFilter = @{}) {
    $body = ConvertTo-Json -Depth 4 -Compress -InputObject @{
        filter = @{ processInstanceKey = $ProcessInstanceKey } + $additionalFilter
    }
    (Invoke-RestMethod -Uri "$api/$resource/search" -Method Post -ContentType 'application/json' -Body $body -TimeoutSec 8 @authentication).items
}

try {
    $instance = Invoke-RestMethod -Uri "$api/process-instances/$ProcessInstanceKey" -TimeoutSec 8 @authentication
} catch {
    if ($_.Exception.Response.StatusCode -eq 404) {
        throw "Process instance $ProcessInstanceKey is not visible (HTTP 404). Check the key and retry if it was just created."
    }
    throw
}

$elements = @(Search-OrderFlowHistory 'element-instances' @{ state = 'ACTIVE' } |
    Select-Object -ExpandProperty elementId)
$endEvents = @(Search-OrderFlowHistory 'element-instances' @{ type = 'END_EVENT'; state = 'COMPLETED' } |
    Select-Object -ExpandProperty elementId)
$subscriptions = @(Search-OrderFlowHistory 'message-subscriptions' @{
    messageName = 'PaymentConfirmed'
    messageSubscriptionState = 'CREATED'
} | Select-Object elementId, messageName, messageSubscriptionState)
$incidents = @(Search-OrderFlowHistory 'incidents' @{ state = 'ACTIVE' } |
    Select-Object incidentKey, elementId, errorType, state)
$evaluations = @(Search-OrderFlowHistory 'decision-instances' |
    Select-Object decisionDefinitionId, decisionDefinitionVersion, decisionDefinitionKey, state)
$variable = Search-OrderFlowHistory 'variables' @{ name = 'fulfillmentRoute'; scopeKey = $ProcessInstanceKey } |
    Select-Object -First 1
$route = if ($null -ne $variable) { ConvertFrom-Json -InputObject $variable.value -NoEnumerate }

[pscustomobject]@{
    ProcessInstanceKey = $instance.processInstanceKey
    ProcessDefinitionId = $instance.processDefinitionId
    ProcessDefinitionVersion = $instance.processDefinitionVersion
    ProcessDefinitionKey = $instance.processDefinitionKey
    State = $instance.state
    HasIncident = $instance.hasIncident
    ActiveElements = $elements
    OpenPaymentSubscriptions = $subscriptions
    ActiveIncidents = $incidents
    DecisionEvaluations = $evaluations
    RouteVariableObserved = $null -ne $variable
    FulfillmentRoute = $route
    CompletedEndEvents = $endEvents
}
