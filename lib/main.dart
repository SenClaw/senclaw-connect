import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/prefs.dart';
import 'screens/main_shell.dart';
import 'screens/welcome_screen.dart';
import 'services/language_service.dart';
import 'theme/app_theme.dart';
import 'theme/theme_mode_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _registerFontLicenses();
  await LanguageService().init();
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [prefsProvider.overrideWithValue(prefs)],
      child: const SenClawApp(),
    ),
  );
}

/// The bundled fonts are OFL: their license ships in the app and shows on the
/// licenses page.
void _registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (pkg, file) in const [
      ('Be Vietnam Pro', 'OFL-BeVietnamPro.txt'),
      ('JetBrains Mono', 'OFL-JetBrainsMono.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks(
          [pkg], await rootBundle.loadString('assets/fonts/$file'));
    }
  });
}

class SenClawApp extends ConsumerWidget {
  const SenClawApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return ListenableBuilder(
      listenable: LanguageService(),
      builder: (context, _) {
        return MaterialApp(
          title: 'SenClaw',
          debugShowCheckedModeBanner: false,
          locale: LanguageService().currentLocale,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: mode,
          home: const Initializer(),
        );
      },
    );
  }
}

class Initializer extends StatefulWidget {
  const Initializer({super.key});

  @override
  State<Initializer> createState() => _InitializerState();
}

class _InitializerState extends State<Initializer> {
  final storage = const FlutterSecureStorage();
  bool? _isPaired;

  @override
  void initState() {
    super.initState();
    _checkPairing();
  }

  Future<void> _checkPairing() async {
    final cid = await storage.read(key: 'channel_id');
    setState(() {
      _isPaired = cid != null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isPaired == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return _isPaired! ? const MainShell() : const WelcomeScreen();
  }
}
