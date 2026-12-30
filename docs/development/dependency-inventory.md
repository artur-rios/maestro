# Dependency inventory

**Audit date:** 2026-12-30

## Verified implementation

- Commit audited: `356c47f`, the head of `develop` on 2026-12-30.
- Versions: read from the manifests and the lock file at that commit
  (`pubspec.yaml`, `pubspec.lock`, `.fvmrc`, `.flutter-version`, `ci/*.sh`,
  `yggdrasil.yml`, `.github/workflows/*.yml` and
  `tooling/packaging/windows/install_inno_setup.ps1`).
- Latest stable: read on 2026-12-30 from the registry each row cites (the
  pub.dev package API, Flutter's release metadata, GitHub's releases and tags,
  the image registry's tag list, and Bifrost's release tags).
- Selected toolchain: Flutter 3.50.4 stable and its bundled Dart 3.14.4 SDK
- Local gates: none were run for this audit. No formatter, analyzer, test or
  build result is claimed here.
- CI: Jenkins ran the `analyze-test` and `linux-platform` checks on this commit
  and both passed.
- Pub graph: `pubspec.lock` was compared with pub.dev for each of its 145 hosted
  packages. 140 are at their latest stable release. One direct dependency,
  `sqlite3`, is one patch release behind a version published after the lock file
  was last resolved. Four transitive packages (`cross_file`, `equatable`,
  `material_color_utilities`, `test_api`) are below pub.dev's latest stable;
  each is held there by the constraint of a locked package or of the Flutter
  SDK, as the comparison table below shows. `pubspec.yaml` has no
  `dependency_overrides`.
- Publisher signing: not exercised by this audit. In the repository,
  `ci/release-finalize.sh` signs the update manifest and stops when either
  signing key is missing, and `tooling/release/verify_release.dart` fails when a
  signature or a public key is present and the signature cannot be verified.

## Toolchain

