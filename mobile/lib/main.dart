import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final token = prefs.getString('srs_token');
  User? initialUser;
  final savedUser = prefs.getString('srs_user');
  if (token != null && token.isNotEmpty && savedUser != null) {
    try {
      final decoded = jsonDecode(savedUser);
      if (decoded is Map<String, dynamic>) initialUser = User.fromJson(decoded);
    } on FormatException {
      await prefs.remove('srs_user');
      await prefs.remove('srs_token');
    }
  }
  runApp(SmartRoadApp(initialUser: initialUser));
}

class SmartRoadApp extends StatefulWidget {
  const SmartRoadApp({super.key, this.initialUser});

  final User? initialUser;

  @override
  State<SmartRoadApp> createState() => _SmartRoadAppState();
}

class _SmartRoadAppState extends State<SmartRoadApp> {
  User? currentUser;

  @override
  void initState() {
    super.initState();
    currentUser = widget.initialUser;
  }

  void onLogin(User user) => setState(() => currentUser = user);

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('srs_token');
    await prefs.remove('srs_user');
    if (mounted) setState(() => currentUser = null);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SmartRoad S.O.S',
      debugShowCheckedModeBanner: false,
      theme: buildDarkTheme(),
      home: currentUser == null
          ? LoginScreen(onLogin: onLogin)
          : HomeScreen(user: currentUser!, onLogout: logout),
    );
  }
}