<#
.SYNOPSIS
  Connects a USB-attached Android phone (or an emulator) to the LOCAL PhishGuard
  Worker, with nothing exposed to the network, then installs and opens the
  device-test build. Feature 010, T1017; Feature 011 build (screenshot OCR, FR-16).

.DESCRIPTION
  The Worker listens on the computer's loopback only (127.0.0.1:8787). This
  script runs `adb reverse tcp:8787 tcp:8787`, which makes the phone's own
  127.0.0.1:8787 a tunnel, through the adb connection, to the computer's
  127.0.0.1:8787. No port is opened on the computer's network interfaces, no
  firewall rule is needed, and nothing is reachable from the Wi-Fi or the
  internet. The tunnel ends when the cable is unplugged or `adb reverse
  --remove-all` runs.

  Start the two local processes first, each in its own terminal, from the
  repository root:

    node server/staging/ai-stub/anthropic_stub.mjs 8790
    cd server; npx wrangler dev -c staging/ai-stub/wrangler.toml --env-file staging/ai-stub/empty.env --local

  The first is a stand-in for Anthropic's API (synthetic answers, labelled as
  such). The second is the real Worker. To use the production Worker with no
  AI key instead (link check real, AI check "not configured"):

    cd server; npx wrangler dev --ip 127.0.0.1 --port 8787

  The device-test APK is a PROFILE build: compiled ahead of time like a
  release, but debuggable and signed with the debug key, so it can never be
  published. Only development builds allow plain HTTP, and only to loopback
  (android/app/src/profile/res/xml/network_security_config.xml).

.PARAMETER Serial
  The adb serial of the device. Optional when exactly one device is attached.

.PARAMETER Apk
  The device-test APK to install.

.PARAMETER NoInstall
  Set up the tunnel and open the app, without installing.

.PARAMETER Remove
  Remove the tunnel and stop.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tool\device_test\phone_test.ps1
#>
param(
  [string]$Serial,
  [string]$Apk = (Join-Path $env:LOCALAPPDATA 'phishguard-builds\011-screenshot-ocr-share-warning\phishguard-device-test-profile.apk'),
  [switch]$NoInstall,
  [switch]$Remove
)

$ErrorActionPreference = 'Stop'
$adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
if (-not (Test-Path $adb)) { throw "adb not found at $adb. Install the Android SDK platform-tools." }

function Test-LoopbackPort([int]$Port) {
  $client = New-Object System.Net.Sockets.TcpClient
  try { $client.Connect('127.0.0.1', $Port); return $true } catch { return $false } finally { $client.Dispose() }
}

$devices = & $adb devices | Select-Object -Skip 1 | Where-Object { $_ -match '\tdevice$' } | ForEach-Object { ($_ -split "`t")[0] }
if (-not $Serial) {
  if (@($devices).Count -ne 1) {
    throw "Attach exactly one device, or pass -Serial. Attached: $($devices -join ', ')"
  }
  $Serial = @($devices)[0]
}
if ($devices -notcontains $Serial) { throw "Device $Serial is not attached (or not authorised: accept the USB debugging prompt on the phone)." }

if ($Remove) {
  & $adb -s $Serial reverse --remove tcp:8787
  Write-Host "Tunnel removed on $Serial."
  return
}

if (-not (Test-LoopbackPort 8787)) {
  throw 'Nothing answers on 127.0.0.1:8787. Start the Worker first (see the help: Get-Help .\tool\device_test\phone_test.ps1 -Full).'
}
if (-not (Test-LoopbackPort 8790)) {
  Write-Warning 'The Anthropic stand-in (127.0.0.1:8790) is not running. With the stand-in Worker, AI checks will fail as "not completed".'
}

& $adb -s $Serial reverse tcp:8787 tcp:8787 | Out-Null
Write-Host "Tunnel: $Serial 127.0.0.1:8787 -> this computer's 127.0.0.1:8787 (over adb only)."

if (-not $NoInstall) {
  if (-not (Test-Path $Apk)) { throw "APK not found: $Apk. Build it: flutter build apk --profile --dart-define=API_BASE_URL=http://127.0.0.1:8787" }
  & $adb -s $Serial install -r $Apk
}

& $adb -s $Serial shell am start -n com.example.phishguard/.MainActivity | Out-Null
Write-Host 'PhishGuard is open on the device. Remove the tunnel afterwards with -Remove.'
