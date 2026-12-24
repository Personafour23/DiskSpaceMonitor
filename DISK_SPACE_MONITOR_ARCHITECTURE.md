---
title: "DiskSpaceMonitor: Полное архитектурное руководство и разбор работы"
date: 2026-10-25
tags:
  - macos
  - swift
  - swiftui
  - architecture
  - liquid-glass
  - iokit
  - smc
  - widgetkit
aliases:
  - DiskSpaceMonitor Architecture
  - Архитектура DiskSpaceMonitor
---

# 🛸 DiskSpaceMonitor — Полная архитектура и разбор работы приложения

> [!NOTE]
> Данный документ составлен в формате технической документации уровня ведущих open-source проектов на GitHub (в стиле Kubernetes, Swift, Raycast, Ice). Он полностью адаптирован для **Obsidian** (поддерживает внутренние теги, подсветку синтаксиса, callouts и интерактивные диаграммы Mermaid).

---

## 📌 Оглавление

1. [Введение и концепция](#введение-и-концепция)
2. [Общая архитектурная схема (C4 / Mermaid)](#общая-архитектурная-схема)
3. [Слои приложения и модули](#слои-приложения-и-модули)
4. [Пошаговый разбор ключевых механизмов](#пошаговый-разбор-ключевых-механизмов)
   - 4.1 [Инициализация и фоновый агент (LSUIElement & Lifecycle)](#41-инициализация-и-фоновый-агент-lsuielement--lifecycle)
   - 4.2 [Дисковая подсистема: APFS, Purgeable и реактивный опрос](#42-дисковая-подсистема-apfs-purgeable-и-реактивный-опрос)
   - 4.3 [Низкоуровневый опрос сенсоров: Apple Silicon SMC & IOKit](#43-низкоуровневый-опрос-сенсоров-apple-silicon-smc--iokit)
   - 4.4 [Реактивное состояние (@MainActor ObservableObject)](#44-реактивное-состояние-mainactor-observableobject)
   - 4.5 [Интерфейс Liquid Glass (MenuBarExtra & HUD Panel)](#45-интерфейс-liquid-glass-menubarextra--hud-panel)
   - 4.6 [Системные виджеты Apple WidgetKit и обход песочницы](#46-системные-виджеты-apple-widgetkit-и-обход-песочницы)
   - 4.7 [Системные автоматизации (Извлечение, Корзина, Автозапуск)](#47-системные-автоматизации-извлечение-корзина-автозапуск)
   - 4.8 [Уведомления, размер Корзины и навигация по дискам](#48-уведомления-размер-корзины-и-навигация-по-дискам)
5. [Пайплайн сборки, подписи и упаковки](#пайплайн-сборки-подписи-и-упаковки)
6. [Таблица ключевых файлов и их назначение](#таблица-ключевых-файлов-и-их-назначение)

---

## 1. Введение и концепция

**DiskSpaceMonitor** — нативное легковесное системное утилитарное приложение для macOS 14.0+ (Sonoma, Sequoia и новее), созданное на базе **Swift 5.9+**, **SwiftUI**, **Combine** и **IOKit**.

### Ключевые требования и задачи:
- ⚡ **Нулевая нагрузка на CPU / RAM**: Отсутствие тяжелых фреймворков (Electron, Qt). Использование чистых системных API Apple.
- 🪟 **Liquid Glass UI**: Соответствие Human Interface Guidelines (HIG) с динамическим акриловым размытием (`.ultraThinMaterial`), контурным свечением и тактильной анимацией.
- 🔍 **Точность APFS**: Учет очищаемого дискового пространства (*Purgeable Space*), которое Finder скрывает или трактует двояко.
- 🌡️ **Прямое считывание температур CPU / GPU**: Работа с контроллером управления системой (*Apple SMC*) без необходимости в правах суперпользователя (`root`/`sudo`).
- 🔄 **Фоновый режим работы**: Полноценный фоновый агент (Agent App), не занимающий место в Dock и списке окон `Cmd + Tab`.

---

## 2. Общая архитектурная схема

Приложение спроектировано по принципам **Clean Architecture** и **Protocol-Oriented Programming (POP)**. Бизнес-логика, системный ввод-вывод и представление строго разделены.

```mermaid
flowchart TB
    subgraph Hardware_OS [" Аппаратный уровень и macOS Kernel "]
        SMC["AppleSMC (IOKit Kernel Driver)\nДатчики температуры Tp../Tg.."]
        VFS["APFS / HFS+ Virtual File System\nURLResourceKeys"]
        TrashFS["~/.Trash\n(User Trash Folder)"]
        NSWorkspaceNotif["NSWorkspace NotificationCenter\n(Mount, Unmount, Rename, Wake)"]
        UserNotif["UNUserNotificationCenter\n(macOS Banners & Sound)"]
        SMApp["SMAppService (macOS Login Items)"]
        FinderScript["AppleScript / Finder Bridge"]
    end

    subgraph CoreLayer [" 🧠 DiskMonitorCore (Framework) "]
        HWService["HardwareThermalService\n(SMC Communication, Cache)"]
        DiskService["SystemDiskMonitoringService\n(AsyncStream, URLResourceKey)"]
        TrashService["TrashSizeService\n(Async Size, TCC-safe)"]
        NotifMgr["SystemNotificationManager\n(AlertEvaluator + Delegate)"]
        LaunchMgr["LaunchAtLoginManager\n(SMAppService wrapper)"]
        Formatter["DiskSpaceFormatter\n(ByteCountFormatStyle)"]
        Models["Models:\nDiskVolume, VolumeCapacity,\nVolumeType, HardwareThermalMetrics"]
    end

    subgraph AppLayer [" 🖥️ DiskSpaceMonitor (Main App Target) "]
        ViewModel["DiskMonitorViewModel\n(@MainActor ObservableObject)"]
        AppLifecycle["DiskSpaceMonitorApp\n(MenuBarExtra + AppDelegate)"]
        PopView["MenuBarPopupView\n(Liquid Glass Popover)"]
        HUDWindow["DesktopWidgetWindowController\n(Floating NSPanel)"]
        HUDView["DesktopWidgetView\n(Interactive HUD Widget)"]
    end

    subgraph ExtensionLayer [" 📱 DiskSpaceWidgetExtension (WidgetKit Target) "]
        Timeline["DiskTimelineProvider\n(TimelineProvider)"]
        WidgetView["DiskWidgetViews\n(Small, Medium, Large)"]
        SharedCache["/tmp/com.rafael.DiskSpaceMonitor_thermal.json"]
    end

    %% Связи
    SMC --> HWService
    VFS --> DiskService
    TrashFS --> TrashService
    NSWorkspaceNotif --> DiskService
    NotifMgr --> UserNotif
    SMApp --> LaunchMgr
    FinderScript --> ViewModel

    HWService --> Models
    DiskService --> Models
    Models --> ViewModel
    TrashService --> ViewModel
    ViewModel --> NotifMgr

    ViewModel --> PopView
    ViewModel --> HUDView
    HUDWindow --> HUDView
    AppLifecycle --> ViewModel
    AppLifecycle --> HUDWindow

    HWService -. Запись кэша .-> SharedCache
    SharedCache -. Чтение резерва .-> Timeline
    HWService --> Timeline
    DiskService --> Timeline
    Timeline --> WidgetView
```

---

## 3. Слои приложения и модули

Проект разбит на два независимых таргета компиляции и один встроенный плагин-расширение:

```
DiskSpaceMonitor/
├── Sources/
│   ├── DiskMonitorCore/                  <-- Изолированное ядро (Domain & Infrastructure)
│   │   ├── Models/                       <-- Чистые неизменяемые модели (Sendable)
│   │   ├── Services/                     <-- Драйверы IOKit, файловой системы, автозапуска
│   │   └── Formatters/                   <-- Потокобезопасное форматирование байт и процентов
│   │
│   ├── DiskSpaceMonitor/                 <-- Основное приложение (UI, MenuBar, HUD)
│   │   ├── App/                          <-- Точка входа, AppDelegate, оконный менеджер HUD
│   │   ├── ViewModels/                   <-- Презентационная логика (@MainActor)
│   │   └── Views/                        <-- SwiftUI вью (Liquid Glass, StorageBar, Popover)
│   │
│   └── DiskSpaceWidgetExtension/         <-- Системный виджет macOS (WidgetKit)
│       ├── DiskSpaceWidget.swift         <-- Точка входа WidgetBundle
│       ├── DiskTimelineProvider.swift    <-- Генератор таймлайнов виджета
│       ├── DiskWidgetEntry.swift         <-- Снимок данных виджета
│       └── Views/DiskWidgetViews.swift   <-- Размеры Small (1x1), Medium (2x1), Large (2x2)
```

---

## 4. Пошаговый разбор ключевых механизмов

### 4.1. Инициализация и фоновый агент (LSUIElement & Lifecycle)

В macOS существует три типа приложений:
1. `regular` — стандартные окна с иконкой в Dock.
2. `accessory` — утилиты строки меню / агенты.
3. `prohibited` — демоны без UI.

Чтобы `DiskSpaceMonitor` работал бесшовно, применены две системные директивы:

#### В `Sources/DiskSpaceMonitor/Info.plist`:
```xml
<key>LSUIElement</key>
<true/>
<key>NSSupportsAutomaticTermination</key>
<false/>
```
- **`LSUIElement = true`**: Сообщает подсистеме LaunchServices, что приложение является *агентом пользовательского интерфейса*. Оно не создает иконку в Dock и не отображается в списке переключения по `Cmd + Tab`.
- **`NSSupportsAutomaticTermination = false`**: Запрещает системе выгружать приложение из ОЗУ, когда все всплывающие окна закрыты.

#### В `DiskSpaceMonitorApp.swift`:
```swift
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        WidgetCenter.shared.reloadAllTimelines()
        ...
    }
}
```
При запуске `NSApp.setActivationPolicy(.accessory)` окончательно закрепляет статус утилиты строки меню.

---

### 4.2. Дисковая подсистема: APFS, Purgeable и реактивный опрос

#### Проблема APFS: «Физическое» vs «Очищаемое» место
В файловой системе APFS свободное место делится на две категории:
1. `volumeAvailableCapacityKey` — физически не занятые блоки.
2. `volumeAvailableCapacityForImportantUsageKey` — реальное эффективное свободное место, доступное пользователю (включает системные кэши и локальные снапшоты Time Machine, которые macOS удалит автоматически при первой необходимости).

В `VolumeCapacity.swift` мы реализовали математику вычисления:
```swift
public var effectiveAvailableBytes: Int64 {
    max(availableBytes, importantUsageAvailableBytes)
}

public var purgeableBytes: Int64 {
    max(0, effectiveAvailableBytes - availableBytes)
}
```

#### Реактивные уведомления NSWorkspace
Вместо того чтобы постоянно в цикле терзать SSD/диск операциями ввода-вывода (что расходует батарею MacBook), `SystemDiskMonitoringService.swift` подписывается на системные события шины I/O:
```mermaid
sequenceDiagram
    participant User as Пользователь / Система
    participant Kernel as macOS Kernel / Diskarbitration
    participant NSWorkspace as NSWorkspace Notification Center
    participant Service as SystemDiskMonitoringService
    participant ViewModel as DiskMonitorViewModel
    participant UI as MenuBar & Widget

    User->>Kernel: Подключил флешку (USB-C)
    Kernel->>NSWorkspace: didMountNotification
    NSWorkspace->>Service: Push event в AsyncStream
    Service->>Service: Сканирование FileManager.mountedVolumeURLs
    Service-->>ViewModel: Новый массив [DiskVolume]
    ViewModel-->>UI: Анимация появления тома + Eject кнопка
```

---

### 4.3. Низкоуровневый опрос сенсоров: Apple Silicon SMC & IOKit

Одной из самых сложных инженерных задач было получение температуры процессора и видеоядра **без прав суперпользователя (root)**.

#### Что такое Apple SMC?
**SMC (System Management Controller)** — микроконтроллер, управляющий термодатчиками, кулерами и питанием Mac.
В чипах M1/M2/M3/M4 Apple SMC эмулируется прошивкой Apple Silicon. Доступ к нему осуществляется через драйвер ядра `AppleSMC` с помощью фреймворка `IOKit`.

#### Структура вызова `SMCParamStruct` (80 байт)
Для обмена данными с ядром через `IOConnectCallStructMethod` необходима точная структура параметров памяти C:
```swift
private struct SMCParamStruct {
    var key: UInt32 = 0
    var vers = SMCVersion()
    var pLimitData = SMCPLimitData()
    var keyInfo = SMCKeyInfoData()
    var padding: UInt16 = 0
    var result: UInt8 = 0
    var status: UInt8 = 0
    var data8: UInt8 = 0
    var data32: UInt32 = 0
    var bytes: (UInt8, UInt8, ... 32 байта) = (...)
}
```

#### Ключи датчиков Apple Silicon:
- **CPU (P-cores, E-cores)**: `Tp00`, `Tp04`, `Tp08`, `Tp0C`, `Tp0g`, `Tp0j`, `Tp0m`, `Tp0p`, `Tp0u`, `Tp0y`, `Tp1E`, `Tp1I`...
- **GPU (Графические кластеры)**: `Tg08`, `Tg0C`, `Tg0O`, `Tg0R`, `Tg0U`, `Tg0X`, `Tg0a`, `Tg0d`, `Tg0g`, `Tg0j`...

#### Декодирование типа данных `flt ` (IEEE 754 Single Precision Float):
В отличие от старых Intel Mac (где использовался формат с фиксированной точкой `sp78`), на процессорах Apple Silicon температура передается как 4-байтный float little-endian:
```swift
if dataType == "flt " && size == 4 {
    var f: Float = 0
    var byteArr = [b.0, b.1, b.2, b.3]
    memcpy(&f, &byteArr, 4)
    return Double(f) // Градусы Цельсия!
}
```

---

### 4.4. Реактивное состояние (@MainActor ObservableObject)

Класс `DiskMonitorViewModel` является единым источником правды (*Single Source of Truth*):

```swift
@MainActor
public final class DiskMonitorViewModel: ObservableObject {
    @Published public private(set) var volumes: [DiskVolume] = []
    @Published public private(set) var thermalMetrics: HardwareThermalMetrics = .unavailable
    @Published public private(set) var trashStatus: TrashStatus = .unknown
    @Published public var menuBarDisplayMode: MenuBarDisplayMode
    @Published public var menuBarThermalMode: MenuBarThermalMode
    @Published public var notificationsEnabled: Bool
    @Published public var isDesktopWidgetVisible: Bool
    @Published public var isWidgetAlwaysOnTop: Bool
    @Published public var isLaunchAtLogin: Bool
    ...
}
```

#### Защита потоков:
- Все обновления UI гарантированно происходят на главном потоке благодаря `@MainActor`.
- Фоновые задачи сбора метрик выполняются через легковесные `Task` (`Task.sleep(nanoseconds: 3_000_000_000)` — раз в 3 секунды), минимизируя расход аккумулятора.

---

### 4.5. Интерфейс Liquid Glass (MenuBarExtra & HUD Panel)

Интерфейс построен в стиле macOS Liquid Glass:

```
┌─────────────────────────────────────────────────────────────┐
│ 💾 Дисковое пространство              [⚙️]  [🔄]            │
│ 465 ГБ свободно суммарно                                    │
│                                                             │
│ [ 􀫥 CPU: 38°C ]  [ 􀛨 GPU: 35°C ]            [ 🟢 В норме ] │
├─────────────────────────────────────────────────────────────┤
│ [ 🗑️ Корзина • 4 ГБ ]         [ 􀤂 Хранилище ]              │
├─────────────────────────────────────────────────────────────┤
│ Память в строке меню:                                       │
│ ┌─────────────────────────────────────────────────────────┐ │
│ │  [ ⊘ Без всего ]      [ 💽 В ГБ ]        [ В % ]        │ │
│ └─────────────────────────────────────────────────────────┘ │
│ Температура в строке меню:                                  │
│ ┌─────────────────────────────────────────────────────────┐ │
│ │ [ ⊘ Выкл ]   [ 􀫥 CPU ]   [ 􀛨 GPU ]   [ 􀞥 CPU+GPU ]    │ │
│ └─────────────────────────────────────────────────────────┘ │
│ 􀋙 Уведомления о месте и нагреве                    [  🟢 ]  │
│ 􀆨 Запускать при старте системы                     [  🟢 ]  │
│ 􀍠 Виджет на рабочем столе                         [  🟢 ]  │
├─────────────────────────────────────────────────────────────┤
│ Macintosh HD (APFS)                              465 ГБ своб│
│ [████████████████████░░░░░░░░░░░░░░░░░░░░░░]                │
│ 994 ГБ всего • 47% свободно                                 │
└─────────────────────────────────────────────────────────────┘
```

#### Технологии Liquid Glass:
1. **Материал**: `.background(.ultraThinMaterial)` — аппаратное динамическое размытие подложки рабочего стола.
2. **Контурное свечение**: Внешняя обводка `stroke(Color.white.opacity(0.15), lineWidth: 0.5)` с градиентным бликом.
3. **Плавающий HUD (`DesktopWidgetPanel : NSPanel`)**:
   Особый тип панели macOS, который не перехватывает глобальный фокус ввода (`canBecomeKey = true`, `canBecomeMain = false`), что позволяет пользователю работать с документами, пока виджет висит на экране.

---

### 4.6. Системные виджеты Apple WidgetKit и обход песочницы

#### Архитектурное ограничение Apple:
Расширения WidgetKit (`DiskSpaceWidgetExtension.appex`) по умолчанию изолированы системной песочницей (`com.apple.security.app-sandbox = true`). В песочнице прямой доступ к вызовам IOKit `AppleSMC` блокируется ядром.

#### Решение (Двухуровневый мост данных):
1. **Разрешение в Entitlements**:
   В `DiskSpaceWidgetExtension.entitlements` добавлено специализированное исключение Apple:
   ```xml
   <key>com.apple.security.temporary-exception.iokit-user-client-class</key>
   <array>
       <string>AppleSMCClient</string>
   </array>
   <key>com.apple.security.temporary-exception.files.absolute-path.read-only</key>
   <array>
       <string>/tmp/com.rafael.DiskSpaceMonitor_thermal.json</string>
   </array>
   ```
2. **Атомарный кэш**:
   Основное приложение (работающее вне песочницы) каждые 3 секунды записывает свежий снимок температур в `/tmp/com.rafael.DiskSpaceMonitor_thermal.json`. Если расширение виджета не может достучаться до SMC напрямую, оно мгновенно считывает актуальные данные из кэша.

---

### 4.7. Системные автоматизации (Извлечение, Корзина, Автозапуск)

1. **Безопасное извлечение диска**:
   ```swift
   NSWorkspace.shared.unmountAndEjectDevice(at: volume.mountURL)
   ```
   Отмонтирует внешние накопители и DMG-образы с синхронизацией файловых буферов.
2. **Очистка корзины без терминальных паролей**:
   Использует нативный мост `NSAppleScript(source: "tell application \"Finder\" to empty trash")` в фоновом потоке, что вызывает стандартный системный диалог Finder без прав root.
3. **Переход в «Управление хранилищем»**:
   ```swift
   NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.settings.Storage")!)
   ```
   Мгновенно открывает панель настроек накопителей macOS Ventura/Sonoma/Sequoia.
4. **Автозапуск через `SMAppService`**:
   Современный API macOS 13+:
   ```swift
   try SMAppService.mainApp.register()
   ```
   Регистрирует приложение в списке «Объекты входа» macOS без использования устаревших Helper-демонов.

---

### 4.8. Уведомления, размер Корзины и навигация по дискам

1. **Уведомления с защитой от спама (`SystemNotificationManager` + `AlertEvaluator`)**:
   - Логика принятия решений вынесена в чистый тестируемый класс `AlertEvaluator` (отдельно от `UNUserNotificationCenter`, поэтому безопасно покрыта юнит-тестами в `AlertEvaluatorTests.swift`).
   - **Диски**: игнорируются тома «только чтение» (DMG-установщики); уведомление отправляется при падении ниже `15%`, повторно эскалируется при `≤5%`, с кулдауном 30 минут и сбросом при возврате к норме.
   - **Температура**: требуется 3 замера подряд `≥82°C` (~9 секунд), чтобы игнорировать короткие пики; кулдаун 15 минут и гистерезис сброса ниже `75°C`.
   - `AppDelegate` назначает `SystemNotificationManager.shared` делегатом `UNUserNotificationCenter`, чтобы баннеры отображались даже при активном меню-баре.
   - Проверка `isSupported` защищает от вызова `UNUserNotificationCenter.current()` вне `.app`-бандла (например, при запуске `swift test`).

2. **Асинхронный подсчёт размера Корзины (`TrashSizeService`)**:
   - В фоновой задаче `Task.detached(priority: .utility)` обходит `~/.Trash` и суммирует выделенный размер файлов (`totalFileAllocatedSizeKey` → `fileAllocatedSizeKey` → `fileSizeKey`).
   - Возвращает три состояния:
     - `.occupied(bytes)` — кнопка активна и показывает `Корзина • <объём>` (при пустых папках с `0` байт оставляет стандартную подпись).
     - `.empty` — кнопка приглушена и отключена (`Корзина пуста` / `Пусто`).
     - `.unknown` — при ограничении доступа macOS (TCC / Full Disk Access) кнопка остаётся активной с классической подписью `Очистить корзину`.

3. **Открытие томов в Finder и «Извлечь все»**:
   - В `VolumeRowView` и `DesktopWidgetView` строка диска и шкала обёрнуты в кнопки (`NSWorkspace.shared.open(volume.mountURL)`), а кнопка извлечения вынесена отдельно, чтобы клик по ней не открывал Finder.
   - В `DiskListView` при наличии 2 и более извлекаемых внешних томов появляется кнопка **«Извлечь все»** (`ejectAllExternalVolumes()`), которая по очереди извлекает все накопители и выводит сводку успешных и неудавшихся (например, занятых) томов.

---

## 5. Пайплайн сборки, подписи и упаковки

Скрипт [build_app.sh](./build_app.sh) автоматизирует полный цикл создания продакшн-версии приложения:

```mermaid
flowchart LR
    A["build_app.sh"] --> B["Очистка Products/Release"]
    B --> C["xcodebuild Release\n-scheme DiskSpaceMonitor"]
    C --> D["Компиляция DiskMonitorCore (arm64)"]
    D --> E["Компиляция DiskSpaceWidgetExtension.appex"]
    E --> F["Компиляция DiskSpaceMonitor.app"]
    F --> G["Локальная подпись CodeSign (Sign to Run Locally '-')"]
    G --> H["Копирование в корень:\nDiskSpaceMonitor.app"]
    H --> I["Упаковка в дистрибутив:\nDiskSpaceMonitor.zip"]
```

#### Команда запуска сборки:
```bash
./build_app.sh
```

---

## 6. Таблица ключевых файлов и их назначение

| Файл | Слой | Описание |
| :--- | :--- | :--- |
| **`HardwareThermalService.swift`** | Core | Считывание SMC-ключей Apple Silicon (`Tp..`, `Tg..`), декодирование `flt `, кэширование. |
| **`SystemDiskMonitoringService.swift`** | Core | Сканирование дисков через `FileManager`, расчет APFS, подписка на события `NSWorkspace`. |
| **`SystemNotificationManager.swift`** | Core | Уведомления macOS (`UserNotifications`), делегат баннеров и `AlertEvaluator` с кулдауном/гистерезисом. |
| **`TrashSizeService.swift`** | Core | Асинхронный расчёт размера `~/.Trash` с безопасной обработкой ограничений TCC. |
| **`LaunchAtLoginManager.swift`** | Core | Управление системной регистрацией автозапуска через `SMAppService`. |
| **`DiskSpaceFormatter.swift`** | Core | Форматирование байт и процентов с помощью Swift FormatStyle. |
| **`DiskMonitorViewModel.swift`** | Presentation | Реактивное состояние UI, обработка команд (open, eject, eject all, empty trash, notifications, preferences). |
| **`DiskSpaceMonitorApp.swift`** | App Entry | Точка входа SwiftUI, `MenuBarExtra`, настройка фонового агента и делегата уведомлений в `AppDelegate`. |
| **`MenuBarPopupView.swift`** | Views | Всплывающее окно меню-бара, переключатели памяти (`Без всего`, `В ГБ`, `В %`), температуры (`Выкл`, `CPU`, `GPU`, `CPU+GPU`), уведомлений и кнопка размера Корзины. |
| **`DiskListView.swift`** | Views | Список внутренних/внешних томов, открытие в Finder и кнопка **«Извлечь все»** (при 2+ дисках). |
| **`VolumeRowView.swift`** | Views | Строка тома с открытием в Finder по клику и отдельной кнопкой извлечения. |
| **`DesktopWidgetView.swift`** | Views | Интерактивный плавающий HUD-виджет: датчики, открытие в Finder, извлечение, размер Корзины и Хранилище. |
| **`DesktopWidgetWindowController.swift`** | App | Управление окном `NSPanel`, закрепление поверх окон, анимации появления/скрытия. |
| **`DiskTimelineProvider.swift`** | WidgetKit | Поставщик таймлайнов системного виджета macOS. |
| **`DiskWidgetViews.swift`** | WidgetKit | Отрисовка системных виджетов в размерах Small, Medium и Large. |
| **`DiskSpaceWidgetExtension.entitlements`**| Security | Разрешения песочницы для доступа к `AppleSMCClient` и кэшу. |
| **`AlertEvaluatorTests.swift`** | Tests | Юнит-тесты уведомлений: эскалация, игнор read-only томов, кулдауны и гистерезис температуры. |

---

> [!TIP]
> **Как открыть эту документацию в Obsidian:**
> 1. В приложении **Obsidian** выберите **«Open folder as vault»** (Открыть папку как хранилище).
> 2. Выберите корневую директорию репозитория `DiskSpaceMonitor`.
> 3. Заметка `DISK_SPACE_MONITOR_ARCHITECTURE.md` откроется со всеми интерактивными диаграммами, кодом и перекрёстными ссылками!
