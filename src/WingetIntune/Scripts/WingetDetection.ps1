# WinTuner - Winget Detection script https://wintuner.app
# 
# Script parameters in `{parameter_name}`
# packageId - The package id of the application to be detected
# version - The version of the application to be detected

# --------------------------- Start parameters -------------------------------
$packageId = "{packageId}"
$version = "{version}"
# --------------------------- End parameters ---------------------------------

# ------------------------------------Start script, do not edit below -----------------------------------------
Start-Transcript -Path "$env:ProgramData\Microsoft\IntuneManagementExtension\Logs\$packageId-detection.log" -Force
Write-Host "Starting $packageId $version detection"

# Need to get the full path of winget, because detection script is run in a different context
Function Get-WingetCmd {

    $WingetCmd = $null
    #Get WinGet Path

    try {
        # Get Admin Context Winget Location
        $WingetInfo = (Get-Item "$env:ProgramFiles\WindowsApps\Microsoft.DesktopAppInstaller_*_8wekyb3d8bbwe\winget.exe").VersionInfo | Sort-Object -Property FileVersionRaw
        # if multiple versions, pick most recent one
        $WingetCmd = $WingetInfo[-1].FileName
    }
    catch {
        #Get User context Winget Location
        if (Test-Path "$env:LocalAppData\Microsoft\WindowsApps\Microsoft.DesktopAppInstaller_8wekyb3d8bbwe\winget.exe")
        {
            $WingetCmd ="$env:LocalAppData\Microsoft\WindowsApps\Microsoft.DesktopAppInstaller_8wekyb3d8bbwe\winget.exe"
        }
    }
    Write-Host "Winget location: $WingetCmd"
    return $WingetCmd
}

# Convert command output to array of values
Function Get-ColumnValuesFromWingetOutput {
    param (
        [array]$Output
    )
    if ($Output -is [string]) {
        return @($Output) # Convert single string to array
    }

    if ($Output -is [array] -and $Output.Length -gt 2) {
        # Anchor on the separator line (--- dashes) which is stable across winget versions.
        # Newer winget appends a "N package(s)" count line, so we cannot rely on $Output[-1].
        # Source-refresh messages ("Updating sources...") appear before the table, so we
        # cannot rely on the first alpha line being the header.
        $separatorIndex = -1
        for ($s = 0; $s -lt $Output.Length; $s++) {
            if ($Output[$s] -match '^-{10,}') {
                $separatorIndex = $s
                break
            }
        }

        if ($separatorIndex -le 0 -or $separatorIndex + 1 -ge $Output.Length) {
            Write-Host "Could not find separator line in winget output"
            return @()
        }

        $headerRow = $Output[$separatorIndex - 1]

        # Find the start index of each column by searching for non-space transitions
        $columnStarts = @()
        for ($i = 0; $i -lt $headerRow.Length; $i++) {
            if (($i -eq 0 -or $headerRow[$i - 1] -eq ' ') -and $headerRow[$i] -ne ' ') {
                $columnStarts += $i
            }
        }

        # Multiple entries can be listed for the same package (e.g. old and new MSI registration),
        # use the row with the highest installed version.
        $bestColumns = @()
        for ($r = $separatorIndex + 1; $r -lt $Output.Length; $r++) {
            $row = $Output[$r]
            if ([string]::IsNullOrWhiteSpace($row)) { continue }

            # Extract column values from the data row, guarding against short rows
            $columns = @()
            for ($i = 0; $i -lt $columnStarts.Count; $i++) {
                $start = $columnStarts[$i]
                $end = if ($i + 1 -lt $columnStarts.Count) { $columnStarts[$i + 1] } else { $row.Length }
                if ($start -ge $row.Length) {
                    $columns += ""
                } else {
                    $length = [Math]::Min($end, $row.Length) - $start
                    $columns += $row.Substring($start, $length).Trim()
                }
            }

            if ($columns.Length -lt 3) { continue }
            if ($bestColumns.Length -eq 0) {
                $bestColumns = $columns
            } elseif ($columns[1] -eq $bestColumns[1] -and (Compare-Versions -VersionExpected $bestColumns[2] -VersionInstalled $columns[2]) -gt 0) {
                $bestColumns = $columns
            }
        }

        return $bestColumns
    }
    else {
        Write-Host "Unexpected output format from winget list command"
        return @()
    }
}

Function Compare-Versions {
    param (
        [string]$VersionExpected,
        [string]$VersionInstalled
    )
    try {
        $vi = [version]$VersionInstalled
        $ve = [version]$VersionExpected
        return $vi.CompareTo($ve)
    } catch {
        # Fallback to string comparison if version parsing fails
        return $VersionInstalled.CompareTo($VersionExpected)
    }
}

$wingetCmd = Get-WingetCmd
if ($null -eq $wingetCmd) {
    Write-Host "winget not detected, exiting with code 1"
    Exit 1
}

$wingetOutput = & $wingetCmd "list" "--id" $packageId "--exact" "--accept-source-agreements"

if($wingetOutput -is [array]) { # the output will be either an array of lines or a string when it is just one line.

    $columns = Get-ColumnValuesFromWingetOutput -Output $wingetOutput
    if ($columns.Length -lt 4) {
        Write-Host "Got invalid column count $($columns.Length) expected at least 4, exiting with code 10"
        Write-Host "Winget output:"
        Write-Host "$($wingetOutput)"
        Exit 10
    }

    if ($columns[1] -eq $packageId) {
        if ($null -eq $version -or $version -eq "") {
            Write-Host "$($packageId) version $($columns[2]) is installed, exiting with code 0"
            Exit 0
        }
        if ($columns[2] -eq $version) {
            Write-Host "$($packageId) version $($version) is installed, exiting with code 0"
            Exit 0
        }
        $versionValue = Compare-Versions -VersionExpected $version -VersionInstalled $columns[2]
        if ($versionValue -lt 0) {
            Write-Host "$($packageId) is installed but $($columns[2]) is lower than expected $($version), exit code 4"
            Exit 4
        } else {
            Write-Host "$($packageId) is installed $($columns[2]) is equal of higher than expected $($version), exit code 0"
            Exit 0
        }
    }
}

Write-Host "$($packageId) not detected using winget, exiting with code 10"
Write-Host "Winget output:"
Write-Host "$($wingetOutput)"
Exit 10
