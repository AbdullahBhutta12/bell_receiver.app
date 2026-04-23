// ============================================================
// main.dart — Ustad G ↔ Usman Push Notification App
// FCM HTTP v1 API (OAuth2 JWT) — unchanged from previous version
//
// ── CHANGES IN THIS VERSION ─────────────────────────────────
// [CHANGE 1] Renamed roles: Manager → Ustad G, Cook → Usman
// [CHANGE 2] Notification text: title "Ustad G", body "Usman bat suno 🔔"
// [CHANGE 3] Role persisted via SharedPreferences (skips role screen on relaunch)
// [CHANGE 4] "Change Role" option added to AppBar of both screens
// [CHANGE 5] Android notification channel created at startup (HIGH importance,
//            sound, vibration, channel ID "cook_alerts")
// [CHANGE 6] flutter_local_notifications shows real system-tray notification
//            when app is in the FOREGROUND (was only in-app dialog before)
// [CHANGE 7] iOS foreground presentation options enabled (alert + badge + sound)
//
// ── NEW pubspec.yaml dependencies (add, then run `flutter pub get`) ──────────
//   flutter_local_notifications: ^17.2.2   ← [CHANGE 5,6]
//   shared_preferences: ^2.2.2             ← [CHANGE 3]
//   dart_jsonwebtoken: ^2.8.0              ← already present
//   http: ^1.1.0                           ← already present
// ============================================================

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart'; // [CHANGE 5,6]
import 'package:shared_preferences/shared_preferences.dart';                   // [CHANGE 3]
import 'package:http/http.dart' as http;
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_callkit_incoming/entities/call_event.dart';
import 'package:flutter_callkit_incoming/entities/call_kit_params.dart';

// ─────────────────────────────────────────────────────────────
// CONSTANTS
// ─────────────────────────────────────────────────────────────
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
// FCM topic — unchanged
const String cookTopic = 'cook_alerts';

// [CHANGE 3] Key under which the chosen role is stored in SharedPreferences
const String _kRolePrefKey = 'saved_role';

// [CHANGE 5] Android notification channel — HIGH importance ensures:
//   • heads-up banner (pops over other apps)
//   • sound plays
//   • device vibrates
// The channel ID "cook_alerts" must match what we send in the FCM payload.
const AndroidNotificationChannel _androidChannel = AndroidNotificationChannel(
  'cook_alerts',                          // id  ← must match FCM payload channel_id
  'Ustad G Alerts',                       // human-readable name shown in Settings
  description: 'Alerts from Ustad G',    // shown in Android notification settings
  importance : Importance.max,            // MAX = heads-up + sound + vibration
  playSound  : true,
  enableVibration: true,
);

// [CHANGE 6] Global plugin instance — top-level so background isolate can reach it
final FlutterLocalNotificationsPlugin _localNotifications =
FlutterLocalNotificationsPlugin();

// ════════════════════════════════════════════════════════════
// SERVICE ACCOUNT CREDENTIALS  (FCM v1 — UNCHANGED)
// ════════════════════════════════════════════════════════════
// HOW TO GET THESE:
//   Firebase Console → Project Settings → Service Accounts
//   → "Generate new private key" → download the JSON file
//   Copy the three values below from that JSON.

