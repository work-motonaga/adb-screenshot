Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$scriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
Write-Host ("[DEBUG] script dir: " + $scriptDir)
$lastDeviceFile = Join-Path $scriptDir "last_device.txt"

$form = New-Object System.Windows.Forms.Form
$form.Text = "Android Screenshot"
$form.AutoSize = $false
$form.ClientSize = New-Object System.Drawing.Size(520,420)
$form.MinimumSize = New-Object System.Drawing.Size(420,360)
$form.StartPosition = "CenterScreen"
$form.Font = New-Object System.Drawing.Font("Meiryo UI",12)
$form.KeyPreview = $true

$layout = New-Object System.Windows.Forms.TableLayoutPanel
$layout.Dock = [System.Windows.Forms.DockStyle]::Fill
$layout.Padding = New-Object System.Windows.Forms.Padding(10)
$layout.RowCount = 3
$layout.ColumnCount = 2
$layout.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::AutoSize)))
$layout.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
$layout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::AutoSize)))
$layout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::AutoSize)))
$layout.RowStyles.Add((New-Object System.Windows.Forms.RowStyle([System.Windows.Forms.SizeType]::Percent, 100)))
$form.Controls.Add($layout)

$label = New-Object System.Windows.Forms.Label
$label.Text = "端末:"
$label.AutoSize = $true
$label.Anchor = [System.Windows.Forms.AnchorStyles]::Left
$layout.Controls.Add($label, 0, 0)

$combo = New-Object System.Windows.Forms.ListBox
$combo.Dock = [System.Windows.Forms.DockStyle]::Fill
$combo.IntegralHeight = $false
$combo.Height = 120
$combo.MinimumSize = New-Object System.Drawing.Size(0,120)
$layout.Controls.Add($combo, 1, 0)

$buttons = New-Object System.Windows.Forms.FlowLayoutPanel
$buttons.AutoSize = $true
$buttons.Dock = [System.Windows.Forms.DockStyle]::Left
$buttons.WrapContents = $false
$buttons.Margin = New-Object System.Windows.Forms.Padding(0,8,0,0)
$layout.Controls.Add($buttons, 1, 1)

$refresh = New-Object System.Windows.Forms.Button
$refresh.Text = "端末一覧更新 [R]"
$refresh.AutoSize = $true
$buttons.Controls.Add($refresh)
$toolTip = New-Object System.Windows.Forms.ToolTip
$toolTip.AutoPopDelay = 5000
$toolTip.InitialDelay = 300
$toolTip.ReshowDelay = 100
$toolTip.ShowAlways = $true
$toolTip.SetToolTip($refresh, "端末一覧を更新します。ショートカット: R")

$capture = New-Object System.Windows.Forms.Button
$capture.Text = "スクショ取得 [S]"
$capture.AutoSize = $true
$capture.Margin = New-Object System.Windows.Forms.Padding(8,3,3,3)
$buttons.Controls.Add($capture)
$toolTip.SetToolTip($capture, "スクリーンショットを保存し、クリップボードにもコピーします。ショートカット: S / Enter")

$openDir = New-Object System.Windows.Forms.Button
$openDir.Text = "保存先を開く [E]"
$openDir.AutoSize = $true
$openDir.Margin = New-Object System.Windows.Forms.Padding(8,3,3,3)
$buttons.Controls.Add($openDir)
$toolTip.SetToolTip($openDir, "保存フォルダをエクスプローラーで開きます。ショートカット: E")

# Square preview side = total width of the three action buttons (including margins)
$previewSide =
    $refresh.GetPreferredSize([System.Drawing.Size]::Empty).Width +
    $capture.GetPreferredSize([System.Drawing.Size]::Empty).Width +
    $openDir.GetPreferredSize([System.Drawing.Size]::Empty).Width +
    $refresh.Margin.Horizontal +
    $capture.Margin.Horizontal +
    $openDir.Margin.Horizontal

$statusLabel = New-Object System.Windows.Forms.Label
$statusLabel.Text = ""
$statusLabel.AutoSize = $true
$statusLabel.Margin = New-Object System.Windows.Forms.Padding(10,8,0,0)
$statusLabel.Anchor = [System.Windows.Forms.AnchorStyles]::Left
$buttons.Controls.Add($statusLabel)

$previewLabel = New-Object System.Windows.Forms.Label
$previewLabel.Text = "プレビュー:"
$previewLabel.AutoSize = $true
$previewLabel.Margin = New-Object System.Windows.Forms.Padding(0,12,0,0)
$previewLabel.Anchor = [System.Windows.Forms.AnchorStyles]::Left
$layout.Controls.Add($previewLabel, 0, 2)

