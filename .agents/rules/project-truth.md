---
trigger: always_on
description: "AC-IR-Remote's actual stack and infrastructure. Overrides any portable rule that contradicts it."
---

# Project Truth — AC-IR-Remote

**Precedence: this file overrides any portable rule that contradicts it.** The vendored rules in
`.agents/rules/` are portable across projects, so some of them will describe stacks this
repository does not have. Where they disagree with the facts below, these facts win.

Every claim here must be **checked against the repository**, never assumed.
`.agents/bin/check-index.mjs` keeps the rule *structure* honest; nothing keeps a *fact* honest
except re-checking it — so re-check before adding a row, and delete a row the moment it stops
being true.

## Stack

Verified against `pubspec.yaml`, `analysis_options.yaml`, `android/app/build.gradle`, and `packages/in_app_purchase_android/android/build.gradle`.

| Fact | Implication for the rules |
| :--- | :--- |
| Dart SDK `^3.6.0`, Flutter (`flutter_lints: ^5.0.0`), no codegen (`build_runner` not installed) | Follow `dart-flutter.md`; do not suggest `build_runner`, `freezed`, or `json_serializable` unless asked |
| State management: `ChangeNotifier` + `ListenableBuilder` + `StatefulWidget` (`setState`) | Do not introduce Riverpod, Bloc, or Provider |
| **Test runner**: `flutter test` (`package:flutter_test`); no PHP/JS/Python test runners | Use `flutter test` and `dart analyze lib test` |
| Persistence: `shared_preferences: ^2.5.3` + bundled JSON asset `assets/all_remotes.json` (~2.1 MB); no SQL database or backend server | Database/ORM/N+1/migration rules in portable files do not apply here |
| Monetization: `google_mobile_ads: ^6.0.0` (gated by `MonetizationService.kAdsEnabled = false`), `in_app_purchase: ^3.2.3` with local override `packages/in_app_purchase_android` (Play Billing `8.0.0`) | Keep `packages/in_app_purchase_android/` tracked in git; handle Play Billing stream updates asynchronously |
| Android build: `minSdk 24`, `compileSdk`/`targetSdk 36`, Java/Kotlin `17`, native IR via `ConsumerIrManager` | Enforce even-length pulse arrays and positive frequencies at the `MethodChannel` boundary |

## What this codebase actually contains

Verified by directory listing, not by convention.

| Area | Contents |
| :--- | :--- |
| Models / entities | `lib/models/remote_model.dart` (`AcBrand`, `AcMode`, `AcSwing`, `IrSignal`, `AcDeviceState`, `RemoteData`) |
| Domain layer (services, actions) | `lib/services/ir_service.dart`, `lib/services/monetization_service.dart`, `lib/services/remote_repository.dart`, `lib/services/protocols/` (`ac_ir_encoder.dart`, `protocol_registry.dart`, `panasonic_protocol.dart`, and all other brand encoders) |
| Localization | `lib/l10n/app_localizations.dart` (`AppLanguage`, `AppLocaleController`, `AppStrings` for `zh` / `ms` / `en`) |
| Entry points (app & native) | `lib/main.dart`, `android/app/src/main/kotlin/com/xxjsxx/acremote/MainActivity.kt` (`MethodChannel('com.xxjsxx.acremote/ir')`) |
| Policies / authorization | None (offline Android utility app; Play Billing entitlement only) |
| Jobs / workers | None (`Isolate.run` used for large bundled JSON decoding on non-web) |
| Frontend (UI) | `lib/ui/remote_screen.dart`, `lib/ui/brand_picker_sheet.dart`, `lib/ui/auto_match_dialog.dart`, `lib/ui/upgrade_pro_dialog.dart` |
| Tests, and what they already cover | `test/widget_test.dart` (models, protocol checksums & boundaries, `AppStrings` & search, `RemoteRepository`, `BrandPickerSheet` widget test) |
| Assets | `assets/all_remotes.json` (~2.11 MB Panasonic fallback Pronto library), `assets/app_icon.png` |
| Vendored override | `packages/in_app_purchase_android/` (Play Billing `8.0.0`, `compileSdk 36`, Java 17) |

## Provenance

The vendored rules under `.agents/rules/` were generalised across several projects. Where one of
them describes a capability this repository does not have, record it above rather than deleting
the rule — the base is shared, and another project may need exactly that rule.

## How to extend this file

Add a row whenever a portable rule is found to contradict live code. **Verify the claim against
the repository first**: a fact recorded here that is no longer true is worse than no row, because
everything after it inherits its credibility.

If a rule you added here turns out to be true of *every* project rather than just this one, it
belongs in the base, not here — see the promotion gate in the `agent-rules` README.
