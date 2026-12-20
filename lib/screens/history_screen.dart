import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../localization/app_language.dart';
import '../localization/app_strings.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() =>
      _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String selectedFilter = 'すべて';

  final filters = [
    'すべて',
    '水やり',
    'センサー',
    '照明',
    '警告',
  ];

  late final Stream<QuerySnapshot<Map<String, dynamic>>>
      events = FirebaseFirestore.instance
          .collection('pico01')
          .doc('devices')
          .collection('eventHistory')
          .orderBy('timestamp', descending: true)
          .snapshots();

  // 多言語対応
  String tr(String key) {
    return AppStrings.tr(key);
  }

  String bilingual(String ja, String my) {
    return appLanguage.isMyanmar ? my : ja;
  }

  // カテゴリー翻訳
  String translateCategory(String category) {
    switch (category) {
      case 'すべて':
        return tr('all');

      case '水やり':
        return tr('watering');

      case 'センサー':
        return tr('sensor');

      case '照明':
        return tr('lighting');

      case '警告':
        return tr('warning');

      default:
        return category;
    }
  }

  // Firebase履歴の翻訳
  static const Map<String, String> eventTranslations = {
    'システム起動':
        'စနစ် စတင်ခြင်း',

    'Smart Farm テストモード起動':
        'Smart Farm စမ်းသပ်စနစ် စတင်ခြင်း',

    '育成ライト点灯テスト':
        'စိုက်ပျိုးရေးမီး ဖွင့်ခြင်း စမ်းသပ်မှု',

    '育成ライト消灯テスト':
        'စိုက်ပျိုးရေးမီး ပိတ်ခြင်း စမ်းသပ်မှု',

    'テストモード：照度不足による自動点灯':
        'စမ်းသပ်မှု - အလင်းရောင်မလုံလောက်၍ အလိုအလျောက် မီးဖွင့်ခြင်း',

    'テストモード：自動消灯':
        'စမ်းသပ်မှု - အလိုအလျောက် မီးပိတ်ခြင်း',

    '水やりテスト完了':
        'ရေလောင်းစနစ် စမ်းသပ်မှု ပြီးဆုံးခြင်း',

    'テストモード：実際の水やりなし':
        'စမ်းသပ်မှု - လက်တွေ့ ရေလောင်းခြင်း မရှိပါ',

    '自動水やり開始':
        'အလိုအလျောက် ရေလောင်းခြင်း စတင်သည်',

    '自動水やり完了':
        'အလိုအလျောက် ရေလောင်းခြင်း ပြီးဆုံးသည်',

    '水やり開始':
        'ရေလောင်းခြင်း စတင်သည်',

    '水やり完了':
        'ရေလောင်းခြင်း ပြီးဆုံးသည်',

    '土壌水分不足':
        'မြေဆီလွှာ စိုထိုင်းဆ မလုံလောက်ပါ',

    'センサー異常':
        'အာရုံခံကိရိယာ ချို့ယွင်းမှု',

    'センサーデータ取得':
        'အာရုံခံကိရိယာ အချက်အလက် ရယူခြင်း',

    'センサーデータ送信':
        'အာရုံခံကိရိယာ အချက်အလက် ပေးပို့ခြင်း',

    '育成ライト点灯':
        'စိုက်ပျိုးရေးမီး ဖွင့်ခြင်း',

    '育成ライト消灯':
        'စိုက်ပျိုးရေးမီး ပိတ်ခြင်း',

    '照度不足':
        'အလင်းရောင် မလုံလောက်ပါ',

    '自動点灯':
        'အလိုအလျောက် မီးဖွင့်ခြင်း',

    '自動消灯':
        'အလိုအလျောက် မီးပိတ်ခြင်း',
  };

  String translateEvent(String text) {
    if (!appLanguage.isMyanmar) {
      return text;
    }

    return eventTranslations[text.trim()] ?? text;
  }

  // カテゴリーの色
  Color categoryColor(String category) {
    if (category == '水やり') {
      return Colors.blue;
    }

    if (category == '警告') {
      return Colors.orange;
    }

    if (category == '照明') {
      return Colors.amber.shade800;
    }

    return Colors.green;
  }

  // カテゴリーのアイコン
  IconData categoryIcon(String category) {
    if (category == '水やり') {
      return Icons.water_drop;
    }

    if (category == '警告') {
      return Icons.warning_amber_rounded;
    }

    if (category == '照明') {
      return Icons.lightbulb_outline;
    }

    return Icons.thermostat;
  }

  DateTime? eventDate(Map<String, dynamic> item) {
    final value = item['timestamp'];

    return value is Timestamp
        ? value.toDate().toLocal()
        : null;
  }

  bool isToday(Map<String, dynamic> item) {
    final date = eventDate(item);
    final now = DateTime.now();

    return date != null &&
        date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  String formatTime(Map<String, dynamic> item) {
    final date = eventDate(item);

    if (date == null) {
      return tr('unknown_date');
    }

    String two(int n) =>
        n.toString().padLeft(2, '0');

    final day = isToday(item)
        ? tr('today')
        : '${date.year}/${two(date.month)}/${two(date.day)}';

    return '$day ${two(date.hour)}:${two(date.minute)}';
  }

  // 集計カード
  Widget summaryCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Expanded(
      child: Card(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                color: color,
                size: 28,
              ),

              const SizedBox(height: 10),

              Text(
                title,
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 13,
                ),
              ),

              const SizedBox(height: 5),

              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: TextStyle(
                    color: color,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 履歴カード
  Widget historyCard(Map<String, dynamic> item) {
    final category =
        item['category']?.toString() ?? '';

    final color = categoryColor(category);

    final title = item['title']?.toString();

    final description =
        item['description']?.toString() ?? '';

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withAlpha(25),
                borderRadius:
                    BorderRadius.circular(12),
              ),
              child: Icon(
                categoryIcon(category),
                color: color,
                size: 26,
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    title == null
                        ? tr('history')
                        : translateEvent(title),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    translateEvent(description),
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.grey,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    formatTime(item),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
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

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<
        QuerySnapshot<Map<String, dynamic>>>(
      stream: events,
      builder: (context, snapshot) {
        return ListenableBuilder(
          listenable: appLanguage,
          builder: (context, child) {
            if (snapshot.hasError) {
              return Center(
                child: Text(
                  '${bilingual(
                    '履歴取得エラー',
                    'မှတ်တမ်းများ ရယူ၍မရပါ',
                  )}\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              );
            }

            if (!snapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            final histories = snapshot.data!.docs
                .map((doc) => doc.data())
                .toList();

            final filtered = histories.where((item) {
              return selectedFilter == 'すべて' ||
                  item['category'] == selectedFilter;
            }).toList();

            final wateringCount =
                histories.where((item) {
              return item['category'] == '水やり' &&
                  isToday(item);
            }).length;

            final warningCount =
                histories.where((item) {
              return item['category'] == '警告' &&
                  isToday(item);
            }).length;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('cultivation_history'),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF166534),
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    bilingual(
                      '水やり・センサー・照明・警告の記録',
                      'ရေလောင်းခြင်း၊ အာရုံခံကိရိယာ၊ အလင်းရောင်နှင့် သတိပေးချက် မှတ်တမ်းများ',
                    ),
                    style: const TextStyle(
                      color: Colors.grey,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    bilingual(
                      'Firebase 履歴（${histories.length}件）',
                      'Firebase မှတ်တမ်း (${histories.length} ခု)',
                    ),
                    style: const TextStyle(
                      color: Colors.grey,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 今日の集計
                  Row(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      summaryCard(
                        tr('today_watering'),
                        '$wateringCount ${tr('times')}',
                        Icons.water_drop,
                        Colors.blue,
                      ),

                      const SizedBox(width: 8),

                      summaryCard(
                        tr('today_warnings'),
                        '$warningCount ${tr('records')}',
                        Icons.warning_amber_rounded,
                        Colors.orange,
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // フィルター
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: filters.map((filter) {
                      final selected =
                          selectedFilter == filter;

                      return ChoiceChip(
                        label: Text(
                          translateCategory(filter),
                        ),

                        selected: selected,

                        showCheckmark: false,

                        selectedColor:
                            const Color(0xFF166534),

                        backgroundColor: Colors.white,

                        labelStyle: TextStyle(
                          color: selected
                              ? Colors.white
                              : Colors.black87,
                        ),

                        onSelected: (_) {
                          setState(() {
                            selectedFilter = filter;
                          });
                        },
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 20),

                  if (filtered.isEmpty)
                    Center(
                      child: Text(tr('no_history')),
                    ),

                  ...filtered.map(historyCard),
                ],
              ),
            );
          },
        );
      },
    );
  }
}