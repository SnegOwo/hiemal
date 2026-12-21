import 'dart:io';

import 'package:hiemal/api/credmal.dart';
import 'package:hiemal/cache/cachemanager.dart';
import 'package:hiemal/cache/dubinfomanager.dart';
import 'package:hiemal/constant.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/notifservice.dart';
import 'package:hiemal/screens/homescreen.dart';
import 'package:hiemal/screens/openscreen.dart';
import 'package:hiemal/theme/theme.dart';
import 'package:hiemal/api/account_sync.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/util/perf_mode.dart';
import 'package:hiemal/util/app_scroll_behavior.dart';
import 'package:hiemal/widgets/common/desktop_shortcuts.dart';
import 'package:hiemal/widgets/hiemal/star_prompt.dart';
import 'package:hiemal/util/error/error_reporting.dart';
import 'package:hiemal/util/pathutils.dart';
import 'package:hiemal/update/update_check.dart';
import 'package:hiemal/util/linux_desktop_helper.dart';
import 'package:hiemal/util/local_profile_service.dart';
import 'package:hiemal/util/streamutils.dart';
import 'package:hiemal/widgets/customfuture.dart';
import 'package:hiemal/util/frame_stats.dart';
import 'package:hiemal_api/hiemal_local_api.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_phoenix/flutter_phoenix.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Global UserData
late User user;
int androidSDKVersion = 0;
final int homeIndex = 0;
final int forumIndex = 1; // Used for phone navigation
final int socialIndex =
    1; // Used for tablet navigation (combines forums + clubs)
final int userIndex = 2;
final int exploreIndex = 3;
final int phoneProfileIndex = 4; // Used for phone navigation
final int searchIndex = 4; // Used for tablet navigation
final int bookmarksIndex = 5;
final int calendarIndex = 6;
final int profileIndex = 7;
final int settingsIndex = 8;
GlobalKey<ScaffoldMessengerState> messenger = GlobalKey();

/// Restores bundled env entries the override load did not set.
/// dotenv.load clears the whole env first and its parser is
/// first-wins, so a mergeWith map would beat the override file
/// instead of the other way round.
void restoreBundledEnvKeys(Map<String, String> bundled) {
  dotenv.env.addAll(Map<String, String>.fromEntries(
      bundled.entries.where((e) => !dotenv.env.containsKey(e.key))));
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    // Universal Log Config for Hiemal
    hiemalLogConfig.debugMode = kDebugMode;
    await dotenv.load(fileName: 'assets/n8TN5qDG22PAuP50Il', isOptional: true);
    // An own MAL app registration overrides the bundled public client id:
    // put MAL_CLIENT_ID (and MAL_CLIENT_SECRET only for a BYO `web` app)
    // into the gitignored assets/local/env.local. Absent file = bundled
    // public client, unchanged.
    try {
      final bundled = Map<String, String>.from(dotenv.env);
      await dotenv.load(
        fileName: 'assets/local/env.local',
        isOptional: true,
      );
      restoreBundledEnvKeys(bundled);
    } catch (_) {
      // Empty/unreadable override: load() cleared env before failing,
      // so restore the bundled values.
      await dotenv.load(
          fileName: 'assets/n8TN5qDG22PAuP50Il', isOptional: true);
    }
    Environment.i.malClientId = CredMal.clientId;
    FrameStats.install();
    PaintingBinding.instance.imageCache.maximumSizeBytes = 128 * 1024 * 1024;
    ErrorReporting.init();
  } catch (e) {
    logHiemal('startup configuration failed: $e');
  }

  Node? node;
  Future<void> guard(String label, Future<void> task) async {
    try {
      await task;
    } catch (e) {
      logHiemal('$label failed: $e');
    }
  }

  // These are independent plugin/file/server boots. Running them in parallel
  // keeps cold start at roughly the slowest one instead of their sum.
  await Future.wait([
    guard('streams', StreamUtils.i.init()),
    guard('local profile', LocalProfileService.i.load()),
    if (Platform.isAndroid)
      guard(
          'sdk info',
          DeviceInfoPlugin().androidInfo.then((androidInfo) {
            androidSDKVersion = androidInfo.version.sdkInt;
          })),
    if (Platform.isAndroid)
      guard('high refresh', FlutterDisplayMode.setHighRefreshRate()),
    if (Platform.isLinux) guard('desktop helpers', LinuxDesktopHelper.init()),
    if (!kIsWeb) guard('local API', HiemalLocalApi.i.runApp()),
    if (!kIsWeb && (Platform.isAndroid || Platform.isLinux))
      guard(
          'notifications',
          NotificationService().init().then((_) async {
            node = await NotificationService().onSelectWhileAsleep();
          })),
  ]);

  runApp(Phoenix(child: _buildProvider(node)));
  Future.delayed(
    const Duration(seconds: 20),
    CacheManager.instance.tidyContentCache,
  );
}

