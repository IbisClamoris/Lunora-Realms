# Lunora Realms

**Твоя игровая вселенная. В одном месте.**  
*Your personal game universe. All in one place.*

Lunora Realms — настольное приложение для Windows, которое помогает собрать игровую библиотеку, следить за прогрессом, хранить билды персонажей и сохранять собственную историю приключений. Это не просто список игр, а личное пространство для всего, что связано с твоими игровыми мирами.

Lunora Realms is a Windows desktop app for bringing your game library, progress, character builds, and gaming memories together. More than a game list, it is a personal space for everything connected to your worlds.

---

## Возможности · Features

### 🎮 Игровая библиотека · Game Library
- Собственная библиотека игр с импортом из Steam.
- Ручное добавление игр и подробные страницы каждой игры.
- Обложки, жанры, статусы и игровое время.
- Your own game library with Steam import.
- Add games manually and explore dedicated game pages.
- Covers, genres, statuses, and playtime in one place.

### ⚔️ Персонажи и билды · Characters & Builds
- Создание персонажей и сохранение нескольких билдов.
- Гибкий редактор характеристик и навыков.
- История изменений билдов с просмотром предыдущих значений.
- Create characters and keep multiple builds for each game.
- A flexible editor for stats and skills.
- Build history with clear before-and-after changes.

### 📖 Дневник и хроника · Journal & Timeline
- Записи о прохождении, заметки и скриншоты.
- Достижения и игровые события в общей хронологии.
- История приключений, к которой можно вернуться.
- Keep playthrough notes, journal entries, and screenshots.
- Bring achievements and gaming activity into one timeline.
- Your adventures, recorded and easy to revisit.

### 📊 Статистика · Statistics
- Игровое время, сессии и активные дни.
- Динамика активности за разные периоды.
- Разбивка библиотеки по жанрам и статусам.
- Track playtime, sessions, and active days.
- Explore activity trends across different periods.
- See your library by genre and status.

### 🌙 Темы Lunora · Lunora Themes
Шесть самостоятельных тем с собственными палитрами, декоративными элементами и оформлением интерфейса: Botanical, Lavender, Midnight, Moonlight, Rose Garden и Vintage Library.

Six distinctive themes, each with its own palette, decorative details, and interface styling: Botanical, Lavender, Midnight, Moonlight, Rose Garden, and Vintage Library.

### 💾 Локальные данные · Local Data
- Игровая библиотека хранится локально на компьютере.
- Предусмотрено резервное копирование билдов.
- Без обязательной облачной учётной записи и синхронизации между устройствами.
- Your game library is stored locally on your PC.
- Build backups are supported.
- No cloud account or cross-device sync is required.

---

## Steam

Интеграция со Steam позволяет подключить аккаунт и импортировать принадлежащие пользователю игры, игровое время и доступные метаданные. Импорт сопоставляет игры по AppID и не должен перезаписывать пользовательские статусы, жанры и билды.

Steam integration lets you connect your account and import owned games, playtime, and available metadata. Imports match games by AppID and preserve user-managed statuses, genres, and builds.

Для локальной разработки Steam backend запускается отдельно. Инструкции по настройке находятся в [backend/README.md](backend/README.md). Не публикуйте локальный сервер разработки напрямую в интернете.

For local development, the Steam backend runs separately. Setup instructions are available in [backend/README.md](backend/README.md). Do not expose the development server directly to the internet.

---

## Установка · Installation

1. Откройте [Releases](https://github.com/IbisClamoris/Lunora-Realms/releases).
2. Скачайте **Lunora-Realms-Setup** для Windows.
3. Запустите установщик и следуйте инструкциям.

1. Visit the [Releases](https://github.com/IbisClamoris/Lunora-Realms/releases) page.
2. Download **Lunora-Realms-Setup** for Windows.
3. Run the installer and follow the instructions.

Контрольная сумма SHA-256 публикуется рядом с установщиком. Её можно использовать для проверки загруженного файла.

A SHA-256 checksum is published alongside the installer and can be used to verify the downloaded file.

---

## Разработка · Development

**Технологии · Built with**
- Flutter & Dart
- SQLite
- SharedPreferences
- Windows secure storage
- Node.js Steam backend

**Запуск приложения · Run the app**

```powershell
flutter pub get
flutter run -d windows
```

**Тесты · Tests**

```powershell
flutter test
```

Lunora Realms развивается как Windows-only приложение. Android-версия и синхронизация между устройствами не входят в текущую дорожную карту.

Lunora Realms is developed as a Windows-only application. Android support and cross-device synchronization are not part of the current roadmap.

---

<p align="center">
  <strong>Lunora Realms</strong><br>
  <em>Make every world feel like yours.</em>
</p>
