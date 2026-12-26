#!/usr/bin/env bash
# Чекер итогового проекта курса «Docker: Быстрый старт».
# Kivi Bank — вымышленный банк.
#
# Запуск из папки, где лежит ваш compose.yaml:
#
#     bash check.sh
#
# Чекер поднимает стенд, делает проверочный перевод, выполняет
# docker compose down и docker compose up -d и смотрит, что перевод на месте.
# Тома и данные он не удаляет. Нужен curl.
set -u

TIMEOUT="${1:-120}"

if [ -t 1 ]; then
    RED=$'\033[31m'; GREEN=$'\033[32m'; CYAN=$'\033[36m'; YELLOW=$'\033[33m'; OFF=$'\033[0m'
else
    RED=''; GREEN=''; CYAN=''; YELLOW=''; OFF=''
fi

step() { printf '\n%s== %s%s\n' "$CYAN" "$1" "$OFF"; }
ok() { printf '%s[OK] %s%s\n' "$GREEN" "$1" "$OFF"; }

stop_check() {
    printf '\n%s[НЕ ПРОЙДЕНО] %s%s\n' "$RED" "$1" "$OFF"
    if [ -n "${2:-}" ]; then printf 'Что сделать: %s\n' "$2"; fi
    if [ -n "${3:-}" ]; then printf 'Где разбиралось: %s\n' "$3"; fi
    printf '\nИсправьте и запустите чекер ещё раз.\n'
    exit 1
}

http_code() {
    local code
    code="$(curl -s -o /dev/null -m 10 -w '%{http_code}' "$1" 2>/dev/null)"
    printf '%s' "${code:-000}"
}

inspect() { docker inspect -f "$1" "$2" 2>/dev/null | tr -d '\r'; }

field() { printf '%s' "$1" | cut -d'|' -f"$2"; }

find_service() { printf '%s\n' "$SERVICES" | awk -F'|' -v re="$1" '$2 ~ re { print; exit }'; }

host_port() { docker compose port "$1" "$2" 2>/dev/null | tr -d '\r' | sed -n 's/.*:\([0-9][0-9]*\)$/\1/p' | head -n 1; }

LAST_LOG=''
show_logs() {
    printf '\n%sПоследние строки лога (docker compose logs %s):%s\n' "$YELLOW" "$1" "$OFF"
    LAST_LOG="$(docker logs --tail 12 "$2" 2>&1 | tr -d '\r')"
    printf '%s\n' "$LAST_LOG" | sed 's/^/    /'
}

stop_on_crash() {
    show_logs "$APP_SERVICE" "$APP_NAME"
    local now="Сейчас в вашем compose.yaml: healthcheck у базы: $HEALTH_STATE; depends_on с condition: service_healthy у сервиса: $DEPENDS_STATE."
    case "$LAST_LOG" in
        *"points to this container itself"*)
            stop_check 'Сервис переводов упал: он ищет базу на localhost, а внутри контейнера localhost — это сам контейнер.' \
                "В DB_HOST укажите имя сервиса базы из compose.yaml (у вас это «$DB_SERVICE»)." \
                'урок 11, ловушка localhost' ;;
        *"database is not ready"*)
            stop_check 'Сервис переводов упал на старте: база ещё не была готова принимать подключения.' \
                "Добавьте базе healthcheck, а сервису depends_on с condition: service_healthy. $now" \
                'урок 12, «запущен» не значит «готов»' ;;
        *"password authentication failed"*)
            stop_check 'Сервис переводов упал: база не приняла пароль.' \
                'Сверьте DB_USER и DB_PASSWORD сервиса с POSTGRES_USER и POSTGRES_PASSWORD базы. Если пароль в .env меняли после первого запуска, в уже созданной базе остался старый: верните его или удалите том командой docker compose down -v (данные базы удалятся).' \
                'урок 11, файл .env; урок 10, тома' ;;
        *"cannot resolve DB_HOST"*)
            stop_check 'Сервис переводов упал: в сети стенда нет хоста с именем из DB_HOST.' \
                "В DB_HOST укажите имя сервиса базы из compose.yaml (у вас это «$DB_SERVICE»)." \
                'урок 11, имена сервисов' ;;
        *"environment variable(s) not set"*)
            stop_check 'Сервис переводов упал: ему не передали обязательные переменные окружения.' \
                'Сервису нужны DB_HOST, DB_USER, DB_PASSWORD, DB_NAME (см. README проекта). Проверьте блок environment и файл .env.' \
                'урок 8, переменные окружения; урок 11, environment и .env' ;;
        *"does not exist"*)
            stop_check 'Сервис переводов упал: в PostgreSQL нет такой базы или пользователя.' \
                'DB_NAME и DB_USER сервиса должны совпадать с POSTGRES_DB и POSTGRES_USER базы. Они задаются при первом запуске тома: если меняли их позже, удалите том командой docker compose down -v (данные базы удалятся).' \
                'урок 11, файл .env; урок 10, тома' ;;
    esac
    stop_check 'Сервис переводов остановился.' \
        'Причина в логе выше: найдите строку с FATAL или ERROR.' \
        'урок 8, docker logs'
}

