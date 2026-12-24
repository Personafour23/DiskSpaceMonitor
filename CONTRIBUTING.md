# Руководство для контрибьюторов

Спасибо за интерес к развитию **DiskSpaceMonitor**!

## Требования

- **macOS 14.0+** (Sonoma, Sequoia или новее)
- **Xcode 15+** с поддержкой Swift 5.9+

## Локальная сборка и подпись

По умолчанию проект настроен на локальную ad-hoc подпись (`Sign to Run Locally`, `CODE_SIGN_IDENTITY = "-"`), поэтому сертификат Apple Developer не требуется.

Если вы хотите подписать приложение собственным сертификатом:
1. Откройте `DiskSpaceMonitor.xcodeproj` в Xcode.
2. Для таргетов `DiskSpaceMonitor` и `DiskSpaceWidgetExtension` укажите свою **Team** и уникальный **Bundle Identifier**.
3. При смене идентификатора обновите имя кэш-файла температур в `Sources/DiskMonitorCore/Services/HardwareThermalService.swift` и `DiskSpaceWidgetExtension.entitlements`.

## Сборка из командной строки

```bash
./build_app.sh
```

## Запуск тестов

```bash
swift test
```

## Правила изменений

- Бизнес-логику, модели и сервисы размещайте в `Sources/DiskMonitorCore` (без привязки к SwiftUI).
- UI-компоненты изолируйте в `Sources/DiskSpaceMonitor` и `Sources/DiskSpaceWidgetExtension`.
- При добавлении новых `.swift` файлов не забудьте зарегистрировать их в `DiskSpaceMonitor.xcodeproj`.
- Для новых модулей логики добавляйте юнит-тесты в `Tests/DiskMonitorCoreTests`.
- Перед открытием Pull Request убедитесь, что проходят и `./build_app.sh`, и `swift test`.
