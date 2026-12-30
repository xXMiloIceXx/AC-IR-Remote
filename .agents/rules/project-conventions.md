---
trigger: model_decision
description: "AC-IR-Remote's commands, layout and local conventions. Read before running tooling or changing structure."
---

# Project Conventions — AC-IR-Remote

**This file is project-owned.** It is not vendored and `rules-sync` never touches it. The portable
layers live in the vendored files beside it; this file holds only what is true of *this*
repository. Companion file: [`project-truth.md`](project-truth.md).

## Commands

```bash
# install dependencies
flutter pub get

# static analysis (fast, targets app code & tests)
dart analyze lib test

# tests
flutter test

# format check (reports only) / format (rewrites)
dart format --output=none --set-exit-if-changed lib test
dart format lib test

# release build (requires android/key.properties)
flutter build apk --release

# verify agent rules index & vendored lockfile
node .agents/bin/check-index.mjs
node .agents/bin/rules-sync.mjs check
```

## Layout

- `lib/main.dart` — app entry point, locale/repository/monetization bootstrap, theme setup.
- `lib/models/remote_model.dart` — brand/mode/swing enums, `IrSignal`, `AcDeviceState`, JSON data classes.
- `lib/l10n/app_localizations.dart` — `zh` / `ms` / `en` localization controller and `AppStrings`.
- `lib/services/` — `ir_service.dart` (MethodChannel wrapper), `remote_repository.dart` (state + prefs + Panasonic fallback), `monetization_service.dart` (AdMob + Play Billing).
- `lib/services/protocols/` — `ac_ir_encoder.dart`, `protocol_registry.dart`, `panasonic_protocol.dart` (Panasonic 19B/27B/32B encoders), and all other brand protocol encoders.
- `lib/ui/` — `remote_screen.dart`, `brand_picker_sheet.dart`, `auto_match_dialog.dart`, `upgrade_pro_dialog.dart`.
- `android/app/src/main/kotlin/com/xxjsxx/acremote/MainActivity.kt` — `ConsumerIrManager` native bridge.
- `packages/in_app_purchase_android/` — local dependency override required for Play Billing `8.0.0` / `compileSdk 36`.
- `test/widget_test.dart` — unit and widget tests.
- Directories mentioned by portable rules that do not exist: `resources/js/`, `app/Http/`, `database/`, `routes/`, `Policies/`, `Jobs/`.

## Local traps

- **`packages/in_app_purchase_android` must stay un-ignored in `.gitignore`.** A broad `packages/` ignore breaks `flutter pub get` on fresh clones because `pubspec.yaml` declares a path `dependency_overrides`.
- **Even-length raw IR patterns.** Realme UI / ColorOS `ConsumerIrManager.transmit` rejects odd-length pulse/space arrays. Always run raw arrays through `AcIrEncoder.ensureEvenPattern(...)` in Dart and validate even length in `MainActivity.kt`.
- **Keep uncustomized `customRoom` as `''`.** Never seed localized default room names into `AcDeviceState.customRoom` during `init()`; `''` lets `AppStrings.defaultRoom(brand)` adapt dynamically when switching between `zh`, `ms`, and `en`.
- **`in_app_purchase` `restorePurchases()` is stream-driven.** The returned `Future` completes before Google Play pushes restored items onto `purchaseStream`. Wait on the stream (via `Completer` with timeout) before reporting "no purchase found".
- **Offload `assets/all_remotes.json` decoding.** The file is ~2.1 MB; decode via `Isolate.run` on non-web platforms to keep the UI isolate responsive.

## Release gate

- [ ] `dart format --output=none --set-exit-if-changed lib test`
- [ ] `dart analyze lib test`
- [ ] `flutter test`
- [ ] `flutter build apk --release` (with real AdMob IDs when `kAdsEnabled = true` and valid `android/key.properties`)

## Working-tree discipline

The working tree may be shared with the user's own editor, so the checked-out branch can change
between turns. **Assert the branch in the same command that commits** — printing it is not enough.
