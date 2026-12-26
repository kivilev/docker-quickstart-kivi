# Урок 10, по желанию. На ноутбуке кончилось место

Kivi Bank — вымышленный банк. Полгода вы работали с Docker и ни разу не прибирались. Сегодня система написала, что диск заполнен. Коллега советует: `docker system prune -a --volumes` и забыть. Но на машине рабочая база и архив, второй копии которого нет. Разберитесь, что занимает место, и уберите только мусор.

## Подготовка: создаём беспорядок

Займёт около 400 МБ, всё уберём в конце. **Одинаково в Windows, Linux и macOS:**

```shell sleep=15
docker run -d --name kivi-work-db -e POSTGRES_PASSWORD=secret -v kivi-workdata:/var/lib/postgresql/data postgres:16
docker run -d --name kivi-old-db -e POSTGRES_PASSWORD=secret postgres:16
docker run --name kivi-report ubuntu:24.04 bash -c "head -c 200M /dev/zero > /tmp/report.tmp; echo report is ready"
docker run --rm -v kivi-export:/data ubuntu:24.04 bash -c "head -c 150M /dev/zero > /data/export.tmp"
docker run --rm -v kivi-archive:/data ubuntu:24.04 bash -c "echo 'select 1; -- the only copy of the 2025 archive' > /data/archive_2025.sql"
```

```shell
docker stop kivi-old-db
```

## Что известно

- `kivi-work-db`: рабочая база, с ней вы работаете каждый день. Её данные трогать нельзя.
- `kivi-old-db`: старая база, давно не нужна.
- Про остальное никто не помнит. Содержимое тома можно посмотреть, подключив его к одноразовому контейнеру.

## Что получить

1. Список: какие контейнеры и тома с именем `kivi…` есть на машине, сколько занимает каждый и что в нём.
2. Мусор удалён, рабочая база работает, архив на месте.
3. Ответ коллеге: что именно удалила бы его команда.

## Ограничения

- Никаких `prune`. Удаляем по имени.
- Прежде чем удалить том, посмотрите, что внутри.
- На машине могут быть и другие контейнеры, рабочие. Их не трогаем: в командах помогает `--filter name=kivi`.

## Зачем это в жизни

Место кончается у всех, кто работает с Docker, и обычно в неудачный день. Человек торопится, копирует команду из интернета и удаляет вместе с мусором базу. Привычка сначала посмотреть, а потом удалять стоит пять минут.

## Подсказки

| Вопрос | Команда |
|---|---|
| Сколько занято всего | `docker system df` |
| Кто сколько занял, по каждому объекту | `docker system df -v` |
| Сколько контейнер записал в свой слой | `docker ps -a --size` |
| Какие тома ни к чему не подключены | `docker volume ls --filter dangling=true` |

## Самопроверка

**Одинаково в Windows, Linux и macOS:**

```shell manual
docker ps -a --filter name=kivi --format "{{.Names}}"
docker volume ls --filter name=kivi --format "{{.Name}}"
docker exec kivi-work-db pg_isready -h 127.0.0.1 -U postgres
docker run --rm -v kivi-archive:/data:ro ubuntu:24.04 cat /data/archive_2025.sql
```

Ожидаемый вывод:

```text
kivi-work-db
kivi-archive
kivi-workdata
127.0.0.1:5432 - accepting connections
select 1; -- the only copy of the 2025 archive
```

И вопрос: когда вы удаляли `kivi-old-db`, что стало с её безымянным томом?

## Если не получилось

| Что видите | Причина и что делать |
|---|---|
| `volume is in use` | Том подключён к контейнеру, пусть и остановленному. Сначала удалите контейнер |
| `archive_2025.sql: No such file or directory` | Архив удалён вместе с томом, а Docker при чтении создал новый пустой. Именно от этого задание и учит. Повторите подготовку |
| Windows: место в Docker освободилось, а на диске C нет | Docker Desktop хранит всё в одном файле виртуального диска. После удаления он обычно не сжимается сам, но свободное место внутри Docker использует снова |

## Уборка

```shell manual
docker rm -f -v kivi-work-db kivi-old-db kivi-report
docker volume rm kivi-workdata kivi-archive
```

Решение автора откроется на платформе после сдачи задания.

---
Проверено: Docker 29.10.2, 2026-12-25, Windows 11 + WSL2 (PowerShell 5.1) и Linux (Docker Engine, bash). macOS: не проверено на стенде автора.
