# DiskSpaceMonitor для macOS

Легковесное, реактивное приложение / фоновый агент строки меню для macOS (Sonoma, Sequoia+), отображающее текущее свободное и занятое дисковое пространство на всех накопителях системы, живую температуру процессора (CPU) и графического ядра (GPU), а также быстрые системные действия.

Архитектура спроектирована по стандартам **Clean Architecture** и **Protocol-Oriented Programming**: бизнес-логика полностью отвязана от UI и переиспользуется между строкой меню, плавающим интерактивным HUD-виджетом и нативными плитками Apple WidgetKit.

📖 **[Полное инженерное руководство и разбор архитектуры (для Obsidian / GitHub)](./DISK_SPACE_MONITOR_ARCHITECTURE.md)**

---

## 🏗 Архитектура проекта

```
DiskSpaceMonitor/
├── .github/
│   ├── workflows/ci.yml                      # Автоматическая проверка тестов и сборки macOS
│   ├── ISSUE_TEMPLATE/                       # Шаблоны баг-репортов и идей
│   └── pull_request_template.md              # Шаблон Pull Request
├── CHANGELOG.md                              # История версий
├── CONTRIBUTING.md                           # Руководство для контрибьюторов
├── LICENSE                                   # Лицензия MIT
├── SECURITY.md                               # Описание прав, песочницы и SMC-доступа
├── DISK_SPACE_MONITOR_ARCHITECTURE.md        # Детальный архитектурный гайд для Obsidian
├── Package.swift                             # Манифест Swift Package Manager (macOS 14+)
├── DiskSpaceMonitor.xcodeproj                # Проект Xcode (Два таргета: App + WidgetKit)
├── DiskSpaceWidgetExtension.entitlements     # Права песочницы виджета (AppleSMCClient exception)
├── build_app.sh                              # Скрипт сборки нативного .app и .zip бандла
├── Sources/
│   ├── DiskMonitorCore/                      # Независимый фреймворк предметной области
│   │   ├── Models/
│   │   │   ├── VolumeType.swift              # Классификация томов и SF Symbols
│   │   │   ├── VolumeCapacity.swift          # Метрики объема, расчет APFS purgeable
│   │   │   ├── DiskWarningLevel.swift        # Пороговые уровни (normal, warning, critical)
│   │   │   ├── DiskVolume.swift              # Сущность смонтированного диска
│   │   │   └── HardwareThermalMetrics.swift  # Температуры CPU/GPU и уровень нагрева
│   │   ├── Services/
│   │   │   ├── DiskMonitoringServiceProtocol.swift # Контракт для DI и тестирования
│   │   │   ├── SystemDiskMonitoringService.swift   # Системная реализация (NSWorkspace, APFS)
│   │   │   ├── HardwareThermalService.swift        # Драйвер Apple Silicon SMC (IOKit, flt)
│   │   │   ├── LaunchAtLoginManager.swift          # Системный автозапуск (SMAppService)
│   │   │   ├── SystemNotificationManager.swift     # Уведомления (AlertEvaluator + UserNotifications)
│   │   │   └── TrashSizeService.swift              # Асинхронный подсчёт размера ~/.Trash (TCC-safe)
│   │   └── Formatters/
│   │       └── DiskSpaceFormatter.swift      # Потокобезопасные декларативные FormatStyle
│   │
│   ├── DiskSpaceMonitor/                     # UI и исполняемое приложение (App Target)
│   │   ├── App/
│   │   │   ├── DiskSpaceMonitorApp.swift     # SwiftUI MenuBarExtra (.window) + Background Agent
│   │   │   └── DesktopWidgetWindowController.swift # Менеджер плавающей панели NSPanel
│   │   ├── ViewModels/
│   │   │   └── DiskMonitorViewModel.swift    # @MainActor ObservableObject
│   │   └── Views/
│   │       ├── Components/
│   │       │   ├── StorageBarView.swift      # Индикатор занятого / очищаемого / свободного места
│   │       │   └── VolumeRowView.swift       # Строка тома с кнопкой извлечения (Eject)
│   │       ├── DiskListView.swift            # Список с группировкой (Внутренние / Внешние)
│   │       ├── DesktopWidgetView.swift       # Интерактивный HUD виджет Liquid Glass
│   │       └── MenuBarPopupView.swift        # Popover-окно меню-бара
│   │
│   └── DiskSpaceWidgetExtension/             # Системный виджет macOS (WidgetKit Target)
│       ├── DiskSpaceWidget.swift             # WidgetBundle
│       ├── DiskWidgetEntry.swift             # Снимок состояния таймлайна
│       ├── DiskTimelineProvider.swift        # TimelineProvider с опросом SMC/кэша
│       └── Views/
│           └── DiskWidgetViews.swift         # Представления Small, Medium, Large
│
└── Tests/
    └── DiskMonitorCoreTests/
        ├── Mocks/
        │   └── MockDiskMonitoringService.swift # Мок для юнит-тестов
        ├── AlertEvaluatorTests.swift         # Тесты порогов, cooldown и гистерезиса уведомлений
        ├── DiskVolumeTests.swift             # Тестирование расчетов и пограничных случаев
        └── DiskSpaceFormatterTests.swift     # Тестирование форматирования байт и процентов
```

