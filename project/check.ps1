<#
  Чекер итогового проекта курса «Docker: Быстрый старт».
  Kivi Bank — вымышленный банк.

  Запуск из папки, где лежит ваш compose.yaml:

      powershell -ExecutionPolicy Bypass -File .\check.ps1

  Чекер поднимает стенд, делает проверочный перевод, выполняет
  docker compose down и docker compose up -d и смотрит, что перевод на месте.
  Тома и данные он не удаляет.
#>
param(
    [int]$Timeout = 120
)

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'

function Write-Step([string]$text) {
    Write-Host ''
    Write-Host "== $text" -ForegroundColor Cyan
}

function Write-Ok([string]$text) {
    Write-Host "[OK] $text" -ForegroundColor Green
}

function Stop-Check([string]$what, [string]$fix, [string]$lesson) {
    Write-Host ''
    Write-Host "[НЕ ПРОЙДЕНО] $what" -ForegroundColor Red
    if ($fix) { Write-Host "Что сделать: $fix" }
    if ($lesson) { Write-Host "Где разбиралось: $lesson" }
    Write-Host ''
    Write-Host 'Исправьте и запустите чекер ещё раз.'
    exit 1
}

# Вывод docker одной строкой на элемент; сообщения об ошибках docker не показываем.
function Get-DockerOutput {
    $out = & docker @args 2>$null
    if ($null -eq $out) { return @() }
    return @($out)
}

# Вывод команды вместе с ошибками (для логов и docker compose up).
function Get-CommandText([string]$command) {
    $out = cmd /c "$command 2>&1"
    if ($null -eq $out) { return @() }
    return @($out)
}

function Invoke-Http([string]$url, [string]$method = 'GET', [string]$body = '') {
    try {
        $p = @{ Uri = $url; Method = $method; UseBasicParsing = $true; TimeoutSec = 10 }
        if ($body) {
            $p.Body = $body
            $p.ContentType = 'application/json'
        }
        $r = Invoke-WebRequest @p
        return @{ Code = [int]$r.StatusCode; Body = [string]$r.Content }
    } catch {
        $resp = $_.Exception.Response
        if ($resp) { return @{ Code = [int]$resp.StatusCode; Body = '' } }
        return @{ Code = 0; Body = '' }
    }
}

function Get-Services {
    $list = @()
    foreach ($line in (Get-DockerOutput compose ps -a --format '{{.Service}}|{{.Image}}|{{.State}}|{{.Name}}')) {
        $p = "$line" -split '\|'
        if ($p.Count -ge 4) {
            $list += [pscustomobject]@{ Service = $p[0]; Image = $p[1]; State = $p[2]; Name = $p[3] }
        }
    }
    return $list
}

function Get-HostPort([string]$service, [int]$port) {
    $out = (Get-DockerOutput compose port $service $port) -join ''
    if ($out -match ':(\d+)\s*$') { return $Matches[1] }
    return ''
}

function Show-Logs($svc) {
    Write-Host ''
    Write-Host "Последние строки лога (docker compose logs $($svc.Service)):" -ForegroundColor Yellow
    $script:LastLog = Get-CommandText "docker logs --tail 12 $($svc.Name)"
    foreach ($line in $script:LastLog) { Write-Host "    $line" }
}

