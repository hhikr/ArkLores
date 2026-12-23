import 'dart:convert';
import 'dart:io';

import 'package:arklores/core/update/app_update.dart';
import 'package:arklores/core/update/app_update_provider.dart';
import 'package:arklores/features/settings/settings_service.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/app_update_fixture.dart';
import '../../support/temp_dir.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('update prompts default on and settings persist', () async {
    final settings = SettingsService();
    expect(await settings.loadAutoUpdateCheck(), isTrue);
    expect(await settings.loadLastUpdateCheck(), isNull);
    await settings.saveAutoUpdateCheck(false);
    expect(await SettingsService().loadAutoUpdateCheck(), isFalse);
    await settings.saveAutoUpdateCheck(true);
    expect(await SettingsService().loadAutoUpdateCheck(), isTrue);
  });

  test('startup checks never download and count failures towards 24-hour limit',
      () async {
    final settings = SettingsService();
    var requests = 0;
    final updater = AppUpdater(
      checkRetryDelay: Duration.zero,
      client: () => MockClient((request) async {
        if (request.url.host == 'api.github.com') {
          requests++;
          return http.Response('rate limited', 403);
        }
        return http.Response('unavailable', 503);
      }),
    );
    AppUpdateNotifier create() => AppUpdateNotifier(
          updater: updater,
          installer: AppInstaller(enabled: false),
          settings: settings,
          currentVersion: '0.20.0',
        );
    final now = DateTime.utc(2026, 10, 26);
    final first = create();
    addTearDown(first.dispose);
    await first.autoCheck(enabled: false, now: now);
    expect(requests, 0);
    await first.autoCheck(enabled: true, now: now);
    expect(first.state.phase, AppUpdatePhase.failed);
    expect(requests, 1);
    final second = create();
    addTearDown(second.dispose);
    await second.autoCheck(
      enabled: true,
      now: now.add(const Duration(hours: 23)),
    );
    expect(requests, 1);
    await second.autoCheck(
      enabled: true,
      now: now.add(const Duration(hours: 24)),
    );
    expect(requests, 2);
  });

  test('verified APK waits for permission then installs once on resume',
      () async {
    final dir = await Directory.systemTemp.createTemp('update_provider_');
    addTearDown(() => deleteTempDir(dir));
    const channel = MethodChannel('test/app_update');
    var allowed = false;
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'canInstall') return allowed;
      if (call.method == 'install') {
        expect(
          File((call.arguments as Map)['path'] as String).existsSync(),
          isTrue,
        );
      }
      return null;
    });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final bytes = utf8.encode('APK');
    final notifier = AppUpdateNotifier(
      currentVersion: '0.20.0',
      settings: SettingsService(),
      installer: AppInstaller(channel: channel, enabled: true),
      updater: AppUpdater(
        cacheDirectory: () async => dir,
        client: () => MockClient((request) async {
          if (request.url.host == 'api.github.com') {
            return http.Response(
              jsonEncode([appReleaseJson('0.21.0')]),
              200,
            );
          }
          if (request.url.path.endsWith('.sha256')) {
            return http.Response(sha256.convert(bytes).toString(), 200);
          }
          return http.Response.bytes(bytes, 200);
        }),
      ),
    );
    addTearDown(notifier.dispose);
    await notifier.check();
    expect(notifier.state.phase, AppUpdatePhase.available);
    expect(calls, isEmpty);
    await notifier.downloadAndInstall('test');
    expect(notifier.state.phase, AppUpdatePhase.needsPermission);
    expect(calls, isNot(contains('install')));
    await notifier.openInstallSettings();
    expect(calls, contains('openInstallSettings'));
    await notifier.onResumed();
    expect(notifier.state.phase, AppUpdatePhase.needsPermission);
    allowed = true;
    await Future.wait([notifier.onResumed(), notifier.onResumed()]);
    expect(notifier.state.phase, AppUpdatePhase.ready);
    expect(calls.where((c) => c == 'install'), hasLength(1));
    await notifier.onResumed();
    expect(calls.where((c) => c == 'install'), hasLength(1));
    expect(
      await SettingsService().loadInstalledReleaseSha('0.21.0'),
      sha256.convert(bytes).toString(),
    );
  });

  test('detects same-version update by build number and by buildless SHA change',
      () async {
    final settings = SettingsService();
    final oldSha = '1' * 64;
    final newSha = '2' * 64;
    await settings.saveInstalledReleaseSha('1.2.0', oldSha);

    // 1) Same version with higher build number.
    final byBuild = AppUpdateNotifier(
      currentVersion: '1.2.0',
      currentBuild: 54,
      settings: settings,
      installer: AppInstaller(enabled: false),
      updater: AppUpdater(
        client: () => MockClient(
          (_) async => http.Response(
            jsonEncode([
              {
                ...appReleaseJson('1.2.0'),
                'body': 'Hotfix\n<!-- arklores-build: 55 -->',
              },
            ]),
            200,
          ),
        ),
      ),
    );
    addTearDown(byBuild.dispose);
    final foundBuild = await byBuild.check();
    expect(foundBuild?.build, 55);
    expect(byBuild.state.phase, AppUpdatePhase.available);

    // 2) Same version without build number, detected via changed SHA-256.
    final bySha = AppUpdateNotifier(
      currentVersion: '1.2.0',
      currentBuild: 54,
      settings: settings,
      installer: AppInstaller(enabled: false),
      updater: AppUpdater(
        client: () => MockClient((request) async {
          if (request.url.host == 'api.github.com') {
            return http.Response(jsonEncode([appReleaseJson('1.2.0')]), 200);
          }
          return http.Response('$newSha  ArkLores-1.2.0.apk\n', 200);
        }),
      ),
    );
    addTearDown(bySha.dispose);
    final foundSha = await bySha.check();
    expect(foundSha?.versionName, '1.2.0');
    expect(bySha.state.phase, AppUpdatePhase.available);
  });
}