| Dependency | Current | Latest stable | Selected | Source | Reason |
| --- | --- | --- | --- | --- | --- |
| Flutter SDK | 3.50.4 | 3.50.4 | 3.50.4 | [Flutter Windows release metadata](https://storage.googleapis.com/flutter_infra_release/releases/releases_windows.json) | The current stable Flutter release is selected. |
| Dart SDK | 3.14.4 | 3.14.4 (bundled with Flutter 3.50.4) | 3.14.4 | [Flutter Windows release metadata](https://storage.googleapis.com/flutter_infra_release/releases/releases_windows.json) | Flutter 3.50.4 bundles this Dart SDK; keep the toolchain pair aligned. |

## Direct Dart packages

| Dependency | Current | Latest stable | Selected | Source | Reason |
| --- | --- | --- | --- | --- | --- |
| archive | 4.8.3 | 4.8.3 | 4.8.3 | [pub.dev 4.8.3](https://pub.dev/packages/archive/versions/4.8.3) | Current resolved version is latest stable. |
| bifrost_ui | git tag `0.3.0` | git tag `0.3.0` | git tag `0.3.0` (`45e50cdeee67678abdf545588bd1cffef9fc7630`) | [GitHub mirror, packages/bifrost_ui](https://github.com/artur-rios/bifrost/tree/0.3.0/packages/bifrost_ui) | The platform's design system (theme, tokens, fonts, shared widgets). A git dependency from the public mirror, which CI fetches without a credential; pinned to a release tag, whose commit `pubspec.lock` records. |
| crypto | 3.0.8 | 3.0.8 | 3.0.8 | [pub.dev 3.0.8](https://pub.dev/packages/crypto/versions/3.0.8) | Current resolved version is latest stable. |
| drift | 2.36.0 | 2.36.0 | 2.36.0 | [pub.dev 2.36.0](https://pub.dev/packages/drift/versions/2.36.0) | Current resolved version is latest stable. |
| drift_flutter | 0.3.1 | 0.3.1 | 0.3.1 | [pub.dev 0.3.1](https://pub.dev/packages/drift_flutter/versions/0.3.1) | Current resolved version is latest stable. |
| ffi | 2.2.0 | 2.2.0 | 2.2.0 | [pub.dev 2.2.0](https://pub.dev/packages/ffi/versions/2.2.0) | Current resolved version is latest stable. |
| file_selector | 1.1.0 | 1.1.0 | 1.1.0 | [pub.dev 1.1.0](https://pub.dev/packages/file_selector/versions/1.1.0) | Current resolved version is latest stable. |
| flutter | SDK 3.50.4 | SDK 3.50.4 | SDK 3.50.4 | [Flutter Windows release metadata](https://storage.googleapis.com/flutter_infra_release/releases/releases_windows.json) | Flutter SDK package; follows the selected Flutter SDK. |
| flutter_pty | 0.4.2 | 0.4.2 | 0.4.2 | [pub.dev 0.4.2](https://pub.dev/packages/flutter_pty/versions/0.4.2) | Current resolved version is latest stable. |
| flutter_riverpod | 3.5.0 | 3.5.0 | 3.5.0 | [pub.dev 3.5.0](https://pub.dev/packages/flutter_riverpod/versions/3.5.0) | Current resolved version is latest stable. |
| flutter_secure_storage | 11.2.0 | 11.2.0 | 11.2.0 | [pub.dev 11.2.0](https://pub.dev/packages/flutter_secure_storage/versions/11.2.0) | Current resolved version is latest stable. |
| http | 1.7.0 | 1.7.0 | 1.7.0 | [pub.dev 1.7.0](https://pub.dev/packages/http/versions/1.7.0) | Current resolved version is latest stable. |
| material_ui | 1.14.0 | 1.14.0 | 1.14.0 | [pub.dev 1.14.0](https://pub.dev/packages/material_ui/versions/1.14.0) | Current resolved version is latest stable. |
| path | 1.9.1 | 1.9.1 | 1.9.1 | [pub.dev 1.9.1](https://pub.dev/packages/path/versions/1.9.1) | Current resolved version is latest stable. |
| path_provider | 2.1.7 | 2.1.7 | 2.1.7 | [pub.dev 2.1.7](https://pub.dev/packages/path_provider/versions/2.1.7) | Current resolved version is latest stable. |
| sodium | 4.1.5+4 | 4.1.5+4 | 4.1.5+4 | [pub.dev 4.1.5+4](https://pub.dev/packages/sodium/versions/4.1.5+4) | Current resolved version is latest stable. |
| sqlite3 | 3.9.4 | 3.9.5 | 3.9.4 | [pub.dev 3.9.4](https://pub.dev/packages/sqlite3/versions/3.9.4), [pub.dev 3.9.5](https://pub.dev/packages/sqlite3/versions/3.9.5) | 3.9.5 was published on 2026-12-30 at 11:38 UTC, after `pubspec.lock` was last resolved (commit `eba0a1f`, 2026-12-30 05:22 UTC). `pubspec.yaml`'s `^3.9.1` admits it; nothing in the repository holds it back. |
| url_launcher | 6.3.3 | 6.3.3 | 6.3.3 | [pub.dev 6.3.3](https://pub.dev/packages/url_launcher/versions/6.3.3) | Current resolved version is latest stable. |
| uuid | 4.7.0 | 4.7.0 | 4.7.0 | [pub.dev 4.7.0](https://pub.dev/packages/uuid/versions/4.7.0) | Current resolved version is latest stable. |
| win32 | 6.4.0 | 6.4.0 | 6.4.0 | [pub.dev 6.4.0](https://pub.dev/packages/win32/versions/6.4.0) | Current resolved version is latest stable. |
| window_manager | 0.7.2 | 0.7.2 | 0.7.2 | [pub.dev 0.7.2](https://pub.dev/packages/window_manager/versions/0.7.2) | Current resolved version is latest stable. |
| xterm | 4.0.0 | 4.0.0 | 4.0.0 | [pub.dev 4.0.0](https://pub.dev/packages/xterm/versions/4.0.0) | Current resolved version is latest stable. |
| build_runner | 2.17.2 | 2.17.2 | 2.17.2 | [pub.dev 2.17.2](https://pub.dev/packages/build_runner/versions/2.17.2) | Current resolved version is latest stable. |
| drift_dev | 2.36.0 | 2.36.0 | 2.36.0 | [pub.dev 2.36.0](https://pub.dev/packages/drift_dev/versions/2.36.0) | Current resolved version is latest stable. |
| flutter_lints | 6.0.0 | 6.0.0 | 6.0.0 | [pub.dev 6.0.0](https://pub.dev/packages/flutter_lints/versions/6.0.0) | Current resolved version is latest stable. |
| flutter_test | SDK 3.50.4 | SDK 3.50.4 | SDK 3.50.4 | [Flutter Windows release metadata](https://storage.googleapis.com/flutter_infra_release/releases/releases_windows.json) | Flutter SDK package; follows the selected Flutter SDK. |
| integration_test | SDK 3.50.4 | SDK 3.50.4 | SDK 3.50.4 | [Flutter Windows release metadata](https://storage.googleapis.com/flutter_infra_release/releases/releases_windows.json) | Flutter SDK package; follows the selected Flutter SDK. |
| msix | 3.18.0 | 3.18.0 | 3.18.0 | [pub.dev 3.18.0](https://pub.dev/packages/msix/versions/3.18.0) | Current resolved version is latest stable. |
| yaml | 3.1.4 | 3.1.4 | 3.1.4 | [pub.dev 3.1.4](https://pub.dev/packages/yaml/versions/3.1.4) | Current resolved version is latest stable. |

## Resolved transitive Dart packages

`pubspec.lock` resolves the following complete transitive graph. `Current resolved` and `Selected stable resolved` are intentionally the same lockfile value. Hosted packages use [pub.dev](https://pub.dev) provenance. Flutter SDK packages are grouped only where their Flutter ownership and resolved `0.0.0` SDK version are explicit.

| Package | Current resolved | Selected stable resolved | Source / provenance | Reason |
| --- | --- | --- | --- | --- |
| _fe_analyzer_shared | 112.0.0 | 112.0.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| analyzer | 14.8.0 | 14.8.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| args | 2.7.0 | 2.7.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| async | 2.13.1 | 2.13.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| boolean_selector | 2.1.2 | 2.1.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| build | 5.0.0 | 5.0.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| build_config | 1.4.0 | 1.4.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| build_daemon | 4.1.7 | 4.1.7 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| built_collection | 6.0.0 | 6.0.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| built_value | 8.13.1 | 8.13.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| characters | 1.4.1 | 1.4.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| charcode | 1.4.0 | 1.4.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| checked_yaml | 2.0.4 | 2.0.4 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| cli_util | 0.6.2 | 0.6.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| clock | 1.1.3 | 1.1.3 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| cnativeapi | 0.6.4 | 0.6.4 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| code_assets | 2.2.0 | 2.2.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| collection | 1.19.1 | 1.19.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| console | 4.1.0 | 4.1.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| convert | 3.1.2 | 3.1.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| cross_file | 0.3.5+5 | 0.3.5+5 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| csslib | 1.0.2 | 1.0.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| cupertino_ui | 1.1.8 | 1.1.8 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| dart_style | 3.1.14 | 3.1.14 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| equatable | 2.1.0 | 2.1.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| fake_async | 1.3.3 | 1.3.3 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| ffi_leak_tracker | 0.1.2 | 0.1.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| file | 7.0.1 | 7.0.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| file_selector_android | 0.5.2+13 | 0.5.2+13 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| file_selector_ios | 0.5.3+7 | 0.5.3+7 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| file_selector_linux | 0.9.4+1 | 0.9.4+1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| file_selector_macos | 0.9.5+2 | 0.9.5+2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| file_selector_platform_interface | 2.7.0 | 2.7.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| file_selector_web | 0.9.5 | 0.9.5 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| file_selector_windows | 0.9.3+6 | 0.9.3+6 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| fixnum | 1.1.1 | 1.1.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| flutter_driver | Flutter SDK 3.50.4 (lockfile 0.0.0) | Flutter SDK 3.50.4 (lockfile 0.0.0) | Flutter SDK; pubspec.lock | Flutter-owned SDK package. |
| flutter_localizations | Flutter SDK 3.50.4 (lockfile 0.0.0) | Flutter SDK 3.50.4 (lockfile 0.0.0) | Flutter SDK; pubspec.lock | Flutter-owned SDK package. |
| flutter_secure_storage_darwin | 0.4.3 | 0.4.3 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| flutter_secure_storage_linux | 3.0.3 | 3.0.3 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| flutter_secure_storage_platform_interface | 2.1.1 | 2.1.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| flutter_secure_storage_web | 2.1.1 | 2.1.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| flutter_secure_storage_windows | 4.2.2 | 4.2.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| flutter_web_plugins | Flutter SDK 3.50.4 (lockfile 0.0.0) | Flutter SDK 3.50.4 (lockfile 0.0.0) | Flutter SDK; pubspec.lock | Flutter-owned SDK package. |
| freezed_annotation | 3.1.0 | 3.1.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| fuchsia_remote_debug_protocol | Flutter SDK 3.50.4 (lockfile 0.0.0) | Flutter SDK 3.50.4 (lockfile 0.0.0) | Flutter SDK; pubspec.lock | Flutter-owned SDK package. |
| get_it | 9.3.0 | 9.3.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| glob | 2.2.0 | 2.2.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| graphs | 2.3.2 | 2.3.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| hooks | 2.2.0 | 2.2.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| html | 0.15.8 | 0.15.8 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| http_multi_server | 3.2.3 | 3.2.3 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| http_parser | 4.1.3 | 4.1.3 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| image | 4.15.1 | 4.15.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| intl | 0.20.3 | 0.20.3 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| io | 1.1.0 | 1.1.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| jni | 1.3.0 | 1.3.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| jni_flutter | 1.1.1 | 1.1.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| jni_util | 1.0.1 | 1.0.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| json_annotation | 4.12.0 | 4.12.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| leak_tracker | 11.0.2 | 11.0.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| leak_tracker_flutter_testing | 3.0.10 | 3.0.10 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| leak_tracker_testing | 3.0.2 | 3.0.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| lints | 6.1.0 | 6.1.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| listen | 1.0.1 | 1.0.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| logging | 1.3.0 | 1.3.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| matcher | 0.12.20 | 0.12.20 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| material_color_utilities | 0.13.0 | 0.13.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| meta | 1.19.0 | 1.19.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| mime | 2.1.0 | 2.1.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| native_toolchain_c | 0.19.7 | 0.19.7 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| nativeapi | 0.6.4 | 0.6.4 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| nativeapi_flutter | 0.6.4 | 0.6.4 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| objective_c | 9.6.4 | 9.6.4 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| package_config | 3.0.0 | 3.0.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| path_provider_android | 2.3.2 | 2.3.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| path_provider_foundation | 2.6.1 | 2.6.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| path_provider_linux | 2.2.3 | 2.2.3 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| path_provider_platform_interface | 2.1.3 | 2.1.3 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| path_provider_windows | 2.3.1 | 2.3.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| platform | 3.2.0 | 3.2.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| plugin_platform_interface | 2.1.8 | 2.1.8 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| pool | 1.5.3 | 1.5.3 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| posix | 6.5.4 | 6.5.4 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| process | 5.0.6 | 5.0.6 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| pub_semver | 2.2.1 | 2.2.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| pubspec_parse | 1.7.0 | 1.7.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| quiver | 3.2.2 | 3.2.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| recase | 4.1.0 | 4.1.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| record_use | 1.1.1 | 1.1.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| riverpod | 3.5.0 | 3.5.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| shelf | 1.4.3 | 1.4.3 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| shelf_web_socket | 3.0.0 | 3.0.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| sky_engine | Flutter SDK 3.50.4 (lockfile 0.0.0) | Flutter SDK 3.50.4 (lockfile 0.0.0) | Flutter SDK; pubspec.lock | Flutter-owned SDK package. |
| source_gen | 4.3.1 | 4.3.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| source_span | 1.10.2 | 1.10.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| sqlcipher_flutter_libs | 0.7.0+eol | 0.7.0+eol | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| sqlite3_flutter_libs | 0.6.0+eol | 0.6.0+eol | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| sqlparser | 0.46.0 | 0.46.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| stack_trace | 1.12.2 | 1.12.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| state_notifier | 1.0.0 | 1.0.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| stream_channel | 2.1.4 | 2.1.4 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| stream_transform | 2.1.2 | 2.1.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| string_scanner | 1.4.1 | 1.4.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| sync_http | 0.3.2 | 0.3.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| term_glyph | 1.2.2 | 1.2.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| test_api | 0.7.14 | 0.7.14 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| typed_data | 1.4.0 | 1.4.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| url_launcher_android | 6.3.36 | 6.3.36 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| url_launcher_ios | 6.4.2 | 6.4.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| url_launcher_linux | 3.2.3 | 3.2.3 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| url_launcher_macos | 3.2.6 | 3.2.6 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| url_launcher_platform_interface | 2.3.2 | 2.3.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| url_launcher_web | 2.4.3 | 2.4.3 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| url_launcher_windows | 3.1.7 | 3.1.7 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| vector_math | 2.4.4 | 2.4.4 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| vm_service | 15.4.0 | 15.4.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| watcher | 1.2.1 | 1.2.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| web | 1.1.2 | 1.1.2 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| web_socket | 1.0.1 | 1.0.1 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| web_socket_channel | 3.0.3 | 3.0.3 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| webdriver | 3.2.0 | 3.2.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| xdg_directories | 1.1.0 | 1.1.0 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| yaml_edit | 2.2.4 | 2.2.4 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |
| zmodem | 0.0.6 | 0.0.6 | [pub.dev](https://pub.dev); pubspec.lock | Locked hosted transitive. |

### Lock file compared with pub.dev

`flutter pub outdated` was not run for this audit. Instead, every hosted package
in `pubspec.lock` was compared with the latest stable version pub.dev's package
API reports, and for each package that is behind, the constraints of the locked
packages that depend on it were read from pub.dev, and those of the Flutter SDK
packages from the Flutter 3.50.4 sources. Five packages are behind: one direct
dependency and four transitive packages. Maestro uses no `dependency_overrides`.

| Package | Kind | Current | Latest stable | Constraint found | Disposition |
| --- | --- | --- | --- | --- | --- |
| sqlite3 | direct | 3.9.4 | 3.9.5 | `pubspec.yaml` `^3.9.1`; drift 2.36.0 `^3.4.0`; drift_dev 2.36.0 and drift_flutter 0.3.1 `^3.0.0` | Not held back: 3.9.5 was published after the lock file was last resolved. |
| cross_file | transitive | 0.3.5+5 | 0.4.1 | file_selector_platform_interface 2.7.0 `^0.3.0`; file_selector_linux 0.9.4+1, file_selector_macos 0.9.5+2 and file_selector_windows 0.9.3+6 `^0.3.1` | Held below 0.4 by locked packages that are themselves at their latest stable. |
| equatable | transitive | 2.1.0 | 3.0.0 | xterm 4.0.0 `^2.0.3` | Held below 3.0 by a direct dependency that is itself at its latest stable. |
| material_color_utilities | transitive | 0.13.0 | 0.13.1 | Flutter 3.50.4's `flutter` package pins `0.13.0` ([packages/flutter/pubspec.yaml](https://github.com/flutter/flutter/blob/3.50.4/packages/flutter/pubspec.yaml)) | SDK-constrained transitive exception. |
| test_api | transitive | 0.7.14 | 0.7.16 | Flutter 3.50.4's `flutter_test` package pins `0.7.14` ([packages/flutter_test/pubspec.yaml](https://github.com/flutter/flutter/blob/3.50.4/packages/flutter_test/pubspec.yaml)) | SDK-constrained transitive exception. |

## CI container image

Every check and release step in `yggdrasil.yml` runs in the same image, pinned by tag and digest.

| Dependency | Current | Latest stable | Selected | Source | Reason |
| --- | --- | --- | --- | --- | --- |
| ghcr.io/cirruslabs/flutter | `3.44.0@sha256:46691e311715845de03a3ba4753a475476936805b29431b1f00f1816981033f8` | 3.44.0 | `3.44.0@sha256:46691e311715845de03a3ba4753a475476936805b29431b1f00f1816981033f8` | [ghcr.io/cirruslabs/flutter](https://github.com/cirruslabs/docker-images-flutter/pkgs/container/flutter) tag list | 3.44.0 is the newest version tag the registry lists, and the pinned digest is the one that tag resolves to. The image supplies Ubuntu 24.04 and the tools around the SDK; the checks do not run its Flutter 3.44.0, because `ci/flutter-env.sh` fetches Flutter 3.50.4 and verifies its checksum. |

## Ubuntu apt-get dependencies

All versions are intentionally unpinned: `ci/apt-packages.sh` installs them with `apt-get` inside the CI image, whose base is Ubuntu 24.04, from the current [Ubuntu 24.04 (Noble) stable repositories](https://packages.ubuntu.com/noble/). The script's `apt-get update` immediately precedes each installation, so a check selects the repository-provided stable package version at execution time. A package the image already has is left as it is.

| Package | Current / selected | Source / provenance | Reason |
| --- | --- | --- | --- |
| clang | Ubuntu 24.04 stable repository version | [Ubuntu Noble packages](https://packages.ubuntu.com/noble/) | CI build prerequisite; intentionally not hard-pinned. |
| cmake | Ubuntu 24.04 stable repository version | [Ubuntu Noble packages](https://packages.ubuntu.com/noble/) | CI build prerequisite; intentionally not hard-pinned. |
| ninja-build | Ubuntu 24.04 stable repository version | [Ubuntu Noble packages](https://packages.ubuntu.com/noble/) | CI build prerequisite; intentionally not hard-pinned. |
| pkg-config | Ubuntu 24.04 stable repository version | [Ubuntu Noble packages](https://packages.ubuntu.com/noble/) | CI build prerequisite; intentionally not hard-pinned. |
| libgtk-3-dev | Ubuntu 24.04 stable repository version | [Ubuntu Noble packages](https://packages.ubuntu.com/noble/) | CI build prerequisite; intentionally not hard-pinned. |
| libx11-dev | Ubuntu 24.04 stable repository version | [Ubuntu Noble packages](https://packages.ubuntu.com/noble/) | CI builds of window_manager's native library. |
| libxi-dev | Ubuntu 24.04 stable repository version | [Ubuntu Noble packages](https://packages.ubuntu.com/noble/) | CI builds of window_manager's native library. |
| libsecret-1-dev | Ubuntu 24.04 stable repository version | [Ubuntu Noble packages](https://packages.ubuntu.com/noble/) | CI test and build prerequisite; intentionally not hard-pinned. |
| libsqlite3-dev | Ubuntu 24.04 stable repository version | [Ubuntu Noble packages](https://packages.ubuntu.com/noble/) | CI test and build prerequisite; intentionally not hard-pinned. |
| libjsoncpp-dev | Ubuntu 24.04 stable repository version | [Ubuntu Noble packages](https://packages.ubuntu.com/noble/) | CI build prerequisite; intentionally not hard-pinned. |
| libayatana-appindicator3-dev | Ubuntu 24.04 stable repository version | [Ubuntu Noble packages](https://packages.ubuntu.com/noble/) | CI build prerequisite; intentionally not hard-pinned. |
| dbus-x11 | Ubuntu 24.04 stable repository version | [Ubuntu Noble packages](https://packages.ubuntu.com/noble/) | CI integration-test prerequisite; intentionally not hard-pinned. |
| gnome-keyring | Ubuntu 24.04 stable repository version | [Ubuntu Noble packages](https://packages.ubuntu.com/noble/) | CI integration-test prerequisite; intentionally not hard-pinned. |
| xvfb | Ubuntu 24.04 stable repository version | [Ubuntu Noble packages](https://packages.ubuntu.com/noble/) | CI integration-test prerequisite; intentionally not hard-pinned. |
| file | Ubuntu 24.04 stable repository version | [Ubuntu Noble packages](https://packages.ubuntu.com/noble/) | Required by appimagetool when packaging; intentionally not hard-pinned. |

## GitHub Actions and packaging tools

Both workflows (`ci.yml` and `release-windows.yml`) run on the `windows-2025` GitHub-hosted runner.

| Dependency | Current | Latest stable | Selected | Source | Reason |
| --- | --- | --- | --- | --- | --- |
| actions/checkout | `3d3c42e5aac5ba805825da76410c181273ba90b1` (v7.0.1) | v7.0.1 (v7) | `3d3c42e5aac5ba805825da76410c181273ba90b1` | [release](https://github.com/actions/checkout/releases/tag/v7.0.1), [v7 tag API](https://api.github.com/repos/actions/checkout/git/ref/tags/v7) | Current immutable revision is the commit of the latest stable release tag; the v7 major tag resolves to the same commit. |
| subosito/flutter-action | `65e5822761c45b7f5db6a348c78e39e77e3ff2dc` (v2) | v2.24.0 (v2) | `65e5822761c45b7f5db6a348c78e39e77e3ff2dc` | [release](https://github.com/subosito/flutter-action/releases/tag/v2.24.0), [v2 tag API](https://api.github.com/repos/subosito/flutter-action/git/ref/tags/v2) | Current immutable revision is the commit of the latest stable release tag; the v2 major tag resolves to the same commit. |
| actions/upload-artifact | `cf430e030ddbb5b0abf93d22962f4752f3646cd9` (v7.0.2) | v7.0.2 (v7) | `cf430e030ddbb5b0abf93d22962f4752f3646cd9` | [release](https://github.com/actions/upload-artifact/releases/tag/v7.0.2), [v7 tag API](https://api.github.com/repos/actions/upload-artifact/git/ref/tags/v7) | Current immutable revision is the commit of the latest stable release tag; the v7 major tag resolves to the same commit. |
| appimagetool x86_64 | 1.9.1 asset; SHA-256 `ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0` | 1.9.1 | 1.9.1 asset; SHA-256 `ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0` | [1.9.1 release asset](https://github.com/AppImage/appimagetool/releases/download/1.9.1/appimagetool-x86_64.AppImage) | Current packaging uses the immutable stable release asset and verifies its published digest. |
| PowerShell linux-x64 | 7.7.1 archive; SHA-256 `a65a8c81e51dbc4d4f492c737b0a0c635444107748bfb470b04819932dde79eb` | 7.7.1 | 7.7.1 archive; SHA-256 `a65a8c81e51dbc4d4f492c737b0a0c635444107748bfb470b04819932dde79eb` | [7.7.1 release](https://github.com/PowerShell/PowerShell/releases/tag/v7.7.1) | `ci/pwsh.sh` fetches it because the Windows packaging tests need `pwsh` and the CI image has none; the pinned digest is the release asset's published one. |
| Inno Setup | 6.7.1 installer; SHA-256 `4d11e8050b6185e0d49bd9e8cc661a7a59f44959a621d31d11033124c4e8a7b0` | 7.1.1 | 6.7.1 installer; SHA-256 `4d11e8050b6185e0d49bd9e8cc661a7a59f44959a621d31d11033124c4e8a7b0` | [6.7.1 release asset](https://github.com/jrsoftware/issrc/releases/download/is-6_7_1/innosetup-6.7.1.exe), [7.1.1 release](https://github.com/jrsoftware/issrc/releases/tag/is-7_1_1) | `tooling/packaging/windows/install_inno_setup.ps1` has pinned this installer and its published digest since 2026-08-11 (commit `acf351f`). Newer stable releases exist (6.7.4 on the 6.x line, 7.1.1 overall). The repository records no reason for staying on 6.7.1, and the script carries no `# renovate:` annotation. |

## Desktop artifacts recorded on 2026-08-05

This section is the record of the 2026-08-05 audit (commit `cb5161c`) and was
not re-verified on 2026-12-30: no artifact of the audited commit was
downloaded or checked. It does not describe the current package set, which
`ci/release-validate.sh` requires to be five files, these four and
`maestro-windows-x64-setup.exe`.

The four packages uploaded by CI run
[31044364973](https://github.com/artur-rios/maestro/actions/runs/31044364973)
were downloaded together and checked with
`tooling/release/verify_release.dart`. The verifier returned
`release-verification: passed` and `publisher-signing: unconfigured`.

| Artifact | Size (bytes) | SHA-256 |
| --- | ---: | --- |
| `maestro-linux-x64.AppImage` | 11,139,576 | `f5b35e73cafd80ae73ff08587bc96dee6158e741adcfad5d1a433a9af7457ece` |
| `maestro-linux-amd64.deb` | 9,112,000 | `d329a1655f03424864ec1bbd49ebfc91d0aba5e3d59505787847e43aa782989a` |
| `maestro-windows-x64.msix` | 15,621,593 | `2451b6c67e6d472e38d6a1316c3d3293085d75cae7b4eb6335f8be03aa9b631b` |
| `maestro-windows-x64.zip` | 13,623,893 | `4fdd46a1ea11f42d94069d7d93c6cb51a589fe8a84d55866e3c902736b694235` |

## Exceptions

No package is held by an override: `pubspec.yaml` has no `dependency_overrides`.

The `build_runner`, `drift_dev`, and `drift` exceptions recorded in the
2026-08-05 audit stay resolved. The lock file has `drift 2.36.0`, `drift_dev 2.36.0` and
`build_runner 2.17.2`, each the latest stable release. `pubspec.yaml` pins `drift`
and `drift_dev` to exact versions, and `renovate.json` updates `drift`,
`drift_dev` and `drift_flutter` in one pull request, because the code
`drift_dev` generates must match the `drift` runtime.

`sqlite3 3.9.4` is one patch release behind `3.9.5`, which was published on
2026-12-30 after the lock file was last resolved. It is not a deliberate pin.

`cross_file`, `equatable`, `material_color_utilities` and `test_api` are
transitive packages below their latest stable release; the comparison table
above names the constraint that holds each one.

Inno Setup is pinned at 6.7.1 while 7.1.1 is the latest stable release. The
repository records no reason for it.

`ci/analyze-test.sh` runs `dart run build_runner build` without
`--delete-conflicting-outputs`. `docs/development/uc-04-verification.md` records
`build_runner` reporting that flag as removed and ignored; that behaviour was
not re-checked in this audit.

AppImageTool's rolling `continuous` release is excluded from stable-release
selection in favor of the immutable 1.9.1 release asset, the newest versioned
release.