function Stop-OnCrash($app, $db, [string]$healthState, [string]$dependsState) {
    Show-Logs $app
    $log = ($script:LastLog -join "`n")
    $now = "Сейчас в вашем compose.yaml: healthcheck у базы: $healthState; depends_on с condition: service_healthy у сервиса: $dependsState."
    if ($log -match 'points to this container itself') {
        Stop-Check 'Сервис переводов упал: он ищет базу на localhost, а внутри контейнера localhost — это сам контейнер.' `
            "В DB_HOST укажите имя сервиса базы из compose.yaml (у вас это «$($db.Service)»)." `
            'урок 11, ловушка localhost'
    }
    if ($log -match 'database is not ready') {
        Stop-Check 'Сервис переводов упал на старте: база ещё не была готова принимать подключения.' `
            "Добавьте базе healthcheck, а сервису depends_on с condition: service_healthy. $now" `
            'урок 12, «запущен» не значит «готов»'
    }
    if ($log -match 'password authentication failed') {
        Stop-Check 'Сервис переводов упал: база не приняла пароль.' `
            'Сверьте DB_USER и DB_PASSWORD сервиса с POSTGRES_USER и POSTGRES_PASSWORD базы. Если пароль в .env меняли после первого запуска, в уже созданной базе остался старый: верните его или удалите том командой docker compose down -v (данные базы удалятся).' `
            'урок 11, файл .env; урок 10, тома'
    }
    if ($log -match 'cannot resolve DB_HOST') {
        Stop-Check 'Сервис переводов упал: в сети стенда нет хоста с именем из DB_HOST.' `
            "В DB_HOST укажите имя сервиса базы из compose.yaml (у вас это «$($db.Service)»)." `
            'урок 11, имена сервисов'
    }
    if ($log -match 'environment variable\(s\) not set') {
        Stop-Check 'Сервис переводов упал: ему не передали обязательные переменные окружения.' `
            'Сервису нужны DB_HOST, DB_USER, DB_PASSWORD, DB_NAME (см. README проекта). Проверьте блок environment и файл .env.' `
            'урок 8, переменные окружения; урок 11, environment и .env'
    }
    if ($log -match 'does not exist') {
        Stop-Check 'Сервис переводов упал: в PostgreSQL нет такой базы или пользователя.' `
            'DB_NAME и DB_USER сервиса должны совпадать с POSTGRES_DB и POSTGRES_USER базы. Они задаются при первом запуске тома: если меняли их позже, удалите том командой docker compose down -v (данные базы удалятся).' `
            'урок 11, файл .env; урок 10, тома'
    }
    Stop-Check 'Сервис переводов остановился.' `
        'Причина в логе выше: найдите строку с FATAL или ERROR.' `
        'урок 8, docker logs'
}

function Wait-Service($app, $db, [string]$url, [string]$healthState, [string]$dependsState) {
    $deadline = (Get-Date).AddSeconds($Timeout)
    while ((Get-Date) -lt $deadline) {
        $state = (Get-DockerOutput inspect -f '{{.State.Status}}' $app.Name) -join ''
        if ($state -eq 'exited' -or $state -eq 'dead' -or $state -eq 'restarting') {
            Stop-OnCrash $app $db $healthState $dependsState
        }
        if ((Invoke-Http "$url/health").Code -eq 200) { return }
        Start-Sleep -Seconds 2
    }
    Show-Logs $app
    Stop-Check "Сервис переводов не ответил на $url/health за $Timeout секунд." `
        'Посмотрите docker compose ps и лог выше. Проверьте, что порт 8080 сервиса опубликован.' `
        'урок 8, порты и логи'
}

function Get-CompletionCode([string]$id) {
    $day = Get-Date -Format 'yyyyMMdd'
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $bytes = [System.Text.Encoding]::UTF8.GetBytes("kivi-quickstart|project|$day|$id")
    $hex = -join ($sha.ComputeHash($bytes) | ForEach-Object { $_.ToString('X2') })
    return "KIVI-$day-$id-" + $hex.Substring(0, 6)
}

# ---------------------------------------------------------------- начало

Write-Host 'Проверка итогового проекта: сервис переводов Kivi Bank (вымышленный банк).'
Write-Host 'Чекер перезапустит стенд: docker compose down и up -d. Тома и данные не удаляются.'

