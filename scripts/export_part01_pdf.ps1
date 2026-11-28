param(
    [Parameter(Mandatory)] [string] $Docx
)

$ErrorActionPreference = 'Stop'
$inputPath = (Resolve-Path -LiteralPath $Docx).Path
$outputPath = [IO.Path]::ChangeExtension($inputPath, 'pdf')
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
try {
    $document = $word.Documents.Open($inputPath, $false, $true)
    try {
        # PDF, print quality, full document, heading bookmarks and structure tags.
        $document.ExportAsFixedFormat($outputPath, 17, $false, 0, 0, 1, 1, 0, $true, $true, 1, $true, $true, $false)
    }
    finally {
        $document.Close(0)
        [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($document)
    }
}
finally {
    $word.Quit(0)
    [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($word)
}
Get-Item -LiteralPath $outputPath
