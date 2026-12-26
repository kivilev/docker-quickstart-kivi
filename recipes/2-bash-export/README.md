# Рецепт 2. Bash на Windows: ночная выгрузка

Kivi Bank — вымышленный банк. Ночную выгрузку переводов для бухгалтерии делает на сервере bash-скрипт `export.sh`. Бухгалтерия говорит: в файле за 18 ноября переводов меньше, чем в базе. Нужно прогнать скрипт у себя и разобраться, а у вас Windows и bash нет.

## Дано

- `export.sh`: скрипт выгрузки (`awk`, `sort`, `wc`).
- `transfers.csv`: переводы за три дня, 900 строк, разделитель `;`. Данные сгенерированы.
- `expected/transfers_2026-11-18.csv`: файл, который ушёл в бухгалтерию.
- Образ `ubuntu:24.04`.

## Что получить

Файл `out/transfers_2026-11-18.csv`, такой же, как на сервере. И ответ бухгалтерии: сколько переводов потерялось и почему.

## Ограничения

- WSL, Git Bash и Cygwin не используем: задача рецепта запустить скрипт в контейнере.
- Скрипт не меняем.

## Зачем это в жизни

Скрипт с сервера отлаживают в том же окружении, что на сервере: тот же Ubuntu, тот же `awk`. Ошибки вида «у меня работает» отпадают.

## Команда

Терминал открыт в папке рецепта.

**Windows (PowerShell):**

```powershell
docker run --rm -v "${PWD}:/work" -w /work ubuntu:24.04 bash export.sh transfers.csv 2026-11-18 out
```

**Linux и macOS:**

```bash
docker run --rm -v "$(pwd):/work" -w /work ubuntu:24.04 bash export.sh transfers.csv 2026-11-18 out
```

```text
exported 256 transfers for 2026-11-18, total 19287751.27 -> out/transfers_2026-11-18.csv
```

## Самопроверка

**Windows (PowerShell):**

```powershell
Compare-Object (Get-Content out\transfers_2026-11-18.csv) (Get-Content expected\transfers_2026-11-18.csv)
```

Пустой вывод означает «файлы совпали».

**Linux и macOS:**

```bash
diff out/transfers_2026-11-18.csv expected/transfers_2026-11-18.csv && echo OK
```

## Теперь сами

Проблема воспроизвелась: у вас те же 256 строк. Откройте командную строку Ubuntu с этой же папкой (`docker run --rm -it …`) и ответьте:

1. Сколько исполненных переводов (статус `DONE`) за 18 ноября в исходном файле `transfers.csv`?
2. Какие переводы не попали в выгрузку и какое условие в `export.sh` их отбросило?

Хватит `grep`, `wc -l`, `diff` и чтения скрипта. Поля файла: `id;created_at;from_account;to_account;amount;status`.

**Что сдать:** номера потерянных переводов и условие. Решение автора откроется на платформе после сдачи задания.

## Сломай: перенос строки из Windows

Самая частая ошибка со скриптами на Windows. Делаем копию скрипта с переносами Windows (CRLF), как после правки в Блокноте, и запускаем.

**Windows (PowerShell):**

```powershell fail
docker run --rm -v "${PWD}:/work" -w /work ubuntu:24.04 bash -c "sed 's/$/\r/' export.sh > /tmp/crlf.sh; bash /tmp/crlf.sh transfers.csv 2026-11-18 out"
```

**Linux и macOS:**

```bash fail
docker run --rm -v "$(pwd):/work" -w /work ubuntu:24.04 bash -c "sed 's/$/\r/' export.sh > /tmp/crlf.sh; bash /tmp/crlf.sh transfers.csv 2026-11-18 out"
```

```text
/tmp/crlf.sh: line 5: set: pipefail: invalid option name
```

По тексту ошибки причину не угадать: в конце каждой строки стоит невидимый символ `\r`. Лечение: сохранить файл с переносами LF. В VS Code внизу справа нажмите `CRLF` и выберите `LF`.

## Если не получилось

| Что видите | Причина и что делать |
|---|---|
| `invalid option name` или `$'\r': command not found` | Переносы Windows, раздел «Сломай» выше. Бывает и после `git clone` с `autocrlf=true` |
| `bash: export.sh: No such file or directory` | Терминал открыт не в папке рецепта |
| Linux: папка `out` принадлежит root | Скрипт в контейнере работал от root. Удалить: `sudo rm -r out`, в следующий раз добавьте `--user "$(id -u):$(id -g)"` |

## Уборка

Удалите папку `out`. Контейнеров не осталось.

---
Проверено: Docker 29.10.2, 2026-12-25, Windows 11 + WSL2 (PowerShell 5.1) и Linux (Docker Engine, bash). macOS: не проверено на стенде автора.
