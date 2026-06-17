import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/app_provider.dart';
import 'screens/login_screen.dart';
import 'screens/character_list_screen.dart';
import 'screens/chat_screen.dart';
import 'screens/api_settings_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SillyTavernApp());
}

class SillyTavernApp extends StatelessWidget {
  const SillyTavernApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppProvider()..loadConfig(),
      child: Consumer<AppProvider>(
        builder: (context, provider, _) {
          return MaterialApp(
            title: '酒馆AI 移动端',
            debugShowCheckedModeBanner: false,
            theme: _buildTheme(),
            initialRoute: provider.isConfigured ? '/character_list' : '/login',
            routes: {
              '/login': (context) => const LoginScreen(),
              '/character_list': (context) => const CharacterListScreen(),
              '/chat': (context) => const ChatScreen(),
              '/api_settings': (context) => const ApiSettingsScreen(),
            },
          );
        },
      ),
    );
  }

  ThemeData _buildTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF6C5CE7), // 紫色主题，与酒馆风格搭配
      brightness: Brightness.light,
    );

    return ThemeData(
      colorScheme: colorScheme,
      useMaterial3: true,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: colorScheme.onSurface,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}


