import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'package:vynt/controllers/theme_controller.dart';
import 'package:vynt/providers/auth_provider.dart';
import 'package:vynt/providers/post_provider.dart';
import 'package:vynt/providers/chat_provider.dart';
import 'package:vynt/screens/login_pages/main_login_page.dart';
import 'package:vynt/screens/main_page.dart';
import 'controllers/scroll_monitor.dart';
import 'firebase_options.dart';
import 'constants/constants.dart' as constants;

Future main() async {
  await dotenv.load(fileName: '.env');

  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
  } catch (e) {
    if (e is FirebaseException && e.code == 'duplicate-app') {
      debugPrint('Firebase is already initialized natively.');
      await Firebase.initializeApp();
    } else {
      rethrow;
    }
  }

  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // TODO: Optimize the app resolution for iPad

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ScrollMonitor()),
        ChangeNotifierProvider(create: (_) => ThemeController()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => PostProvider()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
      ],
      child: const Main(),
    ),
  );
}

class Main extends StatelessWidget {
  const Main({super.key});

  @override
  Widget build(BuildContext context) {
    final brightness = MediaQuery.platformBrightnessOf(context);
    final themeController =
        Provider.of<ThemeController>(context, listen: false);
    Future.microtask(() {
      themeController.setThemeMode(brightness);
    });

    return Consumer<ThemeController>(
      builder: (context, themeController, child) {
        return MaterialApp(
          title: constants.appName,
          theme: themeController.lightTheme,
          darkTheme: themeController.darkTheme,
          themeMode:
              themeController.isDarkMode ? ThemeMode.dark : ThemeMode.light,
          home: const AuthWrapper(),
          debugShowCheckedModeBanner: false,
        );
      },
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        } else if (snapshot.hasData) {
          return const Home();
        } else {
          return const MainLoginPage();
        }
      },
    );
  }
}