Write-Step '1. Docker и файлы проекта'
$null = Get-DockerOutput version --format '{{.Server.Version}}'
if ($LASTEXITCODE -ne 0) {
    Stop-Check 'Docker не отвечает.' 'Запустите Docker Desktop и дождитесь, пока он загрузится. Проверка: docker version' 'урок 7, проверка установки'
}
$composeFile = @('compose.yaml', 'compose.yml', 'docker-compose.yaml', 'docker-compose.yml') | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $composeFile) {
    Stop-Check 'В текущей папке нет файла compose.yaml.' 'Запускайте чекер из папки, где лежит ваш compose.yaml.' 'урок 11, файл compose.yaml'
}
$configErrors = Get-CommandText 'docker compose config -q'
if ($LASTEXITCODE -ne 0) {
    foreach ($line in $configErrors) { Write-Host "    $line" }
    Stop-Check "Docker Compose не смог прочитать $composeFile." 'Ошибка выше: чаще всего это отступы в YAML или переменная из .env, которой нет.' 'урок 11, compose.yaml и .env'
}
if (-not (Test-Path '.env')) {
    Stop-Check 'Рядом с compose.yaml нет файла .env.' 'По условию пароли лежат в .env: скопируйте .env.example в .env и задайте свои значения.' 'урок 11, файл .env'
}
$plainPassword = Get-Content $composeFile | Where-Object { $_ -notmatch '^\s*#' -and ($_ -match 'PASSWORD\s*[:=]\s*["'']?[^\s$"'']' -or $_ -match '\$\{\w*PASSWORD\w*:?-[^}]+\}') } | Select-Object -First 1
if ($plainPassword) {
    Write-Host "    $($plainPassword.Trim())"
    Stop-Check "Пароль записан прямо в $composeFile." 'Перенесите пароль в .env, а в compose.yaml оставьте подстановку вида ${DB_PASSWORD}.' 'урок 11, файл .env'
}
Write-Ok "Docker работает, $composeFile читается, пароли вынесены в .env"

Write-Step '2. Запуск стенда: docker compose up -d'
Write-Host 'Если образы ещё не скачаны, это займёт несколько минут.'
$upOutput = Get-CommandText 'docker compose up -d'
$upCode = $LASTEXITCODE
$services = Get-Services
$app = $services | Where-Object { $_.Image -match 'kivi-transfers' } | Select-Object -First 1
$db = $services | Where-Object { $_.Image -match '(^|/)postgres:' } | Select-Object -First 1
$pgadmin = $services | Where-Object { $_.Image -match 'pgadmin4' } | Select-Object -First 1
if ($upCode -ne 0) {
    foreach ($line in ($upOutput | Select-Object -Last 12)) { Write-Host "    $line" }
    $upText = $upOutput -join "`n"
    if ($upText -match 'is unhealthy') {
        if ($db) { Show-Logs $db }
        Stop-Check 'База не стала готовой: healthcheck так и не прошёл.' 'Проверьте команду в healthcheck (pg_isready с вашим пользователем и базой) и лог базы.' 'урок 12, healthcheck'
    }
    if ($upText -match 'dependency failed to start' -and $db) {
        Show-Logs $db
        if (($script:LastLog -join "`n") -match 'pg_upgrade') {
            Stop-Check 'База postgres:18 не запустилась: том подключён не к той папке или в нём лежат данные другой версии.' 'В postgres:18 том подключают к /var/lib/postgresql (без /data). Данные 16-й версии сами не обновятся: возьмите для 18-й новый том, а данные перенесите дампом.' 'урок 12, видео 2: обновляем PostgreSQL'
        }
        Stop-Check 'База остановилась сразу после запуска.' 'Причина в логе базы выше.' 'урок 8, docker logs; урок 12, healthcheck'
    }
    if ($upText -match 'port is already allocated|Ports are not available|address already in use') {
        Stop-Check 'Порт на вашей машине уже занят другой программой или контейнером.' 'Поменяйте левый порт в ports (слева порт вашей машины, справа порт контейнера) или остановите то, что его занимает.' 'урок 8, флаг -p; урок 11, ports'
    }
    if ($upText -match 'pull access denied|manifest unknown|not found') {
        Stop-Check 'Docker не нашёл образ.' 'Проверьте имена и теги образов: ghcr.io/kivilev/kivi-transfers:1.0, postgres:16, dpage/pgadmin4:9.19.' 'урок 8, образы и теги'
    }
    Stop-Check 'Команда docker compose up -d завершилась с ошибкой.' 'Ошибка выше. Посмотрите также docker compose ps -a и docker compose logs.' 'урок 11, команды Compose'
}
if (-not $app) {
    Stop-Check 'В стенде нет сервиса из образа ghcr.io/kivilev/kivi-transfers:1.0.' 'Добавьте сервис переводов в compose.yaml.' 'README проекта; урок 11, services и image'
}
if (-not $db) {
    Stop-Check 'В стенде нет базы из образа postgres.' 'Добавьте сервис с образом postgres:16.' 'README проекта; урок 11, services и image'
}
if (-not $pgadmin) {
    Stop-Check 'В стенде нет pgAdmin (образ dpage/pgadmin4).' 'Добавьте сервис pgAdmin: образ dpage/pgadmin4:9.19, переменные PGADMIN_DEFAULT_EMAIL и PGADMIN_DEFAULT_PASSWORD.' 'README проекта; урок 11, стенд PostgreSQL и pgAdmin'
}
Write-Ok "Сервисы найдены: база «$($db.Service)» ($($db.Image)), сервис «$($app.Service)», pgAdmin «$($pgadmin.Service)»"

