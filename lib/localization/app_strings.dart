import 'app_language.dart';

class AppStrings {
  static String tr(String key) {
    final language = appLanguage.languageCode;

    return _translations[language]?[key] ?? _translations['ja']?[key] ?? key;
  }

  static const Map<String, Map<String, String>> _translations = {
    'ja': {
      // Navigation
      'home': 'ホーム',
      'graph': 'グラフ',
      'history': '履歴',
      'settings': '設定',

      // Home
      'plant_name': '栽培管理システム',
      'app_description': 'スマート栽培システム',
      'temperature': '温度',
      'humidity': '湿度',
      'soil_moisture': '土壌水分',
      'light': '照度',
      'online': '接続中',
      'offline': '未接続',
      'auto_watering': '自動水やり',
      'pump_status': 'ポンプ状態',
      'grow_light': '育成ライト',
      'water_now': '今すぐ水やり',
      'watering_preparing': '水やり制御は準備中です',

      // Settings
      'language_settings': '言語設定',
      'watering_settings': '水やり設定',
      'lighting_settings': '照明設定',
      'notification_settings': '通知設定',
      'device_settings': 'デバイス情報',
      'soil_threshold': '土壌水分しきい値',
      'watering_duration': '水やり時間',
      'auto_lighting': '自動照明',
      'lighting_time': '自動照明時間',
      'lighting_description': '照度に応じて自動で点灯・消灯',
      'notification': '通知',
      'device_name': 'デバイス名',
      'connection_status': '接続状態',
      'last_communication': '最終通信',
      'save_settings': '設定を保存',
      'settings_saved': '設定を保存しました',
      'saving': '保存中...',
      'preparing': '準備中',
      'hardware_preparing': '実機制御は準備中',
      'logout': 'ログアウト',
      'seconds': '秒',

      // Graph
      'sensor_graph': 'センサーグラフ',
      'sensor_data': 'センサーデータ',
      'today': '今日',
      'no_data': 'データがありません',

      // History
      'cultivation_history': '栽培履歴',
      'history_description': '水やり・センサー・照明・警告の記録',
      'today_watering': '今日の水やり',
      'today_warnings': '今日の警告',
      'all': 'すべて',
      'watering': '水やり',
      'sensor': 'センサー',
      'lighting': '照明',
      'warning': '警告',
      'no_history': '履歴がありません',
      'unknown_date': '日時不明',
      'times': '回',
      'records': '件',

      // Login
      'login': 'ログイン',
      'email': 'メールアドレス',
      'password': 'パスワード',
      'login_failed': 'ログインに失敗しました',

      // Common
      'loading': '読み込み中...',
      'error': 'エラー',
      'retry': '再試行',
      'cancel': 'キャンセル',
      'confirm': '確認',
      'on': 'ON',
      'off': 'OFF',
    },

    'my': {
      // Navigation
      'home': 'ပင်မ',
      'graph': 'ဂရပ်',
      'history': 'မှတ်တမ်း',
      'settings': 'ဆက်တင်',

      // Home
      'plant_name': 'စိုက်ပျိုးရေး စောင့်ကြည့်စနစ်',
      'app_description': 'စမတ်စိုက်ပျိုးရေးစနစ်',
      'temperature': 'အပူချိန်',
      'humidity': 'လေထုစိုထိုင်းဆ',
      'soil_moisture': 'မြေဆီလွှာစိုထိုင်းဆ',
      'light': 'အလင်းရောင်',
      'online': 'ချိတ်ဆက်ထားသည်',
      'offline': 'ချိတ်ဆက်မထားပါ',
      'auto_watering': 'အလိုအလျောက် ရေလောင်းခြင်း',
      'pump_status': 'ရေစုပ်စက် အခြေအနေ',
      'grow_light': 'အပင်စိုက်ပျိုးရေးမီး',
      'water_now': 'ယခု ရေလောင်းမည်',
      'watering_preparing': 'ရေလောင်းစနစ် ပြင်ဆင်နေဆဲ',

      // Settings
      'language_settings': 'ဘာသာစကား',
      'watering_settings': 'ရေလောင်းစနစ်',
      'lighting_settings': 'အလင်းရောင်စနစ်',
      'notification_settings': 'အသိပေးချက် ဆက်တင်',
      'device_settings': 'စက်ပစ္စည်း အချက်အလက်',
      'soil_threshold': 'မြေဆီလွှာစိုထိုင်းဆ သတ်မှတ်ချက်',
      'watering_duration': 'ရေလောင်းကြာချိန်',
      'auto_lighting': 'အလိုအလျောက် မီးထိန်းချုပ်ခြင်း',
      'lighting_time': 'မီးဖွင့်နိုင်သည့်အချိန်',
      'lighting_description': 'အလင်းရောင်အလိုက် မီးဖွင့်ပိတ်ခြင်း',
      'notification': 'အသိပေးချက်',
      'device_name': 'စက်ပစ္စည်းအမည်',
      'connection_status': 'ချိတ်ဆက်မှု အခြေအနေ',
      'last_communication': 'နောက်ဆုံးဆက်သွယ်ချိန်',
      'save_settings': 'ဆက်တင်များ သိမ်းမည်',
      'settings_saved': 'ဆက်တင်များ သိမ်းပြီးပါပြီ',
      'saving': 'သိမ်းဆည်းနေသည်...',
      'preparing': 'ပြင်ဆင်နေဆဲ',
      'hardware_preparing': 'စက်ပစ္စည်းထိန်းချုပ်မှု ပြင်ဆင်နေဆဲ',
      'logout': 'အကောင့်မှ ထွက်မည်',
      'seconds': 'စက္ကန့်',

      // Graph
      'sensor_graph': 'အာရုံခံကိရိယာ ဂရပ်',
      'sensor_data': 'အာရုံခံကိရိယာ အချက်အလက်',
      'today': 'ယနေ့',
      'no_data': 'အချက်အလက် မရှိသေးပါ',

      // History
      'cultivation_history': 'စိုက်ပျိုးရေး မှတ်တမ်း',
      'history_description':
          'ရေလောင်းခြင်း၊ အလင်းရောင်နှင့် သတိပေးချက်မှတ်တမ်းများ',
      'today_watering': 'ယနေ့ ရေလောင်းမှု',
      'today_warnings': 'ယနေ့ သတိပေးချက်',
      'all': 'အားလုံး',
      'watering': 'ရေလောင်းခြင်း',
      'sensor': 'အာရုံခံကိရိယာ',
      'lighting': 'အလင်းရောင်',
      'warning': 'သတိပေးချက်',
      'no_history': 'မှတ်တမ်း မရှိသေးပါ',
      'unknown_date': 'အချိန် မသိရပါ',
      'times': 'ကြိမ်',
      'records': 'ခု',

      // Login
      'login': 'အကောင့်ဝင်မည်',
      'email': 'အီးမေးလ်',
      'password': 'စကားဝှက်',
      'login_failed': 'အကောင့်ဝင်၍ မရပါ',

      // Common
      'loading': 'ဖတ်ယူနေသည်...',
      'error': 'အမှား',
      'retry': 'ထပ်မံကြိုးစားမည်',
      'cancel': 'ပယ်ဖျက်မည်',
      'confirm': 'အတည်ပြုမည်',
      'on': 'ဖွင့်',
      'off': 'ပိတ်',
    },
  };
}
