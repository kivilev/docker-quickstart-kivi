# Итоговый проект: поднять сервис переводов Kivi Bank у себя

Kivi Bank — вымышленный банк. Вас взяли в команду переводов. Сервис уже есть в виде готового образа, у команды есть только README «что нужно сервису». Задача: поднять сервис со всеми зависимостями у себя и проверить, что он работает.

## README сервиса (выдаётся целиком, как в жизни)

> **kivi-transfers 1.0**
>
> - Образ `ghcr.io/kivilev/kivi-transfers:1.0` (amd64 и arm64). Внутри контейнера сервис слушает порт **8080**. Swagger UI: `/swagger`, проверка: `/health`.
> - Нужен **PostgreSQL 16**. Подключение через переменные окружения `DB_HOST`, `DB_USER`, `DB_PASSWORD`, `DB_NAME` (необязательная `DB_PORT`, по умолчанию 5432).
> - Схему сервис создаёт сам при старте. Если база в этот момент не готова, сервис пишет в лог `FATAL: database is not ready` и завершается: он не умеет ждать.
> - Для разработчиков рядом поднимают pgAdmin: образ `dpage/pgadmin4:9.19`, логин и пароль через `PGADMIN_DEFAULT_EMAIL` и `PGADMIN_DEFAULT_PASSWORD`, порт внутри контейнера 80.

## Дано

- Этот README, `.env.example`, чекер `check.ps1` и `check.sh`.
- Всё нужное уже было в уроках 10–12: тома, `compose.yaml`, `.env`, `healthcheck`, `depends_on`.

## Что получить

1. `compose.yaml` с тремя сервисами: база с именованным томом и `healthcheck`, сервис переводов с `depends_on` и `condition: service_healthy`, pgAdmin. Пароли только в `.env` (скопируйте `.env.example`).
2. Сервис отвечает на `http://localhost:8080/health`, Swagger UI открывается на `http://localhost:8080/swagger`.
3. Перевод, сделанный через Swagger UI, виден в базе: в pgAdmin или через `docker compose exec db psql`.
4. После `docker compose down` и `docker compose up -d` перевод на месте.
5. Чекер проходит и выдаёт код для формы сдачи.

## Ограничения

- Имя проекта Compose берёт из папки. Если папка названа по-русски, получите `project name must not be empty`: добавьте в файл первую строку `name: kivi-project`.
- Теги образов: `ghcr.io/kivilev/kivi-transfers:1.0`, `postgres:16`, `dpage/pgadmin4:9.19`.
- Пароли в `compose.yaml` не пишем: чекер это проверяет.
- Контейнер базы наружу можно не публиковать: сервис и pgAdmin ходят к ней по имени сервиса.

## Как сделать перевод через Swagger UI

Swagger UI учить не нужно, три шага:

1. Откройте `http://localhost:8080/swagger`.
2. Раскройте `POST /transfers` («Создать перевод») и нажмите **Try it out**.
3. В поле с JSON уже есть пример. Нажмите **Execute**. Ниже появится ответ с кодом `201` и номером перевода `"id"`.

Запасной вариант одной командой.

**Windows (PowerShell):**

```powershell
Invoke-RestMethod -Method Post -Uri http://localhost:8080/transfers -ContentType "application/json" -Body '{"from_account":"40817810000000000001","to_account":"40817810000000000002","amount":1500,"comment":"first"}'
```

**Linux и macOS:**

```bash
curl -X POST http://localhost:8080/transfers -H "Content-Type: application/json" -d '{"from_account":"40817810000000000001","to_account":"40817810000000000002","amount":1500,"comment":"first"}'
```

Список переводов: `http://localhost:8080/transfers` в браузере.

Найти перевод в базе без pgAdmin. **Одинаково в Windows, Linux и macOS** (имя сервиса `db` и пользователь из вашего `.env`):

```
docker compose exec db psql -U kivi -d kivi_transfers -c "select * from transfers;"
```

## Чекер

Запускайте из папки, где лежат ваш `compose.yaml` и `.env`. Чекер сам выполнит `docker compose up -d`, сделает перевод, перезапустит стенд (`down` и `up -d`, без удаления томов) и проверит, что перевод на месте. На каждую ошибку он пишет, что не так и в каком уроке это разбиралось.

**Windows (PowerShell):** политика выполнения по умолчанию запрещает запуск `.ps1`-файлов (`running scripts is disabled on this system`). Команда ниже обходит это только для одного запуска и ничего в системе не меняет:

```powershell
powershell -ExecutionPolicy Bypass -File .\check.ps1
```

**Linux и macOS** (нужен `curl`):

```bash
bash check.sh
```

На успехе чекер печатает `ПРОЕКТ ПРИНЯТ` и строку `Код для формы сдачи: KIVI-...`. Этот код и сдаём вместе с `compose.yaml`.

## Если не получилось

Чекер называет урок. Самые частые причины:

| Сообщение чекера | Куда смотреть |
|---|---|
| сервис упал: база ещё не была готова | урок 12: `healthcheck` у базы и `depends_on` с `condition: service_healthy` |
| ищет базу на localhost | урок 11: в `DB_HOST` имя сервиса базы |
| база не приняла пароль | урок 11: `.env`; пароль созданной базы не меняется при правке `.env` |
| данные не в именованном томе | урок 10: том на `/var/lib/postgresql/data` и раздел `volumes` |
| база postgres:18 не запустилась | урок 12, часть 2: путь тома и перенос данных |
| pgAdmin не запущен | урок 11: `PGADMIN_DEFAULT_EMAIL` должен быть адресом |

## По желанию: PostgreSQL 18

Поднимите стенд на `postgres:18`. Одной цифры мало, это вторая часть урока 12:

- папка данных другая: `/var/lib/postgresql` (без `/data`);
- старый том от 16-й версии не подойдёт. Нужен новый том, например `pgdata18`, а переводы перенесите дампом.

Чекер принимает и 16, и 18.

## Уборка

**Одинаково в Windows, Linux и macOS:**

```
docker compose down -v
```

Решение автора откроется на платформе после сдачи задания.

---
Проверено: Docker 29.10.2, Compose v5.8.1, 2026-12-25, Windows 11 + WSL2 (Windows PowerShell 5.1) и Linux (Docker Engine, bash): эталон, оба чекера, вариант с PostgreSQL 18 и пять сломанных вариантов. `check.ps1` под политикой выполнения по умолчанию не запускается, с `-ExecutionPolicy Bypass` работает. Образ сервиса собран локально: скачивание с Docker Hub не проверено, образ ещё не опубликован. macOS: не проверено на стенде автора.