# Что записано в настройках контейнеров.
$healthState = 'нет'
if (((Get-DockerOutput inspect -f '{{if .Config.Healthcheck}}yes{{else}}no{{end}}' $db.Name) -join '') -eq 'yes') { $healthState = 'есть' }
$dependsState = 'нет'
$labels = Get-DockerOutput inspect -f '{{range $k, $v := .Config.Labels}}{{$k}}={{$v}}{{println}}{{end}}' $app.Name
$dependsLine = $labels | Where-Object { "$_" -like 'com.docker.compose.depends_on=*' } | Select-Object -First 1
if ("$dependsLine" -match ("[=,]" + [regex]::Escape($db.Service) + ":service_healthy")) { $dependsState = 'есть' }

Write-Step '3. Сервис переводов отвечает'
$appPort = Get-HostPort $app.Service 8080
if (-not $appPort) {
    $state = (Get-DockerOutput inspect -f '{{.State.Status}}' $app.Name) -join ''
    if ($state -ne 'running') { Stop-OnCrash $app $db $healthState $dependsState }
    Stop-Check 'Порт 8080 сервиса переводов не опубликован.' 'Добавьте сервису ports, например "8080:8080": слева порт вашей машины, справа порт контейнера.' 'урок 8, флаг -p; урок 11, ports'
}
$url = "http://localhost:$appPort"
Wait-Service $app $db $url $healthState $dependsState
Write-Ok "Сервис отвечает: $url/health"
if ((Invoke-Http "$url/swagger").Code -ne 200) {
    Stop-Check "Страница $url/swagger не открывается." 'Проверьте, что запущен образ ghcr.io/kivilev/kivi-transfers:1.0.' 'README проекта'
}
Write-Ok "Swagger UI открывается: $url/swagger"

Write-Step '4. Готовность базы и том'
if ($healthState -ne 'есть') {
    Stop-Check "У базы «$($db.Service)» нет healthcheck." 'Сейчас сервис успел подключиться случайно. Добавьте базе healthcheck (pg_isready), а сервису depends_on с condition: service_healthy.' 'урок 12, «запущен» не значит «готов»'
}
if ($dependsState -ne 'есть') {
    Stop-Check "Сервис «$($app.Service)» не ждёт готовности базы." "Добавьте сервису depends_on: $($db.Service) с condition: service_healthy. Простой depends_on ждёт только запуска контейнера, а не готовности базы." 'урок 12, depends_on и condition'
}
Write-Ok 'У базы есть healthcheck, сервис ждёт её через condition: service_healthy'
$mounts = Get-DockerOutput inspect -f '{{range .Mounts}}{{.Type}}|{{.Name}}|{{.Destination}}{{println}}{{end}}' $db.Name
$dataMounts = @($mounts | Where-Object { "$_" -match '\|/var/lib/postgresql' })
$anonymous = @($dataMounts | Where-Object { "$_" -match '^volume\|[0-9a-f]{64}\|' })
$named = @($dataMounts | Where-Object { "$_" -match '^volume\|' -and "$_" -notmatch '^volume\|[0-9a-f]{64}\|' })
if ($anonymous.Count -gt 0 -or $named.Count -eq 0) {
    foreach ($line in $dataMounts) { Write-Host "    $line" }
    Stop-Check 'Данные базы лежат не в именованном томе: после docker compose down они пропадут.' 'Подключите именованный том к папке данных PostgreSQL. В postgres:16 это /var/lib/postgresql/data (в postgres:18 путь другой: /var/lib/postgresql, см. страницу образа). Том объявите в разделе volumes в конце файла.' 'урок 10, тома; урок 12, тома в Compose'
}
Write-Ok 'Данные базы в именованном томе'