wait_service() {
    local deadline=$(( $(date +%s) + TIMEOUT )) state
    while [ "$(date +%s)" -lt "$deadline" ]; do
        state="$(inspect '{{.State.Status}}' "$APP_NAME")"
        case "$state" in exited|dead|restarting) stop_on_crash ;; esac
        if [ "$(http_code "$URL/health")" = "200" ]; then return 0; fi
        sleep 2
    done
    show_logs "$APP_SERVICE" "$APP_NAME"
    stop_check "Сервис переводов не ответил на $URL/health за $TIMEOUT секунд." \
        'Посмотрите docker compose ps и лог выше. Проверьте, что порт 8080 сервиса опубликован.' \
        'урок 8, порты и логи'
}

completion_code() {
    local day src hex
    day="$(date +%Y%m%d)"
    src="kivi-quickstart|project|$day|$1"
    if command -v sha256sum >/dev/null 2>&1; then
        hex="$(printf '%s' "$src" | sha256sum)"
    elif command -v shasum >/dev/null 2>&1; then
        hex="$(printf '%s' "$src" | shasum -a 256)"
    else
        hex="$(printf '%s' "$src" | openssl dgst -sha256 | sed 's/^.*= //')"
    fi
    printf 'KIVI-%s-%s-%s' "$day" "$1" "$(printf '%s' "$hex" | cut -c1-6 | tr 'a-f' 'A-F')"
}

# ---------------------------------------------------------------- начало

echo 'Проверка итогового проекта: сервис переводов Kivi Bank (вымышленный банк).'
echo 'Чекер перезапустит стенд: docker compose down и up -d. Тома и данные не удаляются.'

step '1. Docker и файлы проекта'
if ! command -v curl >/dev/null 2>&1; then
    stop_check 'Не найдена программа curl.' 'Установите curl (например, sudo apt install curl) и запустите чекер снова.' ''
fi
if ! docker version --format '{{.Server.Version}}' >/dev/null 2>&1; then
    stop_check 'Docker не отвечает.' 'Запустите Docker и проверьте: docker version. На Linux может понадобиться sudo или группа docker.' 'урок 7, проверка установки'
fi
COMPOSE_FILE_NAME=''
for f in compose.yaml compose.yml docker-compose.yaml docker-compose.yml; do
    if [ -f "$f" ]; then COMPOSE_FILE_NAME="$f"; break; fi
done
if [ -z "$COMPOSE_FILE_NAME" ]; then
    stop_check 'В текущей папке нет файла compose.yaml.' 'Запускайте чекер из папки, где лежит ваш compose.yaml.' 'урок 11, файл compose.yaml'
fi
if ! CONFIG_ERRORS="$(docker compose config -q 2>&1)"; then
    printf '%s\n' "$CONFIG_ERRORS" | sed 's/^/    /'
    stop_check "Docker Compose не смог прочитать $COMPOSE_FILE_NAME." 'Ошибка выше: чаще всего это отступы в YAML или переменная из .env, которой нет.' 'урок 11, compose.yaml и .env'
fi
if [ ! -f .env ]; then
    stop_check 'Рядом с compose.yaml нет файла .env.' 'По условию пароли лежат в .env: скопируйте .env.example в .env и задайте свои значения.' 'урок 11, файл .env'
fi
PLAIN_PASSWORD="$(grep -v '^[[:space:]]*#' "$COMPOSE_FILE_NAME" | grep -E "PASSWORD[[:space:]]*[:=][[:space:]]*[\"']?[^[:space:]\$\"']|\\$\{[A-Z_]*PASSWORD[A-Z_]*:?-[^}]+\}" | head -n 1)"
if [ -n "$PLAIN_PASSWORD" ]; then
    printf '    %s\n' "$PLAIN_PASSWORD"
    stop_check "Пароль записан прямо в $COMPOSE_FILE_NAME." 'Перенесите пароль в .env, а в compose.yaml оставьте подстановку вида ${DB_PASSWORD}.' 'урок 11, файл .env'
