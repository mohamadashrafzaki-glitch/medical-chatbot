# Mobile App — Open Items

## Type Safety
- [x] Repository methods return raw `Future<Map<String,dynamic>>` — migrate to typed DTOs per domain (auth, booking, lab, etc.); CONTEXT notes "room for OpenAPI codegen later" — evaluate `openapi-generator` against backend Swagger spec
- [x] No unit tests for BLoC layer (`auth_bloc.dart`, `locale_bloc.dart`, `theme_cubit.dart`) — add bloc_test coverage for all state transitions

## Integration Tests
- [x] Verify all 7 integration tests pass on `emulator-5554` with `--dart-define=SKIP_FCM=true` — newer tests (`clinical_workflow_test.dart`, `lab_results_test.dart`) were added but not tracked with last verified pass date
- [x] Add integration test for offline mode — disable network, trigger a cached route, verify `offline_cache_interceptor.dart` serves cached response
- [x] Add integration test for Socket.IO reconnect — verify `socket_service.dart` reconnects after simulated disconnect (cross-ref notifications tentacle)

## UI Gaps
- [x] Staff dashboard functional tabs — integration test covers page load only; add tab navigation and data assertion
- [x] Hospital dashboard bed/department views — load check only; add data rendering assertions
- [x] Dark mode integration test — app respects `ThemeMode.system`; test does not currently verify theme switches with OS preference change

## Architecture
- [x] `flutter_secure_storage` auto-login blocks manual login retest in dev — add a dev-only "Clear credentials" option in Settings page to speed up development iteration
- [x] `cache_database.dart` offline cache TTL — document expiry policy and verify stale-cache behavior when server is reachable again
- [x] Socket reconnect strategy in `socket_service.dart` — verify exponential backoff is implemented; document retry ceiling

## Build
- [x] Run `dart run flutter_launcher_icons && dart run flutter_native_splash:create` after any brand token change — tie this to a CI check so it cannot be forgotten
- [x] `flutter analyze` must remain "No issues found" — add as a required CI check before APK build
