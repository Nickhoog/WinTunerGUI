Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

[System.Windows.Forms.Application]::EnableVisualStyles()

$form = New-Object System.Windows.Forms.Form
$form.Text = 'WinTuner GUI'
$form.StartPosition = 'CenterScreen'
$form.Size = New-Object System.Drawing.Size(1180, 760)
$form.MinimumSize = New-Object System.Drawing.Size(1100, 720)
$form.TopMost = $false
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9)
$form.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::Dpi
$form.AutoSize = $false

$script:IsConnected = $false
$script:ConnectedUsername = ''
$script:SearchResults = @()
$script:DeployItems = @()

function Write-Log {
    param([string]$Message)
    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $txtLog.AppendText("[$timestamp] $Message`r`n")
    $txtLog.SelectionStart = $txtLog.Text.Length
    $txtLog.ScrollToCaret()
}

function Run-LoggedCommand {
    param([scriptblock]$Script)
    try {
        $output = & $Script 2>&1 | Out-String
        if ($output.Trim()) {
            Write-Log $output.Trim()
        }
        return $output
    }
    catch {
        Write-Log "ERROR: $($_.Exception.Message)"
        if ($_.InvocationInfo.PositionMessage) {
            Write-Log $_.InvocationInfo.PositionMessage
        }
        return $null
    }
}

function Test-Connected {
    if (-not $script:IsConnected) {
        [System.Windows.Forms.MessageBox]::Show('Je moet eerst verbinden met een tenant.', 'Niet verbonden') | Out-Null
        return $false
    }
    return $true
}

function Set-UiState {
    $btnSearch.Enabled = $script:IsConnected
    $btnBuild.Enabled = $script:IsConnected
    $btnRefreshDeploy.Enabled = $script:IsConnected
    $btnDeploy.Enabled = $script:IsConnected
    $btnDisconnect.Enabled = $script:IsConnected
    $chkEnableAutoUpdate.Enabled = $script:IsConnected
    $lstSearchResults.Enabled = $script:IsConnected
    $lstDeployApps.Enabled = $script:IsConnected
}

function Get-PropertyValue {
    param($Object, [string[]]$Names)
    foreach ($name in $Names) {
        $prop = $Object.PSObject.Properties[$name]
        if ($prop -and $null -ne $prop.Value -and "$($prop.Value)".Trim()) {
            return "$($prop.Value)"
        }
    }
    return ''
}

function Refresh-DeployList {
    $lstDeployApps.Items.Clear()
    $script:DeployItems = @()

    $root = $txtPackageFolder.Text.Trim()
    if (-not (Test-Path $root)) {
        Write-Log "Package folder niet gevonden: $root"
        return
    }

    $packageDirs = Get-ChildItem -Path $root -Directory -ErrorAction SilentlyContinue
    foreach ($pkg in $packageDirs) {
        $versionDirs = Get-ChildItem -Path $pkg.FullName -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending
        foreach ($ver in $versionDirs) {
            $item = [PSCustomObject]@{
                PackageId = $pkg.Name
                Version   = $ver.Name
                Path      = $ver.FullName
            }
            $script:DeployItems += $item
            [void]$lstDeployApps.Items.Add("$($item.PackageId) | $($item.Version)")
        }
    }

    Write-Log "Deploylijst vernieuwd. Gevonden apps: $($script:DeployItems.Count)"
}

# Root layout
$root = New-Object System.Windows.Forms.TableLayoutPanel
$root.Dock = 'Fill'
$root.ColumnCount = 1
$root.RowCount = 3
$root.Padding = New-Object System.Windows.Forms.Padding(12)
$root.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 115)))
$root.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 100)))
$root.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 120)))
$form.Controls.Add($root)

# Top panel
$topPanel = New-Object System.Windows.Forms.Panel
$topPanel.Dock = 'Fill'
$root.Controls.Add($topPanel, 0, 0)

