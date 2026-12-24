# 裝、更新、停掉 Kunigo：用系統管理員開的 PowerShell，在放 Kunigo 的資料夾執行，做哪一件看後面寫什麼；停在一半的，再執行一次同一行就接著做完
# powershell -ExecutionPolicy Bypass -File windows.ps1：建好資料庫、寫好設定檔、打開三支程式，之後電腦開機自己開；已經做好的不動
# powershell -ExecutionPolicy Bypass -File windows.ps1 Kunigo-<版本>.tar.gz：換成那一版；用 Docker 跑的也是這一行
# powershell -ExecutionPolicy Bypass -File windows.ps1 off：三支都停掉，開機也不再開
param([string]$what = '', [string]$file = '')
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$root = $here
$line = 'powershell -ExecutionPolicy Bypass -File windows.ps1'
$again = "$line $what".Trim()
$back = ''
$programs = [ordered]@{ 'Kunigo' = '站台'; 'Kunigo.MailJob' = '寄信'; 'Kunigo.EdgeJob' = '資安' }

function Stop-Here($why) {
    Write-Host "`n$why"
    exit 1
}

# 做之前要有的：缺一樣就什麼都不動
function Find-Need {
    $script:dotnet = @((Get-Command dotnet -ErrorAction SilentlyContinue).Source, "$env:ProgramFiles\dotnet\dotnet.exe") | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
    if (-not $dotnet -or -not (& $dotnet --list-runtimes | Select-String '^Microsoft\.AspNetCore\.App 10\.')) {
        Stop-Here "找不到 ASP.NET Core Runtime 10：照 README 裝好，再執行一次：$again"
    }
    $newest = Get-ItemProperty 'HKLM:\SOFTWARE\PostgreSQL\Installations\*' -ErrorAction SilentlyContinue | Sort-Object { [version]($_.Version -replace '[^0-9.].*$') } | Select-Object -Last 1
    $script:psql = if ($newest) { Join-Path $newest.'Base Directory' 'bin\psql.exe' } else { (Get-Command psql -ErrorAction SilentlyContinue).Source }
    if (-not $psql) { Stop-Here "找不到 Postgres：照 README 裝好，再執行一次：$again" }
    if (-not $env:PGHOST) {
        $env:PGHOST = 'localhost'
        $port = if ($newest) { (Get-ItemProperty "HKLM:\SOFTWARE\PostgreSQL\Services\$($newest.PSChildName)" -ErrorAction SilentlyContinue).Port }
        if ($port -and -not $env:PGPORT) { $env:PGPORT = $port }
    }
}

function Stop-Kunigo {
    if ($docker) {
        docker compose down
        if ($LASTEXITCODE -ne 0) { Stop-Here "停不下來，原因寫在上面。改好之後再執行一次：$again" }
        return
    }
    foreach ($name in $programs.Keys) {
        if (Get-ScheduledTask -TaskName $name -TaskPath '\Kunigo\' -ErrorAction SilentlyContinue) {
            Stop-ScheduledTask -TaskName $name -TaskPath '\Kunigo\'
            Unregister-ScheduledTask -TaskName $name -TaskPath '\Kunigo\' -Confirm:$false
        }
    }
    # 等到真的停了：檔案才換得掉
    for ($i = 0; $i -lt 30 -and (Get-CimInstance Win32_Process -Filter "Name='dotnet.exe'" | Where-Object { $_.CommandLine -like "*$root\bin\Kunigo*" }); $i++) { Start-Sleep 1 }
}

# 資料庫：$from 是那一版所在的資料夾；Postgres 在別台的照 PGHOST 連
function Update-Database($from) {
    $lost = if (@($programs.Keys | Where-Object { -not (Test-Path "$root\settings\$_\settings.json") }).Count) { 'yes' } else { 'no' }
    foreach ($name in $programs.Keys) { New-Item -ItemType Directory -Force "$root\settings\$name" | Out-Null }
    Write-Host '下面問密碼時，打裝 Postgres 時設的那一組，打的時候畫面上不會出現字。'
    & $psql -U postgres -v "lost=$lost" -f "$from/database/Postgres/init.sql" -f "$from/database/Postgres/update.sql"
    if ($LASTEXITCODE -ne 0) { Stop-Here "原因寫在上面，改好之後再執行一次：$again$back" }
}

# 換上新版：設定檔、資料、自己放進來的檔都留著
function Move-New {
    foreach ($one in Get-ChildItem $here -Force) {
        if ($one.Name -eq 'settings') {
            Copy-Item "$($one.FullName)\*" "$root\settings" -Recurse -Force
            continue
        }
        if (Test-Path "$root\$($one.Name)") { Remove-Item "$root\$($one.Name)" -Recurse -Force }
        Move-Item $one.FullName $root
    }
    Remove-Item $here -Recurse -Force
}

