import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/update/app_installer.dart';
import 'package:hiemal/update/update_dialog.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// Where the Android updater looks for the latest release.
///
/// The manifest is JSON: `{"version": "0.1.4-alpha", "url": "https://...",
/// "sha256": "...", "notes": "one or several lines"}`. `version` and `url` are
/// required. `sha256` is checked against the download, `notes` are shown.
const String updateManifestUrl =
    'https://hiemal.vercel.app/android/latest.json';

/// Public GitHub API fallback: the manifest is preferred, but the release
/// feed keeps manual checks working before the website deploy catches up.
const String updateReleaseApiUrl =
    'https://api.github.com/repos/SnegOwo/hiemal/releases/latest';

const String _notifiedVersionKey = 'update_notified_version_android';
const Duration _manifestTimeout = Duration(seconds: 8);

/// One release from the update manifest.
class AppUpdate {
  const AppUpdate({
    required this.version,
    required this.url,
    this.notes = '',
    this.sha256,
  });

  final String version;
  final String url;
  final String notes;

  /// Hex digest of the APK, when the source publishes one.
  final String? sha256;

  /// Returns null unless [json] carries non-empty `version` and `url`.
  static AppUpdate? fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    final url = json['url'];
    if (version is! String ||
        version.isEmpty ||
        url is! String ||
        url.isEmpty) {
      return null;
    }
    final notes = json['notes'];
    return AppUpdate(
      version: version,
      url: url,
      notes: notes is String ? notes : '',
      sha256: _digest(json['sha256']),
    );
  }
}

String? _digest(Object? value) {
  if (value is! String) return null;
  final hex = value.toLowerCase().replaceFirst('sha256:', '');
  return RegExp(r'^[0-9a-f]{64}$').hasMatch(hex) ? hex : null;
}

/// The app only ever installs from its own releases.
bool isTrustedUpdateUrl(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https' || uri.userInfo.isNotEmpty) {
    return false;
  }
  return uri.host == 'hiemal.vercel.app' ||
      (uri.host == 'github.com' &&
          uri.path.startsWith('/SnegOwo/hiemal/releases/'));
}

/// Fetches the update manifest, or null when it is unreachable or malformed.
Future<AppUpdate?> fetchAppUpdate({http.Client? client}) async {
  final httpClient = client ?? http.Client();
  try {
    try {
      final manifest = await _fetchManifest(httpClient);
      if (manifest != null) return manifest;
    } catch (_) {
      // Fall through to the public release feed.
    }
    try {
      return await _fetchLatestRelease(httpClient);
    } catch (_) {
      return null;
    }
  } finally {
    if (client == null) httpClient.close();
  }
}

Future<AppUpdate?> _fetchManifest(http.Client client) async {
  final response =
      await client.get(Uri.parse(updateManifestUrl)).timeout(_manifestTimeout);
  if (response.statusCode != 200) return null;
  final decoded = jsonDecode(response.body);
  if (decoded is! Map<String, dynamic>) return null;
  return AppUpdate.fromJson(decoded);
}

Future<AppUpdate?> _fetchLatestRelease(http.Client client) async {
  final response = await client
      .get(Uri.parse(updateReleaseApiUrl))
      .timeout(_manifestTimeout);
  if (response.statusCode != 200) return null;
  final decoded = jsonDecode(response.body);
  if (decoded is! Map<String, dynamic>) return null;
  final tag = decoded['tag_name'];
  final assets = decoded['assets'];
  if (tag is! String || tag.isEmpty || assets is! List) return null;
  String? url;
  String? sha256;
  for (final asset in assets) {
    if (asset is! Map) continue;
    final name = asset['name'];
    final candidate = asset['browser_download_url'];
    if (name is String &&
        name.toLowerCase().endsWith('.apk') &&
        candidate is String &&
        candidate.isNotEmpty) {
      url = candidate;
      sha256 = _digest(asset['digest']);
      break;
    }
  }
  if (url == null) return null;
  final version = tag.startsWith('v') ? tag.substring(1) : tag;
  final body = decoded['body'];
  return AppUpdate(
    version: version,
    url: url,
    notes: body is String ? body : '',
    sha256: sha256,
  );
}

/// Compares dotted numeric versions; a `-suffix` is ignored and missing
/// segments count as 0.
bool isNewerVersion(String latest, String current) {
  List<int> parts(String version) => version
      .split('-')
      .first
      .split('.')
      .map((part) => int.tryParse(part.trim()) ?? 0)
      .toList();

  final a = parts(latest);
  final b = parts(current);
  for (var i = 0; i < a.length || i < b.length; i++) {
    final x = i < a.length ? a[i] : 0;
    final y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

/// Checks the manifest and, when something newer is out, offers the download.
///
/// [manual] (from the About screen) always reports the outcome and always
/// shows the dialog; the background check stays quiet and shows the dialog
/// once per version.
Future<void> checkForUpdates(
  BuildContext context, {
  bool manual = false,
  http.Client? client,
}) async {
  final current = (await PackageInfo.fromPlatform()).version;
  final update = await fetchAppUpdate(client: client);
  if (!context.mounted) return;

  if (update == null) {
    if (manual) {
      _showSnack(context, "Couldn't check for updates.");
    }
    return;
  }

  if (!isNewerVersion(update.version, current)) {
    if (manual) {
      _showSnack(context, "You're up to date (v$current).");
    }
    return;
  }

  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return;
  if (!manual && prefs.getString(_notifiedVersionKey) == update.version) {
    return;
  }

  final result = await _showUpdateDialog(context, update);
  // An update that Android is installing may still be cancelled there.
  if (result != 'installing') {
    await prefs.setString(_notifiedVersionKey, update.version);
  }
  if (result == 'open') {
    await launchUrl(Uri.parse(update.url),
        mode: LaunchMode.externalApplication);
  }
}

void _showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));
}

Future<String?> _showUpdateDialog(BuildContext context, AppUpdate update) {
  return showGeneralDialog<String>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'update',
    barrierColor: Colors.black54,
    transitionDuration: HiemalMotion.large,
    pageBuilder: (context, _, __) => UpdateDialog(
      update: update,
      installer: Platform.isAndroid ? AppInstaller() : null,
    ),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.9, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Fires a quiet update check shortly after the app starts.
class UpdatePrompt extends StatefulWidget {
  const UpdatePrompt({super.key, required this.child, this.navigatorKey});

  final Widget child;
  final GlobalKey<NavigatorState>? navigatorKey;

  static const Duration delay = Duration(seconds: 15);

  @override
  State<UpdatePrompt> createState() => _UpdatePromptState();
}

class _UpdatePromptState extends State<UpdatePrompt> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(UpdatePrompt.delay, _check);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    if (!mounted) return;
    final ctx = widget.navigatorKey?.currentContext ?? context;
    await checkForUpdates(ctx);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