$lblAdmin = New-Object System.Windows.Forms.Label
$lblAdmin.Text = 'Admin account'
$lblAdmin.Location = New-Object System.Drawing.Point(10, 14)
$lblAdmin.Size = New-Object System.Drawing.Size(110, 24)
$topPanel.Controls.Add($lblAdmin)

$txtUsername = New-Object System.Windows.Forms.TextBox
$txtUsername.Location = New-Object System.Drawing.Point(130, 12)
$txtUsername.Size = New-Object System.Drawing.Size(420, 24)
$txtUsername.Anchor = 'Top,Left,Right'
$txtUsername.Text = 'admin@bedrijf.nl'
$topPanel.Controls.Add($txtUsername)

$btnCheckPs = New-Object System.Windows.Forms.Button
$btnCheckPs.Text = 'Check PS 7.4+'
$btnCheckPs.Location = New-Object System.Drawing.Point(570, 10)
$btnCheckPs.Size = New-Object System.Drawing.Size(120, 30)
$btnCheckPs.Anchor = 'Top,Right'
$topPanel.Controls.Add($btnCheckPs)

$btnImport = New-Object System.Windows.Forms.Button
$btnImport.Text = 'Import module'
$btnImport.Location = New-Object System.Drawing.Point(700, 10)
$btnImport.Size = New-Object System.Drawing.Size(120, 30)
$btnImport.Anchor = 'Top,Right'
$topPanel.Controls.Add($btnImport)

$btnConnect = New-Object System.Windows.Forms.Button
$btnConnect.Text = 'Connect tenant'
$btnConnect.Location = New-Object System.Drawing.Point(830, 10)
$btnConnect.Size = New-Object System.Drawing.Size(130, 30)
$btnConnect.Anchor = 'Top,Right'
$topPanel.Controls.Add($btnConnect)

$btnDisconnect = New-Object System.Windows.Forms.Button
$btnDisconnect.Text = 'Disconnect'
$btnDisconnect.Location = New-Object System.Drawing.Point(970, 10)
$btnDisconnect.Size = New-Object System.Drawing.Size(110, 30)
$btnDisconnect.Anchor = 'Top,Right'
$topPanel.Controls.Add($btnDisconnect)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Text = 'Status: niet verbonden'
$lblStatus.Location = New-Object System.Drawing.Point(10, 46)
$lblStatus.Size = New-Object System.Drawing.Size(700, 24)
$lblStatus.Anchor = 'Top,Left,Right'
$topPanel.Controls.Add($lblStatus)

$lblFolder = New-Object System.Windows.Forms.Label
$lblFolder.Text = 'Package folder'
$lblFolder.Location = New-Object System.Drawing.Point(10, 78)
$lblFolder.Size = New-Object System.Drawing.Size(110, 24)
$topPanel.Controls.Add($lblFolder)

$txtPackageFolder = New-Object System.Windows.Forms.TextBox
$txtPackageFolder.Location = New-Object System.Drawing.Point(130, 76)
$txtPackageFolder.Size = New-Object System.Drawing.Size(560, 24)
$txtPackageFolder.Anchor = 'Top,Left,Right'
$txtPackageFolder.Text = 'C:\WinTuner\Apps'
$topPanel.Controls.Add($txtPackageFolder)

$btnOpenFolder = New-Object System.Windows.Forms.Button
$btnOpenFolder.Text = 'Open folder'
$btnOpenFolder.Location = New-Object System.Drawing.Point(700, 74)
$btnOpenFolder.Size = New-Object System.Drawing.Size(120, 30)
$btnOpenFolder.Anchor = 'Top,Right'
$topPanel.Controls.Add($btnOpenFolder)

$btnRefreshDeploy = New-Object System.Windows.Forms.Button
$btnRefreshDeploy.Text = 'Refresh apps'
$btnRefreshDeploy.Location = New-Object System.Drawing.Point(830, 74)
$btnRefreshDeploy.Size = New-Object System.Drawing.Size(130, 30)
$btnRefreshDeploy.Anchor = 'Top,Right'
$topPanel.Controls.Add($btnRefreshDeploy)

