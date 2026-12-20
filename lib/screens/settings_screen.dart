import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../localization/app_language.dart';
import '../localization/app_strings.dart';

class SettingsScreen extends StatefulWidget {
  final bool autoWatering;
  final ValueChanged<bool> onAutoWateringChanged;

  const SettingsScreen({
    super.key,
    required this.autoWatering,
    required this.onAutoWateringChanged,
  });

  @override
  State<SettingsScreen> createState() =>
      _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final device = FirebaseFirestore.instance
      .collection('pico01')
      .doc('devices');

  double soilThreshold = 30;
  double wateringDuration = 5;

  bool notificationEnabled = true;
  bool autoWatering = false;
  final targetLightController = TextEditingController(text: '100000');
  final lampLuxController = TextEditingController(text: '0');

  @override
  void dispose() {
    _heartbeatTimer?.cancel();
    _deviceSubscription?.cancel();
    targetLightController.dispose();
    lampLuxController.dispose();
    super.dispose();
  }

  bool loading = true;
  bool saving = false;
  bool changingLanguage = false;

  String? error;
  String deviceName = 'Pico WH';
  Timestamp? _lastUpdated;
  Timer? _heartbeatTimer;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _deviceSubscription;

  bool get online {
    final timestamp = _lastUpdated;
    if (timestamp == null) return false;
    final age = DateTime.now().difference(timestamp.toDate());
    return !age.isNegative && age < const Duration(seconds: 180);
  }

  String get lastCommunication {
    final timestamp = _lastUpdated;
    if (timestamp == null) return '--:--';
    final date = timestamp.toDate().toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${date.year}/${two(date.month)}/${two(date.day)} '
        '${two(date.hour)}:${two(date.minute)}:${two(date.second)}';
  }

  String tr(String key) {
    return AppStrings.tr(key);
  }

  String bilingual(String ja, String my) {
    return appLanguage.isMyanmar ? my : ja;
  }

  @override
  void initState() {
    super.initState();
    loadSettings();
    _deviceSubscription = device.snapshots().listen((snapshot) {
      if (!mounted) return;
      final data = snapshot.data();
      final timestamp = data?['lastUpdated'];
      setState(() {
        _lastUpdated = timestamp is Timestamp ? timestamp : null;
      });
    }, onError: (Object error) {
      if (!mounted) return;
      setState(() => _lastUpdated = null);
    });
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
  }

  // Firebaseから設定を取得
  Future<void> loadSettings() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final data = (await device.get(
        const GetOptions(source: Source.server),
      )).data();

      if (data == null) {
        throw StateError(tr('no_data'));
      }

      if (!mounted) return;

