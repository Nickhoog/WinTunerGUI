Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

[System.Windows.Forms.Application]::EnableVisualStyles()

# ─── Kleurpalet ──────────────────────────────────────────────────────────────
$clrPrimary   = [System.Drawing.Color]::FromArgb(0, 120, 212)
$clrPrimaryDk = [System.Drawing.Color]::FromArgb(0, 90, 158)
$clrSuccess   = [System.Drawing.Color]::FromArgb(16, 124, 16)
$clrDanger    = [System.Drawing.Color]::FromArgb(164, 38, 44)
$clrBgForm    = [System.Drawing.Color]::FromArgb(240, 242, 245)
$clrWhite     = [System.Drawing.Color]::White
$clrText      = [System.Drawing.Color]::FromArgb(32, 32, 32)
$clrTextMuted = [System.Drawing.Color]::FromArgb(96, 96, 96)
$clrSecBg     = [System.Drawing.Color]::FromArgb(245, 245, 245)
$clrSecBorder = [System.Drawing.Color]::FromArgb(180, 180, 180)

# ─── State ───────────────────────────────────────────────────────────────────
$script:IsConnected       = $false
$script:ConnectedUsername = ''
$script:SearchResults     = @()
$script:DeployItems       = @()

# ─── Helper: knoppen stijl ───────────────────────────────────────────────────
function New-PrimaryButton {
    param([string]$Text)
    $b = New-Object System.Windows.Forms.Button
    $b.Text      = $Text
    $b.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $b.BackColor = $clrPrimary
    $b.ForeColor = $clrWhite
    $b.Font      = New-Object System.Drawing.Font('Segoe UI', 9)
    $b.FlatAppearance.BorderSize           = 0
    $b.FlatAppearance.MouseOverBackColor   = $clrPrimaryDk
    $b.Cursor    = [System.Windows.Forms.Cursors]::Hand
    return $b
}

function New-SecondaryButton {
    param([string]$Text)
    $b = New-Object System.Windows.Forms.Button
    $b.Text      = $Text
    $b.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
    $b.BackColor = $clrSecBg
    $b.ForeColor = $clrText
    $b.Font      = New-Object System.Drawing.Font('Segoe UI', 9)
    $b.FlatAppearance.BorderSize  = 1
    $b.FlatAppearance.BorderColor = $clrSecBorder
    $b.Cursor    = [System.Windows.Forms.Cursors]::Hand
    return $b
}

# ─── Functies ────────────────────────────────────────────────────────────────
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
        if ($output.Trim()) { Write-Log $output.Trim() }
        return $output
    }
    catch {
        Write-Log "FOUT: $($_.Exception.Message)"
        if ($_.InvocationInfo.PositionMessage) {
            Write-Log $_.InvocationInfo.PositionMessage
        }
        return $null
    }
}

function Test-Connected {
    if (-not $script:IsConnected) {
        [System.Windows.Forms.MessageBox]::Show(
            'Je moet eerst verbinden met een tenant.',
            'Niet verbonden',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Warning
        ) | Out-Null
        return $false
    }
    return $true
}

function Get-WinTunerState {
    # Al geladen in huidige sessie?
    if (Get-Module -Name WinTuner) { return 'loaded' }
    # Commando's beschikbaar (bijv. via auto-load)?
    if (Get-Command -Name 'Connect-WtWinTuner' -ErrorAction SilentlyContinue) { return 'loaded' }
    # Vindbaar via standaard module-paden?
    if (Get-Module -ListAvailable -Name WinTuner -ErrorAction SilentlyContinue) { return 'installed' }
    # Handmatige padcontrole (dekt cross-PS-versie installaties: 5.1 vs 7.x)
    $checkPaths = @(
        (Join-Path $env:USERPROFILE 'Documents\PowerShell\Modules\WinTuner'),
        (Join-Path $env:USERPROFILE 'Documents\WindowsPowerShell\Modules\WinTuner'),
        (Join-Path $env:ProgramFiles 'PowerShell\Modules\WinTuner'),
        (Join-Path $env:ProgramFiles 'WindowsPowerShell\Modules\WinTuner')
    )
    foreach ($p in $checkPaths) {
        if (Test-Path $p -ErrorAction SilentlyContinue) { return 'installed' }
    }
    return 'missing'
}

function Test-WinTunerModule {
    return (Get-WinTunerState) -ne 'missing'
}