fi
ok "Docker работает, $COMPOSE_FILE_NAME читается, пароли вынесены в .env"

step '2. Запуск стенда: docker compose up -d'
echo 'Если образы ещё не скачаны, это займёт несколько минут.'
UP_OUTPUT="$(docker compose up -d 2>&1)"
UP_CODE=$?
SERVICES="$(docker compose ps -a --format '{{.Service}}|{{.Image}}|{{.State}}|{{.Name}}' 2>/dev/null | tr -d '\r')"
APP_LINE="$(find_service 'kivi-transfers')"
DB_LINE="$(find_service '(^|/)postgres:')"
PGADMIN_LINE="$(find_service 'pgadmin4')"
APP_SERVICE="$(field "$APP_LINE" 1)"; APP_NAME="$(field "$APP_LINE" 4)"
DB_SERVICE="$(field "$DB_LINE" 1)"; DB_IMAGE="$(field "$DB_LINE" 2)"; DB_NAME="$(field "$DB_LINE" 4)"
PGADMIN_SERVICE="$(field "$PGADMIN_LINE" 1)"; PGADMIN_NAME="$(field "$PGADMIN_LINE" 4)"
HEALTH_STATE='нет'
DEPENDS_STATE='нет'
if [ "$UP_CODE" -ne 0 ]; then
    printf '%s\n' "$UP_OUTPUT" | tail -n 12 | sed 's/^/    /'
    case "$UP_OUTPUT" in
        *"is unhealthy"*)
            if [ -n "$DB_NAME" ]; then show_logs "$DB_SERVICE" "$DB_NAME"; fi
            stop_check 'База не стала готовой: healthcheck так и не прошёл.' 'Проверьте команду в healthcheck (pg_isready с вашим пользователем и базой) и лог базы.' 'урок 12, healthcheck' ;;
        *"dependency failed to start"*)
            if [ -n "$DB_NAME" ]; then show_logs "$DB_SERVICE" "$DB_NAME"; fi
            case "$LAST_LOG" in
                *pg_upgrade*)
                    stop_check 'База postgres:18 не запустилась: том подключён не к той папке или в нём лежат данные другой версии.' 'В postgres:18 том подключают к /var/lib/postgresql (без /data). Данные 16-й версии сами не обновятся: возьмите для 18-й новый том, а данные перенесите дампом.' 'урок 12, видео 2: обновляем PostgreSQL' ;;
            esac
            stop_check 'База остановилась сразу после запуска.' 'Причина в логе базы выше.' 'урок 8, docker logs; урок 12, healthcheck' ;;
        *"port is already allocated"*|*"Ports are not available"*|*"address already in use"*)
            stop_check 'Порт на вашей машине уже занят другой программой или контейнером.' 'Поменяйте левый порт в ports (слева порт вашей машины, справа порт контейнера) или остановите то, что его занимает.' 'урок 8, флаг -p; урок 11, ports' ;;
        *"pull access denied"*|*"manifest unknown"*|*"not found"*)
            stop_check 'Docker не нашёл образ.' 'Проверьте имена и теги образов: ghcr.io/kivilev/kivi-transfers:1.0, postgres:16, dpage/pgadmin4:9.19.' 'урок 8, образы и теги' ;;
    esac
    stop_check 'Команда docker compose up -d завершилась с ошибкой.' 'Ошибка выше. Посмотрите также docker compose ps -a и docker compose logs.' 'урок 11, команды Compose'
fi
if [ -z "$APP_NAME" ]; then
    stop_check 'В стенде нет сервиса из образа ghcr.io/kivilev/kivi-transfers:1.0.' 'Добавьте сервис переводов в compose.yaml.' 'README проекта; урок 11, services и image'
fi
if [ -z "$DB_NAME" ]; then
    stop_check 'В стенде нет базы из образа postgres.' 'Добавьте сервис с образом postgres:16.' 'README проекта; урок 11, services и image'
fi
if [ -z "$PGADMIN_NAME" ]; then
    stop_check 'В стенде нет pgAdmin (образ dpage/pgadmin4).' 'Добавьте сервис pgAdmin: образ dpage/pgadmin4:9.19, переменные PGADMIN_DEFAULT_EMAIL и PGADMIN_DEFAULT_PASSWORD.' 'README проекта; урок 11, стенд PostgreSQL и pgAdmin'
