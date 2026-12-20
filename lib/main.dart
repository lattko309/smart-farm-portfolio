import 'dart:async';
import 'package:flutter/material.dart';
import 'screens/graph_screen.dart';
import 'screens/history_screen.dart';
import 'screens/settings_screen.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';
import 'screens/login_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'localization/app_language.dart';
import 'localization/app_strings.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.web);

  await appLanguage.loadLanguage();

  runApp(const SmartFarmApp());
}

class SmartFarmApp extends StatelessWidget {
  const SmartFarmApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appLanguage,
      builder: (context, child) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Smart Farm',
          theme: ThemeData(
            fontFamilyFallback: const ['NotoSansMyanmar'],
            colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
            useMaterial3: true,
            scaffoldBackgroundColor: const Color(0xFFF0F5EF),
          ),
          home: StreamBuilder<User?>(
            stream: FirebaseAuth.instance.authStateChanges(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }

              if (snapshot.hasData) {
                return HomeScreen();
              }

              return LoginScreen();
            },
          ),
        );
      },
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool autoWatering = false;
  int selectedIndex = 0;
  Timer? _heartbeatTimer;
  int manualPumpDuration = 5;
  bool sendingPumpRequest = false;
  bool sendingStopRequest = false;

  @override
  void initState() {
    super.initState();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _heartbeatTimer?.cancel();
    super.dispose();
  }

  final deviceStream = FirebaseFirestore.instance
      .collection('pico01')
      .doc('devices')
      .snapshots(includeMetadataChanges: true);

  String tr(String key) {
    return AppStrings.tr(key);
  }

  String bilingual(String ja, String my) {
    return appLanguage.isMyanmar ? my : ja;
  }

  Widget sensorCard(
    String title,
    String value,
    IconData icon,
    Color color,
    dynamic isReal,
  ) {
    final String sourceLabel = isReal == true
        ? bilingual('実測データ', 'အမှန်တကယ်တိုင်းတာမှု')
        : isReal == false
        ? bilingual('テストデータ', 'စမ်းသပ်ဒေတာ')
        : bilingual('未確認', 'မစစ်ဆေးရသေးပါ');

    final Color sourceColor = isReal == true
        ? Colors.green.shade700
        : isReal == false
        ? Colors.orange.shade800
        : Colors.grey;

    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 30),

            const SizedBox(height: 10),

            Text(
              title,
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),

            const SizedBox(height: 6),

            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),

            const SizedBox(height: 10),

            Row(
              children: [
                Icon(Icons.circle, size: 9, color: sourceColor),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    sourceLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: sourceColor,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  double? lightNumber(dynamic value) {
    if (value is! num || !value.isFinite) return null;
    return value.toDouble();
  }

  Widget lightRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget lightManagementCard(Map<String, dynamic> data) {
    final daily = lightNumber(data['dailyLight']);
    final target = lightNumber(data['targetLight']);
    final lamp = lightNumber(data['lampLux']);
    final hours = lightNumber(data['requiredLightHours']);
    final timer = lightNumber(data['recommendedTimer']);
    final progress = lightNumber(data['lightProgress']);
    final date = data['lightDate'];
    final dailyLightIsReal = data['dailyLightIsReal'];

    final sourceLabel = dailyLightIsReal == true
        ? bilingual('実測データから計算', 'အမှန်တကယ်တိုင်းတာမှုမှ တွက်ချက်ထားသည်')
        : dailyLightIsReal == false
        ? bilingual('テストデータ', 'စမ်းသပ်ဒေတာ')
        : bilingual('データの種類は未確認', 'ဒေတာအမျိုးအစား မသိရသေးပါ');

    final sourceColor = dailyLightIsReal == true
        ? Colors.green.shade700
        : dailyLightIsReal == false
        ? Colors.orange.shade800
        : Colors.grey;
    final jst = DateTime.now().toUtc().add(const Duration(hours: 9));
    final today =
        '${jst.year}-${jst.month.toString().padLeft(2, '0')}-${jst.day.toString().padLeft(2, '0')}';
    final valid =
        date == today &&
        daily != null &&
        daily >= 0 &&
        target != null &&
        target > 0 &&
        progress != null &&
        progress >= 0;
    final percent = valid ? progress.clamp(0.0, 100.0).toDouble() : 0.0;
    final calibrated = lamp != null && lamp > 0;
    final canRecommend = valid && calibrated && hours != null && hours >= 0;
    final unknown = bilingual('未計算', 'မတွက်ချက်ရသေးပါ');
    String recommendation = unknown;
    if (!valid) {
      recommendation = bilingual('今日のデータ待ち', 'ယနေ့ အချက်အလက် စောင့်နေသည်');
    } else if (daily >= target) {
      recommendation = bilingual('目標達成', 'ရည်မှန်းချက် ပြည့်မီပါပြီ');
    } else if (!calibrated) {
      recommendation = bilingual('測定準備中', 'တိုင်းတာရန် ပြင်ဆင်နေဆဲ');
    } else if (canRecommend) {
      if (timer == -1) {
        recommendation = bilingual('12時間超の不足', '၁၂ နာရီထက်ပို၍ လိုအပ်နေသည်');
      } else if (timer == 3 || timer == 9 || timer == 12) {
        recommendation = '${timer!.toInt()}H';
      }
    }
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.circle, size: 9, color: sourceColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    sourceLabel,
                    style: TextStyle(
                      color: sourceColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(bilingual('今日の光量達成率', 'ယနေ့ အလင်းရောင် ရရှိမှု')),
            Text(
              valid ? '${percent.toStringAsFixed(1)} %' : '--',
              style: const TextStyle(
                fontSize: 30,
                color: Colors.green,
                fontWeight: FontWeight.bold,
              ),
            ),
            LinearProgressIndicator(
              value: percent / 100,
              minHeight: 10,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 12),
            lightRow(
              bilingual('積算光量', 'စုစုပေါင်း အလင်းရောင်'),
              valid ? '${daily.toStringAsFixed(2)} lx·h' : '--',
            ),
            lightRow(
              bilingual('目標光量', 'ရည်မှန်းထားသော အလင်းရောင်'),
              target != null && target > 0
                  ? '${target.toStringAsFixed(0)} lx·h'
                  : '--',
            ),
            lightRow(
              bilingual('ライトの追加照度', 'မီးမှရရှိသော အပိုအလင်းအား'),
              calibrated ? '${lamp.toStringAsFixed(0)} lx' : unknown,
            ),
            const Divider(),
            lightRow(
              bilingual('必要な照明時間（概算）', 'ခန့်မှန်း မီးဖွင့်ချိန်'),
              valid && daily >= target
                  ? '0 h'
                  : canRecommend
                  ? '${hours.toStringAsFixed(2)} h'
                  : unknown,
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F5EF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bilingual('おすすめタイマー（参考）', 'Timer အကြံပြုချက် (ခန့်မှန်း)'),
                  ),
                  Text(
                    recommendation,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    bilingual(
                      '手動で設定してください。夜間の休息時間と残りの昼間の時間を考慮してください。',
                      'Timer ကို ကိုယ်တိုင်သတ်မှတ်ပါ။ ညဘက် အနားယူချိန်နှင့် ကျန်ရှိသော နေ့အချိန်ကို ထည့်တွက်ပါ။',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool validCommandId(dynamic id) =>
      id is String && id.isNotEmpty && id.length <= 128 && id != 'idle';

  bool controlFieldsReady(Map<String, dynamic> data) =>
      data['pumpStatus'] is bool &&
      data['manualPumpRequestId'] is String &&
      data['manualPumpHandledId'] is String &&
      data['manualStopRequestId'] is String &&
      data['manualStopHandledId'] is String &&
      data['manualStopTargetId'] is String;

  Future<void> requestManualPump() async {
    if (sendingPumpRequest || sendingStopRequest) return;
    final duration = manualPumpDuration;
    setState(() => sendingPumpRequest = true);
    try {
      final ref = FirebaseFirestore.instance
          .collection('pico01')
          .doc('devices');
      final id = FirebaseFirestore.instance.collection('pico01').doc().id;
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final doc = await transaction.get(ref);
        final data = doc.data();
        if (data == null || !controlFieldsReady(data)) {
          throw StateError('Device control fields unavailable');
        }
        final updated = data['lastUpdated'];
        if (updated is! Timestamp) throw StateError('Device status unknown');
        final age = DateTime.now().difference(updated.toDate());
        if (age.isNegative || age.inSeconds >= 180) {
          throw StateError('Device offline');
        }
        if (duration < 1 ||
            duration > 10 ||
            data['pumpStatus'] != false ||
            data['manualPumpRequestId'] != data['manualPumpHandledId'] ||
            data['manualStopRequestId'] != data['manualStopHandledId']) {
          throw StateError('Device busy');
        }
        transaction.update(ref, {
          'manualPumpRequestId': id,
          'manualPumpDuration': duration,
          'manualPumpRequestedAt': FieldValue.serverTimestamp(),
        });
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            bilingual('START要求を送信しました', 'START command ပို့ပြီးပါပြီ'),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(bilingual('送信エラー: $error', 'ပို့၍မရပါ: $error')),
        ),
      );
    } finally {
      if (mounted) setState(() => sendingPumpRequest = false);
    }
  }

  Future<void> requestManualStop(String targetId) async {
    if (sendingStopRequest || sendingPumpRequest || !validCommandId(targetId)) {
      return;
    }
    setState(() => sendingStopRequest = true);
    try {
      final ref = FirebaseFirestore.instance
          .collection('pico01')
          .doc('devices');
      final id = FirebaseFirestore.instance.collection('pico01').doc().id;
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snapshot = await transaction.get(ref);
        final data = snapshot.data();
        if (data == null || !controlFieldsReady(data)) {
          throw StateError('Device control fields unavailable');
        }
        if (data['manualPumpRequestId'] != targetId) {
          throw StateError('START changed; refresh and retry');
        }
        final active = data['pumpStatus'] == true;
        final pending =
            data['manualPumpRequestId'] != data['manualPumpHandledId'];
        if (!active && !pending) throw StateError('No active or pending START');
        if (data['manualStopRequestId'] != data['manualStopHandledId'] &&
            data['manualStopTargetId'] == targetId) {
          throw StateError('STOP already pending');
        }
        transaction.update(ref, {
          'manualStopRequestId': id,
          'manualStopTargetId': targetId,
          'manualStopRequestedAt': FieldValue.serverTimestamp(),
        });
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            bilingual(
              'STOP要求を送信しました。応答待ちです。',
              'STOP ပို့ပြီးပါပြီ။ အတည်ပြုချက် စောင့်နေသည်။',
            ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            bilingual('STOP送信エラー: $error', 'STOP ပို့၍မရပါ: $error'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => sendingStopRequest = false);
    }
  }

  Widget homePage() {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: deviceStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text(
              '${bilingual('データ取得エラー', 'အချက်အလက် ရယူ၍မရပါ')}\n${snapshot.error}',
              textAlign: TextAlign.center,
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final data = snapshot.data?.data();

        if (data == null) {
          return Center(child: Text(tr('no_data')));
        }

        final temperature = (data['temperature'] as num?)?.toDouble() ?? 0;

        final humidity = (data['humidity'] as num?)?.toDouble() ?? 0;

        final soilMoisture = (data['soilMoisture'] as num?)?.toDouble() ?? 0;

        final light = (data['light'] as num?)?.toDouble() ?? 0;

        final lastUpdated = data['lastUpdated'];
        final age = lastUpdated is Timestamp
            ? DateTime.now().difference(lastUpdated.toDate())
            : null;
        final online =
            age != null &&
            !age.isNegative &&
            age < const Duration(seconds: 180);

        final updatedAt = lastUpdated is Timestamp
            ? lastUpdated.toDate().toUtc().add(const Duration(hours: 9))
            : null;

        final updatedTime = updatedAt == null
            ? '--'
            : '${updatedAt.hour.toString().padLeft(2, '0')}:'
                  '${updatedAt.minute.toString().padLeft(2, '0')}:'
                  '${updatedAt.second.toString().padLeft(2, '0')}';

        String ageLabel = bilingual('未確認', 'မသိရသေးပါ');

        if (age != null && !age.isNegative) {
          if (age.inSeconds < 60) {
            ageLabel = bilingual(
              '${age.inSeconds}秒前',
              'လွန်ခဲ့သော ${age.inSeconds} စက္ကန့်',
            );
          } else if (age.inMinutes < 60) {
            ageLabel = bilingual(
              '${age.inMinutes}分前',
              'လွန်ခဲ့သော ${age.inMinutes} မိနစ်',
            );
          } else if (age.inHours < 24) {
            ageLabel = bilingual(
              '${age.inHours}時間前',
              'လွန်ခဲ့သော ${age.inHours} နာရီ',
            );
          } else {
            ageLabel = bilingual(
              '${age.inDays}日前',
              'လွန်ခဲ့သော ${age.inDays} ရက်',
            );
          }
        }

        final pumpStatus = data['pumpStatus'] == true;
        final requestId = data['manualPumpRequestId'];
        final fieldsReady = controlFieldsReady(data);
        final pumpPending =
            fieldsReady && requestId != data['manualPumpHandledId'];
        final stopPending =
            fieldsReady &&
            data['manualStopRequestId'] != data['manualStopHandledId'];
        final currentStopPending =
            stopPending && data['manualStopTargetId'] == requestId;
        final serverConfirmed =
            !snapshot.data!.metadata.isFromCache &&
            !snapshot.data!.metadata.hasPendingWrites;
        final canStartPump =
            online &&
            serverConfirmed &&
            fieldsReady &&
            !pumpStatus &&
            !pumpPending &&
            !stopPending &&
            !sendingPumpRequest &&
            !sendingStopRequest;
        // STOP remains available even if the last Pico heartbeat is stale.
        // A server acknowledgement is required; it is not a hardware E-stop.
        final canStopPump =
            serverConfirmed &&
            fieldsReady &&
            validCommandId(requestId) &&
            (pumpStatus || pumpPending) &&
            !currentStopPending &&
            !sendingStopRequest &&
            !sendingPumpRequest;

        final firebaseAutoWatering = data['autoWatering'] == true;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Plant information
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF166534),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.eco, size: 45, color: Colors.white),

                    const SizedBox(height: 12),

                    Text(
                      '${tr('plant_name')} 🌱',
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      tr('app_description'),
                      style: const TextStyle(color: Colors.white70),
                    ),

                    const SizedBox(height: 12),

                    Text(
                      bilingual(
                        'Firebase データ取得済み',
                        'Firebase အချက်အလက် ရရှိပြီးပါပြီ',
                      ),
                      style: const TextStyle(color: Colors.white),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      online
                          ? bilingual(
                              '● デバイス：オンライン',
                              '● စက်ပစ္စည်း - ချိတ်ဆက်ထားသည်',
                            )
                          : bilingual(
                              age == null ? '● デバイス：未確認' : '● デバイス：オフライン',
                              age == null
                                  ? '● စက်ပစ္စည်း - မစစ်ဆေးရသေးပါ'
                                  : '● စက်ပစ္စည်း - ချိတ်ဆက်မထားပါ',
                            ),
                      style: TextStyle(
                        color: online
                            ? Colors.lightGreenAccent
                            : Colors.orangeAccent,
                      ),
                    ),
                    const SizedBox(height: 12),

                    const Divider(color: Colors.white24),

                    Row(
                      children: [
                        const Icon(
                          Icons.access_time,
                          color: Colors.white70,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            bilingual(
                              '最終更新：$updatedTime (JST)',
                              'နောက်ဆုံးရရှိချိန် - $updatedTime (JST)',
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 6),

                    Text(
                      ageLabel,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),

                    if (!online) ...[
                      const SizedBox(height: 10),
                      Text(
                        bilingual(
                          '⚠ 最新データを確認できません。',
                          '⚠ နောက်ဆုံးဒေတာကို အတည်မပြုနိုင်ပါ။',
                        ),
                        style: const TextStyle(
                          color: Colors.orangeAccent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 24),

              Text(
                bilingual('現在の環境', 'လက်ရှိပတ်ဝန်းကျင်'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                bilingual(
                  'Firebase 登録データ',
                  'Firebase တွင် သိမ်းထားသော အချက်အလက်',
                ),
                style: const TextStyle(color: Colors.grey),
              ),

              const SizedBox(height: 12),

              // Sensor data
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: appLanguage.isMyanmar ? 220 : 190,
                children: [
                  sensorCard(
                    tr('temperature'),
                    '${temperature.toStringAsFixed(1)} °C',
                    Icons.thermostat,
                    Colors.orange,
                    data['temperatureIsReal'],
                  ),

                  sensorCard(
                    tr('humidity'),
                    '${humidity.toStringAsFixed(1)} %',
                    Icons.water_drop,
                    Colors.blue,
                    data['humidityIsReal'],
                  ),

                  sensorCard(
                    tr('soil_moisture'),
                    '${soilMoisture.toStringAsFixed(1)} %',
                    Icons.grass,
                    Colors.green,
                    data['soilMoistureIsReal'],
                  ),

                  sensorCard(
                    tr('light'),
                    '${light.toStringAsFixed(0)} lx',
                    Icons.wb_sunny,
                    Colors.amber.shade800,
                    data['lightIsReal'],
                  ),
                ],
              ),

              const SizedBox(height: 20),

              lightManagementCard(data),

              const SizedBox(height: 16),

              // Watering
              Card(
                color: Colors.white,
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          tr('auto_watering'),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          '${tr('settings')}：'
                          '${tr(firebaseAutoWatering ? 'on' : 'off')}',
                        ),
                        value: firebaseAutoWatering,
                        onChanged: null,
                      ),

                      const Divider(),

                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              bilingual(
                                'LED制御状態（クラウド）',
                                'LED control အခြေအနေ (Cloud)',
                              ),
                            ),
                          ),

                          const SizedBox(width: 8),

                          Text(
                            pumpStatus
                                ? bilingual(
                                    '動作要求中',
                                    'အလုပ်လုပ်ရန် တောင်းဆိုထား',
                                  )
                                : bilingual('停止記録', 'ရပ်ထားကြောင်း မှတ်တမ်း'),
                            style: TextStyle(
                              color: pumpStatus ? Colors.green : Colors.grey,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      Text(
                        bilingual(
                          '手動水やり（LEDテスト）',
                          'ကိုယ်တိုင်ရေပေးခြင်း (LED Test)',
                        ),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(bilingual('動作時間', 'အလုပ်လုပ်မည့်ကြာချိန်')),
                          Text(
                            '$manualPumpDuration sec',
                            style: const TextStyle(
                              color: Colors.green,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: manualPumpDuration.toDouble(),
                        min: 1,
                        max: 10,
                        divisions: 9,
                        label: '$manualPumpDuration sec',
                        onChanged: canStartPump
                            ? (value) {
                                setState(
                                  () => manualPumpDuration = value.toInt(),
                                );
                              }
                            : null,
                      ),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton.icon(
                          onPressed: canStartPump ? requestManualPump : null,
                          icon: const Icon(Icons.play_arrow),
                          label: Text(
                            sendingPumpRequest
                                ? bilingual('送信中...', 'ပို့နေသည်...')
                                : pumpStatus
                                ? bilingual('テスト動作中', 'စမ်းသပ်နေသည်')
                                : pumpPending
                                ? bilingual('START応答待ち', 'START စောင့်နေသည်')
                                : bilingual('LEDテスト開始', 'LED Test စတင်မည်'),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.red.shade700,
                          ),
                          onPressed: canStopPump
                              ? () => requestManualStop(requestId as String)
                              : null,
                          icon: const Icon(Icons.stop),
                          label: Text(
                            sendingStopRequest || currentStopPending
                                ? bilingual('STOP応答待ち', 'STOP စောင့်နေသည်')
                                : bilingual('停止 / STOP', 'ရပ်မည် / STOP'),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (currentStopPending)
                        Text(
                          bilingual(
                            'Picoの停止応答を待っています。',
                            'Pico ရပ်တန့်ကြောင်း အတည်ပြုချက် စောင့်နေသည်。',
                          ),
                          style: const TextStyle(color: Colors.orange),
                        ),
                      if (!fieldsReady || !serverConfirmed)
                        Text(
                          bilingual('制御データ未確認', 'Control data အတည်မပြုရသေးပါ'),
                          style: const TextStyle(color: Colors.orange),
                        ),
                      Text(
                        bilingual(
                          '※ LEDテスト専用。自動水やりは条件判定のみ。実際のポンプは接続しないでください。',
                          '※ LED Test သာဖြစ်သည်။ Auto watering တွင် အခြေအနေစစ်ဆေးမှုသာ လုပ်သည်။ ရေပန့်အစစ် မချိတ်ပါနှင့်။',
                        ),
                        style: TextStyle(
                          color: Colors.orange.shade800,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appLanguage,
      builder: (context, child) {
        final List<Widget> pages = [
          homePage(),
          GraphScreen(),
          HistoryScreen(),
          SettingsScreen(
            autoWatering: autoWatering,
            onAutoWateringChanged: (value) {
              setState(() {
                autoWatering = value;
              });
            },
          ),
        ];

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Smart Farm 🌱',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFF166534),
              ),
            ),
            backgroundColor: const Color(0xFFF0F5EF),
          ),

          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: IndexedStack(index: selectedIndex, children: pages),
            ),
          ),

          bottomNavigationBar: NavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: (index) {
              setState(() {
                selectedIndex = index;
              });
            },
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.home_outlined),
                selectedIcon: const Icon(Icons.home),
                label: tr('home'),
              ),

              NavigationDestination(
                icon: const Icon(Icons.show_chart),
                label: tr('graph'),
              ),

              NavigationDestination(
                icon: const Icon(Icons.history),
                label: tr('history'),
              ),

              NavigationDestination(
                icon: const Icon(Icons.settings),
                label: tr('settings'),
              ),
            ],
          ),
        );
      },
    );
  }
}
