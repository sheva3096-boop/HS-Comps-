# Збірки Полів бою

Помічник для Hearthstone Battlegrounds на iPhone: обираєш 5 типів істот у лобі й бачиш найкращі збірки для цього матчу.
Обрану збірку можна винести у вікно «картинка в картинці» поверх гри.

Дані: Firestone (тіри експертів і статистика), HSReplay (тіри JeefHS), HSMonk, BattleBytes. Назви карт російською (HearthstoneJSON).

## Файли

| Файл | Що це |
| --- | --- |
| `app.html` | Шаблон застосунку (інтерфейс і логіка) |
| `build.ps1` | Завантажує свіжі дані та збирає `site/index.html` |
| `snapshots/*.json` | Знімки HSReplay, HSMonk, BattleBytes (оновлюються вручну) |
| `public/` | Іконка та маніфест для екрана «Додому» |
| `.github/workflows/deploy.yml` | Автозбірка й публікація на GitHub Pages кожні 6 годин |

## Як викласти на GitHub (один раз)

1. На github.com натисни **New repository**, назви, наприклад, `bg-comps`, тип **Public**, створи.
2. На сторінці репозиторію натисни **uploading an existing file** (або **Add file → Upload files**)
   і перетягни **весь вміст** цієї папки, включно з папкою `.github`. Натисни **Commit changes**.
   - Якщо папка `.github` не перетягується: **Add file → Create new file**, у назві введи
     `.github/workflows/deploy.yml` і встав вміст цього файлу.
3. **Settings → Pages → Build and deployment → Source: GitHub Actions**.
4. **Actions** → «Оновлення і публікація» → **Run workflow** (або просто зачекай: запуск відбувається після кожного коміту).
5. За 2–3 хвилини сайт буде за адресою `https://ТВІЙ-ЛОГІН.github.io/bg-comps/`.

## На iPhone

1. Відкрий адресу сайту в **Safari** → «Поділитися» → **На екран «Додому»**.
2. Обери 5 типів у лобі → натисни **«Обрати цю збірку»** → **«Картинка в картинці»**.
3. Перейди в Hearthstone: вікно зі збіркою лишиться поверх гри. Його можна зменшити щипком
   або сховати за край екрана.

## Оновлення даних

- **Firestone** оновлюється автоматично: GitHub перезбирає сайт кожні 6 годин, а сторінка ще й підтягує свіжі дані при відкритті.
- **HSReplay / HSMonk / BattleBytes** зберігаються як знімки в `snapshots/`. Після патча відредагуй ці JSON
  (або попроси Claude їх оновити) і закоміть — сайт перезбереться сам.
- Локально: `powershell -ExecutionPolicy Bypass -File build.ps1`, результат у `site/index.html`.