void restartApp(BuildContext context) {
  Phoenix.rebirth(context);
}

MultiProvider _buildProvider(Node? node) {
  return MultiProvider(
    providers: [ChangeNotifierProvider<User?>(create: (_) => null)],
    child: RestartApp(
      child: MyApp(
        notifNode: node,
      ),
    ),
  );
}

class RestartApp extends StatefulWidget {
  RestartApp({required this.child});

  final Widget child;

  static void restartApp(BuildContext context) {
    context.findAncestorStateOfType<_RestartAppState>()!.restartApp();
  }

  @override
  _RestartAppState createState() => _RestartAppState();
}

class _RestartAppState extends State<RestartApp> {
  Key key = UniqueKey();

  void restartApp() {
    setState(() {
      key = UniqueKey();
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: key,
      child: widget.child,
    );
  }
}

class MyApp extends StatelessWidget {
  final Node? notifNode;

  const MyApp({Key? key, this.notifNode}) : super(key: key);
  static GlobalKey<NavigatorState> navigatorKey =
      GlobalKey(debugLabel: "Main Navigator");

  @override
  Widget build(BuildContext context) {
    return StateFullFutureWidget<User>(
        future: () async {
          final user = await User.getInstance();
          PerfMode.setPotato(user.potatoMode);
          if (user.potatoMode) {
            PaintingBinding.instance.imageCache.maximumSizeBytes = 48 << 20;
            PaintingBinding.instance.imageCache.maximumSize = 200;
          }
          if (user.pref.showDubStatus) {
            await DubInfoManager().ensureLoaded();
          }
          return user;
        },
        loadingChild: loadingStartup,
        done: (snap) {
          user = snap.data!;
          AccountSync.instance.syncIfDirty();
          return DynamicColorBuilder(
              builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
            final colorScheme = currentColorScheme(
                context, lightDynamic, darkDynamic, user.theme.themeMode);
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              navigatorKey: navigatorKey,
              navigatorObservers: [modalRouteTracker],
              scaffoldMessengerKey: messenger,
              home: OpenScreen(notifNode: notifNode),
              themeMode: user.theme.themeMode == UserThemeMode.Auto
                  ? ThemeMode.system
                  : (user.theme.themeMode == UserThemeMode.Light
                      ? ThemeMode.light
                      : ThemeMode.dark),
              darkTheme: hiemalThemeData(colorScheme),
              theme: hiemalThemeData(colorScheme),
              scrollBehavior: const AppScrollBehavior(),
              builder: (context, child) => UpdatePrompt(
                navigatorKey: navigatorKey,
                child: StarPrompt(
                  navigatorKey: navigatorKey,
                  child: DesktopShortcuts(
                      child: child ?? const SizedBox.shrink()),
                ),
              ),
              title: 'Hiemal',
              localizationsDelegates: [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                S.delegate,
              ],
              locale: Locale.fromSubtags(languageCode: "en_US"),
              supportedLocales: S.delegate.supportedLocales,
              onGenerateRoute: (route) {
                // Handle '/'
                if (route.name == '/') {
                  return MaterialPageRoute(
                      builder: (context) => OpenScreen(
                          loadWidget: HomeScreen(pageIndex: 0),
                          notifNode: notifNode));
                }
                var fromExistingScreen = false;
                try {
                  fromExistingScreen =
                      ((route.arguments as List?)?.firstOrNull) ?? false;
                } catch (e) {}
                return MaterialPageRoute(
                  builder: (context) => CFutureBuilder<Widget>(
                    future: HiemalPathUtils.resolveRoute(
                      route.name,
                      fromExistingScreen: fromExistingScreen,
                    ),
                    done: (snapshot) => snapshot.data!,
                    loadingChild: loadingStartup,
                  ),
                );
              },
            );
          });
        });
  }
}
