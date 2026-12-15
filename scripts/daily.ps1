# Daily run, started by Windows Task Scheduler (task "DocBaoAI daily": 6:00, then 9:00, 13:00 and 19:00 as retries).
# 1. Deletes issues older than KEEP_DAYS (scripts/publish.mjs), without needing Claude.
# 2. Asks Claude (Sonnet) to write today's issue, following scripts/daily-prompt.md. A retry run finds the
#    issue written and only checks and pushes.
#    If Claude is missing, broken or too old, reinstalls Claude Code and tries once more.
# 3. Asks Claude to add the English edition of every article (scripts/translate-prompt.md), for the app's
#    bilingual view. Optional: when it fails, the issue is published in Vietnamese only.
# 4. When the final check passes, commits public/data and data, then pushes main.
# When no issue could be written, shows a Windows notification and exits 1 (visible in Task Scheduler).
# Log: work/logs/daily-<date>.log
#
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\daily.ps1

$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

# Windows PowerShell talks to other programs in ASCII by default: the Vietnamese prompt would reach Claude
# as "?" and its answer would land in the log garbled
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
try { [Console]::InputEncoding = [Console]::OutputEncoding = $OutputEncoding } catch { }

$date = [System.TimeZoneInfo]::ConvertTimeBySystemTimeZoneId([DateTime]::UtcNow, 'SE Asia Standard Time').ToString('yyyy-MM-dd')
New-Item -ItemType Directory -Force "work\logs" | Out-Null
$log = "work\logs\daily-$date.log"
function Log($msg) { "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $msg" | Out-File -Append -Encoding utf8 $log }

