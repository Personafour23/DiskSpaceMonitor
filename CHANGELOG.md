# Changelog

Все заметные изменения в **DiskSpaceMonitor** фиксируются в этом файле.

## [Unreleased]

### Добавлено
- **Системные уведомления (`SystemNotificationManager` + `AlertEvaluator`)**: баннеры macOS при малом свободном месте (`≤15%` и эскалация `≤5%`, игнор read-only/DMG томов, кулдаун 30 мин) и длительном нагреве CPU/GPU (`≥82°C`, 3 замера подряд, кулдаун 15 мин, гистерезис `<75°C`).
- **Размер Корзины (`TrashSizeService`)**: асинхронный подсчёт `~/.Trash` с отображением на кнопке (`Корзина • X ГБ`), отключением при пустой корзине и безопасным режимом при ограничениях TCC.
- **Открытие дисков в Finder и «Извлечь все»**: клик по строке диска или шкале в меню-баре и HUD-виджете открывает том в Finder; при 2+ внешних дисках появляется кнопка массового извлечения.
- **Выбор температуры CPU/GPU в строке меню (`MenuBarThermalMode`)**: режимы `Выкл`, `CPU`, `GPU`, `CPU+GPU` (`C:38° G:34°`), независимые от отображения памяти.
- **Фоновый агент**: `LSUIElement = true`, `NSSupportsAutomaticTermination = false`, старт опроса при запуске и мгновенное обновление после выхода из сна.
- **GitHub-инфраструктура**: `LICENSE`, `CONTRIBUTING.md`, `SECURITY.md`, шаблоны Issue/PR и CI-workflow (`swift test` + `xcodebuild`).
- Юнит-тесты `AlertEvaluatorTests` (всего 12 тестов в `DiskMonitorCoreTests`).

### Изменено
- Упрощена кнопка выбора процентов в настройках строки меню: `В %` без дублирующейся иконки.
- Очищен `DiskSpaceMonitor.xcodeproj` от привязки к персональному `DEVELOPMENT_TEAM`.
- Добавлен `exclude: ["Info.plist"]` в `Package.swift` для сборки без предупреждений.

## [1.0.0]

### Добавлено
- Мониторинг свободного, занятого и очищаемого места APFS (`VolumeCapacity`, `SystemDiskMonitoringService`).
- Прямое чтение температур CPU и GPU через Apple Silicon SMC (`HardwareThermalService`).
- Переключатель режима памяти в строке меню (`Без всего`, `В ГБ`, `В %`).
- Безопасное извлечение внешних томов, очистка Корзины, переход в «Управление хранилищем» и автозапуск (`SMAppService`).
- Плавающий интерактивный Liquid Glass HUD-виджет (`DesktopWidgetView`) и системный виджет macOS WidgetKit (`Small`, `Medium`, `Large`).
- Скрипт сборки и упаковки `build_app.sh` (`.app` и `.zip`).
