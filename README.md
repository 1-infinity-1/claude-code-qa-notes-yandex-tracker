# claude-code-qa-notes-yandex-tracker

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Lint](https://github.com/1-infinity-1/claude-code-qa-notes-yandex-tracker/actions/workflows/lint.yml/badge.svg)](https://github.com/1-infinity-1/claude-code-qa-notes-yandex-tracker/actions/workflows/lint.yml)

> **Slash-команда Claude Code:** формирует QA NOTES по фактическим изменениям в текущей git-ветке и публикует их комментарием в Яндекс Трекер.

После реализации задачи в Claude Code вызовите `/qa-notes` — команда сама определит тикет по имени ветки, соберёт QA NOTES по фиксированному шаблону и оставит красиво оформленный комментарий в Yandex Tracker.

---

## Кому это нужно

- Вы разрабатываете в Claude Code.
- Задачи ведутся в Яндекс Трекере.
- Имя git-ветки совпадает с ключом тикета (`LOYAL-528`, `BACK-42` и т.п.).
- Вам надоело писать QA NOTES вручную и держать в голове, какие пункты обязательно осветить.

---

## Как это работает

1. Вы запускаете `/qa-notes` в Claude Code, находясь в фича-ветке проекта.
2. Команда читает имя ветки и проверяет формат `^[A-Z]+-[0-9]+$`. Имя ветки = ключ тикета в Трекере.
3. Claude анализирует изменения: **в первую очередь** опирается на in-session контекст (если фича делалась в этой же сессии), а к `git diff` обращается только когда контекст потерян.
4. Claude формирует QA NOTES по обязательному шаблону: **что изменилось**, **как было**, **как стало**, **шаги проверки**, **регрессии**, **технические детали**.
5. Результат сохраняется в `.claude/state/qa-notes.md` (локально, в проекте).
6. Bash-скрипт `post_qa_notes.sh` отправляет содержимое файла POST-запросом в Yandex Tracker API.
7. В чате Claude Code появляется ссылка на тикет с опубликованным комментарием.

---

## Требования

- `bash` ≥ 4
- `git`
- `curl`
- `jq` (установка: `brew install jq` на macOS, `apt-get install jq` на Debian/Ubuntu)
- Claude Code (CLI или IDE)
- OAuth-токен Яндекс Трекера и `org_id` вашей организации

---

## Установка

### 1. Клонируйте репозиторий

```bash
git clone https://github.com/1-infinity-1/claude-code-qa-notes-yandex-tracker.git
cd claude-code-qa-notes-yandex-tracker
```

### 2. Скопируйте файлы в `~/.claude/`

```bash
mkdir -p ~/.claude/commands ~/.claude/scripts
cp commands/qa-notes.md ~/.claude/commands/
cp scripts/post_qa_notes.sh ~/.claude/scripts/
chmod +x ~/.claude/scripts/post_qa_notes.sh
```

### 3. Настройте окружение

Скопируйте блок `env` из [`settings.example.json`](settings.example.json) в ваш `~/.claude/settings.json` (создайте файл, если его нет) и замените плейсхолдеры реальными значениями:

```json
{
  "env": {
    "TRACKER_TOKEN": "ваш_oauth_токен",
    "TRACKER_ORG_ID": "id_организации",
    "TRACKER_ORG_HEADER": "X-Org-ID"
  }
}
```

> **Важно:** переменные подхватятся **при следующем старте** Claude Code. В текущей сессии их ещё нет.

### 4. Где взять токен и org_id

- **OAuth-токен:** [oauth.yandex.ru](https://oauth.yandex.ru/) — создайте приложение со скоупом `tracker:write`. Подробности — в [официальной документации Yandex Tracker](https://yandex.ru/dev/tracker/doc/ru/concepts/access).
- **TRACKER_ORG_ID:** ID вашей организации в Yandex 360 / Yandex Cloud Organization. Найти можно в админке организации или через `GET https://api.tracker.yandex.net/v3/myself`.
- **TRACKER_ORG_HEADER:** для Yandex 360 — `X-Org-ID` (значение по умолчанию). Для Cloud Organization — `X-Cloud-Org-ID`.

---

## Использование

1. Перейдите в репозиторий проекта.
2. Убедитесь, что текущая ветка имеет формат ключа тикета:

   ```bash
   git rev-parse --abbrev-ref HEAD
   # должно вернуть что-то вроде LOYAL-528
   ```

3. После реализации задачи запустите команду в Claude Code:

   ```
   /qa-notes
   ```

4. Claude сформирует QA NOTES, сохранит в `.claude/state/qa-notes.md` и опубликует комментарий. В чат вернётся ссылка вида `https://tracker.yandex.ru/LOYAL-528`.

Если публикация упала — файл `.claude/state/qa-notes.md` останется на диске, можно проверить вручную или перезапустить скрипт:

```bash
~/.claude/scripts/post_qa_notes.sh .claude/state/qa-notes.md
```

---

## Пример QA NOTES

Команда оформляет комментарий с использованием YFM-разметки Яндекс Трекера — заголовок в рамке, акцентный блок «Как проверить», свёрнутые технические детали:

```md
{% block align=center padding=xs border=solid borderSize=s borderColor=info %}

### ✧✧✧ QA NOTES ✧✧✧

{% endblock %}

#### ✏️ Что изменилось

- При оформлении заказа добавлена валидация бонусного баланса.
- Касается флоу применения скидки на этапе корзины.

#### ⏮️ Как работало раньше

- Бонусы списывались без проверки актуального остатка.
- В редких случаях баланс уходил в минус.

#### ⏭️ Как должно работать теперь

- Перед списанием проверяется актуальный остаток.
- Если бонусов недостаточно — показывается понятная ошибка.
- Минусовой баланс невозможен.

{% note info %}

**✅ Как проверить**

1. В корзине применить бонусы при сумме, превышающей баланс.
2. Убедиться, что появляется сообщение об ошибке.
3. Применить ровно столько бонусов, сколько на балансе — заказ оформляется.

{% endnote %}

#### 🔁 Что проверить дополнительно

- Применение бонусов под разными ролями (гость, авторизованный).
- Поведение при параллельных заказах с одного аккаунта.

{% cut "⚙️ Технические детали для QA" %}

- Добавлен новый эндпоинт `/bonus/check-balance`.
- Фича-флаги не используются.

{% endcut %}
```

---

## Безопасность

- **Токен — личный.** Никогда не коммитьте `settings.json` с реальным значением. В `.gitignore` репозитория есть правило, защищающее от случайного коммита.
- **Локальное состояние.** `.claude/state/qa-notes.md` может содержать черновик QA NOTES. Добавьте `.claude/state/` в `.gitignore` своего рабочего проекта, если не хотите его коммитить.
- **Скрипт не логирует токен** и не печатает заголовки запроса в диагностике.

---

## Troubleshooting

| Симптом | Причина и решение |
|---|---|
| `required command not found: jq` | Установите `jq`: `brew install jq` или `apt-get install jq`. |
| `branch name '<name>' does not match issue key format` | Ветка не подходит под `^[A-Z]+-[0-9]+$`. Переименуйте или переключитесь на правильную. |
| `not inside a git repository` | Запустите команду внутри клона проекта. |
| HTTP 401 / 403 | Проверьте `TRACKER_TOKEN` (валиден, не отозван, есть скоуп `tracker:write`) и `TRACKER_ORG_ID`. |
| HTTP 404 | Тикет с таким ключом не найден или у токена нет к нему доступа. |
| Блоки `{% block %}`, `{% note %}`, `{% cut %}` рендерятся как сырой текст в Трекере | В исходнике QA NOTES нет пустых строк до открывающего и после закрывающего тега. YFM требует их строго. |
| `TRACKER_TOKEN is not set` | Перезапустите Claude Code после правки `settings.json` — переменные подхватываются на старте. |

---

## Структура репозитория

```
claude-code-qa-notes-yandex-tracker/
├── README.md
├── LICENSE
├── .gitignore
├── settings.example.json              # шаблон env для ~/.claude/settings.json
├── commands/
│   └── qa-notes.md                    # сама slash-команда
├── scripts/
│   └── post_qa_notes.sh               # bash-скрипт публикации
└── .github/
    └── workflows/
        └── lint.yml                   # shellcheck на push/PR
```

---

## Лицензия

[MIT](LICENSE) © 2026 Eduard Balyuk
