import 'package:shared_preferences/shared_preferences.dart';
import 'package:ai_app_factory/models/project_file.dart';
import 'package:ai_app_factory/services/compat_gate.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues(<String, Object>{});
  test('wireWindowsGoogleOAuth يربط GoogleDriveSync وGoogleDriveSyncCard معاً على ويندوز', () {
    final files = <ProjectFile>[
      ProjectFile.text('pubspec.yaml', 'name: demo_app\nversion: 1.0.0+1\n'),
      ProjectFile.text('lib/services/win_google_oauth.dart', 'class WinGoogleOAuth {}'),
      ProjectFile.text('lib/features/sync/google_drive_sync.dart', '''
import 'package:google_sign_in/google_sign_in.dart';

class GoogleDriveSync {
  final GoogleSignIn _signIn = GoogleSignIn();
  GoogleSignInAccount? get currentUser => _signIn.currentUser;
  Future<GoogleSignInAccount?> trySilentSignIn() async => null;
  Future<GoogleSignInAccount?> signIn() async => null;
  Future<void> signOut() async {
    await _signIn.signOut();
  }
  Future<Map<String, String>> _authHeaders() async {
    return {};
  }
}
'''),
      ProjectFile.text('lib/features/sync/google_drive_sync_card.dart', r'''
import 'package:flutter/material.dart';
import 'google_drive_sync.dart';

class GoogleDriveSyncCard extends StatefulWidget {
  const GoogleDriveSyncCard({super.key});
  @override
  State<GoogleDriveSyncCard> createState() => _GoogleDriveSyncCardState();
}

class _GoogleDriveSyncCardState extends State<GoogleDriveSyncCard> {
  final GoogleDriveSync _sync = GoogleDriveSync.i;
  DateTime? _lastSync;

  Future<void> _init() async {
    await _sync.trySilentSignIn();
    final last = await _sync.getLastSync();
    if (!mounted) return;
    setState(() => _lastSync = last);
  }

  Future<void> _doSignIn() => _run(() async {
        final acc = await _sync.signIn();
        if (!mounted) return;
        if (acc != null) {
          toast(context, 'تم تسجيل الدخول: ${acc.email}');
        }
      });

  Future<void> _doSignOut() => _run(() async {
        await _sync.signOut();
        if (!mounted) return;
        toast(context, 'تم تسجيل الخروج من Google Drive');
      });

  @override
  Widget build(BuildContext context) {
    final user = _sync.currentUser;
    if (user == null) return const SizedBox.shrink();
    return Text(user.email,);
  }
}
'''),
    ];

    final (out, wired) = Modernizer.wireWindowsGoogleOAuth(files);
    expect(wired, contains('lib/features/sync/google_drive_sync.dart'));
    expect(wired, contains('lib/features/sync/google_drive_sync_card.dart'));

    final syncText = out.firstWhere((f) => f.path == 'lib/features/sync/google_drive_sync.dart').text;
    expect(syncText, contains("import 'package:demo_app/services/win_google_oauth.dart';"));
    expect(syncText, contains('WinGoogleOAuth.authHeaders()'));
    expect(syncText, contains('WinGoogleOAuth.signOut()'));
    expect(syncText, contains('Future<String?> signInEmail() async'));
    expect(syncText, contains('hasWindowsOAuthConfig()'));

    final cardText = out.firstWhere((f) => f.path == 'lib/features/sync/google_drive_sync_card.dart').text;
    expect(cardText, contains('String? _email;'));
    expect(cardText, contains('trySilentSignInEmail()'));
    expect(cardText, contains('_promptWindowsOAuthConfig()'));
    expect(cardText, contains('hasWindowsOAuthConfig()'));
    expect(cardText, contains('signInEmail()'));
    expect(cardText, contains('final email = _email ?? _sync.currentUser?.email;'));
  });
}
