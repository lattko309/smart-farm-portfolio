import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:math' as math;

import '../localization/app_language.dart';
import '../localization/app_strings.dart';

class GraphScreen extends StatelessWidget {
  const GraphScreen({super.key});

  String tr(String key) {
    return AppStrings.tr(key);
  }

  String bilingual(String ja, String my) {
    return appLanguage.isMyanmar ? my : ja;
  }

  Widget graphCard(
    String title,
    String unit,
    IconData icon,
    Color color,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    String field,
  ) {
    final valid = docs.where((d) {
      return d.data()[field] is num && d.data()['timestamp'] is Timestamp;
    }).toList();

    final values = valid
        .map((d) => (d.data()[field] as num).toDouble())
        .toList();

    final spots = List.generate(
      values.length,
      (i) => FlSpot(i.toDouble(), values[i]),
    );

    final maxValue = values.fold<double>(0.0, (a, b) => math.max(a, b));

    final baseMax = field == 'temperature'
        ? 40.0
        : field == 'light'
        ? math.max(20.0, (maxValue * 1.2 / 20).ceil() * 20.0)
        : 100.0;

    final low = values.fold<double>(0, (a, b) => math.min(a, b));

    final high = values.fold<double>(baseMax, (a, b) => math.max(a, b));

    final interval = (high - low) / 4;

    final step = math.max(1, (valid.length / 5).ceil()).toDouble();

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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

                const SizedBox(width: 8),

                Text(
                  values.isEmpty
                      ? '--'
                      : '${values.last.toStringAsFixed(field == 'light' ? 0 : 1)} $unit',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            Text(
              '${bilingual('単位', 'ယူနစ်')}：$unit',
              style: const TextStyle(color: Colors.grey),
            ),

            const SizedBox(height: 24),

            if (values.isEmpty)
              Center(child: Text(tr('no_data')))
            else
              SizedBox(
                height: 220,
                child: LineChart(
                  LineChartData(
                    minX: 0,

                    maxX: math.max(1, values.length - 1).toDouble(),

                    minY: low,
                    maxY: high,

                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: interval,
                    ),

                    borderData: FlBorderData(show: false),

                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),

                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),

                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 48,
                          interval: interval,
                          getTitlesWidget: (v, m) {
                            return Text(
                              v.toStringAsFixed(0),
                              style: const TextStyle(fontSize: 10),
                            );
                          },
                        ),
                      ),

                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          interval: step,
                          reservedSize: 30,
                          getTitlesWidget: (v, m) {
                            final i = v.toInt();

                            if (i < 0 ||
                                i >= valid.length ||
                                v != i.toDouble()) {
                              return const SizedBox.shrink();
                            }

                            final t =
                                (valid[i].data()['timestamp'] as Timestamp)
                                    .toDate()
                                    .toLocal();

                            final hour = t.hour.toString().padLeft(2, '0');

                            final minute = t.minute.toString().padLeft(2, '0');

                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                '$hour:$minute',
                                style: const TextStyle(fontSize: 9),
                              ),
                            );
                          },
                        ),
                      ),
                    ),

                    lineBarsData: [
                      LineChartBarData(
                        spots: spots,
                        isCurved: false,
                        color: color,
                        barWidth: 2,
                        isStrokeCapRound: true,

                        dotData: const FlDotData(show: false),

                        belowBarData: BarAreaData(
                          show: true,
                          color: color.withAlpha(30),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget dailyLightCard() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('pico01')
          .doc('devices')
          .collection('sensorHistory')
          .orderBy('timestamp', descending: true)
          .limit(300)
          .snapshots(),
      builder: (context, snapshot) {
        final now = DateTime.now().toUtc().add(const Duration(hours: 9));
        final today =
            '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
        final docs = (snapshot.data?.docs ?? []).reversed.where((doc) {
          final d = doc.data();
          final daily = d['dailyLight'];
          final target = d['targetLight'];
          return d['lightDate'] == today &&
              d['timestamp'] is Timestamp &&
              daily is num &&
              daily.isFinite &&
              daily >= 0 &&
              target is num &&
              target.isFinite &&
              target > 0;
        }).toList();
        final actual = <FlSpot>[];
        double latestTarget = 1.0;
        bool? latestReal;
        DateTime? previousTime;
        for (final doc in docs) {
          final d = doc.data();
          final t = (d['timestamp'] as Timestamp).toDate().toUtc().add(
            const Duration(hours: 9),
          );
          if (t.year != now.year || t.month != now.month || t.day != now.day) {
            continue;
          }
          final x = t.hour + t.minute / 60 + t.second / 3600;
          final daily = (d['dailyLight'] as num).toDouble();
          final target = (d['targetLight'] as num).toDouble();
          final flag = d['dailyLightIsReal'];
          final bool? isReal = flag is bool ? flag : null;
          // Show the latest continuous segment, without joining resets,
          // changes in provenance, or gaps longer than 15 minutes.
          if (actual.isNotEmpty &&
              (daily < actual.last.y ||
                  isReal != latestReal ||
                  (previousTime != null &&
                      t.difference(previousTime) >
                          const Duration(minutes: 15)))) {
            actual.clear();
          }
          actual.add(FlSpot(x, daily));
          latestTarget = target;
          latestReal = isReal;
          previousTime = t;
        }
        final peak = actual.fold<double>(0.0, (a, b) => math.max(a, b.y));
        final high = math.max(20.0, (peak * 1.2 / 20).ceil() * 20.0);
        final interval = high / 4;
        final seriesColor = latestReal == true
            ? Colors.green
            : latestReal == false
            ? Colors.orange
            : Colors.grey.shade700;
        final status = latestReal == true
            ? bilingual('実測データ', 'အမှန်တကယ်တိုင်းတာမှု')
            : latestReal == false
            ? bilingual('テストデータ', 'စမ်းသပ်ဒေတာ')
            : bilingual('未確認データ', 'အတည်မပြုရသေးသောဒေတာ');
        return Card(
          color: Colors.white,
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bilingual('今日の積算光量', 'ယနေ့ စုစုပေါင်းအလင်းရောင်'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$status · ${bilingual('日本時間', 'ဂျပန်စံတော်ချိန်')}',
                  style: TextStyle(color: seriesColor),
                ),
                const SizedBox(height: 12),
                if (snapshot.hasError)
                  Text(bilingual('データ取得エラー', 'အချက်အလက် ရယူ၍မရပါ'))
                else if (!snapshot.hasData)
                  const Center(child: CircularProgressIndicator())
                else if (actual.isEmpty)
                  Text(tr('no_data'))
                else ...[
                  Text(
                    '${actual.last.y.toStringAsFixed(2)} lx·h',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: seriesColor,
                    ),
                  ),
                  Text(
                    '${bilingual('目標', 'ရည်မှန်းချက်')}: ${latestTarget.toStringAsFixed(0)} lx·h',
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: (actual.last.y / latestTarget)
                        .clamp(0.0, 1.0)
                        .toDouble(),
                  ),
                  Text(
                    '${(actual.last.y / latestTarget * 100).toStringAsFixed(2)}%',
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 220,
                    child: LineChart(
                      LineChartData(
                        minX: math.max(0.0, actual.first.x.floorToDouble()),
                        maxX: math.min(
                          24.0,
                          math.max(
                            actual.first.x.floorToDouble() + 1,
                            actual.last.x.ceilToDouble(),
                          ),
                        ),
                        minY: 0,
                        maxY: high,
                        gridData: FlGridData(
                          drawVerticalLine: false,
                          horizontalInterval: interval,
                        ),
                        borderData: FlBorderData(show: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 58,
                              interval: interval,
                              getTitlesWidget: (v, m) => Text(
                                v.toStringAsFixed(0),
                                style: const TextStyle(fontSize: 10),
                              ),
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              interval: 1,
                              reservedSize: 30,
                              getTitlesWidget: (v, m) => Text(
                                '${v.toInt().toString().padLeft(2, '0')}:00',
                                style: const TextStyle(fontSize: 9),
                              ),
                            ),
                          ),
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            spots: actual,
                            color: seriesColor,
                            barWidth: 2,
                            isCurved: false,
                            dotData: FlDotData(show: actual.length == 1),
                            belowBarData: BarAreaData(
                              show: true,
                              color: seriesColor.withAlpha(25),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Text(
                    bilingual(
                      '最新の連続記録のみ表示（リセット・欠測・区分変更で分割）',
                      'နောက်ဆုံးဆက်တိုက်မှတ်တမ်းသာ ပြသသည် (ပြန်စခြင်း၊ ဒေတာပြတ်ခြင်း၊ အမျိုးအစားပြောင်းခြင်းဖြင့် ခွဲထားသည်)',
                    ),
                  ),
                  Text(
                    bilingual(
                      '目標値は暫定値です。',
                      'ရည်မှန်းချက်သည် ယာယီတန်ဖိုးဖြစ်သည်။',
                    ),
                    style: const TextStyle(color: Colors.grey),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('pico01')
          .doc('devices')
          .collection('sensorHistory')
          .orderBy('timestamp', descending: true)
          .limit(24)
          .snapshots(),

      builder: (context, snapshot) {
        return ListenableBuilder(
          listenable: appLanguage,
          builder: (context, child) {
            if (snapshot.hasError) {
              return Center(
                child: Text(
                  '${bilingual('データ取得エラー', 'အချက်အလက် ရယူ၍မရပါ')}\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              );
            }

            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final docs = snapshot.data!.docs.reversed.toList();

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bilingual('栽培データ 📊', 'စိုက်ပျိုးရေး အချက်အလက် 📊'),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF166534),
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    bilingual(
                      '最新の環境データ（${docs.length}件）',
                      'နောက်ဆုံးပတ်ဝန်းကျင် အချက်အလက် (${docs.length} ခု)',
                    ),
                    style: const TextStyle(color: Colors.grey),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    bilingual(
                      '横軸：記録順（時刻表示）',
                      'အလျားလိုက်ဝင်ရိုး - မှတ်တမ်းအစဉ် (အချိန်ပြသမှု)',
                    ),
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),

                  const SizedBox(height: 20),

                  // 温度
                  graphCard(
                    tr('temperature'),
                    '°C',
                    Icons.thermostat,
                    Colors.orange,
                    docs,
                    'temperature',
                  ),

                  // 湿度
                  graphCard(
                    tr('humidity'),
                    '%',
                    Icons.water_drop,
                    Colors.blue,
                    docs,
                    'humidity',
                  ),

                  // 土壌水分
                  graphCard(
                    tr('soil_moisture'),
                    '%',
                    Icons.grass,
                    Colors.green,
                    docs,
                    'soilMoisture',
                  ),

                  // 照度
                  graphCard(
                    tr('light'),
                    'lx',
                    Icons.wb_sunny,
                    Colors.amber.shade800,
                    docs,
                    'light',
                  ),

                  dailyLightCard(),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