Write-Step '5. Перевод проходит'
$marker = 'check-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
$body = '{"from_account":"40817810000000000001","to_account":"40817810000000000002","amount":150.75,"comment":"' + $marker + '"}'
$created = Invoke-Http "$url/transfers" 'POST' $body
$transferId = ''
if ($created.Body -match '"id":\s*(\d+)') { $transferId = $Matches[1] }
if ($created.Code -ne 201 -or -not $transferId) {
    Show-Logs $app
    Stop-Check "Сервис не создал перевод (ответ HTTP $($created.Code))." 'Причина в логе сервиса выше.' 'урок 8, docker logs'
}
$found = Invoke-Http "$url/transfers/$transferId"
if ($found.Code -ne 200 -or $found.Body -notmatch [regex]::Escape($marker)) {
    Stop-Check "Перевод $transferId создан, но сервис не возвращает его." 'Посмотрите лог сервиса: docker compose logs.' 'урок 8, docker logs'
}
Write-Ok "Перевод № $transferId создан и читается"

Write-Step '6. pgAdmin'
$pgPort = Get-HostPort $pgadmin.Service 80
if (-not $pgPort) {
    $state = (Get-DockerOutput inspect -f '{{.State.Status}}' $pgadmin.Name) -join ''
    if ($state -ne 'running') {
        Show-Logs $pgadmin
        Stop-Check 'pgAdmin не запущен.' 'Причина в логе выше. Чаще всего не заданы PGADMIN_DEFAULT_EMAIL и PGADMIN_DEFAULT_PASSWORD или email записан не как адрес.' 'урок 11, стенд PostgreSQL и pgAdmin'
    }
    Stop-Check 'Порт 80 сервиса pgAdmin не опубликован.' 'Добавьте pgAdmin ports, например "5050:80".' 'урок 11, ports'
}
$pgUrl = "http://localhost:$pgPort"
$deadline = (Get-Date).AddSeconds($Timeout)
$pgReady = $false
while ((Get-Date) -lt $deadline) {
    if ((Invoke-Http "$pgUrl/misc/ping").Code -eq 200) { $pgReady = $true; break }
    $state = (Get-DockerOutput inspect -f '{{.State.Status}}' $pgadmin.Name) -join ''
    if ($state -ne 'running') { break }
    Start-Sleep -Seconds 3
}
if (-not $pgReady) {
    Show-Logs $pgadmin
    Stop-Check "pgAdmin не ответил на $pgUrl за $Timeout секунд." 'Причина в логе выше. Проверьте PGADMIN_DEFAULT_EMAIL (нужен адрес вида name@example.com) и PGADMIN_DEFAULT_PASSWORD.' 'урок 11, стенд PostgreSQL и pgAdmin'
}
Write-Ok "pgAdmin отвечает: $pgUrl"

Write-Step '7. Перезапуск: docker compose down и docker compose up -d'
$null = Get-CommandText 'docker compose down'
$upOutput = Get-CommandText 'docker compose up -d'
if ($LASTEXITCODE -ne 0) {
    foreach ($line in ($upOutput | Select-Object -Last 12)) { Write-Host "    $line" }
    Stop-Check 'После docker compose down стенд не поднялся заново.' 'Ошибка выше. Посмотрите docker compose ps -a и docker compose logs.' 'урок 12, Docker Compose детально'
}
Wait-Service $app $db $url $healthState $dependsState
$again = Invoke-Http "$url/transfers/$transferId"
if ($again.Code -eq 404) {
    Stop-Check "После перезапуска перевод № $transferId пропал: база начала с пустых данных." 'Данные базы должны лежать в именованном томе, подключённом к папке данных PostgreSQL (в postgres:16 это /var/lib/postgresql/data).' 'урок 10, тома; урок 12, down и down -v'
}
if ($again.Code -ne 200 -or $again.Body -notmatch [regex]::Escape($marker)) {
    Stop-Check "После перезапуска сервис не вернул перевод № $transferId (ответ HTTP $($again.Code))." 'Посмотрите docker compose logs.' 'урок 8, docker logs'
}
Write-Ok "Перевод № $transferId пережил перезапуск"

Write-Host ''
Write-Host 'ПРОЕКТ ПРИНЯТ. Все проверки пройдены.' -ForegroundColor Green
Write-Host "Код для формы сдачи: $(Get-CompletionCode $transferId)"
Write-Host ''
Write-Host 'Стенд остался запущенным. Остановить: docker compose down'
exit 0