const String _projectId           = 'bell-app-356d5';
const String _serviceAccountEmail = 'firebase-adminsdk-fbsvc@bell-app-356d5.iam.gserviceaccount.com';
const String _privateKey = '''-----BEGIN PRIVATE KEY-----\nMIIEvAIBADANBgkqhkiG9w0BAQEFAASCBKYwggSiAgEAAoIBAQC/rnQi1WBdN144\nBOmRBHZ1VW6RN4MFbFz1QBk+a6O3OTcTH8Rah6vbEBnxOA6NSQu7LkO544nugJ0C\nH/uq+AnutZNKe/2hfvEfuVxkA57wxtaa+VgmePj2br55uEfsfWJ0UN59gN+iHDcn\n5F667zgGtve2O3RWR/1c4vh3STHa1DmUfq5Qc4ojd2KGjAEiAEfKUO8oU1OfKvtE\nHuwXcwwkJUEN/VltvTQiObNwZSNyEwEWfBOU+pekjtq9wvMslVZMLs3PBVVHCEY7\nMw3GmQOYxU3Qv6D++RnqTjyJ0kUzQvIEyk/wafcVmjjU3xtWM2gADBMRSvyJEsdY\nL0HKBQQpAgMBAAECggEAFerXDAtFRdizOkk9gmp14ma5X3tvIitI2ct8LMoBYfhL\nLDGhXGSk/vBxYZvyS1oYhaJS9ioRYdHCTOA8APRJq8oxTv6seqSEN7IUjA8UmR1z\nToHHquaBjn634ufHuZUrW8zKE/mswzbiC6VY5kZngUUMlVa+WltIRNsNuWiyKFOR\nozwHu87dUuYNKiT/PZH0whKJkEJB2CAFj/SWMBJcQIP+5KlBfzQTi3FuCD958bND\n/nA2fx5SKrvklEmCBLjviq82yQ5KDmiatQ7ZcS/DbndY/tCwYtxLM1o7EuOX8RRl\nnoZFh009SK2QxGRS4Xo8tdogQG9BUo8fvtz0aPkEXQKBgQD34JOCAS/FJ2dc0Z8C\nPGClsOB7iz5GRDiUyTkYJ/6gzNcED4jCD4bp4c/POpqxeEUveIVipuqySFS+rJUW\nWfuE3fBJeFgIrFdIhXT3c4Zym2RNFaYtvu3XUxzyzPwHTzCdNhTVJ4ZaAauR3BEV\nzDfS/fXhYZT/U3m9hGPb2aQKpwKBgQDF9nSEfNy4brKzT+/UUqmb1dhRLHePnS43\ns5FXBBTVduLC7s3XHD+C1EeiIPIlgN/DsGGh4yLtCJK6HjQO61jjuGssc+25q/GH\n5WcMMyteqTjkXuUkGbPB3kIGOqUQvVqyctymg/gaLr5JQU4hw4TrQ72YvAmaiFWx\nvwuoyRPkrwKBgF1iO/A0ZjzOVYCAcHk1KewCMPAaS0HJnc9f56SUHLeTtEWRXKJP\nmzItok6d8318pAP4UbgSzkSQP2z+M8SR7dHmkwn6zp+l3dQygxhea35t0GHCEDMX\nxR7j7voCA8j1KolvwHV1SIZMLsjqsX0WzMkuaB2a17lBR5IAeGZxHf3tAoGAfnoC\nYW8g2ZioBVYKBR43DMAob1w4mwGyOJY6QlzyLpvBLwfBbTC4Bw83IQdpjbpzvCPh\njLuAYe57R/vqCKomZX86wfDjLiADtW5EUxASIm19UrKqNVFSfodQqYgoU7SW0LH/\n9UcVaSz6F/VoRLwVHPZvmLhybk+yaFiFy3WEhzMCgYBIzmSFQdoQ88zuEZCOPOip\niswxtpcdygdTuCjtyKKWn/3eSrc2VI5ivRPgXsUndfgUMItTjJYFSZt6m3iRWMPu\nSCui6Au9xROLeqANZA37cN09t9oRr35GepQZ20faztxdfWKREzp5gDaZ9U0rZ04C\noGzG9Y/ddMKksFdZsSXCKQ==\n-----END PRIVATE KEY-----\n''';

