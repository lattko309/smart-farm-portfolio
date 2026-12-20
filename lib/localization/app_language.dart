import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppLanguage extends ChangeNotifier {
  static const String _key = 'app_language';

  String _languageCode = 'ja';

  String get languageCode => _languageCode;

  bool get isMyanmar => _languageCode == 'my';

  Locale get locale => Locale(_languageCode);

  // 保存された言語を読み込む
  Future<void> loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();

    final savedLanguage = prefs.getString(_key);

    _languageCode = savedLanguage == 'my' ? 'my' : 'ja';

    notifyListeners();
  }

  // 言語を変更する
  Future<void> changeLanguage(String languageCode) async {
    if (languageCode != 'ja' && languageCode != 'my') {
      return;
    }

    if (_languageCode == languageCode) {
      return;
    }

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(_key, languageCode);

    _languageCode = languageCode;

    notifyListeners();
  }
}

// アプリ全体で使用する言語管理
final appLanguage = AppLanguage();