$previewBox = New-Object System.Windows.Forms.PictureBox
$previewBox.Dock = [System.Windows.Forms.DockStyle]::None
$previewBox.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$previewBox.SizeMode = [System.Windows.Forms.PictureBoxSizeMode]::Zoom
$previewBox.BackColor = [System.Drawing.Color]::White
$previewBox.Size = New-Object System.Drawing.Size($previewSide, $previewSide)
$previewBox.MinimumSize = New-Object System.Drawing.Size($previewSide, $previewSide)
$previewBox.MaximumSize = New-Object System.Drawing.Size($previewSide, $previewSide)
$previewBox.Anchor = [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Top
$previewBox.Margin = New-Object System.Windows.Forms.Padding(0,12,0,0)
$layout.Controls.Add($previewBox, 1, 2)

$deviceDisplayMap = @{}

function Get-LastSelectedSerial {
    if (Test-Path -LiteralPath $lastDeviceFile) {
        return (Get-Content -LiteralPath $lastDeviceFile -ErrorAction SilentlyContinue | Select-Object -First 1).Trim()
    }
    return ""
}

function Save-LastSelectedSerial([string]$serial) {
    if (-not [string]::IsNullOrWhiteSpace($serial)) {
        Set-Content -LiteralPath $lastDeviceFile -Value $serial -Encoding UTF8
    }
}

function Get-SerialFromSelection {
    if (-not $combo.SelectedItem) {
        return ""
    }

    $selectedDisplay = $combo.SelectedItem.ToString()
    if ($deviceDisplayMap.ContainsKey($selectedDisplay)) {
        return $deviceDisplayMap[$selectedDisplay]
    }
    return $selectedDisplay
}

function Set-PreviewImage([string]$imagePath) {
    if ($previewBox.Image) {
        $previewBox.Image.Dispose()
        $previewBox.Image = $null
    }

    if (Test-Path -LiteralPath $imagePath) {
        $stream = [System.IO.File]::Open($imagePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        $bitmap = $null
        try {
            $bitmap = New-Object System.Drawing.Bitmap($stream)
            $previewBox.Image = New-Object System.Drawing.Bitmap($bitmap)
        }
        finally {
            if ($bitmap) {
                $bitmap.Dispose()
            }
            $stream.Dispose()
        }
    }
}

function Adjust-WindowSize {
    $layout.PerformLayout()
    $preferredClient = $layout.GetPreferredSize([System.Drawing.Size]::Empty)

    $nonClientWidth = $form.Width - $form.ClientSize.Width
    $nonClientHeight = $form.Height - $form.ClientSize.Height

    $desiredWidth = [Math]::Max($form.MinimumSize.Width, $preferredClient.Width + $nonClientWidth)
    $desiredHeight = [Math]::Max($form.MinimumSize.Height, $preferredClient.Height + $nonClientHeight)

    $workArea = [System.Windows.Forms.Screen]::FromControl($form).WorkingArea
    $finalWidth = [Math]::Min($desiredWidth, $workArea.Width)
    $finalHeight = [Math]::Min($desiredHeight, $workArea.Height)

    $form.Size = New-Object System.Drawing.Size($finalWidth, $finalHeight)
}

$adbCmd = "adb"
$adbOnPath = Get-Command adb -ErrorAction SilentlyContinue
if (-not $adbOnPath) {
    $fallbackAdb = Join-Path $env:USERPROFILE "AppData\Local\Android\Sdk\platform-tools\adb.exe"
    if (Test-Path -LiteralPath $fallbackAdb) {
        $adbCmd = $fallbackAdb
        Write-Host ("[DEBUG] adb check: PATH=NG, fallback=OK, adb=" + $adbCmd)
    }
    else {
        Write-Host ("[DEBUG] adb check: PATH=NG, fallback=NG")
        [System.Windows.Forms.MessageBox]::Show(
            "adb コマンドへの PATH を設定してください。`n(確認先: PATH / %USERPROFILE%\AppData\Local\Android\Sdk\platform-tools\adb.exe)",
            "adb が見つかりません",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Error
        ) | Out-Null
        return
    }
}
else {
    Write-Host ("[DEBUG] adb check: PATH=OK, adb=" + $adbOnPath.Source)
}

function Update-DeviceList {
$combo.Items.Clear()
$deviceDisplayMap.Clear()

$devices = & $adbCmd devices |
    Select-Object -Skip 1 |
    Where-Object { $_ -match "\s+device$" }

foreach ($line in $devices) {
    $serial = (($line -split '\s+')[0]).Trim([char]0xFEFF, [char]0x200B, [char]0x0000)
    if (-not [string]::IsNullOrWhiteSpace($serial)) {
        $manufacturer = ((& $adbCmd -s $serial shell getprop ro.product.manufacturer 2>$null) -join "").Trim()
        $model = ((& $adbCmd -s $serial shell getprop ro.product.model 2>$null) -join "").Trim()

        $friendlyName = "$manufacturer $model".Trim()
        if ([string]::IsNullOrWhiteSpace($friendlyName)) {
            $friendlyName = "名称不明"
        }

        $displayName = "$serial | $friendlyName"
        $deviceDisplayMap[$displayName] = $serial
        [void]$combo.Items.Add($displayName)
    }
}

if ($combo.Items.Count -gt 0) {
    $lastSerial = Get-LastSelectedSerial
    $selectedIndex = -1

    if (-not [string]::IsNullOrWhiteSpace($lastSerial)) {
        for ($i = 0; $i -lt $combo.Items.Count; $i++) {
            $item = $combo.Items[$i].ToString()
            if ($deviceDisplayMap.ContainsKey($item) -and $deviceDisplayMap[$item] -eq $lastSerial) {
                $selectedIndex = $i
                break
            }
        }
    }

    if ($selectedIndex -ge 0) {
        $combo.SelectedIndex = $selectedIndex
    }
    else {
        $combo.SelectedIndex = 0
    }
}

}

$refresh.Add_Click({
Update-DeviceList
Adjust-WindowSize
})

$openDir.Add_Click({
    if (Test-Path -LiteralPath $scriptDir) {
        Start-Process -FilePath $scriptDir | Out-Null
    }
})

$form.Add_KeyDown({
    param($sender, $e)

    if ($e.Control -or $e.Alt -or $e.Shift) {
        return
    }

    switch ($e.KeyCode) {
        ([System.Windows.Forms.Keys]::R) {
            $refresh.PerformClick()
            $e.Handled = $true
            $e.SuppressKeyPress = $true
        }
        ([System.Windows.Forms.Keys]::S) {
            $capture.PerformClick()
            $e.Handled = $true
            $e.SuppressKeyPress = $true
        }
        ([System.Windows.Forms.Keys]::Enter) {
            $capture.PerformClick()
            $e.Handled = $true
            $e.SuppressKeyPress = $true
        }
        ([System.Windows.Forms.Keys]::E) {
            $openDir.PerformClick()
            $e.Handled = $true
            $e.SuppressKeyPress = $true
        }
    }
})

$combo.Add_SelectedIndexChanged({
    $serial = Get-SerialFromSelection
    Save-LastSelectedSerial $serial
})

$capture.Add_Click({

if (-not $combo.SelectedItem) {
    [System.Windows.Forms.MessageBox]::Show(
        "端末を選択してください"
    )
    return
}

$serial = Get-SerialFromSelection
Save-LastSelectedSerial $serial

$dt = Get-Date -Format "yyyyMMdd_HHmmss"
$file = "screen_${serial}_$dt.png"
$savePath = Join-Path $scriptDir $file
Write-Host ("[DEBUG] screenshot save path: " + $savePath)

$statusLabel.Text = "取得中 ..."
$capture.Enabled = $false
$refresh.Enabled = $false
$combo.Enabled = $false
$form.UseWaitCursor = $true
[System.Windows.Forms.Application]::DoEvents()

try {
    & $adbCmd -s $serial shell screencap -p /sdcard/screen.png | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw "端末でスクリーンショット取得に失敗しました。"
    }

    & $adbCmd -s $serial pull /sdcard/screen.png $savePath | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw "PCへのファイル転送に失敗しました。"
    }

    & $adbCmd -s $serial shell rm /sdcard/screen.png | Out-Null

    Set-PreviewImage $savePath

    $image = $null
    try {
        $image = [System.Drawing.Image]::FromFile($savePath)
        [System.Windows.Forms.Clipboard]::SetImage($image)
    }
    finally {
        if ($image) {
            $image.Dispose()
        }
    }

    [System.Windows.Forms.MessageBox]::Show(
        "保存しました。クリップボードにもコピーしました。`n$savePath",
        "成功",
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Information
    ) | Out-Null
}
catch {
    [System.Windows.Forms.MessageBox]::Show(
        "スクリーンショットの取得に失敗しました。`n$($_.Exception.Message)",
        "失敗",
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Error
    ) | Out-Null
}
finally {
    $statusLabel.Text = ""
    $form.UseWaitCursor = $false
    $combo.Enabled = $true
    $refresh.Enabled = $true
    $capture.Enabled = $true
}

})

Update-DeviceList
Adjust-WindowSize

$form.Add_Shown({
    Adjust-WindowSize
})

$form.ShowDialog()
