$ErrorActionPreference = 'Stop'
$backend = Split-Path -Parent $MyInvocation.MyCommand.Path
Write-Host 'Lunora Realms Steam backend setup' -ForegroundColor Cyan
Write-Host 'The API key is entered locally and is never sent to the Flutter app.'
$secure = Read-Host 'Steam Web API key (https://steamcommunity.com/dev/apikey)' -AsSecureString
$ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
  $key = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
  if ([string]::IsNullOrWhiteSpace($key)) { throw 'Steam API key cannot be empty.' }
  if ($key -notmatch '^[A-Fa-f0-9]{32}$') { throw 'The key should be a 32-character hexadecimal Steam Web API key.' }
  $nl = [Environment]::NewLine
  $content = 'PORT=8787' + $nl + 'HOST=127.0.0.1' + $nl + 'PUBLIC_BASE_URL=http://127.0.0.1:8787' + $nl + 'STEAM_WEB_API_KEY=' + $key + $nl
  [IO.File]::WriteAllText((Join-Path $backend '.env'), $content, [Text.UTF8Encoding]::new($false))
  Write-Host 'Saved backend/.env. This file is excluded from Git.' -ForegroundColor Green
} finally {
  [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)
  $key = $null
}
