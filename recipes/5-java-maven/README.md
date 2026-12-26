# Рецепт 5. Java без JDK: сборка сервиса платежей

Kivi Bank — вымышленный банк. Коллега из Java-команды просит собрать JAR сервиса платежей из ветки с исправлением, чтобы проверить его на стенде. У вас нет ни JDK, ни Maven.

## Дано

- Проект Maven: `pom.xml`, исходники в `src/`, тесты.
- Образ `maven:3.9.16-eclipse-temurin-21`: Maven 3.9 и JDK 21.

## Что получить

Файл `target/payments-1.0.jar`. Тесты проходят. JAR запускается и печатает комиссию.

## Зачем это в жизни

Чужой проект «один раз посмотреть» собирают без установки его инструментов. А кэш зависимостей в именованном томе делает повторные сборки быстрыми.

## Команды

Терминал открыт в папке рецепта.

**Windows (PowerShell):**

```powershell
docker run --rm -v "${PWD}:/work" -w /work -v kivi-m2:/root/.m2 maven:3.9.16-eclipse-temurin-21 mvn -q package
```

**Linux и macOS:**

```bash
docker run --rm -v "$(pwd):/work" -w /work -v kivi-m2:/root/.m2 maven:3.9.16-eclipse-temurin-21 mvn -q package
```

Здесь работают оба способа из урока 10. Папка проекта смонтирована: JAR нужен вам на диске. Кэш Maven лежит в томе `kivi-m2`: заглядывать в него не нужно, а терять жалко. Без тома Maven каждый раз скачивал бы всё заново, ведь контейнер одноразовый.

Запускаем собранный JAR в том же образе.

**Windows (PowerShell):**

```powershell
docker run --rm -v "${PWD}:/work" -w /work maven:3.9.16-eclipse-temurin-21 java -jar target/payments-1.0.jar 2500
```

**Linux и macOS:**

```bash
docker run --rm -v "$(pwd):/work" -w /work maven:3.9.16-eclipse-temurin-21 java -jar target/payments-1.0.jar 2500
```

## Самопроверка

В папке `target/` есть `payments-1.0.jar`. Запуск печатает:

```text
kivi-payments 1.0: fee for 2500 is 12.50
```

## Теперь сами

На сборочной машине в банке интернета нет. Докажите, что вторая сборка обходится без него: соберите проект в контейнере, которому сеть выключена совсем. Понадобятся флаг `--network none` у `docker run` и ключ `-o` (offline) у `mvn`.

Потом запустите ту же команду без тома `kivi-m2` и посмотрите, что изменится.

**Что сдать:** команду сборки без сети и ответ: почему без тома она падает. Решение автора откроется на платформе после сдачи задания.

## Если не получилось

| Что видите | Причина и что делать |
|---|---|
| `there is no POM in this directory` | Терминал открыт не в папке с `pom.xml` |
| `Could not transfer artifact` | Нет доступа к Maven Central. Проверьте интернет и прокси |
| `Tests run: …, Failures: 1` | Тест не прошёл, JAR не собран. Здесь так быть не должно: проверьте, что `src/` не менялся |
| Linux: папка `target` принадлежит root | Сборка в контейнере шла от root. Удалить: `sudo rm -r target` |

## Уборка

```shell
docker volume rm kivi-m2
```

Папку `target/` просто удалите.

---
Проверено: Docker 29.10.2, 2026-12-25, Windows 11 + WSL2 (PowerShell 5.1) и Linux (Docker Engine, bash). macOS: не проверено на стенде автора.
