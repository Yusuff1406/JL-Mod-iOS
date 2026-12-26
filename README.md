# JL-Mod для iOS

Неофициальный порт эмулятора Java-игр [JL-Mod](https://github.com/woesss/JL-Mod) на iPhone и iPad (iOS 15 и новее). JIT и джейлбрейк не нужны.

## Что умеет

- 2D-игры MIDP 2.0, игровой API, фирменные API Nokia, Siemens, Samsung, Motorola, Sony Ericsson, Vodafone и других
- 3D: Mascot Capsule v3 и M3G (JSR-184), с повышенной чёткостью до 4×
- Звук: MIDI через Sonivox или свой банк SF2/DLS, WAV, MP3, AMR, тоны
- Настройки JL-Mod для каждой игры, профили, импорт `config.json` из JL-Mod
- Клавиатуры JL-Mod, редактор своей раскладки, геймпады, обычная клавиатура
- Фильтры: сглаживание, чёткие пиксели, ЖК, ЭЛТ, Scale2x
- Папка приложения видна в «Файлах»: игры, сохранения (`data`), банки (`soundbanks`), фоны (`skins`)

Сохранения лежат в том же формате, что и в JL-Mod: содержимое папки `data/<игра>` можно переносить между телефонами.

## Установка

Скачай [JL-Mod.ipa](https://github.com/Yusuff1406/JL-Mod-iOS/raw/builds/JL-Mod.ipa) и подпиши его в Feather, AltStore, SideStore или другой программе. Файл не подписан.

## Как устроено

| Папка | Что внутри |
| --- | --- |
| `ios` | оболочка на Swift, проект XcodeGen |
| `java/src` | библиотека J2ME поверх miniJVM |
| `java/rt` | библиотека классов miniJVM |
| `native` | виртуальная машина, 2D, 3D и звук на C |
| `host` | запуск движка на Linux без экрана и тесты |

Сборка: `java/build.sh`, затем `cd ios && xcodegen && xcodebuild -scheme JLMod`.
Тесты движка: `make -C host && host/tests/run.sh GfxTest`.

## Лицензии

Код порта, как и JL-Mod, под Apache License 2.0. Составные части и их лицензии перечислены в `ios/Resources/Licences.txt`.