function Notify($title, $text) {
  try {
    $null = [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
    $xml = [Windows.UI.Notifications.ToastNotificationManager]::GetTemplateContent([Windows.UI.Notifications.ToastTemplateType]::ToastText02)
    $lines = $xml.GetElementsByTagName('text')
    $null = $lines.Item(0).AppendChild($xml.CreateTextNode($title))
    $null = $lines.Item(1).AppendChild($xml.CreateTextNode($text))
    $app = '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe'
    [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($app).Show([Windows.UI.Notifications.ToastNotification]::new($xml))
  } catch {
    Log "notification failed: $_"
  }
}

# One run at a time (the scheduled task and a manual run could overlap)
try {
  $lock = [System.IO.File]::Open("$root\work\daily.lock", 'OpenOrCreate', 'ReadWrite', 'None')
} catch {
  Log 'another run is in progress, exiting'
  exit 0
}

# Messages the CLI prints when it is too old for the model or the API
$VERSION_RE = 'update Claude Code|unrecognized_model|model catalog|please (update|upgrade)|newer version|version .* (is )?(no longer|not) supported|minimum (required )?version'

# Whether $exe really runs: an update can leave a renamed exe (claude.exe.old.*) or a 500-byte stub that only
# prints "native binary not installed"
function Test-Claude($exe) {
  if (-not $exe -or -not (Test-Path $exe)) { return $false }
  try { return [bool]((& $exe --version 2>$null | Out-String) -match '\d+\.\d+\.\d+') } catch { return $false }
}

# Several installs can be on PATH: use the first claude.exe that works instead of whatever "claude" resolves to
function Find-Claude {
  $candidates = foreach ($c in Get-Command claude -All -ErrorAction SilentlyContinue) {
    Join-Path (Split-Path $c.Source) 'node_modules\@anthropic-ai\claude-code\bin\claude.exe'
    if ($c.Source -like '*.exe') { $c.Source }
  }
  $candidates += Join-Path $env:USERPROFILE '.local\bin\claude.exe'
  foreach ($exe in $candidates | Select-Object -Unique) { if (Test-Claude $exe) { return $exe } }
  return $null
}

# Subagents run in the background in print mode, and by default the CLI stops them 10 minutes after the main
# agent's last turn: on 2026-12-15 that killed the last "Tìm hiểu sâu" writer and no issue was assembled.
# Wait up to an hour instead (the whole run normally takes 20-30 minutes).
$env:CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS = '3600000'

function Write-Issue { Invoke-Claude 'scripts\daily-prompt.md' 'scripts/daily-settings.json' }

function Invoke-Claude($promptFile, $settings) {
  if (-not $script:claude) { Log 'claude: no working claude.exe found'; return @{ Code = 127; Out = '' } }
  $prompt = (Get-Content -Raw -Encoding utf8 $promptFile).Replace('{{DATE}}', $date)
  # The model reads untrusted web pages, so it runs isolated from the user's own Claude settings and MCP
  # servers, with the narrow permissions in scripts/daily-settings.json: read the project, write only
  # work/ and public/data/issues/, run only the project's npm scripts. No node/shell/git, no web access.
  $global:LASTEXITCODE = 0
  try {
    $out = $prompt | & $script:claude -p --model claude-sonnet-5-5 --setting-sources project `
      --settings $settings --strict-mcp-config *>&1 | Out-String
    $code = $LASTEXITCODE
  } catch {
    $out = "$_"
    $code = 127
  }
  $out | Out-File -Append -Encoding utf8 $log
  Log "claude exit code $code"
  return @{ Code = $code; Out = $out }
}

# "claude update" once left only the stub behind (the native package was not downloaded), so reinstall with
# npm, check the result, and run the package's postinstall if the binary is still missing
function Update-Claude {
  Log "updating Claude Code (was $(if ($script:claude) { & $script:claude --version } else { 'missing' }))"
  npm install -g @anthropic-ai/claude-code@latest *>&1 | Out-File -Append -Encoding utf8 $log
  $script:claude = Find-Claude
  if (-not $script:claude) {
    $pkg = Join-Path (npm root -g) '@anthropic-ai\claude-code\install.cjs'
    if (Test-Path $pkg) { node $pkg *>&1 | Out-File -Append -Encoding utf8 $log }
    $script:claude = Find-Claude
  }
  if ($script:claude) { Log "Claude Code now $(& $script:claude --version) at $script:claude" } else { Log 'ERROR: still no working claude.exe' }
}

Log "== start, issue date $date"

# Old issues are pruned before anything else, so deletion happens even if Claude fails
node scripts/publish.mjs *>&1 | Out-File -Append -Encoding utf8 $log

$wrote = $false
if (Test-Path "public\data\issues\$date.json") {
  Log "issue $date already exists, skip writing"
} else {
  # Temporary files from the previous run
  foreach ($dir in 'work\text', 'work\drafts') {
    if (Test-Path $dir) { Remove-Item -Recurse -Force $dir }
  }
  $script:claude = Find-Claude
  Log "claude: writing issue $date with $script:claude"
  $run = Write-Issue
  $versionProblem = $run.Out -match $VERSION_RE
  if ($run.Code -eq 127 -or ($run.Code -ne 0 -and $versionProblem)) {
    Log "claude missing, or failed and mentions its version: update, then retry once"
    Update-Claude
    if (Test-Path 'work\drafts') { Remove-Item -Recurse -Force 'work\drafts' }
    $run = Write-Issue
  } elseif ($versionProblem) {
    # Worked, but the CLI warned it is out of date: update for tomorrow (checked, so tomorrow is not broken)
    Update-Claude
  }
  $wrote = Test-Path "public\data\issues\$date.json"
  if (-not $wrote) {
    Log "ERROR: issue $date was not written"
    Notify 'Đọc Báo AI: chưa làm được số hôm nay' "Số $date chưa được viết. Tác vụ sẽ thử lại; xem log work\logs\daily-$date.log"
  }
}

# English edition of every article. Its drafts are checked by scripts/merge-en.mjs before they reach the issue;
# the issue is still kept as it was before, in case the final check fails because of the English part.
$issue = "public\data\issues\$date.json"
$needsEnglish = $false
if (Test-Path $issue) {
  node scripts/merge-en.mjs $date --missing *>&1 | Out-Null
  $needsEnglish = $LASTEXITCODE -ne 0
}
if ($needsEnglish) {
  if (-not $script:claude) { $script:claude = Find-Claude }
  Copy-Item -Force $issue "work\$date-before-en.json"
  if (Test-Path 'work\drafts') { Get-ChildItem 'work\drafts' -Filter 'en-*.json' | Remove-Item -Force }
  Log "claude: English edition of $date"
  $null = Invoke-Claude 'scripts\translate-prompt.md' 'scripts/translate-settings.json'
  node scripts/merge-en.mjs $date --missing *>&1 | Out-File -Append -Encoding utf8 $log
  node scripts/publish.mjs *>&1 | Out-Null
  if ($LASTEXITCODE -ne 0) {
    Log 'ERROR: check failed after the English edition, restoring the Vietnamese-only issue'
    Copy-Item -Force "work\$date-before-en.json" $issue
  }
}

# Final check; push only when it passes
node scripts/publish.mjs *>&1 | Out-File -Append -Encoding utf8 $log
if ($LASTEXITCODE -ne 0) {
  # A broken issue written now would block every later run: set it aside so the next retry writes it again
  if ($wrote) {
    New-Item -ItemType Directory -Force 'work\failed' | Out-Null
    Move-Item -Force "public\data\issues\$date.json" "work\failed\$date-$(Get-Date -Format HHmmss).json"
    node scripts/publish.mjs *>&1 | Out-Null
    git restore -- public/data/index.json 2>$null
  }
  Log "ERROR: check failed, not pushing"
  Notify 'Đọc Báo AI: số hôm nay không qua kiểm tra' "Xem log work\logs\daily-$date.log"
  exit 1
}

# Only content: code changes in progress (staged or not) stay local
$paths = @('public/data', 'data') | Where-Object { Test-Path $_ }
$changed = git status --porcelain -- public/data/issues data
if ($changed) {
  git add -A -- $paths
  git commit -m "content: diem tin $date" -- $paths *>&1 | Out-File -Append -Encoding utf8 $log
} else {
  # Only the timestamp in index.json moved: not worth a commit
  git restore -- public/data/index.json
  Log "nothing to commit"
}
# Also pushes a content commit an earlier run could not push (network down)
if (git rev-list "origin/main..main" 2>$null) {
  git push origin main *>&1 | Out-File -Append -Encoding utf8 $log
  Log "push exit code $LASTEXITCODE"
  if ($LASTEXITCODE -ne 0) { Notify 'Đọc Báo AI: chưa đẩy được lên GitHub' "Xem log work\logs\daily-$date.log" }
}
Log "== done"
if (-not (Test-Path "public\data\issues\$date.json")) { exit 1 }
