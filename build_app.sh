#!/bin/bash
set -e

echo "🔨 Сборка релизной версии DiskSpaceMonitor и WidgetKit..."
rm -rf .build/DerivedData/Build/Products/Release

# Сборка через Xcode
xcodebuild build \
    -project DiskSpaceMonitor.xcodeproj \
    -scheme DiskSpaceMonitor \
    -configuration Release \
    -destination 'platform=macOS' \
    -derivedDataPath .build/DerivedData \
    CODE_SIGN_IDENTITY="-" \
    QUIET=YES

echo "📦 Копирование готового приложения в корень проекта..."
rm -rf DiskSpaceMonitor.app
cp -R .build/DerivedData/Build/Products/Release/DiskSpaceMonitor.app ./DiskSpaceMonitor.app

echo "🗜️ Создание архива DiskSpaceMonitor.zip для переноса и установки..."
rm -f DiskSpaceMonitor.zip
ditto -c -k --sequesterRsrc --keepParent DiskSpaceMonitor.app DiskSpaceMonitor.zip

echo "✅ Готово!"
echo "📍 Приложение: $(pwd)/DiskSpaceMonitor.app"
echo "📍 Архив:     $(pwd)/DiskSpaceMonitor.zip"
echo ""
echo "Для установки перетащите DiskSpaceMonitor.app в папку «Программы» (/Applications)."