fi
ok "Сервисы найдены: база «$DB_SERVICE» ($DB_IMAGE), сервис «$APP_SERVICE», pgAdmin «$PGADMIN_SERVICE»"

# Что записано в настройках контейнеров.
if [ "$(inspect '{{if .Config.Healthcheck}}yes{{else}}no{{end}}' "$DB_NAME")" = "yes" ]; then HEALTH_STATE='есть'; fi
DEPENDS_LINE="$(inspect '{{range $k, $v := .Config.Labels}}{{$k}}={{$v}}{{println}}{{end}}' "$APP_NAME" | grep '^com.docker.compose.depends_on=')"
case "$DEPENDS_LINE" in
    *"=$DB_SERVICE:service_healthy"*|*",$DB_SERVICE:service_healthy"*) DEPENDS_STATE='есть' ;;
esac

step '3. Сервис переводов отвечает'
APP_PORT="$(host_port "$APP_SERVICE" 8080)"
if [ -z "$APP_PORT" ]; then
    if [ "$(inspect '{{.State.Status}}' "$APP_NAME")" != "running" ]; then stop_on_crash; fi
    stop_check 'Порт 8080 сервиса переводов не опубликован.' 'Добавьте сервису ports, например "8080:8080": слева порт вашей машины, справа порт контейнера.' 'урок 8, флаг -p; урок 11, ports'
fi
URL="http://localhost:$APP_PORT"
wait_service
ok "Сервис отвечает: $URL/health"
if [ "$(http_code "$URL/swagger")" != "200" ]; then
    stop_check "Страница $URL/swagger не открывается." 'Проверьте, что запущен образ ghcr.io/kivilev/kivi-transfers:1.0.' 'README проекта'
fi
ok "Swagger UI открывается: $URL/swagger"

step '4. Готовность базы и том'
if [ "$HEALTH_STATE" != 'есть' ]; then
    stop_check "У базы «$DB_SERVICE» нет healthcheck." 'Сейчас сервис успел подключиться случайно. Добавьте базе healthcheck (pg_isready), а сервису depends_on с condition: service_healthy.' 'урок 12, «запущен» не значит «готов»'
fi
if [ "$DEPENDS_STATE" != 'есть' ]; then
    stop_check "Сервис «$APP_SERVICE» не ждёт готовности базы." "Добавьте сервису depends_on: $DB_SERVICE с condition: service_healthy. Простой depends_on ждёт только запуска контейнера, а не готовности базы." 'урок 12, depends_on и condition'
fi
ok 'У базы есть healthcheck, сервис ждёт её через condition: service_healthy'
DATA_MOUNTS="$(inspect '{{range .Mounts}}{{.Type}}|{{.Name}}|{{.Destination}}{{println}}{{end}}' "$DB_NAME" | grep '|/var/lib/postgresql')"
ANONYMOUS="$(printf '%s\n' "$DATA_MOUNTS" | grep -E '^volume\|[0-9a-f]{64}\|')"
NAMED="$(printf '%s\n' "$DATA_MOUNTS" | grep -E '^volume\|' | grep -Ev '^volume\|[0-9a-f]{64}\|')"
if [ -n "$ANONYMOUS" ] || [ -z "$NAMED" ]; then
    printf '%s\n' "$DATA_MOUNTS" | sed 's/^/    /'
    stop_check 'Данные базы лежат не в именованном томе: после docker compose down они пропадут.' 'Подключите именованный том к папке данных PostgreSQL. В postgres:16 это /var/lib/postgresql/data (в postgres:18 путь другой: /var/lib/postgresql, см. страницу образа). Том объявите в разделе volumes в конце файла.' 'урок 10, тома; урок 12, тома в Compose'
fi
ok 'Данные базы в именованном томе'

step '5. Перевод проходит'
MARKER="check-$(date +%Y%m%d-%H%M%S)"
BODY="{\"from_account\":\"40817810000000000001\",\"to_account\":\"40817810000000000002\",\"amount\":150.75,\"comment\":\"$MARKER\"}"
CREATED="$(curl -s -m 10 -w '\n%{http_code}' -X POST -H 'Content-Type: application/json' -d "$BODY" "$URL/transfers" 2>/dev/null)"
CREATED_CODE="$(printf '%s' "$CREATED" | tail -n 1)"
TRANSFER_ID="$(printf '%s' "$CREATED" | sed -n 's/.*"id":[[:space:]]*\([0-9][0-9]*\).*/\1/p' | head -n 1)"
if [ "$CREATED_CODE" != "201" ] || [ -z "$TRANSFER_ID" ]; then
    show_logs "$APP_SERVICE" "$APP_NAME"
    stop_check "Сервис не создал перевод (ответ HTTP ${CREATED_CODE:-000})." 'Причина в логе сервиса выше.' 'урок 8, docker logs'