// ════════════════════════════════════════════════════════════
// OAUTH2 ACCESS TOKEN  (UNCHANGED)
// Builds a signed JWT, exchanges it for a Google Bearer token.
// Token is valid 1 hour.
// ════════════════════════════════════════════════════════════
Future<String> _getAccessToken() async {
  final now = DateTime.now();

  final jwt = JWT({
    'iss'  : _serviceAccountEmail,
    'scope': 'https://www.googleapis.com/auth/firebase.messaging',
    'aud'  : 'https://oauth2.googleapis.com/token',
    'iat'  : now.millisecondsSinceEpoch ~/ 1000,
    'exp'  : now.add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
  });

  final signedJwt = jwt.sign(
    RSAPrivateKey(_privateKey),
    algorithm: JWTAlgorithm.RS256,
  );
  debugPrint('JWT signed, fetching OAuth2 token...');

  final tokenResponse = await http.post(
    Uri.parse('https://oauth2.googleapis.com/token'),
    headers: {'Content-Type': 'application/x-www-form-urlencoded'},
    body: {
      'grant_type': 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      'assertion' : signedJwt,
    },
  );

  if (tokenResponse.statusCode != 200) {
    throw Exception(
      'Token fetch failed: ${tokenResponse.statusCode} — ${tokenResponse.body}',
    );
  }

  final token =
  (jsonDecode(tokenResponse.body) as Map<String, dynamic>)['access_token']
  as String;
  debugPrint('Access token obtained.');
  return token;
}

// ════════════════════════════════════════════════════════════
// FCM v1 SEND NOTIFICATION
// [CHANGE 2] Updated notification title and body text
// Everything else (URL, auth, body shape, platform overrides) is UNCHANGED
// ════════════════════════════════════════════════════════════
Future<void> _sendFcmV1Notification(String accessToken) async {
  final url = Uri.parse(
    'https://fcm.googleapis.com/v1/projects/$_projectId/messages:send',
  );

  final response = await http.post(
    url,
    headers: {
      'Content-Type' : 'application/json',
      'Authorization': 'Bearer $accessToken', // Bearer token — unchanged
    },
      body: jsonEncode({
        "message": {
          "topic": "cook_alerts",
          "data": {
            "title": "Ustad G",
            "body": "Usman bat suno 🔔",
            "type": "call"
          },
          "android": {
            "priority": "HIGH"
          }
        }
      }));

  if (response.statusCode == 200) {
    debugPrint('FCM v1: notification sent successfully.');
  } else {
    throw Exception(
      'FCM v1 send failed: ${response.statusCode} — ${response.body}',
    );
  }
}

// ════════════════════════════════════════════════════════════
// BACKGROUND MESSAGE HANDLER  (must be top-level)
// FCM automatically shows the system-tray notification when the app is
// in the background or terminated, so no extra work is needed here.
// The handler must still exist so FCM registers background support.
// ════════════════════════════════════════════════════════════
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();

  final title = message.data['title'];
  final body = message.data['body'];

  await showIncomingCall(title, body);
}

// ─────────────────────────────────────────────────────────────
// [CHANGE 5,6] INIT LOCAL NOTIFICATIONS + CREATE ANDROID CHANNEL
// Called once in main() before runApp.
// ─────────────────────────────────────────────────────────────
Future<void> _initLocalNotifications() async {
  // Use the launcher icon for all local notifications
  const initSettings = InitializationSettings(
    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    iOS    : DarwinInitializationSettings(), // sensible iOS defaults
  );

  await _localNotifications.initialize(
    initSettings,
    // Fires when user taps the local notification while app is open
    onDidReceiveNotificationResponse: (NotificationResponse details) {
      debugPrint('Local notification tapped — payload: ${details.payload}');
    },
  );

  // [CHANGE 5] Register the high-importance Android channel.
  // Android 8.0+ requires a channel to be registered before any notification
  // can be shown. Calling this repeatedly is safe — Android ignores duplicates.
  await _localNotifications
      .resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(_androidChannel);

  debugPrint('[CHANGE 5] Notification channel "${_androidChannel.id}" registered.');
}

