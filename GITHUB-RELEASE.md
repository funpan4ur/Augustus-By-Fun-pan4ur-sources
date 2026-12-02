# Как выложить лаунчер на GitHub (без исходников)

Игрок скачивает **один ZIP**: лаунчер + клиент + Java 8. Никаких `.java`,
`build.gradle.kts`, `src\` и прочего он не видит и не получает.

---

## 1. Собрать пакет

Двойной клик по **`package-release.bat`** (или):

```bat
powershell -NoProfile -ExecutionPolicy Bypass -File .\package-release.ps1 -Version b4.23.5
```

Результат: `dist\AugustusPasta-b4.23.5-win64.zip` (~145 МБ).

Внутри архива:

```
Augustus Pasta\
  AugustusPasta.vbs        <- главный файл, по нему двойной клик
  AugustusPasta.bat        <- запасной запуск
  AugustusPasta.ps1        <- консольный лаунчер (меню 1..6)
  README.txt
  client\OpenAugustus-Plus.jar
  runtime\                 <- встроенная Java 8 (Temurin)
  Augustus By Fun pan4ur\  <- папка данных чита
```

Скрипт сам скачивает Java 8 при первом запуске и кладёт её в `runtime\`.
Повторный запуск переиспользует уже распакованную Java.

Флаги:

| Флаг | Что делает |
|---|---|
| `-NoRuntime` | собрать лёгкий архив без Java (нужна установленная JRE 8) |
| `-RuntimeZip <путь>` | взять Java из своего архива, без скачивания |
| `-NoZip` | только папка `dist\Augustus Pasta`, без ZIP |
| `-Version <текст>` | версия в имени архива |

---

## 2. Почему jar не лежит в git

Обычный репозиторий GitHub не принимает файл больше **100 МБ**, а клиент весит
~108 МБ. Поэтому:

* в git — только исходники (для тебя);
* в **Releases** — готовый ZIP (лимит 2 ГБ на файл).

Так игрок вообще не видит исходников, если репозиторий с ними приватный.

---

## 3. Самое важное: чтобы исходники не утекли

Публичный репозиторий = исходники видны всем, даже если в релизе их нет.
Если сурсы должны остаться скрытыми, используй **два репозитория**:

1. **`augustus-pasta-src`** — приватный, там лежат исходники и этот проект.
2. **`augustus-pasta`** — публичный, пустой по сути (только `README.md`),
   а в его **Releases** лежит ZIP с лаунчером.

Игрок заходит в публичный репозиторий → Releases → качает ZIP.
Исходников там нет вообще.

---

## 4. Вариант А: залить релиз через GitHub CLI (быстро)

Установи [GitHub CLI](https://cli.github.com/), затем:

```bat
gh auth login

rem --- приватный репозиторий с исходниками (по желанию) ---
cd /d "D:\OpenAugustus-Plus-b4.23.5\OpenAugustus-Plus-b4.23.5"
git init
git add .
git commit -m "Augustus Pasta b4.23.5"
gh repo create augustus-pasta-src --private --source . --push

rem --- публичная витрина только с релизом ---
gh repo create augustus-pasta --public --description "Augustus Pasta launcher"
gh release create b4.23.5 "dist\AugustusPasta-b4.23.5-win64.zip" ^
   -R <твой_ник>/augustus-pasta ^
   --title "Augustus Pasta b4.23.5" ^
   --notes "Лаунчер + клиент + встроенная Java 8. Скачай ZIP, распакуй, запусти AugustusPasta.vbs."
```

Готовая ссылка для игроков:

```
https://github.com/<твой_ник>/augustus-pasta/releases/latest
```

Её и раздавай.

---

## 5. Вариант Б: через сайт GitHub

1. Создай публичный репозиторий (можно с одним `README.md`).
2. Справа **Releases** → **Draft a new release**.
3. **Choose a tag** → напиши `b4.23.5` → *Create new tag*.
4. Заголовок: `Augustus Pasta b4.23.5`.
5. Перетащи `dist\AugustusPasta-b4.23.5-win64.zip` в поле с файлами.
6. **Publish release**.

Всё, файл доступен по прямой ссылке без входа в аккаунт.

---

## 6. Автоматическая сборка по тегу (опционально)

В проекте есть готовый workflow `.github/workflows/release.yml`, но он
намеренно **не добавлен в git**: токен `gh` без scope `workflow` не может
пушить такие файлы.

Готовый файл лежит вне репозитория — `dist\release-workflow.yml`.
Чтобы включить автосборку по тегу:

1. Дай токену право `workflow`:

   ```bat
   gh auth refresh -s workflow
   ```

2. Положи файл обратно и закоммить:

   ```bat
   mkdir .github\workflows
   copy dist\release-workflow.yml .github\workflows\release.yml
   git add -f .github/workflows/release.yml
   git commit -m "Add release workflow"
   git push
   ```

3. Дальше тег запускает сборку и публикацию:

   ```bat
   git tag b4.23.5
   git push origin b4.23.5
   ```

Workflow сам:
1. поставит JDK 8 и JDK 21,
2. соберёт `OpenAugustus-Plus.jar`,
3. скачает Temurin 8,
4. упакует `dist\AugustusPasta-*.zip`,
5. создаст Release с этим архивом.

Workflow публикует релиз **в тот репозиторий, где лежат исходники**.
Если нужна публичная витрина без исходников — собери локально (шаг 1)
и залей через `gh release create -R ...` (вариант А).

---

## 7. Проверка «как у игрока»

1. Распакуй ZIP в другую папку, например `D:\test\Augustus Pasta`.
2. Двойной клик по `AugustusPasta.vbs` — откроется консольное меню.
3. В строке **JAVA** должно быть `bundled runtime  (Temurin 8)`.
4. Нажми `1` и Enter, чтобы запустить клиент.

Лаунчер использует путь относительно самого себя, поэтому работает из любой
папки и на любом ПК с Windows x64. Папку данных `Augustus By Fun pan4ur`
он создаёт сам при первом запуске. На рабочем столе он ничего не создаёт.

---

## 8. Обновление версии

1. Поменяй `version = "..."` в `build.gradle.kts` и `$script:Version` в `AugustusPasta.ps1`.
2. `gradlew.bat build`
3. `package-release.bat -Version <новая_версия>`
4. Новый тег `v<новая_версия>` и новый Release.

---

## Важные мелочи

* `dist\`, `build\`, `runtime\`, `client\`, `launcher-*.png` уже в `.gitignore` —
  в git они не попадут.
* `libs\augustus-runtime-deps.jar` и `libs\augustus-compat-guava.jar` (вместе ~58 МБ)
  **должны** быть в репозитории с исходниками, иначе Gradle не соберёт jar.
* Первый запуск у игрока может вызвать SmartScreen: «Подробнее» →
  «Выполнить в любом случае». Лаунчер не подписан сертификатом.
* Антивирус иногда ругается на `.vbs`. Запасной вход — `AugustusPasta.bat`.
