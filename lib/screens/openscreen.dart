import 'package:hiemal/constant.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/screens/homescreen.dart';
import 'package:hiemal/screens/intro/introscreen.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/util/android_widget_service.dart';
import 'package:hiemal/widgets/customfuture.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:flutter/material.dart';

class OpenScreen extends StatefulWidget {
  final Node? notifNode;
  final Widget? loadWidget;
  final int? pageIndex;

  /// Once the app itself is on screen, instead of the thing that loads.
  final VoidCallback? onReady;
  const OpenScreen(
      {Key? key,
      this.notifNode,
      this.loadWidget,
      this.pageIndex,
      this.onReady})
      : super(key: key);

  @override
  State<OpenScreen> createState() => _OpenScreenState();
}

class _OpenScreenState extends State<OpenScreen> with WidgetsBindingObserver {
  late Future<User> userFuture;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    userFuture = user.runPostInitialization();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      setUIStyle(context);
      AndroidWidgets.syncSoon(delay: const Duration(seconds: 2));
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AndroidWidgets.syncSoon();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CFutureBuilder<User>(
      future: userFuture,
      done: (sp) {
        user = sp.data!;
        if (widget.onReady case final ready?) {
          WidgetsBinding.instance.addPostFrameCallback((_) => ready());
        }
        return Directionality(
          textDirection:
              user.pref.isRtl ? TextDirection.rtl : TextDirection.ltr,
          child: user.pref.firstTime
              ? (widget.loadWidget ?? IntroScreen())
              : HomeScreen(
                  notifNode: widget.notifNode,
                  loadWidget: widget.loadWidget,
                  pageIndex: widget.pageIndex,
                ),
        );
      },
      loadingChild: loadingStartup,
    );
  }
}