Future<void> showIncomingCall(String title, String body) async {
  final params = CallKitParams(
    id: DateTime.now().millisecondsSinceEpoch.toString(),
    nameCaller: title,
    appName: 'Service Bell',
    handle: body,
    type: 0,
    duration: 30000,
    textAccept: 'Accept',
    textDecline: 'Reject',
  );

  await FlutterCallkitIncoming.showCallkitIncoming(params);
}

// ─────────────────────────────────────────────────────────────
// APP ENTRY POINT
// [CHANGE 3] Reads saved role so we can skip role-selection screen
// ─────────────────────────────────────────────────────────────
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialise Firebase
  await Firebase.initializeApp();

  // Register the background FCM handler
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  // [CHANGE 5,6] Create the Android notification channel and init plugin
  await _initLocalNotifications();

  // [CHANGE 3] Load persisted role — null on first launch
  final prefs     = await SharedPreferences.getInstance();
  final savedRole = prefs.getString(_kRolePrefKey); // 'ustad_g' | 'usman' | null

  FlutterCallkitIncoming.onEvent.listen((event) {
    if (event == null) return;

    switch (event.event) {
      case Event.actionCallAccept:
        print("CALL ACCEPTED");

        final context = navigatorKey.currentContext;
        if (context != null) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => CallScreen()),
          );
        }
        break;

      case Event.actionCallDecline:
        print("CALL DECLINED");
        FlutterCallkitIncoming.endAllCalls();
        break;

      case Event.actionCallEnded:
        print("CALL ENDED");
        break;

      default:
        print("OTHER EVENT: ${event.event}");
    }
  });

  runApp(KitchenApp(initialRole: savedRole));
}

// ─────────────────────────────────────────────────────────────
// ROOT WIDGET Acha ab kaam pr aatay hain.
// [CHANGE 3] Uses savedRole to decide the home screen at startup
// ─────────────────────────────────────────────────────────────
class KitchenApp extends StatelessWidget {
  final String? initialRole; // [CHANGE 3] null = first launch

  const KitchenApp({super.key, required this.initialRole});

  @override
  Widget build(BuildContext context) {
    // [CHANGE 3] Route directly to the right screen if a role is already saved
    Widget home;
    if (initialRole == 'ustad_g') {
      home = const UstadGScreen();
    } else if (initialRole == 'usman') {
      home = const UsmanScreen();
    } else {
      home = const RoleSelectionScreen(); // first launch — no saved role
    }

    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Kitchen Caller',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFF6B35),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      home: home, // [CHANGE 3]
    );
  }
}

