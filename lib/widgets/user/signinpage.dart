import 'package:hiemal/api/auth/auth.dart';
import 'package:hiemal/api/anilist/anilist_auth.dart';
import 'package:hiemal/api/credanilist.dart';
import 'package:hiemal/api/maluser.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/util/image_decode.dart';
import 'package:hiemal/widgets/avatarwidget.dart';
import 'package:hiemal/widgets/hiemal/fade_blur.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal/widgets/hiemal/stagger.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../constant.dart';
import '../../main.dart';

class SigninWidget extends StatefulWidget {
  final bool isIntro;
  final VoidCallback? update;
  const SigninWidget({Key? key, this.isIntro = false, this.update})
      : super(key: key);

  @override
  _SigninWidgetState createState() => _SigninWidgetState();
}

class _SigninWidgetState extends State<SigninWidget> {
  late AuthStatus previousStatus;
  UserProf? _userProf;
  bool hasError = false;
  late final VoidCallback _userListener;

  @override
  void dispose() {
    user.removeListener(_userListener);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    previousStatus = user.status;
    _userListener = () {
      if (widget.update != null) {
        widget.update!();
      }
      if (mounted) setState(() {});
      if (widget.isIntro &&
          user.status != previousStatus &&
          user.status == AuthStatus.AUTHENTICATED) {
        getUserData();
      }
    };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) user.addListener(_userListener);
    });
    if (user.status == AuthStatus.AUTHENTICATED && widget.isIntro) {
      getUserData();
    }
  }

  getUserData() async {
    try {
      _userProf = await MalUser.getUserInfo();
    } catch (e) {
      hasError = true;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    var widgets = <Widget>[];
    if (user.status == AuthStatus.AUTHENTICATED && widget.isIntro) {
      if (_userProf == null) {
        widgets = [
          Container(
            child: Center(
              child: loadingCenter(),
            ),
          ),
          SB.h20,
          textWidget(S.current.Loading_Profile)
        ];
      } else {
        widgets = [
          AvatarWidget(
            url: _userProf?.picture,
            radius: BorderRadius.circular(50),
            height: 100,
            width: 100,
          ),
          SB.h20,
          textWidget(hasError
              ? S.current.Logged_In
              : '${S.current.Logged_In_as} ${_userProf?.name}'),
        ];
      }
    } else {
      widgets = [
        HiemalStagger(
          index: 0,
          beginScale: .9,
          child: Image(image: appLogoImage, width: 96, height: 96),
        ),
        const SizedBox(height: 28),
        HiemalStagger(
          index: 1,
          child: AnimatedSwitcher(
            duration: HiemalMotion.standard,
            transitionBuilder: HiemalFadeBlur.switcher,
            child: KeyedSubtree(
              key: ValueKey(signInText),
              child: textWidget(signInText),
            ),
          ),
        ),
        const SizedBox(height: 32),
        HiemalStagger(
          index: 2,
          child: _signInButton(S.current.Tap_to_Sign_In, _handleSignIn,
              primary: true),
        ),
        const SizedBox(height: 12),
        HiemalStagger(
          index: 3,
          child: _signInButton('sign in with anilist', _handleAniListSignIn),
        ),
        SB.h30,
        // Keep manual input only for debug mode as a fallback
        if (kDebugMode)
          Container(
            padding: EdgeInsets.symmetric(horizontal: 20),
            width: 500,
            child: TextFormField(
              decoration: InputDecoration(
                  hintText: "Enter callback URL manually (debug)"),
              onFieldSubmitted: (value) async {
                var uri = Uri.tryParse(value);
                if (uri == null || !(await MalAuth.checkIfSignIn(uri))) {
                  showToast("that login code didn't work 🐧 try again");
                }
              },
            ),
          ),
        SB.h30,
      ];
    }

    return Center(
      child: Stack(
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: widgets,
          )
        ],
      ),
    );
  }

  Widget _signInButton(String label, VoidCallback onTap,
      {bool primary = false}) {
    final palette = HiemalPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: HiemalShape.padScreen),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: HiemalPressable(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 54),
            width: double.infinity,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: primary ? palette.glacier : palette.drift,
              borderRadius: HiemalShape.pill,
              border: primary ? null : Border.all(color: palette.rime),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: -.3,
                color: primary ? palette.frost : palette.glacier,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _handleSignIn() {
    MalAuth.handleSignIn();
    Future.delayed(Duration(seconds: 45)).then((value) {
      if (user.status != AuthStatus.AUTHENTICATED) {
        logHiemal("timed out");
        showToast(S.current.Setup_timed_out);
        if (mounted)
          setState(() {
            user.status = AuthStatus.UNAUTHENTICATED;
          });
      } else {
        if (mounted) setState(() {});
      }
    });
  }

  void _handleAniListSignIn() {
    if (CredAniList.clientId.isEmpty) {
      showToast('AniList sign-in is not configured yet');
      return;
    }
    AniListAuth.handleSignIn();
    Future.delayed(Duration(seconds: 45)).then((value) {
      if (user.status != AuthStatus.AUTHENTICATED) {
        logHiemal("timed out");
        showToast(S.current.Setup_timed_out);
        if (mounted)
          setState(() {
            user.status = AuthStatus.UNAUTHENTICATED;
          });
      } else {
        if (mounted) setState(() {});
      }
    });
  }

  Widget textWidget(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 15),
      ),
    );
  }

  String get signInText => user.status == AuthStatus.INPROGRESS
      ? S.current.Account_fetch_details
      : user.status == AuthStatus.AUTHENTICATED
          ? S.current.Logged_In
          : S.current.Sign_in_Suggestions;
}
