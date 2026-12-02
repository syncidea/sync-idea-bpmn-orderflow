param([object] $InvalidQuantity = 0)

$ErrorActionPreference = 'Stop'
$api = 'http://127.0.0.1:8080/v2'

function Invoke-CamundaRequest($method, $path, $body) {
    $request = @{ Uri = "$api/$path"; Method = $method; TimeoutSec = 5 }
    if ($null -ne $body) {
        $request.ContentType = 'application/json'
        $request.Body = ConvertTo-Json -InputObject $body -Depth 6 -Compress
    }
    Invoke-RestMethod @request
}

function Wait-ForOrderFlowResult($description, [scriptblock] $read) {
    $deadline = [DateTime]::UtcNow.AddSeconds(20)
    do {
        $result = & $read
        if ($null -ne $result) {
            return $result
        }
        Start-Sleep -Milliseconds 500
    } while ([DateTime]::UtcNow -lt $deadline)
    throw "Timed out waiting for $description"
}

$process = Invoke-CamundaRequest Post 'process-instances' @{
    processDefinitionId = 'OrderFlow_StockCheck'
    awaitCompletion = $false
    variables = @{ items = @(@{ sku = 'BOOK'; quantity = $InvalidQuantity }) }
}
$processKey = $process.processInstanceKey
Write-Host "Created invalid order in process $processKey"

$processFilter = @{ filter = @{ processInstanceKey = $processKey } }
$incident = Wait-ForOrderFlowResult 'an active incident' {
    (Invoke-CamundaRequest Post 'incidents/search' $processFilter).items |
        Where-Object state -eq 'ACTIVE' | Select-Object -First 1
}
if ($incident.errorType -ne 'JOB_NO_RETRIES' -or $incident.elementId -ne 'Task_CheckStock') {
    throw "Unexpected incident $($incident.incidentKey) at $($incident.elementId): $($incident.errorType)"
}

$jobKey = $incident.jobKey
$incidentKey = $incident.incidentKey
$job = Wait-ForOrderFlowResult 'the failed job in search results' {
    (Invoke-CamundaRequest Post 'jobs/search' @{ filter = @{ jobKey = $jobKey } }).items |
        Where-Object state -eq 'FAILED' | Select-Object -First 1
}
if ($job.retries -ne 0) {
    throw "Expected zero remaining retries for job $jobKey, got $($job.retries)"
}

$blocked = Invoke-CamundaRequest Get "process-instances/$processKey"
$elements = (Invoke-CamundaRequest Post 'element-instances/search' $processFilter).items
$activeTask = $elements | Where-Object { $_.elementId -eq 'Task_CheckStock' -and $_.state -eq 'ACTIVE' }
if ($blocked.state -ne 'ACTIVE' -or -not $blocked.hasIncident -or -not $activeTask -or
    ($elements | Where-Object elementId -eq 'Gateway_StockAvailable')) {
    throw "Expected process $processKey to wait at Task_CheckStock before the gateway"
}
Write-Host "Incident $incidentKey blocked job $jobKey with $($job.retries) retries"

Invoke-CamundaRequest Put "element-instances/$processKey/variables" @{
    variables = @{ items = @(@{ sku = 'BOOK'; quantity = 2 }) }
} | Out-Null
Invoke-CamundaRequest Patch "jobs/$jobKey" @{ changeset = @{ retries = 1 } } | Out-Null
Invoke-CamundaRequest Post "incidents/$incidentKey/resolution" @{} | Out-Null

$completed = Wait-ForOrderFlowResult "completion of process $processKey" {
    $state = Invoke-CamundaRequest Get "process-instances/$processKey"
    if ($state.state -eq 'COMPLETED' -and -not $state.hasIncident) { $state }
}
$end = Wait-ForOrderFlowResult 'a completed end event' {
    (Invoke-CamundaRequest Post 'element-instances/search' $processFilter).items |
        Where-Object { $_.type -eq 'END_EVENT' -and $_.state -eq 'COMPLETED' } |
        Select-Object -First 1
}
$resolved = Invoke-CamundaRequest Get "incidents/$incidentKey"
$stock = (Invoke-CamundaRequest Post 'variables/search' @{
    filter = @{ processInstanceKey = $processKey; name = 'stockAvailable' }
}).items | Select-Object -First 1

if ($resolved.state -ne 'RESOLVED' -or $end.elementId -ne 'Event_StockAvailable' -or
    $stock.value -cne 'true') {
    throw "Unexpected recovery outcome for process $processKey"
}

[pscustomobject]@{
    ProcessInstanceKey = $processKey
    JobKey = $jobKey
    IncidentType = $incident.errorType
    RetriesAtIncident = $job.retries
    IncidentState = $resolved.state
    ProcessState = $completed.state
    StockAvailable = $stock.value
    EndEvent = $end.elementId
}