# 開不起來的原因：自己開一次，看它停掉之前寫什麼
function Read-Why($name) {
    $said = [IO.Path]::GetTempFileName()
    $one = Start-Process $dotnet -ArgumentList "`"$root\bin\$name\$name.dll`"" -WorkingDirectory $root -RedirectStandardOutput $said -NoNewWindow -PassThru
    if (-not $one.WaitForExit(10000)) { $one.Kill() }
    $one.WaitForExit()
    Get-Content $said -Encoding UTF8 | Write-Host
    Remove-Item $said
}

function Start-Kunigo {
    if ($docker) {
        docker compose up -d
        if ($LASTEXITCODE -ne 0) {
            docker compose logs setup
            Stop-Here "沒有打開，原因寫在上面。改好之後再執行一次：$again"
        }
        Write-Host "`nKunigo 開好了。"
        return
    }
    # 程式用 LOCAL SERVICE 這個權限很小的帳號跑，只能讀；這台電腦上別的帳號改不了程式，設定檔裡有密碼，連讀都不行
    icacls $root /inheritance:r /grant '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-19:(OI)(CI)RX' '*S-1-5-32-545:(OI)(CI)RX' /Q | Out-Null
    icacls "$root\settings" /inheritance:r /grant '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-19:(OI)(CI)RX' /Q | Out-Null
    foreach ($name in $programs.Keys) {
        # 開機時開；另外每分鐘看一次，開著的不動，停掉的再開
        $every = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 1)
        $task = @{
            TaskName  = $name
            TaskPath  = '\Kunigo\'
            Action    = New-ScheduledTaskAction -Execute $dotnet -Argument "`"$root\bin\$name\$name.dll`"" -WorkingDirectory $root
            Trigger   = (New-ScheduledTaskTrigger -AtStartup), $every
            Principal = New-ScheduledTaskPrincipal -UserId 'S-1-5-19' -LogonType ServiceAccount
            Settings  = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -Priority 4
        }
        Register-ScheduledTask @task | Out-Null
        Start-ScheduledTask -TaskName $name -TaskPath '\Kunigo\'
    }
    # 開不起來的十秒內就會停掉
    Start-Sleep 10
    $shut = @($programs.Keys | Where-Object { (Get-ScheduledTask -TaskName $_ -TaskPath '\Kunigo\').State -ne 'Running' })
    if ($shut.Count -gt 0) {
        foreach ($name in $shut) {
            Write-Host "`n$($programs[$name])沒有開起來："
            Read-Why $name
        }
        Stop-Here "照上面寫的原因改好，再執行一次：$again"
    }

    Write-Host "`nKunigo 開好了，之後電腦開機自己開。"
    $set = Get-Content "$root\settings\Kunigo\settings.json" -Raw -Encoding UTF8 | ConvertFrom-Json
    $env:PGPASSWORD = $set.Database.Password
    $code = & $psql -h $set.Database.Host -p $set.Database.Port -U kunigo -d shared -Atc "SELECT v.code FROM access_key.vw_access_key AS v WHERE v.type = 'start' AND v.active"
    $port = $set.Site.Port
    if ($code) {
        Write-Host "第一次使用，用下面其中一個網址打開，建立公司和第一位管理員：`n在這台電腦上：http://localhost:$port/start?code=$code`n接好網域的：https://<你的網域>/start?code=$code"
    }
    else {
        Write-Host "http://localhost:$port"
    }
}

# 從新版自己的這個檔接著做：換的步驟照新版的
if ($what -eq 'new') {
    $root = Split-Path $here
    $again = "$line $file"
    $back = "`n想先用原本的那一版，執行：$line"
}
$docker = Test-Path "$root\run\Postgres"
Set-Location $root
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators')) {
    Stop-Here "要用系統管理員開 PowerShell：在開始功能表的 PowerShell 按右鍵，選「以系統管理員身分執行」，再執行一次：$again"
}

if ($what -eq '') {
    if (-not $docker) {
        Find-Need
        Stop-Kunigo
        Update-Database $root
    }
    Start-Kunigo
}
elseif ($what -eq 'off') {
    Stop-Kunigo
    Write-Host '三支程式都停掉了，開機也不會自己開。'
}
elseif ($what -eq 'new') {
    if (-not $docker) { Find-Need }
    Stop-Kunigo
    if (-not $docker) { Update-Database $here }
    Move-New
    Start-Kunigo
}
elseif ($what -like '*.tar.gz') {
    if (-not (Test-Path $what)) { Stop-Here "這裡沒有 ${what}：把下載的檔放進這個資料夾，再執行一次：$again" }
    if (Test-Path new) { Remove-Item new -Recurse -Force }
    New-Item -ItemType Directory new | Out-Null
    & "$env:SystemRoot\System32\tar.exe" -xzf $what -C new --strip-components 1
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path new\windows.ps1)) {
        Remove-Item new -Recurse -Force
        Stop-Here "$what 解不開，什麼都沒有動。重新下載，再執行一次：$again"
    }
    & "$root\new\windows.ps1" new $what
    exit $LASTEXITCODE
}
else {
    Stop-Here '後面不寫、寫 off，或寫新版的檔名（例：Kunigo-0.2.0.tar.gz）'
}
exit 0
