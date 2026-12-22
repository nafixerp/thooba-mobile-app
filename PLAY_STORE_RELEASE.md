# Thooba Gold - Play Store release

The Android application ID is `com.nafix.nafo` (the package name locked on the Play listing; the Kotlin
namespace stays `com.nafix.nafo`). Upload key: `android/app/thooba-upload-key.jks`.

## Signing

1. Copy `android/key.properties.example` to `android/key.properties`.
2. Put the existing Play Console upload-key file inside `android/app/`.
3. Fill in the four values in `key.properties`.

Do not create a different key for an existing Play listing. If the original
upload key is unavailable, use Play Console's upload-key reset process.

## Build and upload

```powershell
flutter clean
flutter pub get
flutter analyze
flutter test
flutter build appbundle --release
```

Upload `build/app/outputs/bundle/release/app-release.aab` to a Play Console
internal test track first. This build is version `1.0.1` (code `2`). Every
future upload must use a larger version code.

Store artwork is in `assets/store/`:

- `play_store_icon_512.png` - 512 x 512 app icon
- `feature_graphic_1024x500.png` - 1024 x 500 feature graphic

Before production rollout, confirm the Data safety form, privacy-policy URL,
content rating, app-access instructions, target countries, screenshots, and
release notes in Play Console.