# Middle split
$middle = New-Object System.Windows.Forms.TableLayoutPanel
$middle.Dock = 'Fill'
$middle.ColumnCount = 2
$middle.RowCount = 1
$middle.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 50)))
$middle.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 50)))
$root.Controls.Add($middle, 0, 1)

# Search group
$grpSearch = New-Object System.Windows.Forms.GroupBox
$grpSearch.Text = '1. Winget package zoeken en aanmaken'
$grpSearch.Dock = 'Fill'
$middle.Controls.Add($grpSearch, 0, 0)

$searchLayout = New-Object System.Windows.Forms.TableLayoutPanel
$searchLayout.Dock = 'Fill'
$searchLayout.Padding = New-Object System.Windows.Forms.Padding(10)
$searchLayout.ColumnCount = 3
$searchLayout.RowCount = 7
$searchLayout.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Absolute, 80)))
$searchLayout.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
$searchLayout.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Absolute, 120)))
$searchLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 38)))
$searchLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 100)))
$searchLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 22)))
$searchLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 34)))
$searchLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 24)))
$searchLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 34)))
$searchLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 42)))
$grpSearch.Controls.Add($searchLayout)

$lblSearch = New-Object System.Windows.Forms.Label
$lblSearch.Text = 'Zoekterm'
$lblSearch.TextAlign = 'MiddleLeft'
$lblSearch.Dock = 'Fill'
$searchLayout.Controls.Add($lblSearch, 0, 0)

$txtSearch = New-Object System.Windows.Forms.TextBox
$txtSearch.Dock = 'Fill'
$txtSearch.Text = 'Acrobat'
$searchLayout.Controls.Add($txtSearch, 1, 0)

$btnSearch = New-Object System.Windows.Forms.Button
$btnSearch.Text = 'Zoeken'
$btnSearch.Dock = 'Fill'
$searchLayout.Controls.Add($btnSearch, 2, 0)

$lstSearchResults = New-Object System.Windows.Forms.ListBox
$lstSearchResults.Dock = 'Fill'
$searchLayout.SetColumnSpan($lstSearchResults, 3)
$searchLayout.Controls.Add($lstSearchResults, 0, 1)

$lblSelectedSearch = New-Object System.Windows.Forms.Label
$lblSelectedSearch.Text = 'Geselecteerde Package ID'
$lblSelectedSearch.TextAlign = 'BottomLeft'
$searchLayout.SetColumnSpan($lblSelectedSearch, 3)
$searchLayout.Controls.Add($lblSelectedSearch, 0, 2)

$txtSelectedPackageId = New-Object System.Windows.Forms.TextBox
$txtSelectedPackageId.Dock = 'Fill'
$searchLayout.SetColumnSpan($txtSelectedPackageId, 3)
$searchLayout.Controls.Add($txtSelectedPackageId, 0, 3)

$lblPackageMode = New-Object System.Windows.Forms.Label
$lblPackageMode.Text = 'Package type'
$lblPackageMode.TextAlign = 'BottomLeft'
$searchLayout.SetColumnSpan($lblPackageMode, 3)
$searchLayout.Controls.Add($lblPackageMode, 0, 4)

$cmbPackageMode = New-Object System.Windows.Forms.ComboBox
$cmbPackageMode.Dock = 'Fill'
$cmbPackageMode.DropDownStyle = 'DropDownList'
[void]$cmbPackageMode.Items.Add('Intune package')
[void]$cmbPackageMode.Items.Add('Winget package')
$cmbPackageMode.SelectedIndex = 0
$searchLayout.SetColumnSpan($cmbPackageMode, 3)
$searchLayout.Controls.Add($cmbPackageMode, 0, 5)

$btnBuild = New-Object System.Windows.Forms.Button
$btnBuild.Text = 'Create package'
$btnBuild.Dock = 'Fill'
$searchLayout.SetColumnSpan($btnBuild, 3)
$searchLayout.Controls.Add($btnBuild, 0, 6)