// ═══════════════════════════════════════════════════════════
// SCREEN 1 — Role Selection
// [CHANGE 1] Labels: "Manager" → "Ustad G", "Cook" → "Usman"
// [CHANGE 3] Saves role to SharedPreferences before navigating;
//            uses pushReplacement so Back won't return here
// ═══════════════════════════════════════════════════════════
class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  // [CHANGE 3] Persist role then navigate
  Future<void> _selectRole(BuildContext context, String role) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kRolePrefKey, role); // [CHANGE 3] persist
    debugPrint('[CHANGE 3] Role saved: $role');

    if (!context.mounted) return;
    // pushReplacement removes this screen from the stack so Back
    // doesn't loop back to role selection
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) =>
        role == 'ustad_g' ? const UstadGScreen() : const UsmanScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F5),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              // App icon — UI unchanged
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6B35),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF6B35).withOpacity(0.35),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Icon(Icons.restaurant, size: 48, color: Colors.white),
              ),
              const SizedBox(height: 28),
              Text(
                'Kitchen Caller',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1A1A2E),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Select your role to continue',
                style: theme.textTheme.bodyLarge?.copyWith(color: Colors.grey[600]),
              ),
              const SizedBox(height: 56),

              // [CHANGE 1] Label was 'Manager'
              _RoleCard(
                icon    : Icons.manage_accounts_rounded,
                label   : 'Ustad G',                     // [CHANGE 1]
                subtitle: 'Send alerts to the kitchen',
                color   : const Color(0xFF2D6A4F),
                onTap   : () => _selectRole(context, 'ustad_g'),
              ),
              const SizedBox(height: 20),

              // [CHANGE 1] Label was 'Cook'
              _RoleCard(
                icon    : Icons.soup_kitchen_rounded,
                label   : 'Usman',                        // [CHANGE 1]
                subtitle: 'Receive alerts from Ustad G',  // [CHANGE 1]
                color   : const Color(0xFFFF6B35),
                onTap   : () => _selectRole(context, 'usman'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Reusable role card widget — UI completely unchanged
class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _RoleCard({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.4),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.85),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, color: Colors.white70, size: 18),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// [CHANGE 4] SHARED HELPER — clears role and returns to selection screen
// Used by both UstadGScreen and UsmanScreen AppBar menus.
// ─────────────────────────────────────────────────────────────
Future<void> _changeRole(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.remove(_kRolePrefKey); // [CHANGE 3,4] wipe persisted role
  debugPrint('[CHANGE 4] Role cleared, returning to selection screen.');
  if (!context.mounted) return;
  // Remove all routes so Back doesn't accidentally go back to old screen
  Navigator.pushAndRemoveUntil(
    context,
    MaterialPageRoute(builder: (_) => const RoleSelectionScreen()),
        (_) => false,
  );
}

// ═══════════════════════════════════════════════════════════
// SCREEN 2 — Ustad G Screen  (was: ManagerScreen)
// [CHANGE 1] Class renamed; all labels updated
// [CHANGE 4] AppBar now has a "Change Role" popup menu
// FCM v1 send logic is 100% unchanged
// ═══════════════════════════════════════════════════════════
class UstadGScreen extends StatefulWidget { // [CHANGE 1] was ManagerScreen
  const UstadGScreen({super.key});

  @override
  State<UstadGScreen> createState() => _UstadGScreenState();
}

class _UstadGScreenState extends State<UstadGScreen>
    with SingleTickerProviderStateMixin {
  bool _isSending = false;
  bool _sent      = false;

  // Token cache — unchanged
  String?   _cachedToken;
  DateTime? _tokenExpiry;

  late AnimationController _bellController;
  late Animation<double>   _bellAnimation;

  @override
  void initState() {
    super.initState();
    _bellController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _bellAnimation = Tween<double>(begin: 0, end: 0.08).animate(
      CurvedAnimation(parent: _bellController, curve: Curves.elasticIn),
    );
  }

  @override
  void dispose() {
    _bellController.dispose();
    super.dispose();
  }

  // Token cache helper — unchanged
  Future<String> _getValidToken() async {
    final now = DateTime.now();
    final isValid = _cachedToken != null &&
        _tokenExpiry != null &&
        _tokenExpiry!.isAfter(now.add(const Duration(seconds: 60)));
    if (isValid) {
      debugPrint('Using cached access token.');
      return _cachedToken!;
    }
    final token  = await _getAccessToken(); // unchanged JWT flow
    _cachedToken  = token;
    _tokenExpiry  = now.add(const Duration(hours: 1));
    return token;
  }

  // Main send action — unchanged (calls same _sendFcmV1Notification)
  Future<void> _callUsman() async { // [CHANGE 1] was _callCook
    setState(() { _isSending = true; _sent = false; });
    _bellController.forward().then((_) => _bellController.reverse());
    try {
      final accessToken = await _getValidToken();
      await _sendFcmV1Notification(accessToken); // FCM v1 — UNCHANGED
      setState(() => _sent = true);
      _showSnackBar('✅ Usman ko notify kar diya!', success: true); // [CHANGE 1]
    } catch (e) {
      debugPrint('Send error: $e');
      _showSnackBar('❌ Error: $e', success: false);
    } finally {
      setState(() => _isSending = false);
    }
  }

  void _showSnackBar(String message, {required bool success}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: success ? const Color(0xFF2D6A4F) : Colors.red[700],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F7F4),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2D6A4F),
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false, // no back arrow (role is persisted)
        title: const Text(
          'Ustad G',                                     // [CHANGE 1]
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        // [CHANGE 4] Three-dot menu with "Change Role" option
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            tooltip: 'Options',
            onSelected: (value) {
              if (value == 'change_role') _changeRole(context); // [CHANGE 4]
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'change_role',
                child: Row(
                  children: [
                    Icon(Icons.swap_horiz, size: 20),
                    SizedBox(width: 8),
                    Text('Change Role'), // [CHANGE 4]
                  ],
                ),
              ),
            ],
          ),
        ],
        elevation: 0,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Kitchen Status',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[600],
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _sent ? 'Notification Sent!' : 'Ready to Alert',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: _sent ? const Color(0xFF2D6A4F) : const Color(0xFF1A1A2E),
                ),
              ),
              const SizedBox(height: 48),

              // ── Main "Call Usman" button — UI unchanged ──────────────────
              AnimatedBuilder(
                animation: _bellAnimation,
                builder: (context, child) =>
                    Transform.rotate(angle: _bellAnimation.value, child: child),
                child: GestureDetector(
                  onTap: _isSending ? null : _callUsman,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _isSending
                          ? Colors.grey[300]
                          : const Color(0xFF2D6A4F),
                      boxShadow: _isSending
                          ? []
                          : [
                        BoxShadow(
                          color: const Color(0xFF2D6A4F).withOpacity(0.45),
                          blurRadius: 30,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: _isSending
                        ? const CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 3)
                        : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(
                          Icons.notifications_active_rounded,
                          size: 72,
                          color: Colors.white,
                        ),
                        SizedBox(height: 10),
                        Text(
                          'Call Usman',               // [CHANGE 1]
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 40),
              Text(
                'Tap the button to send\nan alert to Usman', // [CHANGE 1]
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 15,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// SCREEN 3 — Usman Screen  (was: CookScreen)
// [CHANGE 1] Class renamed; all labels updated
// [CHANGE 4] AppBar has "Change Role" popup menu
// [CHANGE 6] Foreground notifications shown in system tray via
//            _showSystemTrayNotification() — KEY FIX
// [CHANGE 7] iOS foreground presentation options enabled
// ═══════════════════════════════════════════════════════════
class UsmanScreen extends StatefulWidget { // [CHANGE 1] was CookScreen
  const UsmanScreen({super.key});

  @override
  State<UsmanScreen> createState() => _UsmanScreenState();
}

class CallScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Incoming Call")),
      body: Center(
        child: Text(
          "Call Accepted ✅",
          style: TextStyle(fontSize: 24),
        ),
      ),
    );
  }
}

class _UsmanScreenState extends State<UsmanScreen>
    with SingleTickerProviderStateMixin {
  bool   _alertReceived = false;
  String _statusText    = 'Waiting for call...';

  late AnimationController _pulseController;
  late Animation<double>   _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.9, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _initFCM();
  }

  Future<void> _initFCM() async {
    final messaging = FirebaseMessaging.instance;

    // Request permission — unchanged
    await messaging.requestPermission(alert: true, badge: true, sound: true);

    // [CHANGE 7] Tell FCM to present notifications visually on iOS even when
    // the app is in the foreground (by default iOS silently delivers them)
    await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
      alert: true,  // show banner
      badge: true,  // update badge count
      sound: true,  // play sound
    );

    // Subscribe to topic — unchanged
    await messaging.subscribeToTopic(cookTopic);
    debugPrint('Subscribed to topic: $cookTopic');

    // ── Foreground message listener ────────────────────────────────────────
    // [CHANGE 6] NOW calls _showSystemTrayNotification() so the notification
    // appears in the system tray even while the app is open.
    // Previously it only showed an in-app AlertDialog which vanished when
    // the user switched apps.
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final title = message.data['title'] ?? 'Ustad G';
      final body  = message.data['body'] ?? 'Call';

      showIncomingCall(title, body);
    });

    // Background → foreground tap — unchanged
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      setState(() {
        _alertReceived = true;
        _statusText    = message.data['body'] ?? 'Usman bat suno 🔔';
      });
    });

    // Terminated → launched — unchanged
    final initial = await messaging.getInitialMessage();
    if (initial != null) {
      setState(() {
        _alertReceived = true;
        _statusText    = initial.notification?.body ?? 'Usman bat suno 🔔';
      });
    }
  }

  // ── [CHANGE 6] NEW METHOD ──────────────────────────────────────────────────
  // Displays a real system-tray notification using flutter_local_notifications.
  //
  // WHY THIS IS NEEDED:
  //   When the app is OPEN (foreground), FCM delivers the message as a data
  //   event to onMessage — it does NOT automatically show a system notification.
  //   Without this, the user would see nothing if they received a call while
  //   looking at a different app or their home screen.
  //
  // HOW IT WORKS:
  //   flutter_local_notifications uses the "cook_alerts" channel we registered
  //   at startup (Importance.max) to post a heads-up notification that:
  //   • appears as a pop-over banner on top of any app
  //   • plays sound
  //   • vibrates the device
  //   • remains in the notification tray until dismissed
  Future<void> _showSystemTrayNotification(String title, String body) async {
    await _localNotifications.show(
      0,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          'cook_alerts',
          'Cook Alerts',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
        ),
      ),
    );
  }

  // In-app alert dialog — UI unchanged, text updated [CHANGE 1,2]
  void _showAlertDialog(String title, String body) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _resetAlert() {
    setState(() {
      _alertReceived = false;
      _statusText    = 'Waiting for call...';
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    FirebaseMessaging.instance.unsubscribeFromTopic(cookTopic);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _alertReceived
          ? const Color(0xFFFFF3EE)
          : const Color(0xFFFFF8F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFF6B35),
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false, // no back arrow
        title: const Text(
          'Usman',                                       // [CHANGE 1]
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        // [CHANGE 4] Three-dot menu with "Change Role" option
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            tooltip: 'Options',
            onSelected: (value) {
              if (value == 'change_role') _changeRole(context); // [CHANGE 4]
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'change_role',
                child: Row(
                  children: [
                    Icon(Icons.swap_horiz, size: 20),
                    SizedBox(width: 8),
                    Text('Change Role'), // [CHANGE 4]
                  ],
                ),
              ),
            ],
          ),
        ],
        elevation: 0,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Animated icon — UI unchanged
              AnimatedBuilder(
                animation: _pulseAnimation,
                builder: (context, child) => Transform.scale(
                  scale: _alertReceived ? 1.0 : _pulseAnimation.value,
                  child: child,
                ),
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _alertReceived
                        ? const Color(0xFFFF6B35)
                        : const Color(0xFFFF6B35).withOpacity(0.15),
                  ),
                  child: Icon(
                    _alertReceived
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_none_rounded,
                    size: 70,
                    color: _alertReceived ? Colors.white : const Color(0xFFFF6B35),
                  ),
                ),
              ),
              const SizedBox(height: 36),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                child: Text(
                  _statusText,
                  key: ValueKey(_statusText),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: _alertReceived ? 28 : 24,
                    fontWeight: FontWeight.bold,
                    color: _alertReceived
                        ? const Color(0xFFFF6B35)
                        : const Color(0xFF1A1A2E),
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _alertReceived
                    ? 'Ustad G needs your attention' // [CHANGE 1]
                    : 'Notifications are active',
                style: TextStyle(fontSize: 15, color: Colors.grey[600]),
              ),
              const SizedBox(height: 48),
              if (_alertReceived)
                ElevatedButton.icon(
                  onPressed: _resetAlert,
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Mark as Acknowledged'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6B35),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    elevation: 4,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}