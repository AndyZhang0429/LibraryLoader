#requires -Version 5.1
<#
    Called by LibraryLoader's ask_package_path():
    shows a folder picker so the user can choose the install root of a package
    that could not be found.

    Writes JSON to -ResultFile:
        { "path": "<selected directory>" }
    When the user cancels, path is an empty string.
#>
param(
    [string]$Package = '',
    [string]$Probe = '',
    [string]$Initial = '',
    [Parameter(Mandatory = $true)][string]$ResultFile
)

$ErrorActionPreference = 'Stop'
$selected = ''

try {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    [System.Windows.Forms.Application]::EnableVisualStyles()

    $dialog = New-Object System.Windows.Forms.FolderBrowserDialog
    $dialog.ShowNewFolderButton = $false
    $dialog.Description = "Could not find $Package automatically. Select its install root (it should contain include/ and lib/), or click Cancel."

    if ($Initial -and (Test-Path -LiteralPath $Initial)) {
        $dialog.SelectedPath = $Initial
    }

    while ($true) {
        $answer = $dialog.ShowDialog()
        if ($answer -ne [System.Windows.Forms.DialogResult]::OK) {
            break
        }

        $path = $dialog.SelectedPath
        if (-not $path) {
            break
        }

        # Warn once when the characteristic header is missing; the user may still
        # choose to use the directory.
        if ($Probe) {
            $probePath = Join-Path $path $Probe
            if (-not (Test-Path -LiteralPath $probePath)) {
                $text = "Could not find $Probe in the selected directory.`nUse it anyway?"
                $choice = [System.Windows.Forms.MessageBox]::Show(
                    $text,
                    'LibraryLoader',
                    [System.Windows.Forms.MessageBoxButtons]::YesNo,
                    [System.Windows.Forms.MessageBoxIcon]::Warning)
                if ($choice -ne [System.Windows.Forms.DialogResult]::Yes) {
                    continue
                }
            }
        }

        $selected = $path
        break
    }
}
catch {
    # Treat failures (for example no graphical desktop) as a cancellation.
    $selected = ''
    Write-Warning $_.Exception.Message
}
finally {
    $json = ConvertTo-Json -InputObject ([pscustomobject]@{ path = $selected }) -Depth 3
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($ResultFile, $json, $utf8)
}