# Deploy group
$grpDeploy = New-Object System.Windows.Forms.GroupBox
$grpDeploy.Text = '2. Gebouwde apps kiezen en deployen'
$grpDeploy.Dock = 'Fill'
$middle.Controls.Add($grpDeploy, 1, 0)

$deployLayout = New-Object System.Windows.Forms.TableLayoutPanel
$deployLayout.Dock = 'Fill'
$deployLayout.Padding = New-Object System.Windows.Forms.Padding(10)
$deployLayout.ColumnCount = 1
$deployLayout.RowCount = 7
$deployLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 100)))
$deployLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 22)))
$deployLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 34)))
$deployLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 22)))
$deployLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 34)))
$deployLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 30)))
$deployLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 42)))
$grpDeploy.Controls.Add($deployLayout)

$lstDeployApps = New-Object System.Windows.Forms.ListBox
$lstDeployApps.Dock = 'Fill'
$deployLayout.Controls.Add($lstDeployApps, 0, 0)

$lblDeployPackage = New-Object System.Windows.Forms.Label
$lblDeployPackage.Text = 'Package ID'
$lblDeployPackage.TextAlign = 'BottomLeft'
$lblDeployPackage.Dock = 'Fill'
$deployLayout.Controls.Add($lblDeployPackage, 0, 1)

$txtDeployPackageId = New-Object System.Windows.Forms.TextBox
$txtDeployPackageId.Dock = 'Fill'
$txtDeployPackageId.ReadOnly = $true
$deployLayout.Controls.Add($txtDeployPackageId, 0, 2)

$lblDeployVersion = New-Object System.Windows.Forms.Label
$lblDeployVersion.Text = 'Versie'
$lblDeployVersion.TextAlign = 'BottomLeft'
$lblDeployVersion.Dock = 'Fill'
$deployLayout.Controls.Add($lblDeployVersion, 0, 3)

$txtDeployVersion = New-Object System.Windows.Forms.TextBox
$txtDeployVersion.Dock = 'Fill'
$txtDeployVersion.ReadOnly = $true
$deployLayout.Controls.Add($txtDeployVersion, 0, 4)

$chkEnableAutoUpdate = New-Object System.Windows.Forms.CheckBox
$chkEnableAutoUpdate.Text = 'Enable auto update na deployment'
$chkEnableAutoUpdate.Dock = 'Fill'
$deployLayout.Controls.Add($chkEnableAutoUpdate, 0, 5)

$btnDeploy = New-Object System.Windows.Forms.Button
$btnDeploy.Text = 'Deploy geselecteerde app'
$btnDeploy.Dock = 'Fill'
$deployLayout.Controls.Add($btnDeploy, 0, 6)

# Log group
$grpLog = New-Object System.Windows.Forms.GroupBox
$grpLog.Text = 'Log'
$grpLog.Dock = 'Fill'
$root.Controls.Add($grpLog, 0, 2)

$txtLog = New-Object System.Windows.Forms.TextBox
$txtLog.Dock = 'Fill'
$txtLog.Multiline = $true
$txtLog.ScrollBars = 'Vertical'
$txtLog.ReadOnly = $true
$txtLog.WordWrap = $false
$grpLog.Controls.Add($txtLog)

# Events
$btnCheckPs.Add_Click({
    $ver = $PSVersionTable.PSVersion
    if ($ver -lt [version]'7.4.0') {
        Write-Log "WAARSCHUWING: PowerShell 7.4 of hoger is vereist. Huidige versie: $ver"
        [System.Windows.Forms.MessageBox]::Show("PowerShell 7.4 of hoger is vereist.`r`nHuidige versie: $ver", 'Versiecheck') | Out-Null
    }
    else {
        Write-Log "PowerShell versie OK: $ver"
    }
})

$btnImport.Add_Click({
    $null = Run-LoggedCommand {
        Import-Module WinTuner -ErrorAction Stop
        'WinTuner module geladen.'
    }
})

