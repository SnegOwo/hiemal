import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/update/app_installer.dart';
import 'package:hiemal/update/update_check.dart';
import 'package:hiemal/update/update_dialog.dart';

const _release =
    'https://github.com/SnegOwo/hiemal/releases/latest/download/hiemal.apk';

class _FakeInstaller extends AppInstaller {
  bool allowed = true;
  bool asked = false;
  UpdateProblem? problem;
  final installed = <String>[];
  final bytes = Completer<void>();
  late void Function(double) progress;
  void Function(String)? status;

  @override
  Future<bool> canInstall() async => allowed;

  @override
  Future<void> askPermission() async => asked = true;

  @override
  void listen(void Function(String status)? onStatus) => status = onStatus;

  @override
  Future<File> download(AppUpdate update,
      {required void Function(double progress) onProgress,
      CancelToken? cancel}) async {
    progress = onProgress;
    await bytes.future;
    return File('hiemal.apk');
  }

  @override
  Future<void> install(File file, AppUpdate update) async {
    if (problem != null) throw problem!;
    installed.add(update.version);
  }
}

void main() {
  test('only installs from the project releases, over https', () {
    expect(isTrustedUpdateUrl(_release), isTrue);
    expect(isTrustedUpdateUrl('https://hiemal.vercel.app/a.apk'), isTrue);
    for (final bad in [
      'http://github.com/SnegOwo/hiemal/releases/a.apk',
      'https://github.com/someone/hiemal/releases/a.apk',
      'https://github.com.evil.test/SnegOwo/hiemal/releases/a.apk',
      'https://github.com@evil.test/SnegOwo/hiemal/releases/a.apk',
      'https://hiemal.vercel.app.evil.test/a.apk',
      'file:///sdcard/a.apk',
      '',
    ]) {
      expect(isTrustedUpdateUrl(bad), isFalse, reason: bad);
    }
  });

  test('reads the digest and ignores a malformed one', () {
    AppUpdate? parse(Object? sha) => AppUpdate.fromJson(
        {'version': '0.1.5', 'url': _release, 'sha256': sha});
    expect(parse('A' * 64)!.sha256, 'a' * 64);
    expect(parse('sha256:${'b' * 64}')!.sha256, 'b' * 64);
    expect(parse('nope')!.sha256, isNull);
    expect(parse(null)!.sha256, isNull);
  });

  testWidgets('never opens the installer for a file that fails the check',
      (tester) async {
    const channel = MethodChannel('test/update');
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      calls.add(call.method);
      return call.method == 'problemWith' ? 'other_signer' : null;
    });
    await expectLater(
      AppInstaller(channel: channel)
          .install(File('x'), const AppUpdate(version: '0.1.5', url: _release)),
      throwsA(isA<UpdateProblem>()),
    );
    expect(calls, ['problemWith']);
  });

  group('dialog', () {
    Future<(_FakeInstaller, Future<String?>)> open(WidgetTester tester) async {
      final installer = _FakeInstaller();
      final key = GlobalKey<NavigatorState>();
      await tester
          .pumpWidget(MaterialApp(navigatorKey: key, home: const Scaffold()));
      final result = showDialog<String>(
        context: key.currentContext!,
        builder: (_) => UpdateDialog(
          update: const AppUpdate(
              version: '0.1.5-alpha', url: _release, notes: 'new calendar'),
          installer: installer,
        ),
      );
      await tester.pumpAndSettle();
      return (installer, result);
    }

    testWidgets('downloads, then hands over to Android', (tester) async {
      final (installer, result) = await open(tester);
      expect(find.text('new calendar'), findsOneWidget);
      await tester.tap(find.text('Update now').first);
      await tester.pump();
      await tester.pump();
      installer.progress(.42);
      await tester.pumpAndSettle();
      expect(find.text('42%'), findsWidgets);

      installer.bytes.complete();
      await tester.pumpAndSettle();
      expect(installer.installed, ['0.1.5-alpha']);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(await result, 'installing');
    });

    testWidgets('continues by itself once Android allows it', (tester) async {
      final (installer, _) = await open(tester);
      installer.allowed = false;
      await tester.tap(find.text('Update now').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open settings').first);
      expect(installer.asked, isTrue);

      installer.allowed = true;
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      installer.bytes.complete();
      await tester.pumpAndSettle();
      expect(installer.installed, ['0.1.5-alpha']);
    });

    testWidgets('explains a problem and offers the browser', (tester) async {
      final (installer, result) = await open(tester);
      installer
        ..problem = const UpdateProblem('The download is damaged. Try again.')
        ..bytes.complete();
      await tester.tap(find.text('Update now').first);
      await tester.pumpAndSettle();
      expect(find.text('The download is damaged. Try again.'), findsOneWidget);
      await tester.tap(find.text('Download in the browser'));
      await tester.pumpAndSettle();
      expect(await result, 'open');
    });
  });
}
