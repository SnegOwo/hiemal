import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hiemal/user/user.dart';

void main() {
  // A payload saved by an older build must never blank the app: enum indices
  // that no longer exist fall back instead of throwing a RangeError.
  test('out-of-range enum indices in stored prefs fall back', () {
    final user = User.fromJson({
      'auth_status': 99,
      'preferences': {
        'defaultDisplayType': 999,
        'homePageTileSize': 999,
        'preferredAnimeTitle': 999,
      },
    });

    expect(user.status, AuthStatus.UNAUTHENTICATED);
    expect(user.pref.defaultDisplayType, isNotNull);
    expect(user.pref.homePageTileSize, isNotNull);
    expect(user.pref.preferredAnimeTitle, isNotNull);
  });

  test('a malformed stored payload starts from defaults', () async {
    SharedPreferences.setMockInitialValues({'user': '{"preferences": '});
    FlutterSecureStorage.setMockInitialValues({});

    final user = await User.getInstance();

    expect(user.pref, isNotNull);
    expect(user.status, AuthStatus.UNAUTHENTICATED);
  });
}