$btnConnect.Add_Click({
    $username = $txtUsername.Text.Trim()
    if (-not $username) {
        [System.Windows.Forms.MessageBox]::Show('Vul een admin account in.', 'Validatie') | Out-Null
        return
    }

    $result = Run-LoggedCommand {
        Connect-WtWinTuner -Username $username -ErrorAction Stop
        "Verbonden met tenant als $username"
    }

    if ($result -ne $null) {
        $script:IsConnected = $true
        $script:ConnectedUsername = $username
        $lblStatus.Text = "Status: verbonden als $username"
        Set-UiState
        Refresh-DeployList
    }
})

$btnDisconnect.Add_Click({
    $script:IsConnected = $false
    $script:ConnectedUsername = ''
    $script:SearchResults = @()
    $script:DeployItems = @()
    $lstSearchResults.Items.Clear()
    $lstDeployApps.Items.Clear()
    $txtSelectedPackageId.Text = ''
    $txtDeployPackageId.Text = ''
    $txtDeployVersion.Text = ''
    $lblStatus.Text = 'Status: niet verbonden'
    $chkEnableAutoUpdate.Checked = $false
    Set-UiState
    Write-Log 'Tenant verbinding lokaal losgekoppeld in de GUI.'
})

$btnOpenFolder.Add_Click({
    $folder = $txtPackageFolder.Text.Trim()
    if (-not (Test-Path $folder)) {
        [System.Windows.Forms.MessageBox]::Show('De package folder bestaat niet.', 'Map niet gevonden') | Out-Null
        return
    }
    Start-Process explorer.exe $folder
    Write-Log "Map geopend: $folder"
})

$btnSearch.Add_Click({
    if (-not (Test-Connected)) { return }

    $query = $txtSearch.Text.Trim()
    if (-not $query) {
        [System.Windows.Forms.MessageBox]::Show('Vul een zoekterm in.', 'Validatie') | Out-Null
        return
    }

    $lstSearchResults.Items.Clear()
    $script:SearchResults = @()

    try {
        $results = Search-WtWinGetPackage $query -ErrorAction Stop
        if (-not $results) {
            Write-Log "Geen resultaten gevonden voor: $query"
            return
        }

        foreach ($r in $results) {
            $id = Get-PropertyValue $r @('PackageIdentifier','Id','PackageId')
            $name = Get-PropertyValue $r @('PackageName','Name','Title')
            $version = Get-PropertyValue $r @('Version','AvailableVersion')
            if (-not $id) { continue }

            $item = [PSCustomObject]@{
                PackageId = $id
                Name = $name
                Version = $version
                Raw = $r
            }
            $script:SearchResults += $item
            $display = if ($name) { "$name | $id | $version" } else { "$id | $version" }
            [void]$lstSearchResults.Items.Add($display)
        }

        Write-Log "Zoekresultaten geladen voor: $query"
    }
    catch {
        Write-Log "ERROR bij zoeken: $($_.Exception.Message)"
    }
})

$lstSearchResults.Add_SelectedIndexChanged({
    $idx = $lstSearchResults.SelectedIndex
    if ($idx -ge 0 -and $idx -lt $script:SearchResults.Count) {
        $selected = $script:SearchResults[$idx]
        $txtSelectedPackageId.Text = $selected.PackageId
        Write-Log "Geselecteerd om te bouwen: $($selected.PackageId)"
    }
})

$cmbPackageMode.Add_SelectedIndexChanged({
    Write-Log "Package type geselecteerd: $($cmbPackageMode.SelectedItem)"
})