---

## ⚙️ Технические решения и особенности macOS

1. **Точный учет свободного места в APFS (Purgeable Space)**:
   - В файловой системе APFS свободное место делится на чисто физическое (`volumeAvailableCapacityKey`) и очищаемое системой (`volumeAvailableCapacityForImportantUsageKey` — локальные снапшоты Time Machine, системные кэши).
   - `VolumeCapacity` корректно вычисляет `effectiveAvailableBytes` и `purgeableBytes`, исключая расхождения с системным Finder и дисковой утилитой.

2. **Прямое считывание и отображение температур CPU / GPU в строке меню**:
   - `HardwareThermalService` считывает аппаратные датчики температуры процессора (`Tp00`...`Tp1g`) и графических ядер (`Tg08`...`Tg1U`) через драйвер ядра `AppleSMC` без прав root.
   - Поддерживает декодирование IEEE-754 Single-Precision Float (`flt `) для чипов M1/M2/M3/M4.
   - В настройках приложения можно включить вывод температуры прямо в верхнюю строку меню macOS: `[ ⊘ Выкл ]`, `[ CPU ]`, `[ GPU ]`, `[ CPU + GPU ]`.

3. **Фоновый режим работы (Background Agent)**:
   - В `Info.plist` установлен флаг `LSUIElement = true`: приложение работает без иконки в Dock и не мешает при переключении окон через `Cmd + Tab`.
   - Флаг `NSSupportsAutomaticTermination = false` защищает от непредвиденной выгрузки системой.
   - Подписка на `NSWorkspace.didWakeNotification` мгновенно актуализирует данные при выходе Mac из сна.

4. **Два вида виджетов**:
   - **Интерактивный плавающий HUD-виджет (`DesktopWidgetView`)**: Включается в настройках программы, свободно перемещается, поддерживает закрепление поверх всех окон (`pin`), кнопки безопасного извлечения дисков, очистку корзины и открытие системных настроек.
   - **Системный виджет macOS (`DiskSpaceWidgetExtension`)**: Добавляется через «Изменить виджеты...» на рабочий стол или в Центр уведомлений (размеры Small, Medium, Large).

5. **Безопасное извлечение накопителей и открытие в Finder**:
   - Интеграция с `NSWorkspace.shared.unmountAndEjectDevice(at:)` с моментальным локальным и системным обновлением списка.
   - Кнопка **«Извлечь все»** в разделе внешних дисков (появляется при 2+ извлекаемых томах) с отчётом о результатах.
   - Нажатие на строку диска или шкалу в popover и HUD-виджете открывает его в Finder.

6. **Быстрые действия и размер Корзины**:
   - `TrashSizeService` асинхронно измеряет `~/.Trash`: кнопка отображает размер (`Корзина • 4 ГБ`), гасится при пустой корзине (`Корзина пуста`) и остаётся доступной без размера при ограничениях доступа macOS (TCC).
   - Очистка Корзины через фоновый мост Finder AppleScript.
   - Переход в системный раздел «Управление хранилищем» (`x-apple.systempreferences:com.apple.settings.Storage`).

7. **Автозапуск через `SMAppService`**:
   - Нативная регистрация в списке объектов входа macOS 13+ без legacy-демонов.

8. **Системные уведомления (`UserNotifications`)**:
   - Опциональный переключатель **«Уведомления о месте и нагреве»** в настройках (⚙️) с запросом разрешения при включении.
   - Логика `AlertEvaluator` защищает от спама: диски «только чтение» (DMG) игнорируются, уведомления о месте приходят при `≤15%` и эскалации до `≤5%` (кулдаун 30 мин), о нагреве — при длительном `≥82°C` (3 замера подряд, кулдаун 15 мин, гистерезис сброса ниже `75°C`).

---

## 🚀 Сборка и запуск

### Требования
- **macOS 14.0+** (Sonoma, Sequoia или новее)
- **Xcode 15+** (Swift 5.9+)

### Сборка готового бандла приложения (.app)
```bash
./build_app.sh
```
Готовое приложение и архив появятся в корне проекта:
- `DiskSpaceMonitor.app`
- `DiskSpaceMonitor.zip`

Для установки перетащите `DiskSpaceMonitor.app` в папку «Программы» (`/Applications`) и запустите его.

> При обновлении уже запущенной версии сначала завершите старый процесс и сбросьте кэш виджетов:
> ```bash
> killall DiskSpaceMonitor DiskSpaceWidgetExtension chronod 2>/dev/null || true
> rm -rf /Applications/DiskSpaceMonitor.app
> cp -R DiskSpaceMonitor.app /Applications/
> open /Applications/DiskSpaceMonitor.app
> ```

### Запуск тестов
```bash
swift test
```

## 🔐 Безопасность и документация
- [SECURITY.md](./SECURITY.md) — описание всех системных прав (`AppleSMC`, `~/.Trash`, `UserNotifications`).
- [CONTRIBUTING.md](./CONTRIBUTING.md) — инструкция по локальной подписи и внесению изменений.
- [CHANGELOG.md](./CHANGELOG.md) — история версий.
- [LICENSE](./LICENSE) — лицензия MIT.
