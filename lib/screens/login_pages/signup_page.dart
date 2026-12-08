import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:rounded_loading_button_plus/rounded_loading_button.dart';

import 'package:vynt/screens/login_pages/login_page.dart';

import '../../providers/auth_provider.dart';
import '../../widgets/login_pages_widgets/onboarding_widgets.dart';
import '../main_page.dart';
import 'profile_setup_page.dart';
import 'package:provider/provider.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        forceMaterialTransparency: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 50.0, sigmaY: 50.0),
            child: Container(
              color: Colors.transparent,
            ),
          ),
        ),
        leading: IconButton(
          icon: Icon(
            CupertinoIcons.back,
            color: textTheme.bodyLarge?.color ?? Colors.black,
          ),
          highlightColor: Colors.transparent,
          onPressed: () {
            Navigator.pop(context);
          },
        ),
      ),
      resizeToAvoidBottomInset: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                "assets/icons/logo/vynt_logo.png",
                width: 150,
                height: 150,
              ),
              Text(
                "Create Account",
                style: TextStyle(
                  fontFamily: "AB",
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: textTheme.bodyLarge?.color ?? Colors.black,
                ),
                textAlign: TextAlign.center,
              ),
              Text(
                "Sign up to start your journey.",
                style: TextStyle(
                  fontFamily: "AB",
                  fontSize: 16,
                  color: textTheme.bodySmall?.color ?? Colors.black,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              const _SignupForm(),
              const SizedBox(height: 20),
              _LoginText(),
              const SizedBox(height: 20),
              LineSeparatorWithText(
                text: 'OR',
                lineColor: textTheme.bodyLarge?.color ?? Colors.grey,
                textColor: textTheme.bodyLarge?.color ?? Colors.grey,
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
                      final authProvider = Provider.of<AuthProvider>(context, listen: false);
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
          ),
        ),
      ),
    );
  }
}

class _SignupForm extends StatefulWidget {
  const _SignupForm();

  @override
  State<_SignupForm> createState() => _SignupFormState();
}

class _SignupFormState extends State<_SignupForm> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final RoundedLoadingButtonController _loadingButtonController =
    RoundedLoadingButtonController();
  String _errorMessage = '';
  bool _isPasswordVisible = false;

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _errorMessage = '';
    });

    if (_nameController.text.isEmpty) {
      setState(() {
        _loadingButtonController.reset();
        _errorMessage = 'Name cannot be empty.';
      });
      return;
    } else if (_usernameController.text.isEmpty) {
      setState(() {
        _loadingButtonController.reset();
        _errorMessage = 'Username cannot be empty.';
      });
      return;
    } else if (_emailController.text.isEmpty) {
      setState(() {
        _loadingButtonController.reset();
        _errorMessage = 'Email cannot be empty.';
      });
      return;
    } else if (_passwordController.text.isEmpty) {
      setState(() {
        _loadingButtonController.reset();
        _errorMessage = 'Password cannot be empty.';
      });
      return;
    }

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final success = await authProvider.registerWithEmail(
        _emailController.text.trim(),
        _passwordController.text,
        _usernameController.text.trim(),
        _nameController.text.trim(),
      );

      if (success) {
        _loadingButtonController.success();
        if (mounted) {
          Navigator.of(context).popUntil((route) => route.isFirst);
          Navigator.pushReplacement(
            context,
            CupertinoPageRoute(builder: (context) => const ProfileSetupPage()),
          );
        }
      } else {
        _loadingButtonController.reset();
        if (mounted) {
          setState(() {
            _errorMessage = 'Registration failed.';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'An error occurred: $e';
        });
        _loadingButtonController.reset();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 50),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (_errorMessage.isNotEmpty)
            Text(
              _errorMessage,
              style: TextStyle(color: Colors.red),
            ),
          const SizedBox(height: 10),
          TextField(
            controller: _nameController,
            decoration: InputDecoration(
              hintText: 'Full Name',
              hintStyle: TextStyle(color: textTheme.bodyMedium?.color),
              filled: true,
              fillColor: colorScheme.secondary,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide.none,
              ),
            ),
            style: TextStyle(color: textTheme.bodyMedium?.color),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _usernameController,
            decoration: InputDecoration(
              hintText: 'Username',
              hintStyle: TextStyle(color: textTheme.bodyMedium?.color),
              filled: true,
              fillColor: colorScheme.secondary,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide.none,
              ),
            ),
            style: TextStyle(color: textTheme.bodyMedium?.color),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _emailController,
            decoration: InputDecoration(
              hintText: 'Email',
              hintStyle: TextStyle(color: textTheme.bodyMedium?.color),
              filled: true,
              fillColor: colorScheme.secondary,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide.none,
              ),
            ),
            style: TextStyle(color: textTheme.bodyMedium?.color),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _passwordController,
            decoration: InputDecoration(
              hintText: 'Password',
              hintStyle: TextStyle(color: textTheme.bodyMedium?.color),
              filled: true,
              fillColor: colorScheme.secondary,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide.none,
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  _isPasswordVisible ? Icons.visibility : Icons.visibility_off,
                  color: textTheme.bodyMedium?.color,
                ),
                onPressed: () {
                  setState(() {
                    _isPasswordVisible = !_isPasswordVisible;
                  });
                },
                highlightColor: Colors.transparent,
                splashColor: Colors.transparent,
              ),
            ),
            obscureText: !_isPasswordVisible,
            style: TextStyle(color: textTheme.bodyMedium?.color),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: 150,
            height: 60,
            child: RoundedLoadingButton(
              color: colorScheme.primary,
              controller: _loadingButtonController,
              onPressed: _submit,
              completionCurve: Curves.easeInOut,
              elevation: 0.2,
              child: Text(
                'Sign up',
                style: TextStyle(color: colorScheme.secondary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginText extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        text: "Already have an account? ",
        style: TextStyle(
          color: Theme.of(context).textTheme.bodyMedium?.color,
        ),
        children: [
          TextSpan(
            text: 'Log in here!',
            style: TextStyle(
              color: Theme.of(context).colorScheme.tertiary,
              fontWeight: FontWeight.bold,
            ),
            recognizer: TapGestureRecognizer()
              ..onTap = () {
                Navigator.pushReplacement(
                  context,
                  CupertinoPageRoute(builder: (context) => const LoginPage()),
                );
              },
          ),
        ],
      ),
    );
  }
}