      setState(() {
        autoWatering = data['autoWatering'] == true;
        targetLightController.text = (data['targetLight'] as num? ?? 100000).toString();
        lampLuxController.text = (data['lampLux'] as num? ?? 0).toString();

        soilThreshold =
            ((data['soilThreshold'] as num?) ?? 30)
                .toDouble()
                .clamp(10.0, 60.0)
                .toDouble();

        wateringDuration =
            ((data['wateringDuration'] as num?) ?? 5)
                .toDouble()
                .clamp(1.0, 10.0)
                .toDouble();

        notificationEnabled =
            data['notificationEnabled'] == true;

        deviceName =
            data['deviceName'] as String? ?? 'Pico WH';


      });
    } catch (e) {
      if (mounted) {
        setState(() => error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  // Firebaseに設定を保存
  Future<void> saveSettings() async {
    if (loading || saving || error != null) return;

    final target = double.tryParse(targetLightController.text.trim());
    final lamp = double.tryParse(lampLuxController.text.trim());
    if (target == null || !target.isFinite || target <= 0 ||
        lamp == null || !lamp.isFinite || lamp < 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(bilingual(
          '目標光量は0より大きく、追加照度は0以上の数値を入力してください。',
          'ရည်မှန်းချက်ကို 0 ထက်ကြီးသော ဂဏန်း၊ အပိုအလင်းအားကို 0 နှင့်အထက် ထည့်ပါ။',
        )),
      ));
      return;
    }
    setState(() => saving = true);

    try {
      await device.update({
        'autoWatering': autoWatering,
        'soilThreshold': soilThreshold.round(),
        'wateringDuration': wateringDuration.round(),
        'notificationEnabled': notificationEnabled,
        'targetLight': target,
        'lampLux': lamp,
      });

      if (!mounted) return;

      widget.onAutoWateringChanged(autoWatering);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('settings_saved')),
          backgroundColor: const Color(0xFF166534),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${bilingual(
              '保存エラー',
              'သိမ်းဆည်း၍ မရပါ',
            )}: $e',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  // 言語変更
  Future<void> changeLanguage(String? value) async {
    if (value == null || changingLanguage) return;

    setState(() => changingLanguage = true);

    try {
      await appLanguage.changeLanguage(value);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            bilingual(
              '言語の変更に失敗しました',
              'ဘာသာစကား ပြောင်းလဲ၍ မရပါ',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => changingLanguage = false);
      }
    }
  }

  // 設定カード
  Widget sectionCard({
    required String title,
    required IconData icon,
    required Color color,
    required List<Widget> children,
  }) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 28),

                const SizedBox(width: 10),

                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),
            const Divider(),

            ...children,
          ],
        ),
      ),
    );
  }

  // 情報表示
  Widget informationRow(
    String title,
    String value, {
    Color color = Colors.grey,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(title),
          ),

          const SizedBox(width: 12),

          Flexible(
            flex: 2,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 言語設定カード
  Widget languageCard() {
    return sectionCard(
      title: tr('language_settings'),
      icon: Icons.language,
      color: Colors.green,
      children: [
        DropdownButton<String>(
          value: appLanguage.languageCode,
          isExpanded: true,
          icon: const Icon(Icons.arrow_drop_down),
          items: const [
            DropdownMenuItem(
              value: 'ja',
              child: Text('日本語'),
            ),
            DropdownMenuItem(
              value: 'my',
              child: Text('မြန်မာဘာသာ'),
            ),
          ],
          onChanged:
              changingLanguage ? null : changeLanguage,
        ),

        const SizedBox(height: 8),

        Text(
          bilingual(
            'アプリの表示言語を変更します。',
            'App တစ်ခုလုံး၏ ဘာသာစကားကို ပြောင်းလဲနိုင်ပါသည်။',
          ),
          style: const TextStyle(
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appLanguage,
      builder: (context, child) {
        return buildSettingsPage();
      },
    );
  }

  Widget buildSettingsPage() {
    if (loading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (error != null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            languageCard(),

            Text(
              '${bilingual(
                '設定取得エラー',
                'ဆက်တင်များ ရယူ၍ မရပါ',
              )}: $error',
              textAlign: TextAlign.center,
            ),

            OutlinedButton(
              onPressed: loadSettings,
              child: Text(tr('retry')),
            ),

            TextButton(
              onPressed: () async {
                await FirebaseAuth.instance.signOut();
              },
              child: Text(tr('logout')),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('settings'),
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF166534),
            ),
          ),

          const SizedBox(height: 8),

          Text(
            bilingual(
              '栽培システムの設定を管理',
              'စိုက်ပျိုးရေးစနစ် ဆက်တင်များကို စီမံရန်',
            ),
            style: const TextStyle(color: Colors.grey),
          ),

          const SizedBox(height: 6),

          Text(
            bilingual(
              'Firebase 設定データ',
              'Firebase ဆက်တင် အချက်အလက်',
            ),
          ),

          const SizedBox(height: 20),

          // ==========================
          // 言語設定
          // ==========================

          languageCard(),

          // ==========================
          // デバイス接続
          // ==========================

          sectionCard(
            title: bilingual(
              'デバイス接続',
              'စက်ပစ္စည်း ချိတ်ဆက်မှု',
            ),
            icon: Icons.wifi,
            color: Colors.blue,
            children: [
              informationRow(
                tr('device_name'),
                deviceName,
              ),

              informationRow(
                bilingual(
                  '接続状態',
                  'ချိတ်ဆက်မှု',
                ),
                _lastUpdated == null
                    ? bilingual('● 未確認', '● မစစ်ဆေးရသေးပါ')
                    : online
                        ? '● ${tr('online')}'
                        : '● ${tr('offline')}',
                color: _lastUpdated == null
                    ? Colors.grey
                    : online ? Colors.green : Colors.red,
              ),

              informationRow(
                tr('last_communication'),
                lastCommunication,
              ),
            ],
          ),

          // ==========================
          // 水やり設定
          // ==========================

          sectionCard(
            title: tr('watering_settings'),
            icon: Icons.water_drop,
            color: Colors.blue,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr('auto_watering')),
                subtitle: Text(
                  bilingual(
                    '土壌水分に応じて水やり',
                    'မြေဆီလွှာစိုထိုင်းဆအလိုက် ရေလောင်းခြင်း',
                  ),
                ),
                value: autoWatering,
                onChanged: saving
                    ? null
                    : (value) {
                        setState(() {
                          autoWatering = value;
                        });
                      },
              ),

              const Divider(),

              informationRow(
                tr('soil_threshold'),
                '${soilThreshold.round()}%',
                color: Colors.green,
              ),

              Slider(
                value: soilThreshold,
                min: 10,
                max: 60,
                divisions: 10,
                label: '${soilThreshold.round()}%',
                activeColor: Colors.green,
                onChanged: saving
                    ? null
                    : (value) {
                        setState(() {
                          soilThreshold = value;
                        });
                      },
              ),

              Text(
                bilingual(
                  '設定値未満で自動水やりを開始（実機制御は準備中）',
                  'သတ်မှတ်တန်ဖိုးအောက် ရောက်လျှင် အလိုအလျောက် ရေလောင်းမည်။ (စက်ပစ္စည်းထိန်းချုပ်မှု ပြင်ဆင်နေဆဲ)',
                ),
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),

              const Divider(),

              informationRow(
                tr('watering_duration'),
                '${wateringDuration.round()} ${tr('seconds')}',
                color: Colors.green,
              ),

              Slider(
                value: wateringDuration,
                min: 1,
                max: 10,
                divisions: 9,
                label:
                    '${wateringDuration.round()} ${tr('seconds')}',
                activeColor: Colors.green,
                onChanged: saving
                    ? null
                    : (value) {
                        setState(() {
                          wateringDuration = value;
                        });
                      },
              ),
            ],
          ),

          // ==========================
          // 光量管理設定
          // ==========================

          sectionCard(
            title: bilingual('光量管理設定', 'အလင်းရောင် စီမံခန့်ခွဲမှု'),
            icon: Icons.wb_sunny_outlined,
            color: Colors.orange,
            children: [
              TextField(
                controller: targetLightController,
                enabled: !saving,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: bilingual('目標光量', 'ရည်မှန်းထားသော အလင်းရောင်'),
                  suffixText: 'lx·h',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Text(bilingual('仮の目標値です。植物に必要な光量を保証するものではありません。',
                'ယာယီရည်မှန်းချက်သာ ဖြစ်ပြီး အပင်အတွက် လုံလောက်မှုကို အာမမခံပါ။')),
              const SizedBox(height: 16),
              TextField(
                controller: lampLuxController,
                enabled: !saving,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: bilingual('育成ライトの追加照度', 'မီးမှရရှိသော အပိုအလင်းအား'),
                  suffixText: 'lx',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Text(bilingual('同じ位置・同じ周囲の明るさで点灯時と消灯時の照度差を入力してください。未測定なら0。',
                'နေရာနှင့် ပတ်ဝန်းကျင်အလင်းတူညီချိန် မီးဖွင့်ထားသောတန်ဖိုးမှ မီးပိတ်ထားသောတန်ဖိုးကို နုတ်ပြီး ထည့်ပါ။ မတိုင်းရသေးလျှင် 0 ထားပါ။')),
              const Divider(),
              informationRow(bilingual('タイマー', 'Timer'), '3H / 9H / 12H'),
              Text(bilingual('タイマーは手動設定です。残りの昼間の時間と夜間の休息を考慮してください。',
                'Timer ကို ကိုယ်တိုင်သတ်မှတ်ပါ။ ကျန်ရှိသော နေ့အချိန်နှင့် ညဘက်အနားယူချိန်ကို ထည့်တွက်ပါ။')),
            ],
          ),

          // ==========================
          // 通知設定
          // ==========================

          sectionCard(
            title: tr('notification_settings'),
            icon: Icons.notifications,
            color: Colors.orange,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  bilingual(
                    'スマホ通知',
                    'ဖုန်းသို့ အသိပေးချက်',
                  ),
                ),
                subtitle: Text(
                  bilingual(
                    '通知機能は準備中',
                    'အသိပေးစနစ် ပြင်ဆင်နေဆဲ',
                  ),
                ),
                value: notificationEnabled,
                onChanged: saving
                    ? null
                    : (value) {
                        setState(() {
                          notificationEnabled = value;
                        });
                      },
              ),
            ],
          ),

          // ==========================
          // アカウント
          // ==========================

          sectionCard(
            title: bilingual(
              'アカウント',
              'အကောင့်',
            ),
            icon: Icons.person,
            color: Colors.green,
            children: [
              Text(
                FirebaseAuth.instance.currentUser?.email ??
                    '',
              ),

              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.logout),
                  label: Text(tr('logout')),
                  onPressed: saving
                      ? null
                      : () async {
                          await FirebaseAuth.instance.signOut();
                        },
                ),
              ),
            ],
          ),

          // ==========================
          // アプリ情報
          // ==========================

          sectionCard(
            title: bilingual(
              'アプリ情報',
              'App အချက်အလက်',
            ),
            icon: Icons.info_outline,
            color: Colors.green,
            children: [
              informationRow(
                bilingual('アプリ名', 'App အမည်'),
                'Smart Farm',
              ),

              informationRow(
                bilingual('バージョン', 'ဗားရှင်း'),
                '1.0.0',
              ),

              informationRow(
                bilingual('開発環境', 'ဖန်တီးသည့်စနစ်'),
                'Flutter Web',
              ),
            ],
          ),

          // ==========================
          // 保存ボタン
          // ==========================

          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              onPressed: saving ? null : saveSettings,

              icon: saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.save),

              label: Text(
                saving
                    ? tr('saving')
                    : tr('save_settings'),
                style: const TextStyle(fontSize: 16),
              ),

              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF166534),
              ),
            ),
          ),

          const SizedBox(height: 20),
        ],
      ),
    );
  }
}