$ErrorActionPreference = 'Stop'
$backend = Split-Path -Parent $MyInvocation.MyCommand.Path
$listener = Get-NetTCPConnection -LocalPort 8787 -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
if ($listener) {
  $existing = Get-CimInstance Win32_Process -Filter ("ProcessId=" + $listener.OwningProcess)
  if ($existing.CommandLine -match 'server\.mjs') { Stop-Process -Id $listener.OwningProcess -Force }
}
$server = Start-Process -FilePath 'node.exe' -ArgumentList 'server.mjs' -WorkingDirectory $backend -PassThru -WindowStyle Hidden
Start-Sleep -Seconds 2
$health = Invoke-RestMethod 'http://127.0.0.1:8787/health'
Write-Host ('Steam backend PID: ' + $server.Id)
Write-Host ('Steam API key configured: ' + $health.steamKeyConfigured)
Write-Host 'Backend: http://127.0.0.1:8787'