function Invoke-WinTunerInstall {
    $answer = [System.Windows.Forms.MessageBox]::Show(
        "De WinTuner PowerShell module is NIET gevonden op dit systeem.`r`n`r`n" +
        "WinTuner is vereist om deze tool te gebruiken.`r`n`r`n" +
        "Wil je WinTuner nu automatisch installeren via de PowerShell Gallery?`r`n" +
        "(Vereist internet en PowerShell 7.4+)",
        'WinTuner niet geinstalleerd',
        [System.Windows.Forms.MessageBoxButtons]::YesNo,
        [System.Windows.Forms.MessageBoxIcon]::Warning
    )

    if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) {
        Write-Log 'WinTuner installatie overgeslagen.'
        return
    }

    Write-Log 'WinTuner installeren via PowerShell Gallery...'
    $form.Cursor  = [System.Windows.Forms.Cursors]::WaitCursor
    $form.Enabled = $false

    try {
        Install-Module -Name WinTuner -Scope CurrentUser -Force -AllowClobber -ErrorAction Stop
        Write-Log 'WinTuner succesvol geinstalleerd! Klik op "Import module" om hem te laden.'
        [System.Windows.Forms.MessageBox]::Show(
            "WinTuner is succesvol geinstalleerd!`r`nKlik op `"Import module`" om hem te laden.",
            'Installatie geslaagd',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Information
        ) | Out-Null
    }
    catch {
        Write-Log "FOUT bij installeren WinTuner: $($_.Exception.Message)"
        [System.Windows.Forms.MessageBox]::Show(
            "Installatie mislukt:`r`n$($_.Exception.Message)`r`n`r`n" +
            'Probeer handmatig via: Install-Module WinTuner -Scope CurrentUser',
            'Installatie mislukt',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Error
        ) | Out-Null
    }
    finally {
        $form.Cursor  = [System.Windows.Forms.Cursors]::Default
        $form.Enabled = $true
        Update-WinTunerStatus
    }
}

function Set-UiState {
    $connected = $script:IsConnected

    $btnSearch.Enabled           = $connected
    $btnBuild.Enabled            = $connected
    $btnRefreshDeploy.Enabled    = $connected
    $btnDeploy.Enabled           = $connected
    $btnDisconnect.Enabled       = $connected
    $chkEnableAutoUpdate.Enabled = $connected
    $lstSearchResults.Enabled    = $connected
    $lstDeployApps.Enabled       = $connected

    if ($connected) {
        $lblStatus.Text      = "  Verbonden als: $($script:ConnectedUsername)"
        $lblStatus.ForeColor = $clrSuccess
        $lblStatus.BackColor = [System.Drawing.Color]::FromArgb(236, 247, 236)
    }
    else {
        $lblStatus.Text      = '  Niet verbonden met een tenant'
        $lblStatus.ForeColor = $clrDanger
        $lblStatus.BackColor = [System.Drawing.Color]::FromArgb(250, 237, 237)
    }
}

function Update-WinTunerStatus {
    $state = Get-WinTunerState
    switch ($state) {
        'loaded' {
            $lblWinTunerStatus.Text      = '  WinTuner: geladen  [OK]'
            $lblWinTunerStatus.ForeColor = $clrSuccess
            $lblWinTunerStatus.BackColor = [System.Drawing.Color]::FromArgb(236, 247, 236)
        }
        'installed' {
            $lblWinTunerStatus.Text      = '  WinTuner: gevonden, klik Import'
            $lblWinTunerStatus.ForeColor = [System.Drawing.Color]::FromArgb(113, 70, 0)
            $lblWinTunerStatus.BackColor = [System.Drawing.Color]::FromArgb(255, 246, 210)
        }
        'missing' {
            $lblWinTunerStatus.Text      = '  WinTuner: NIET gevonden  [!]'
            $lblWinTunerStatus.ForeColor = $clrDanger
            $lblWinTunerStatus.BackColor = [System.Drawing.Color]::FromArgb(250, 237, 237)
        }
    }
    Write-Log "WinTuner status: $state"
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

    $pkgRoot = $txtPackageFolder.Text.Trim()
    if (-not (Test-Path $pkgRoot)) {
        Write-Log "Package folder niet gevonden: $pkgRoot"
        return
    }

    $packageDirs = Get-ChildItem -Path $pkgRoot -Directory -ErrorAction SilentlyContinue
    foreach ($pkg in $packageDirs) {
        $versionDirs = Get-ChildItem -Path $pkg.FullName -Directory -ErrorAction SilentlyContinue |
            Sort-Object Name -Descending
        foreach ($ver in $versionDirs) {
            $item = [PSCustomObject]@{
                PackageId = $pkg.Name
                Version   = $ver.Name
                Path      = $ver.FullName
            }
            $script:DeployItems += $item
            [void]$lstDeployApps.Items.Add("$($item.PackageId)  |  $($item.Version)")
        }
    }

    Write-Log "Deploylijst vernieuwd — $($script:DeployItems.Count) app(s) gevonden."
}

# ─── Form ────────────────────────────────────────────────────────────────────
$form               = New-Object System.Windows.Forms.Form
$form.Text          = 'WinTuner GUI'
$form.StartPosition = 'CenterScreen'
$form.Size          = New-Object System.Drawing.Size(1200, 820)
$form.MinimumSize   = New-Object System.Drawing.Size(1100, 750)
$form.BackColor     = $clrBgForm
$form.Font          = New-Object System.Drawing.Font('Segoe UI', 9)
$form.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::Dpi

# ─── Root layout (header / top / middle / log) ───────────────────────────────
$tblRoot = New-Object System.Windows.Forms.TableLayoutPanel
$tblRoot.Dock        = 'Fill'
$tblRoot.ColumnCount = 1
$tblRoot.RowCount    = 4
$tblRoot.Padding     = New-Object System.Windows.Forms.Padding(0)
$tblRoot.BackColor   = $clrBgForm
$tblRoot.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 58)))   # header
$tblRoot.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 122)))  # top controls
$tblRoot.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 100)))   # middle
$tblRoot.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 138)))  # log
$form.Controls.Add($tblRoot)

# ─── Header ──────────────────────────────────────────────────────────────────
$pnlHeader           = New-Object System.Windows.Forms.Panel
$pnlHeader.Dock      = 'Fill'
$pnlHeader.BackColor = $clrPrimary
$tblRoot.Controls.Add($pnlHeader, 0, 0)

$lblTitle           = New-Object System.Windows.Forms.Label
$lblTitle.Text      = 'WinTuner GUI'
$lblTitle.Font      = New-Object System.Drawing.Font('Segoe UI', 15, [System.Drawing.FontStyle]::Bold)
$lblTitle.ForeColor = $clrWhite
$lblTitle.AutoSize  = $true
$lblTitle.Location  = New-Object System.Drawing.Point(16, 10)
$pnlHeader.Controls.Add($lblTitle)

$lblSubtitle           = New-Object System.Windows.Forms.Label
$lblSubtitle.Text      = 'Intune app packaging & deployment via WinTuner'
$lblSubtitle.Font      = New-Object System.Drawing.Font('Segoe UI', 9)
$lblSubtitle.ForeColor = [System.Drawing.Color]::FromArgb(190, 220, 255)
$lblSubtitle.AutoSize  = $true
$lblSubtitle.Location  = New-Object System.Drawing.Point(18, 36)
$pnlHeader.Controls.Add($lblSubtitle)

$btnInstallWinTuner           = New-Object System.Windows.Forms.Button
$btnInstallWinTuner.Text      = 'WinTuner installeren'
$btnInstallWinTuner.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$btnInstallWinTuner.BackColor = $clrPrimaryDk
$btnInstallWinTuner.ForeColor = $clrWhite
$btnInstallWinTuner.Font      = New-Object System.Drawing.Font('Segoe UI', 9)
$btnInstallWinTuner.Size      = New-Object System.Drawing.Size(162, 30)
$btnInstallWinTuner.Anchor    = 'Top,Right'
$btnInstallWinTuner.Location  = New-Object System.Drawing.Point(920, 14)
$btnInstallWinTuner.FlatAppearance.BorderSize = 1
$btnInstallWinTuner.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(100, 160, 220)
$btnInstallWinTuner.Cursor    = [System.Windows.Forms.Cursors]::Hand
$pnlHeader.Controls.Add($btnInstallWinTuner)

# ─── Top panel (verbinden + package folder) ───────────────────────────────────
$topPanel           = New-Object System.Windows.Forms.Panel
$topPanel.Dock      = 'Fill'
$topPanel.BackColor = $clrBgForm
$topPanel.Padding   = New-Object System.Windows.Forms.Padding(12, 6, 12, 4)
$tblRoot.Controls.Add($topPanel, 0, 1)

$lblAdmin           = New-Object System.Windows.Forms.Label
$lblAdmin.Text      = 'Admin account'
$lblAdmin.Location  = New-Object System.Drawing.Point(12, 16)
$lblAdmin.Size      = New-Object System.Drawing.Size(110, 24)
$lblAdmin.ForeColor = $clrText
$topPanel.Controls.Add($lblAdmin)

$txtUsername          = New-Object System.Windows.Forms.TextBox
$txtUsername.Location = New-Object System.Drawing.Point(130, 13)
$txtUsername.Size     = New-Object System.Drawing.Size(390, 26)
$txtUsername.Text     = 'admin@bedrijf.nl'
$txtUsername.Anchor   = 'Top,Left,Right'
$topPanel.Controls.Add($txtUsername)

$btnCheckPs          = New-SecondaryButton 'Check PS 7.4+'
$btnCheckPs.Location = New-Object System.Drawing.Point(536, 12)
$btnCheckPs.Size     = New-Object System.Drawing.Size(120, 30)
$btnCheckPs.Anchor   = 'Top,Right'
$topPanel.Controls.Add($btnCheckPs)

$btnImport          = New-SecondaryButton 'Import module'
$btnImport.Location = New-Object System.Drawing.Point(664, 12)
$btnImport.Size     = New-Object System.Drawing.Size(120, 30)
$btnImport.Anchor   = 'Top,Right'
$topPanel.Controls.Add($btnImport)

$btnConnect          = New-PrimaryButton 'Connect tenant'
$btnConnect.Location = New-Object System.Drawing.Point(794, 12)
$btnConnect.Size     = New-Object System.Drawing.Size(130, 30)
$btnConnect.Anchor   = 'Top,Right'
$topPanel.Controls.Add($btnConnect)

$btnDisconnect          = New-SecondaryButton 'Disconnect'
$btnDisconnect.Location = New-Object System.Drawing.Point(934, 12)
$btnDisconnect.Size     = New-Object System.Drawing.Size(110, 30)
$btnDisconnect.Anchor   = 'Top,Right'
$topPanel.Controls.Add($btnDisconnect)

$lblStatus           = New-Object System.Windows.Forms.Label
$lblStatus.Text      = '  Niet verbonden met een tenant'
$lblStatus.Location  = New-Object System.Drawing.Point(12, 50)
$lblStatus.Size      = New-Object System.Drawing.Size(450, 26)
$lblStatus.Anchor    = 'Top,Left'
$lblStatus.ForeColor = $clrDanger
$lblStatus.BackColor = [System.Drawing.Color]::FromArgb(250, 237, 237)
$lblStatus.TextAlign = 'MiddleLeft'
$lblStatus.Font      = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
$topPanel.Controls.Add($lblStatus)

$lblWinTunerStatus           = New-Object System.Windows.Forms.Label
$lblWinTunerStatus.Text      = '  WinTuner: controleren...'
$lblWinTunerStatus.Location  = New-Object System.Drawing.Point(470, 50)
$lblWinTunerStatus.Size      = New-Object System.Drawing.Size(340, 26)
$lblWinTunerStatus.Anchor    = 'Top,Left'
$lblWinTunerStatus.ForeColor = $clrTextMuted
$lblWinTunerStatus.BackColor = [System.Drawing.Color]::FromArgb(245, 245, 245)
$lblWinTunerStatus.TextAlign = 'MiddleLeft'
$lblWinTunerStatus.Font      = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
$topPanel.Controls.Add($lblWinTunerStatus)

$lblFolder           = New-Object System.Windows.Forms.Label
$lblFolder.Text      = 'Package folder'
$lblFolder.Location  = New-Object System.Drawing.Point(12, 86)
$lblFolder.Size      = New-Object System.Drawing.Size(110, 24)
$lblFolder.ForeColor = $clrText
$topPanel.Controls.Add($lblFolder)

$txtPackageFolder          = New-Object System.Windows.Forms.TextBox
$txtPackageFolder.Location = New-Object System.Drawing.Point(130, 83)
$txtPackageFolder.Size     = New-Object System.Drawing.Size(524, 24)
$txtPackageFolder.Text     = 'C:\WinTuner\Apps'
$txtPackageFolder.Anchor   = 'Top,Left,Right'
$topPanel.Controls.Add($txtPackageFolder)

$btnOpenFolder          = New-SecondaryButton 'Open folder'
$btnOpenFolder.Location = New-Object System.Drawing.Point(664, 82)
$btnOpenFolder.Size     = New-Object System.Drawing.Size(120, 30)
$btnOpenFolder.Anchor   = 'Top,Right'
$topPanel.Controls.Add($btnOpenFolder)

$btnRefreshDeploy          = New-SecondaryButton 'Refresh apps'
$btnRefreshDeploy.Location = New-Object System.Drawing.Point(794, 82)
$btnRefreshDeploy.Size     = New-Object System.Drawing.Size(130, 30)
$btnRefreshDeploy.Anchor   = 'Top,Right'
$topPanel.Controls.Add($btnRefreshDeploy)

# ─── Middle (zoeken + deployen) ───────────────────────────────────────────────
$middle             = New-Object System.Windows.Forms.TableLayoutPanel
$middle.Dock        = 'Fill'
$middle.ColumnCount = 2
$middle.RowCount    = 1
$middle.Padding     = New-Object System.Windows.Forms.Padding(10, 4, 10, 4)
$middle.BackColor   = $clrBgForm
$middle.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 50)))
$middle.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 50)))
$tblRoot.Controls.Add($middle, 0, 2)

# --- Zoek-groep ---
$grpSearch           = New-Object System.Windows.Forms.GroupBox
$grpSearch.Text      = '1.  Winget package zoeken en aanmaken'
$grpSearch.Dock      = 'Fill'
$grpSearch.Font      = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
$grpSearch.ForeColor = $clrPrimary
$grpSearch.Margin    = New-Object System.Windows.Forms.Padding(0, 0, 6, 0)
$middle.Controls.Add($grpSearch, 0, 0)

$searchLayout             = New-Object System.Windows.Forms.TableLayoutPanel
$searchLayout.Dock        = 'Fill'
$searchLayout.Padding     = New-Object System.Windows.Forms.Padding(10)
$searchLayout.Font        = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Regular)
$searchLayout.ColumnCount = 3
$searchLayout.RowCount    = 7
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

$lblSearch           = New-Object System.Windows.Forms.Label
$lblSearch.Text      = 'Zoekterm'
$lblSearch.TextAlign = 'MiddleLeft'
$lblSearch.Dock      = 'Fill'
$searchLayout.Controls.Add($lblSearch, 0, 0)

$txtSearch      = New-Object System.Windows.Forms.TextBox
$txtSearch.Dock = 'Fill'
$txtSearch.Text = 'Acrobat'
$searchLayout.Controls.Add($txtSearch, 1, 0)

$btnSearch      = New-PrimaryButton 'Zoeken'
$btnSearch.Dock = 'Fill'
$searchLayout.Controls.Add($btnSearch, 2, 0)

$lstSearchResults           = New-Object System.Windows.Forms.ListBox
$lstSearchResults.Dock      = 'Fill'
$lstSearchResults.Font      = New-Object System.Drawing.Font('Consolas', 9)
$lstSearchResults.BackColor = $clrWhite
$searchLayout.SetColumnSpan($lstSearchResults, 3)
$searchLayout.Controls.Add($lstSearchResults, 0, 1)

$lblSelectedSearch           = New-Object System.Windows.Forms.Label
$lblSelectedSearch.Text      = 'Geselecteerde Package ID'
$lblSelectedSearch.TextAlign = 'BottomLeft'
$lblSelectedSearch.ForeColor = $clrTextMuted
$searchLayout.SetColumnSpan($lblSelectedSearch, 3)
$searchLayout.Controls.Add($lblSelectedSearch, 0, 2)

$txtSelectedPackageId      = New-Object System.Windows.Forms.TextBox
$txtSelectedPackageId.Dock = 'Fill'
$searchLayout.SetColumnSpan($txtSelectedPackageId, 3)
$searchLayout.Controls.Add($txtSelectedPackageId, 0, 3)

$lblPackageMode           = New-Object System.Windows.Forms.Label
$lblPackageMode.Text      = 'Package type'
$lblPackageMode.TextAlign = 'BottomLeft'
$lblPackageMode.ForeColor = $clrTextMuted
$searchLayout.SetColumnSpan($lblPackageMode, 3)
$searchLayout.Controls.Add($lblPackageMode, 0, 4)

$cmbPackageMode               = New-Object System.Windows.Forms.ComboBox
$cmbPackageMode.Dock          = 'Fill'
$cmbPackageMode.DropDownStyle = 'DropDownList'
[void]$cmbPackageMode.Items.Add('Intune package')
[void]$cmbPackageMode.Items.Add('Winget package')
$cmbPackageMode.SelectedIndex = 0
$searchLayout.SetColumnSpan($cmbPackageMode, 3)
$searchLayout.Controls.Add($cmbPackageMode, 0, 5)

$btnBuild      = New-PrimaryButton 'Create package'
$btnBuild.Dock = 'Fill'
$searchLayout.SetColumnSpan($btnBuild, 3)
$searchLayout.Controls.Add($btnBuild, 0, 6)

# --- Deploy-groep ---
$grpDeploy           = New-Object System.Windows.Forms.GroupBox
$grpDeploy.Text      = '2.  Gebouwde apps kiezen en deployen'
$grpDeploy.Dock      = 'Fill'
$grpDeploy.Font      = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
$grpDeploy.ForeColor = $clrPrimary
$grpDeploy.Margin    = New-Object System.Windows.Forms.Padding(6, 0, 0, 0)
$middle.Controls.Add($grpDeploy, 1, 0)

$deployLayout             = New-Object System.Windows.Forms.TableLayoutPanel
$deployLayout.Dock        = 'Fill'
$deployLayout.Padding     = New-Object System.Windows.Forms.Padding(10)
$deployLayout.Font        = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Regular)
$deployLayout.ColumnCount = 1
$deployLayout.RowCount    = 7
$deployLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 100)))
$deployLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 22)))
$deployLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 34)))
$deployLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 22)))
$deployLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 34)))
$deployLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 30)))
$deployLayout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Absolute, 42)))
$grpDeploy.Controls.Add($deployLayout)

$lstDeployApps           = New-Object System.Windows.Forms.ListBox
$lstDeployApps.Dock      = 'Fill'
$lstDeployApps.Font      = New-Object System.Drawing.Font('Consolas', 9)
$lstDeployApps.BackColor = $clrWhite
$deployLayout.Controls.Add($lstDeployApps, 0, 0)

$lblDeployPackage           = New-Object System.Windows.Forms.Label
$lblDeployPackage.Text      = 'Package ID'
$lblDeployPackage.TextAlign = 'BottomLeft'
$lblDeployPackage.ForeColor = $clrTextMuted
$lblDeployPackage.Dock      = 'Fill'
$deployLayout.Controls.Add($lblDeployPackage, 0, 1)

$txtDeployPackageId           = New-Object System.Windows.Forms.TextBox
$txtDeployPackageId.Dock      = 'Fill'
$txtDeployPackageId.ReadOnly  = $true
$txtDeployPackageId.BackColor = [System.Drawing.Color]::FromArgb(248, 248, 248)
$deployLayout.Controls.Add($txtDeployPackageId, 0, 2)

$lblDeployVersion           = New-Object System.Windows.Forms.Label
$lblDeployVersion.Text      = 'Versie'
$lblDeployVersion.TextAlign = 'BottomLeft'
$lblDeployVersion.ForeColor = $clrTextMuted
$lblDeployVersion.Dock      = 'Fill'
$deployLayout.Controls.Add($lblDeployVersion, 0, 3)

$txtDeployVersion           = New-Object System.Windows.Forms.TextBox
$txtDeployVersion.Dock      = 'Fill'
$txtDeployVersion.ReadOnly  = $true
$txtDeployVersion.BackColor = [System.Drawing.Color]::FromArgb(248, 248, 248)
$deployLayout.Controls.Add($txtDeployVersion, 0, 4)

$chkEnableAutoUpdate      = New-Object System.Windows.Forms.CheckBox
$chkEnableAutoUpdate.Text = 'Enable auto update na deployment'
$chkEnableAutoUpdate.Dock = 'Fill'
$deployLayout.Controls.Add($chkEnableAutoUpdate, 0, 5)

$btnDeploy      = New-PrimaryButton 'Deploy geselecteerde app'
$btnDeploy.Dock = 'Fill'
$deployLayout.Controls.Add($btnDeploy, 0, 6)

# ─── Log ─────────────────────────────────────────────────────────────────────
$grpLog           = New-Object System.Windows.Forms.GroupBox
$grpLog.Text      = 'Log'
$grpLog.Dock      = 'Fill'
$grpLog.Font      = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
$grpLog.ForeColor = $clrTextMuted
$tblRoot.Controls.Add($grpLog, 0, 3)

$txtLog           = New-Object System.Windows.Forms.TextBox
$txtLog.Dock      = 'Fill'
$txtLog.Multiline = $true
$txtLog.ScrollBars = 'Vertical'
$txtLog.ReadOnly  = $true
$txtLog.WordWrap  = $false
$txtLog.Font      = New-Object System.Drawing.Font('Consolas', 8.5)
$txtLog.BackColor = [System.Drawing.Color]::FromArgb(28, 28, 28)
$txtLog.ForeColor = [System.Drawing.Color]::FromArgb(204, 204, 204)
$grpLog.Controls.Add($txtLog)

# ─── Events ──────────────────────────────────────────────────────────────────
$btnCheckPs.Add_Click({
    $ver = $PSVersionTable.PSVersion
    if ($ver -lt [version]'7.4.0') {
        Write-Log "WAARSCHUWING: PowerShell 7.4+ vereist. Huidige versie: $ver"
        [System.Windows.Forms.MessageBox]::Show(
            "PowerShell 7.4 of hoger is vereist.`r`nHuidige versie: $ver",
            'Versiecheck',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Warning
        ) | Out-Null
    }
    else {
        Write-Log "PowerShell versie OK: $ver"
        [System.Windows.Forms.MessageBox]::Show(
            "PowerShell versie is OK: $ver",
            'Versiecheck',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Information
        ) | Out-Null
    }
})

$btnImport.Add_Click({
    if (-not (Test-WinTunerModule)) {
        Write-Log 'WinTuner module niet gevonden — installeren aanbieden...'
        Invoke-WinTunerInstall
        return
    }
    $null = Run-LoggedCommand {
        Import-Module WinTuner -ErrorAction Stop
        'WinTuner module geladen.'
    }
    Update-WinTunerStatus
})

$btnInstallWinTuner.Add_Click({
    Invoke-WinTunerInstall
})

$btnConnect.Add_Click({
    $username = $txtUsername.Text.Trim()
    if (-not $username) {
        [System.Windows.Forms.MessageBox]::Show(
            'Vul een admin account in.',
            'Validatie',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Warning
        ) | Out-Null
        return
    }

    $result = Run-LoggedCommand {
        Connect-WtWinTuner -Username $username -ErrorAction Stop
        "Verbonden met tenant als $username"
    }

    if ($null -ne $result) {
        $script:IsConnected       = $true
        $script:ConnectedUsername = $username
        Set-UiState
        Refresh-DeployList
    }
})

$btnDisconnect.Add_Click({
    $script:IsConnected       = $false
    $script:ConnectedUsername = ''
    $script:SearchResults     = @()
    $script:DeployItems       = @()
    $lstSearchResults.Items.Clear()
    $lstDeployApps.Items.Clear()
    $txtSelectedPackageId.Text   = ''
    $txtDeployPackageId.Text     = ''
    $txtDeployVersion.Text       = ''
    $chkEnableAutoUpdate.Checked = $false
    Set-UiState
    Write-Log 'Tenant verbinding lokaal losgekoppeld.'
})

$btnOpenFolder.Add_Click({
    $folder = $txtPackageFolder.Text.Trim()
    if (-not (Test-Path $folder)) {
        [System.Windows.Forms.MessageBox]::Show(
            'De package folder bestaat niet.',
            'Map niet gevonden',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Warning
        ) | Out-Null
        return
    }
    Start-Process explorer.exe $folder
    Write-Log "Map geopend: $folder"
})

$btnSearch.Add_Click({
    if (-not (Test-Connected)) { return }

    $query = $txtSearch.Text.Trim()
    if (-not $query) {
        [System.Windows.Forms.MessageBox]::Show(
            'Vul een zoekterm in.',
            'Validatie',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Warning
        ) | Out-Null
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
            $id      = Get-PropertyValue $r @('PackageIdentifier', 'Id', 'PackageId')
            $name    = Get-PropertyValue $r @('PackageName', 'Name', 'Title')
            $version = Get-PropertyValue $r @('Version', 'AvailableVersion')
            if (-not $id) { continue }

            $item = [PSCustomObject]@{
                PackageId = $id
                Name      = $name
                Version   = $version
                Raw       = $r
            }
            $script:SearchResults += $item
            $display = if ($name) { "$name  |  $id  |  $version" } else { "$id  |  $version" }
            [void]$lstSearchResults.Items.Add($display)
        }

        Write-Log "$($script:SearchResults.Count) resultaat/resultaten voor: $query"
    }
    catch {
        Write-Log "FOUT bij zoeken: $($_.Exception.Message)"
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
    Write-Log "Package type: $($cmbPackageMode.SelectedItem)"
})

$btnBuild.Add_Click({
    if (-not (Test-Connected)) { return }

    $packageId = $txtSelectedPackageId.Text.Trim()
    $folder    = $txtPackageFolder.Text.Trim()

    if (-not $packageId) {
        [System.Windows.Forms.MessageBox]::Show(
            'Selecteer eerst een app uit de zoekresultaten.',
            'Validatie',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Warning
        ) | Out-Null
        return
    }
    if (-not $folder) {
        [System.Windows.Forms.MessageBox]::Show(
            'Vul een package folder in.',
            'Validatie',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Warning
        ) | Out-Null
        return
    }

    $selectedMode = [string]$cmbPackageMode.SelectedItem
    Write-Log "Package aanmaken: $packageId ($selectedMode)..."

    if ($selectedMode -eq 'Winget package') {
        $result = Run-LoggedCommand {
            New-WtWingetPackage -PackageId $packageId -PackageFolder $folder -PackageScript -ErrorAction Stop
            "Winget package aangemaakt voor $packageId"
        }
    }
    else {
        $result = Run-LoggedCommand {
            New-WtWingetPackage -PackageId $packageId -PackageFolder $folder -ErrorAction Stop
            "Intune package aangemaakt voor $packageId"
        }
    }

    if ($null -ne $result) {
        Refresh-DeployList
        [System.Windows.Forms.MessageBox]::Show(
            "Package aangemaakt voor:`r`n$packageId`r`nType: $selectedMode",
            'Create package',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Information
        ) | Out-Null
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
        $txtDeployVersion.Text   = $selected.Version
        Write-Log "Geselecteerd om te deployen: $($selected.PackageId) v$($selected.Version)"
    }
})

$btnDeploy.Add_Click({
    if (-not (Test-Connected)) { return }

    $packageId = $txtDeployPackageId.Text.Trim()
    $version   = $txtDeployVersion.Text.Trim()
    $folder    = $txtPackageFolder.Text.Trim()

    if (-not $packageId -or -not $version) {
        [System.Windows.Forms.MessageBox]::Show(
            'Selecteer eerst een gebouwde app uit de deploylijst.',
            'Validatie',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Warning
        ) | Out-Null
        return
    }

    $confirm = [System.Windows.Forms.MessageBox]::Show(
        "Deploy deze app naar de tenant?`r`n`r`nPackage ID: $packageId`r`nVersie: $version",
        'Bevestig deployment',
        [System.Windows.Forms.MessageBoxButtons]::YesNo,
        [System.Windows.Forms.MessageBoxIcon]::Question
    )

    if ($confirm -ne [System.Windows.Forms.DialogResult]::Yes) {
        Write-Log 'Deployment geannuleerd door gebruiker.'
        return
    }

    Write-Log "Deployment starten: $packageId v$version..."
    $result = Run-LoggedCommand {
        Deploy-WtWin32App -PackageId $packageId -Version $version -RootPackageFolder $folder -ErrorAction Stop
        "Deployment gestart voor $packageId v$version"
    }

    if ($null -ne $result) {
        if ($chkEnableAutoUpdate.Checked) {
            try {
                $apps = Get-WtWin32Apps | Where-Object {
                    $_.PackageId -eq $packageId -and $_.Version -eq $version
                }
                $latestApp = $apps | Select-Object -First 1
                if ($latestApp -and $latestApp.GraphId) {
                    $null = Update-WtIntuneApp -AppId $latestApp.GraphId -EnableAutoUpdate -ErrorAction Stop
                    Write-Log "AutoUpdate ingeschakeld voor $packageId ($($latestApp.GraphId))"
                }
                else {
                    Write-Log 'WAARSCHUWING: app niet gevonden voor AutoUpdate — stel dit eventueel handmatig in.'
                }
            }
            catch {
                Write-Log "FOUT bij AutoUpdate: $($_.Exception.Message)"
            }
        }

        [System.Windows.Forms.MessageBox]::Show(
            "Deployment gestart voor:`r`n$packageId`r`nVersie: $version",
            'Deploy',
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Information
        ) | Out-Null
        Refresh-DeployList
    }
})

# ─── Opstarten ───────────────────────────────────────────────────────────────
$form.Add_Shown({
    $btnCheckPs.Focus()

    $ver = $PSVersionTable.PSVersion
    if ($ver -lt [version]'7.4.0') {
        Write-Log "WAARSCHUWING: PowerShell $ver gevonden — WinTuner vereist versie 7.4 of hoger."
    }
    else {
        Write-Log "PowerShell versie OK: $ver"
    }

    Update-WinTunerStatus
    if (-not (Test-WinTunerModule)) {
        Invoke-WinTunerInstall
    }
})

Set-UiState
Write-Log 'WinTuner GUI gestart — verbind met tenant, zoek apps, bouw en deploy.'

[void]$form.ShowDialog()
