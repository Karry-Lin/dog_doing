import 'package:dog_doing/app/app.dart';
import 'package:dog_doing/data/game_settings_repository.dart';
import 'package:dog_doing/data/leaderboard_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarContrastEnforced: false,
    ),
  );
  final prefs = await SharedPreferences.getInstance();
  final leaderboard = LeaderboardService(prefs);
  final gameSettings = GameSettingsRepository(prefs);
  runApp(DaoDunApp(leaderboard: leaderboard, gameSettings: gameSettings));
}
