$ErrorActionPreference = 'Stop'
$backend = Split-Path -Parent $MyInvocation.MyCommand.Path
$listener = Get-NetTCPConnection -LocalPort 8787 -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
$serverPid = $null
if ($listener) {
  $existing = Get-CimInstance Win32_Process -Filter ("ProcessId=" + $listener.OwningProcess)
  if ($existing.CommandLine -match 'server\.mjs') {
    $serverPid = $listener.OwningProcess
  } else {
    throw 'Port 8787 is already used by another process. The Steam backend was not started.'
  }
}
if (-not $serverPid) {
  $server = Start-Process -FilePath 'node.exe' -ArgumentList 'server.mjs' -WorkingDirectory $backend -PassThru -WindowStyle Hidden
  $serverPid = $server.Id
  Start-Sleep -Seconds 2
}
$health = Invoke-RestMethod 'http://127.0.0.1:8787/health'
Write-Host ('Steam backend PID: ' + $serverPid)
Write-Host ('Steam API key configured: ' + $health.steamKeyConfigured)
Write-Host 'Backend: http://127.0.0.1:8787'
