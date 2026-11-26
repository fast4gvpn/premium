<# :
@echo off
powershell -NoProfile -ExecutionPolicy Bypass -Command "Invoke-Expression ([System.IO.File]::ReadAllText('%~f0'))"
exit /b
#>

# ==========================================================
# KHOI LENH CHO MACOS (BASH / ZSH)
# ==========================================================
if [ -n "$BASH_VERSION" ] || [ -n "$ZSH_VERSION" ]; then
  echo "=== [macOS] TAT TIEN TRINH, GO GENUINE & TAT AUTO-UPDATE ==="

  # 1. Tat toan bo tien trinh Adobe dang chay (quet theo duong dan & ten)
  sudo pkill -9 -f "/Adobe/" 2>/dev/null
  sudo pkill -9 -i -f "Adobe" 2>/dev/null
  sudo pkill -9 -f "CCXProcess" 2>/dev/null
  sudo pkill -9 -f "CoreSync" 2>/dev/null
  sudo pkill -9 -f "Creative Cloud" 2>/dev/null
  echo "[DA TAT] Toan bo tien trinh Adobe dang chay"

  # 2. Xoa triet de Adobe Genuine Service (AGS)
  sudo launchctl unload -w /Library/LaunchAgents/com.adobe.GC.Invoker-1.0.plist 2>/dev/null
  sudo launchctl unload -w /Library/LaunchAgents/com.adobe.GC.AGM.plist 2>/dev/null
  sudo launchctl unload -w /Library/LaunchDaemons/com.adobe.agsservice.plist 2>/dev/null

  sudo rm -rf "/Library/Application Support/Adobe/AdobeGCClient"
  sudo rm -rf "/Users/Shared/AdobeGCInfo"
  sudo rm -rf "/Library/Preferences/com.adobe.agsservice.plist"
  sudo rm -f /Library/LaunchAgents/com.adobe.GC.*
  sudo rm -f /Library/LaunchDaemons/com.adobe.agsservice.plist
  sudo rm -f ~/Library/LaunchAgents/com.adobe.GC.*
  echo "[DA XOA] Thu muc va tac vu Adobe Genuine Service"

  # 3. Tat Auto-Update (Giu nguyen toan bo tinh nang Creative Cloud)
  sudo launchctl unload -w /Library/LaunchDaemons/com.adobe.acc.installer.v2.plist 2>/dev/null
  defaults write com.adobe.acc.apps AutoUpdate -bool false 2>/dev/null
  defaults write com.adobe.CreativeCloud AutoUpdate -bool false 2>/dev/null

  OOBE_PREF="/Library/Application Support/Adobe/OOBE/Configs/ServiceConfig.xml"
  if [ -f "$OOBE_PREF" ]; then
    sudo python3 -c '
import re
p = "/Library/Application Support/Adobe/OOBE/Configs/ServiceConfig.xml"
with open(p, "r") as f: c = f.read()
c = re.sub(r"(<feature>\s*<name>SELF_UPDATE</name>\s*<enabled>)true(</enabled>)", r"\1false\2", c)
with open(p, "w") as f: f.write(c)
' 2>/dev/null
  fi

  echo "=== KIEM TRA LAI HE THONG MACOS ==="
  if ps aux | grep -iE "/Adobe/|AdobeGC|AGSService|AGMService" | grep -v "grep" > /dev/null; then
    echo "[CANH BAO] Van con tien trinh Adobe dang chay."
  else
    echo "[OK] Da tat het tien trinh, xoa Genuine va tat Auto-Update tren macOS!"
  fi
  exit 0
fi

# ==========================================================
# KHOI LENH CHO WINDOWS (POWERSHELL)
# ==========================================================
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "[!] Vui long mo PowerShell voi quyen Run as Administrator!" -ForegroundColor Red
    exit
}

Write-Host "=== [Windows] TAT TIEN TRINH, GO GENUINE & TAT AUTO-UPDATE ===" -ForegroundColor Cyan

# 1. Tat toan bo tien trinh nam trong thu muc Adobe va tien trinh nen lien quan
Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -like '*\Adobe\*' } | Stop-Process -Force -ErrorAction SilentlyContinue

$extraProcs = @("AGMService", "AGSService", "AdobeGCClient", "AdobeIPCBroker", "Creative Cloud", "CCXProcess", "CoreSync", "AdobeUpdateService")
foreach ($proc in $extraProcs) {
    Stop-Process -Name $proc -Force -ErrorAction SilentlyContinue
}
Write-Host "[DA TAT] Toan bo tien trinh Adobe dang chay" -ForegroundColor Green

# 2. Xoa sach dich vu va tac vu Adobe Genuine Service (AGS)
$agsServices = @("AGMService", "AGSService")
foreach ($svc in $agsServices) {
    Stop-Service -Name $svc -Force -ErrorAction SilentlyContinue
    sc.exe delete $svc | Out-Null
}

$agsTasks = @("AdobeGCInvoker-1.0", "Adobe Genuine Software Integrity Service")
foreach ($task in $agsTasks) { schtasks.exe /Delete /TN $task /F 2>$null | Out-Null }

$agsPaths = @(
    "${env:ProgramFiles(x86)}\Common Files\Adobe\AdobeGCClient",
    "${env:ProgramFiles}\Common Files\Adobe\AdobeGCClient",
    "${env:ProgramFiles(x86)}\Common Files\Adobe\OOBE\PDApp\AdobeGCClient",
    "${env:ProgramData}\Adobe\AdobeGCClient",
    "${env:LOCALAPPDATA}\Adobe\AdobeGCClient"
)
foreach ($path in $agsPaths) {
    if (Test-Path $path) {
        Remove-Item -Path $path -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "[DA XOA GENUINE] $path" -ForegroundColor Green
    }
}

# 3. Tat Auto-Update (Giu nguyen Creative Cloud hoat dong binh thuong)
Stop-Service -Name "AdobeUpdateService" -Force -ErrorAction SilentlyContinue
sc.exe config "AdobeUpdateService" start= disabled | Out-Null
schtasks.exe /Change /TN "Adobe Acrobat Update Task" /Disable 2>$null | Out-Null

$settingsFile = "${env:APPDATA}\Adobe\Creative Cloud Desktop\settings.json"
if (Test-Path $settingsFile) {
    $json = Get-Content $settingsFile -Raw | ConvertFrom-Json -ErrorAction SilentlyContinue
    if ($null -ne $json) {
        $json | Add-Member -NotePropertyName "autoUpdate" -NotePropertyValue $false -Force
        $json | ConvertTo-Json -Depth 10 | Set-Content $settingsFile -Force
        Write-Host "[DA TAT] Auto-Update ung dung con trong settings.json" -ForegroundColor Green
    }
}

$oobeXml = "${env:ProgramFiles(x86)}\Common Files\Adobe\OOBE\Configs\ServiceConfig.xml"
if (Test-Path $oobeXml) {
    $xmlContent = Get-Content $oobeXml -Raw
    $xmlContent = $xmlContent -replace '(<feature>\s*<name>SELF_UPDATE</name>\s*<enabled>)true(</enabled>)', '$1false$2'
    Set-Content -Path $oobeXml -Value $xmlContent -Force -ErrorAction SilentlyContinue
    Write-Host "[DA TAT] Tu dong cap nhat Creative Cloud Desktop (SELF_UPDATE)" -ForegroundColor Green
}

Write-Host "=== HOAN TAT! DA TAT TIEN TRINH, XOA GENUINE & TAT UPDATE ===" -ForegroundColor Yellow
