import 'package:audioplayers/audioplayers.dart';
import 'package:dog_doing/app/app.dart';
import 'package:dog_doing/core/data/game_settings_repository.dart';
import 'package:dog_doing/features/leaderboard/data/leaderboard_service.dart';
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
  // 讓 BGM 與遊戲內多個短音效共用音訊焦點，避免 Android 上短音效一播就把背景樂打斷。
  try {
    await AudioPlayer.global.setAudioContext(
      AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build(),
    );
  } catch (_) {}
  final prefs = await SharedPreferences.getInstance();
  final leaderboard = LeaderboardService(prefs);
  final gameSettings = GameSettingsRepository(prefs);
  runApp(DaoDunApp(leaderboard: leaderboard, gameSettings: gameSettings));
}
