# Рецепт 1. Python без установки Python: сверка платежей

Kivi Bank — вымышленный банк. Каждое утро бухгалтерия сверяет наши платежи с выпиской банка-партнёра. Скрипт сверки написал коллега. У вас Python не установлен, и ставить его ради одного запуска не хочется.

## Дано

- `reconcile.py`: скрипт сверки, только стандартная библиотека.
- `payments.csv`: наши платежи за день, 500 строк. `partner_statement.csv`: выписка партнёра, 498 строк. Данные сгенерированы.
- `expected/report.txt`: эталонный отчёт.
- Образ `python:3.13-slim`.

## Что получить

Файл `report.txt` в этой папке, такой же, как `expected/report.txt`. Потом небольшая доработка, раздел «Теперь сами».

## Зачем это в жизни

Разовый скрипт на чужом языке запускают в контейнере: нужная версия интерпретатора берётся из образа, на машине ничего не остаётся. Так же запускают `node`, `ruby`, `php`.

## Команда

Терминал открыт в папке рецепта.

**Windows (PowerShell):**

```powershell
docker run --rm -v "${PWD}:/work" -w /work python:3.13-slim python reconcile.py payments.csv partner_statement.csv report.txt
```

**Linux и macOS:**

```bash
docker run --rm -v "$(pwd):/work" -w /work python:3.13-slim python reconcile.py payments.csv partner_statement.csv report.txt
```

- `-v` подключает текущую папку к контейнеру под именем `/work`. Поэтому скрипт видит ваши CSV, а отчёт появляется у вас на диске.
- `-w /work` делает эту папку рабочей. Без неё пришлось бы писать `/work/reconcile.py`, `/work/payments.csv` и так далее.
- `--rm` удаляет контейнер, когда скрипт закончил.

## Самопроверка

Последняя строка вывода: `RESULT: 15 discrepancies`. Сравниваем с эталоном.

**Windows (PowerShell):**

```powershell
Compare-Object (Get-Content report.txt) (Get-Content expected\report.txt)
```

Пустой вывод означает «файлы совпали».

**Linux и macOS:**

```bash
diff report.txt expected/report.txt && echo OK
```

## Теперь сами

Скрипт чужой, а вы дали ему всю папку на запись. Служба безопасности просит иначе: исходные файлы скрипту доступны только на чтение, писать он может лишь в отдельную папку `out`.

Измените команду так, чтобы отчёт появился в `out/report.txt`, а попытка записать что-то рядом с исходниками заканчивалась ошибкой. Скрипт не меняем. Подсказка: флаг `-v` можно указать дважды.

Проверка: запустите свою команду, но путь отчёта укажите прежний, `report.txt`. Скрипт должен упасть с `Read-only file system`.

**Что сдать:** число после `RESULT:`, первую строку раздела `missing at partner` и свою команду с двумя `-v`. Решение автора откроется на платформе после сдачи задания.

## Врезка: старый скрипт на Python 2

В папке `legacy` лежит скрипт, написанный ещё для Python 2: считает, сколько платежей какого размера. Запускаем на свежем Python.

**Windows (PowerShell):**

```powershell fail
docker run --rm -v "${PWD}:/work" -w /work python:3.13-slim python legacy/old_buckets.py payments.csv
```

**Linux и macOS:**

```bash fail
docker run --rm -v "$(pwd):/work" -w /work python:3.13-slim python legacy/old_buckets.py payments.csv
```

```text
  File "/work/legacy/old_buckets.py", line 17
    print "payments by size, python %d.%d" % sys.version_info[:2]
    ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
SyntaxError: Missing parentheses in call to 'print'. Did you mean print(...)?
```

Третий Python такой код не понимает. Искать установщик старой версии и ломать себе систему не нужно, меняем только тег.

**Windows (PowerShell):**

```powershell
docker run --rm -v "${PWD}:/work" -w /work python:2.7-slim python legacy/old_buckets.py payments.csv
```

**Linux и macOS:**

```bash
docker run --rm -v "$(pwd):/work" -w /work python:2.7-slim python legacy/old_buckets.py payments.csv
```

```text
payments by size, python 2.7
  0k -  10k:   42
 10k -  20k:   46
 20k -  30k:   59
 30k -  40k:   51
 40k -  50k:   62
 50k -  60k:   71
 60k -  70k:   60
 70k -  80k:   54
 80k -  90k:   55
TOTAL: 500
```

**Когда так можно.** Python 2 не поддерживается с 2020 года: исправлений безопасности для него нет, образ `python:2.7-slim` тоже не обновляется. Это способ один раз запустить старый код или сверить с ним переписанный. Сервис, который смотрит в сеть, на нём не держим.

## Если не получилось

| Что видите | Причина и что делать |
|---|---|
| `can't open file '/work/reconcile.py'` | Терминал открыт не в папке рецепта, и подключилась другая папка |
| `report.txt` не появился на диске | В `-v` слева должен быть путь на вашей машине (`${PWD}`), справа путь в контейнере |
| Linux: `report.txt` принадлежит `root` | Скрипт в контейнере работал от root. Добавьте `--user "$(id -u):$(id -g)"` после `docker run` |

## Уборка

Удалите `report.txt` и папку `out`. Контейнеров не осталось.

---
Проверено: Docker 29.10.2, 2026-12-25, Windows 11 + WSL2 (PowerShell 5.1) и Linux (Docker Engine, bash), образы `python:3.13-slim` и `python:2.7-slim`. macOS: не проверено на стенде автора.
