# Бонус 1. Сверка платежей в своём образе

Kivi Bank — вымышленный банк. Сверку с банком-партнёром переписали: теперь она читает платежи прямо из базы. Коллеге на соседнем проекте она тоже нужна, но ставить Python и драйвер PostgreSQL он не будет. Упакуйте сверку в образ и добавьте её в стенд.

Файлы, которые автор показывает в видео, лежат в `demo/`. Там похожая, но другая сверка: она читает CSV. Скопировать оттуда готовый ответ не получится.

## Дано

- `compose.yaml`: база `db`, как в итоговом проекте (PostgreSQL 16, том, `healthcheck`). Платежи за день загрузятся сами из папки `init/`.
- `.env.example`: образец файла с паролем.
- `reconcile/`: здесь лежит всё для образа.
  - `reconcile_db.py`: скрипт. Подключение к базе берёт из переменных `DB_HOST`, `DB_USER`, `DB_PASSWORD`, `DB_NAME`. Выписку партнёра ищет в файле `/data/partner_statement.csv`. Отчёт печатает в лог и завершается.
  - `requirements.txt`: скрипту нужен драйвер `psycopg`.
  - `data/partner_statement.csv`: выписка партнёра за сегодня. Завтра файл будет другой.
  - `заметка-коллеги.txt`: рабочая заметка, в образе ей не место.

## Что получить

1. Файл `reconcile/Dockerfile` и рядом `.dockerignore`.
2. В `compose.yaml` второй житель стенда, сервис `reconcile`. Он собирается из папки `reconcile` и называется `kivi/reconcile:1.0`.
3. Сверка запускается одной командой и находит расхождения.

## Ограничения

- Основа образа: `python:3.13-slim`. Без `latest`.
- Процесс в контейнере работает не под root.
- В образе только скрипт и `requirements.txt`. Ни выписки, ни заметки.
- Пароля нет ни в `Dockerfile`, ни в `compose.yaml`: он приходит из `.env` при запуске.
- Правка скрипта не должна заново ставить драйвер.
- Сверка ждёт готовности базы, а не падает на старте.

## Зачем это в жизни

Скрипт, который живёт у одного человека на ноутбуке, это риск: человек ушёл в отпуск, и сверку некому запустить. Образ с версией запустит любой, и на сервере по расписанию будет работать ровно то же, что вы проверили у себя.

## Самопроверка

Сначала сделайте `.env` из образца.

**Windows (PowerShell):**

```powershell
Copy-Item .env.example .env
```

**Linux и macOS:**

```bash
cp .env.example .env
```

Дальше четыре проверки. **Одинаково в Windows, Linux и macOS.**

**1. Сверка работает:**

```shell
docker compose run --rm reconcile
```

В первый раз образ соберётся, база поднимется, и появится отчёт:

```text
Kivi Bank reconciliation report (payments from the database)
our payments: 500, partner rows: 498
missing at partner: 6, extra at partner: 4, amount mismatch: 5
RESULT: 15 discrepancies
```

**2. Не под root.** Первое число не должно быть нулём:

```shell
docker run --rm kivi/reconcile:1.0 id -u
```

**3. В образе ничего лишнего.** В списке ровно два файла, `reconcile_db.py` и `requirements.txt`:

```shell
docker run --rm kivi/reconcile:1.0 ls -A
```

**4. Кэш работает.** Добавьте в `reconcile_db.py` любой комментарий и пересоберите:

```shell
docker compose build reconcile
```

В строке с `pip install` стоит `CACHED`.

**Что сдать:** ваши `Dockerfile` и `.dockerignore` и строку `RESULT` из отчёта.

## Если не получилось

| Что видите | Причина и что делать |
|---|---|
| `service "reconcile" has neither an image nor a build context specified` | В сервисе нет `build:`. Там указываем папку с Dockerfile |
| `failed to read dockerfile: open Dockerfile: no such file or directory` | Файл лежит не в `reconcile/` или называется `Dockerfile.txt`. Блокнот Windows любит добавлять `.txt` |
| `ModuleNotFoundError: No module named 'psycopg'` | Драйвер не поставлен в образ: нужна строка `RUN pip install` |
| `FATAL: environment variable(s) not set` | Переменные не переданы контейнеру. Файл `.env` читает Compose, а в контейнер значения попадают через `environment` |
| `FATAL: cannot connect to the database at localhost` | Внутри контейнера `localhost` это сам контейнер. Нужно имя сервиса базы (урок 11) |
| `FATAL: /data/partner_statement.csv not found` | Папка с выпиской не смонтирована в `/data` |
| Поправили код, а отчёт старый | Compose не пересобирает готовый образ сам: `docker compose run --rm --build reconcile` |

## По желанию

Добавьте ту же сверку в свой `compose.yaml` из итогового проекта. Таблицы `payments` там нет, поэтому сверка упадёт. Прочитайте ошибку и объясните её одной фразой.

## Уборка

```shell
docker compose down -v
docker rmi kivi/reconcile:1.0
```

Если дальше идёте в бонус 2, образ можно оставить.

Решение автора откроется на платформе после сдачи задания.

---
Проверено: Docker 29.10.2 и Compose v5.8.1, 2026-12-25, Windows 11 + WSL2 (PowerShell 5.1) и Linux (Docker Engine, bash). macOS: не проверено на стенде автора.