$btnBuild.Add_Click({
    if (-not (Test-Connected)) { return }

    $packageId = $txtSelectedPackageId.Text.Trim()
    $folder = $txtPackageFolder.Text.Trim()

    if (-not $packageId) {
        [System.Windows.Forms.MessageBox]::Show('Selecteer eerst een app uit de zoekresultaten.', 'Validatie') | Out-Null
        return
    }
    if (-not $folder) {
        [System.Windows.Forms.MessageBox]::Show('Vul een package folder in.', 'Validatie') | Out-Null
        return
    }

    $selectedMode = [string]$cmbPackageMode.SelectedItem

    if ($selectedMode -eq 'Winget package') {
        $result = Run-LoggedCommand {
            New-WtWingetPackage -PackageId $packageId -PackageFolder $folder -PackageScript -ErrorAction Stop
            "Winget package aangemaakt voor $packageId in $folder"
        }
    }
    else {
        $result = Run-LoggedCommand {
            New-WtWingetPackage -PackageId $packageId -PackageFolder $folder -ErrorAction Stop
            "Intune package aangemaakt voor $packageId in $folder"
        }
    }

    if ($result -ne $null) {
        Refresh-DeployList
        [System.Windows.Forms.MessageBox]::Show("Package aangemaakt voor:`r`n$packageId`r`nType: $selectedMode", 'Create package') | Out-Null
    }
})

$btnRefreshDeploy.Add_Click({
    if (-not (Test-Connected)) { return }
    Refresh-DeployList
})

$lstDeployApps.Add_SelectedIndexChanged({
    $idx = $lstDeployApps.SelectedIndex
    if ($idx -ge 0 -and $idx -lt $script:DeployItems.Count) {
        $selected = $script:DeployItems[$idx]
        $txtDeployPackageId.Text = $selected.PackageId
        $txtDeployVersion.Text = $selected.Version
        Write-Log "Geselecteerd om te deployen: $($selected.PackageId) versie $($selected.Version)"
    }
})

$btnDeploy.Add_Click({
    if (-not (Test-Connected)) { return }

    $packageId = $txtDeployPackageId.Text.Trim()
    $version = $txtDeployVersion.Text.Trim()
    $folder = $txtPackageFolder.Text.Trim()

    if (-not $packageId -or -not $version) {
        [System.Windows.Forms.MessageBox]::Show('Selecteer eerst een gebouwde app uit de deploylijst.', 'Validatie') | Out-Null
        return
    }

    $confirm = [System.Windows.Forms.MessageBox]::Show(
        "Deploy deze app naar de tenant?`r`n`r`nPackage ID: $packageId`r`nVersion: $version",
        'Bevestig deployment',
        [System.Windows.Forms.MessageBoxButtons]::YesNo,
        [System.Windows.Forms.MessageBoxIcon]::Question
    )

    if ($confirm -ne [System.Windows.Forms.DialogResult]::Yes) {
        Write-Log 'Deployment geannuleerd door gebruiker.'
        return
    }

    $result = Run-LoggedCommand {
        Deploy-WtWin32App -PackageId $packageId -Version $version -RootPackageFolder $folder -ErrorAction Stop
        "Deployment gestart voor $packageId versie $version"
    }

    if ($result -ne $null) {
        if ($chkEnableAutoUpdate.Checked) {
            try {
                $apps = Get-WtWin32Apps | Where-Object { $_.PackageId -eq $packageId -and $_.Version -eq $version }
                $latestApp = $apps | Select-Object -First 1
                if ($latestApp -and $latestApp.GraphId) {
                    $null = Update-WtIntuneApp -AppId $latestApp.GraphId -EnableAutoUpdate -ErrorAction Stop
                    Write-Log "EnableAutoUpdate ingeschakeld voor $packageId ($($latestApp.GraphId))"
                }
                else {
                    Write-Log 'WAARSCHUWING: gedeployde app niet gevonden voor EnableAutoUpdate. Zet dit eventueel handmatig aan.'
                }
            }
            catch {
                Write-Log "ERROR bij EnableAutoUpdate: $($_.Exception.Message)"
            }
        }

        [System.Windows.Forms.MessageBox]::Show("Deployment gestart voor:`r`n$packageId`r`nVersie: $version", 'Deploy') | Out-Null
        Refresh-DeployList
    }
})

$form.Add_Shown({
    $btnCheckPs.Focus()
})

Set-UiState
Write-Log 'WinTuner GUI gestart. Eerst verbinden met tenant, daarna zoeken, builden en deployen.'

[void]$form.ShowDialog()