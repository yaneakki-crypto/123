# ATVBrowser — браузер для Apple TV (tvOS) через atvloadly

Простой браузер для Apple TV на базе `WKWebView` (загружается в рантайме через `dlopen` без модификации Xcode SDK) с виртуальным курсором для Siri Remote, адресной строкой, поиском и закладками.

## Управление с пульта Apple TV (Siri Remote)
- **Тачпад / свайпы**: перемещение курсора (или скролл страницы в режиме скролла; у краёв экрана срабатывает автоскролл).
- **Нажатие (Select)**: клик по элементу под курсором (если это поле ввода — откроется экранная клавиатура tvOS).
- **Play / Pause**: переключение режима **Курсор ↔ Скролл**.
- **Menu**: показать / скрыть верхнюю панель (Назад, Вперёд, Обновить, URL / Поиск, Закладки).

## 1. Сборка `.ipa` (так как на Linux нет Xcode/tvOS SDK)

### Вариант A: через GitHub Actions (без Mac)
1. Залей этот проект в свой репозиторий на GitHub (ветка `main` или `master`).
2. Перейди во вкладку **Actions** → **Build tvOS IPA** (запустится автоматически или через *Run workflow*).
3. Скачай артефакт `ATVBrowser-ipa` (внутри лежит `ATVBrowser.ipa`).

### Вариант B: локально на Mac
```bash
brew install xcodegen
xcodegen generate
xcodebuild -project ATVBrowser.xcodeproj -scheme ATVBrowser -sdk appletvos -configuration Release -derivedDataPath build CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO build
mkdir -p Payload && cp -R build/Build/Products/Release-appletvos/ATVBrowser.app Payload/ && zip -r ATVBrowser.ipa Payload && rm -rf Payload
```

## 2. Установка на Apple TV через `atvloadly`

1. Убедись, что на Linux запущены `dbus` и `avahi-daemon`, и Apple TV находится в той же локальной сети.
2. Запусти `atvloadly`:
   ```bash
   docker compose up -d
   ```
3. Открой веб-интерфейс в браузере: `http://localhost:5533`
4. Подключи Apple TV (Remote App & Devices на Apple TV → Pair), добавь Apple ID (лучше отдельный/дополнительный аккаунт) и загрузи `ATVBrowser.ipa` — `atvloadly` подпишет и установит приложение, а также будет автоматически переподписывать его каждые 7 дней.
