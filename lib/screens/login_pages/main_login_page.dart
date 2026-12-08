import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:vynt/screens/login_pages/signup_page.dart';
import 'package:vynt/screens/main_page.dart';
import 'package:vynt/widgets/login_pages_widgets/onboarding_widgets.dart';

import 'package:vynt/providers/auth_provider.dart';

import 'login_page.dart';

class MainLoginPage extends StatefulWidget {
  const MainLoginPage({super.key});

  @override
  State<MainLoginPage> createState() => _MainLoginPageState();
}

class _MainLoginPageState extends State<MainLoginPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              "assets/icons/logo/vynt_logo.png",
              width: 150,
              height: 150,
            ),
            const SizedBox(height: 20),
            Text(
              "Welcome to Vynt",
              style: TextStyle(
                fontFamily: "AB",
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).textTheme.bodyLarge?.color,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              "Log in or register to explore your journey.",
              style: TextStyle(
                fontFamily: "AB",
                fontSize: 16,
                color: Theme.of(context).textTheme.bodyMedium?.color,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 30),
            const _ActionButtons(),
          ],
        ),
      ),
    );
  }
}

class _ActionButtons extends StatelessWidget {
  const _ActionButtons();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 150,
              height: 60,
              child: CupertinoButton.filled(
                borderRadius: BorderRadius.circular(25),
                pressedOpacity: 0.8,
                onPressed: () {
                  Navigator.push(
                    context,
                    CupertinoPageRoute(builder: (context) => const LoginPage()),
                  );
                },
                child: const Text('Log in'),
              ),
            ),
            const SizedBox(width: 20),
            SizedBox(
              width: 150,
              height: 60,
              child: CupertinoButton.tinted(
                borderRadius: BorderRadius.circular(25),
                pressedOpacity: 0.8,
                onPressed: () {
                  Navigator.push(
                    context,
                    CupertinoPageRoute(
                        builder: (context) => const SignupPage()),
                  );
                },
                child: const Text('Register Now'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        LineSeparatorWithText(
          text: 'OR',
          lineColor:
              Theme.of(context).textTheme.bodyLarge?.color ?? Colors.grey,
          textColor:
              Theme.of(context).textTheme.bodyLarge?.color ?? Colors.grey,
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SquareTile(
              onTap: () async {
                final authProvider = Provider.of<AuthProvider>(context, listen: false);
                if (await authProvider.signInWithGoogle()) {
                  if (context.mounted) {
                    Navigator.pushAndRemoveUntil(
                      context,
                      CupertinoPageRoute(
                        builder: (context) => const Home(),
                      ),
                      (Route<dynamic> route) => false,
                    );
                  }
                }
              },
              imagePath: 'assets/icons/icon_google.svg',
              imageHeight: 50,
            ),
            const SizedBox(width: 25),
            SquareTile(
              onTap: () async {
                final authProvider =
                    Provider.of<AuthProvider>(context, listen: false);
                if (await authProvider.signInWithApple()) {
                  if (context.mounted) {
                    Navigator.pushAndRemoveUntil(
                      context,
                      CupertinoPageRoute(
                        builder: (context) => const Home(),
                      ),
                      (Route<dynamic> route) => false,
                    );
                  }
                }
              },
              imagePath: 'assets/icons/icon_apple.svg',
              imageHeight: 50,
            ),
          ],
        ),
      ],
    );
  }
}