fi
FOUND="$(curl -s -m 10 "$URL/transfers/$TRANSFER_ID" 2>/dev/null)"
case "$FOUND" in
    *"$MARKER"*) ;;
    *) stop_check "Перевод $TRANSFER_ID создан, но сервис не возвращает его." 'Посмотрите лог сервиса: docker compose logs.' 'урок 8, docker logs' ;;
esac
ok "Перевод № $TRANSFER_ID создан и читается"

step '6. pgAdmin'
PG_PORT="$(host_port "$PGADMIN_SERVICE" 80)"
if [ -z "$PG_PORT" ]; then
    if [ "$(inspect '{{.State.Status}}' "$PGADMIN_NAME")" != "running" ]; then
        show_logs "$PGADMIN_SERVICE" "$PGADMIN_NAME"
        stop_check 'pgAdmin не запущен.' 'Причина в логе выше. Чаще всего не заданы PGADMIN_DEFAULT_EMAIL и PGADMIN_DEFAULT_PASSWORD или email записан не как адрес.' 'урок 11, стенд PostgreSQL и pgAdmin'
    fi
    stop_check 'Порт 80 сервиса pgAdmin не опубликован.' 'Добавьте pgAdmin ports, например "5050:80".' 'урок 11, ports'
fi
PG_URL="http://localhost:$PG_PORT"
PG_READY=no
DEADLINE=$(( $(date +%s) + TIMEOUT ))
while [ "$(date +%s)" -lt "$DEADLINE" ]; do
    if [ "$(http_code "$PG_URL/misc/ping")" = "200" ]; then PG_READY=yes; break; fi
    if [ "$(inspect '{{.State.Status}}' "$PGADMIN_NAME")" != "running" ]; then break; fi
    sleep 3
done
if [ "$PG_READY" != yes ]; then
    show_logs "$PGADMIN_SERVICE" "$PGADMIN_NAME"
    stop_check "pgAdmin не ответил на $PG_URL за $TIMEOUT секунд." 'Причина в логе выше. Проверьте PGADMIN_DEFAULT_EMAIL (нужен адрес вида name@example.com) и PGADMIN_DEFAULT_PASSWORD.' 'урок 11, стенд PostgreSQL и pgAdmin'
fi
ok "pgAdmin отвечает: $PG_URL"

step '7. Перезапуск: docker compose down и docker compose up -d'
docker compose down >/dev/null 2>&1
if ! UP_OUTPUT="$(docker compose up -d 2>&1)"; then
    printf '%s\n' "$UP_OUTPUT" | tail -n 12 | sed 's/^/    /'
    stop_check 'После docker compose down стенд не поднялся заново.' 'Ошибка выше. Посмотрите docker compose ps -a и docker compose logs.' 'урок 12, Docker Compose детально'
fi
wait_service
AGAIN_CODE="$(http_code "$URL/transfers/$TRANSFER_ID")"
if [ "$AGAIN_CODE" = "404" ]; then
    stop_check "После перезапуска перевод № $TRANSFER_ID пропал: база начала с пустых данных." 'Данные базы должны лежать в именованном томе, подключённом к папке данных PostgreSQL (в postgres:16 это /var/lib/postgresql/data).' 'урок 10, тома; урок 12, down и down -v'
fi
AGAIN="$(curl -s -m 10 "$URL/transfers/$TRANSFER_ID" 2>/dev/null)"
case "$AGAIN" in
    *"$MARKER"*) ;;
    *) stop_check "После перезапуска сервис не вернул перевод № $TRANSFER_ID (ответ HTTP $AGAIN_CODE)." 'Посмотрите docker compose logs.' 'урок 8, docker logs' ;;
esac
ok "Перевод № $TRANSFER_ID пережил перезапуск"

printf '\n%sПРОЕКТ ПРИНЯТ. Все проверки пройдены.%s\n' "$GREEN" "$OFF"
printf 'Код для формы сдачи: %s\n\n' "$(completion_code "$TRANSFER_ID")"
echo 'Стенд остался запущенным. Остановить: docker compose down'
exit 0
