# Smart Farm — IoT栽培管理システム

Raspberry Pi Pico WH・各種センサー・Firebase・Flutter Webを組み合わせ、スマートフォンから栽培環境を確認できる個人開発のIoTシステムです。

**開発状況：試作・動作検証段階（2026年12月）**

<img src="docs/images/prototype.jpg" alt="センサー、育成ライト、Pico WH、給水チューブを設置した実際の室内栽培試作機" width="400">

## 開発背景・目的

ミャンマーでの農業経験をきっかけに、離れた場所から植物の状態を把握し、栽培管理の負担を減らす仕組みを考えました。実際の植物にセンサーを設置し、ハードウェアからクラウド、スマートフォンの画面まで一体で開発しています。

## 主な機能

| 機能 | 開発・検証状況 |
| --- | --- |
| 環境計測 | 温度・湿度・土壌水分・照度の実センサー取得 |
| クラウド連携 | Wi-Fi接続、Firebase Authentication、Firestoreへの保存・取得 |
| 可視化 | 最新値・接続状態・最終更新時刻・記録グラフ |
| 光量管理 | 積算照度（lx·h）、目標達成率、追加照明時間の概算 |
| 手動操作 | LEDテストモードでSTART・STOP・タイマー終了を検証 |
| 履歴 | センサー履歴、操作・終了理由などのイベント履歴 |
| 設定 | 土壌水分しきい値、給水時間、目標光量、追加照度 |
| 言語 | 日本語・ミャンマー語の表示切替 |
| 給水 | 実機ポンプ単体の送水動作を確認。実機の遠隔・自動給水は統合検証前 |

## システム構成

```mermaid
flowchart LR
    A["DHT22 / 土壌水分 / BH1750"] --> B["Pico WH<br/>MicroPython"]
    B -->|"計測値・状態・履歴"| C["Firebase<br/>Auth / Firestore"]
    C -->|"設定・操作要求"| B
    C -->|"最新値・履歴"| D["Flutter Web<br/>スマートフォン"]
    D -->|"設定更新・START / STOP"| C
    B -->|"GPIO出力（LED試験）"| E["MOSFET / LED"]
```

Flutter WebはFirebase Hostingにデプロイし、iPhoneのブラウザーから動作を確認しました。実機ポンプの単体送水確認は、上図のLED遠隔操作試験と区別しています。

## 使用技術

| 領域 | 技術 |
| --- | --- |
| マイコン・ファームウェア | Raspberry Pi Pico WH / MicroPython / GPIO / Wi-Fi |
| センサー | DHT22、静電容量式土壌水分センサー、BH1750 |
| 駆動・周辺機器 | MOSFETモジュール、小型水中ポンプ、給水タンク、育成ライト |
| フロントエンド | Flutter / Dart / Flutter Web |
| バックエンド・認証 | Firebase Authentication / Cloud Firestore（REST API） |
| 配信 | Firebase Hosting |
| 検証・開発管理 | Firestore Emulator / Git / VS Code / Thonny |

## 実機写真

| 温湿度・土壌水分センサー | Pico WH・MOSFETモジュール |
| :---: | :---: |
| <img src="docs/images/sensors.jpg" alt="鉢に設置した温湿度・土壌水分センサー" width="360"> | <img src="docs/images/controller.jpg" alt="制御基板とMOSFETモジュール" width="360"> |

| 照度センサー・照明 | 給水タンク・小型ポンプ |
| :---: | :---: |
| <img src="docs/images/light-sensor.jpg" alt="照明近くに配置した照度センサー" width="280"> | <img src="docs/images/water-pump.jpg" alt="給水タンクとチューブを接続したポンプ" width="280"> |

## アプリ画面・測定例

| ログイン | ホーム | 土壌水分・照度グラフ |
| :---: | :---: | :---: |
| <img src="docs/images/login.png" alt="ログイン画面" width="245"> | <img src="docs/images/dashboard.png" alt="デバイス接続状態と環境計測値" width="245"> | <img src="docs/images/sensor-graphs.png" alt="土壌水分と照度の変化" width="245"> |

実際にセンサーを設置した試作環境での表示例（2026年12月21日 01:04 JST）：

| 温度 | 湿度 | 土壌水分 | 照度 |
| ---: | ---: | ---: | ---: |
| 26.4 ℃ | 46.1 % | 80.9 % | 9,977 lx |

※土壌水分はセンサー出力からの換算値です。測定精度および植物に適したしきい値は今後の校正・検証対象です。

| 光量管理・LEDテスト操作 | 積算光量のグラフ | 操作履歴 |
| :---: | :---: | :---: |
| <img src="docs/images/light-and-control.png" alt="積算照度とLEDテスト操作画面" width="245"> | <img src="docs/images/daily-light-graph.png" alt="当日の積算照度グラフ" width="245"> | <img src="docs/images/control-history.png" alt="手動STOPとタイマー終了の記録" width="245"> |

照度を時間で積算し、設定した目標値との差から必要な追加照明時間を概算します。

例：目標 10,000 lx·h、現在 1,883.46 lx·h、追加照度の設定値 500 lx の場合

```text
(10,000 - 1,883.46) / 500 = 16.23 h
```

目標値・追加照度は暫定設定です。lx·hは照度の積算値で、植物の生育に十分な光量を保証するものではありません。照明タイマーは手動設定です。

<img src="docs/images/settings.png" alt="水やり時間・しきい値・目標光量・追加照度の設定画面" width="280">

## セキュリティと制御設計

- 利用者とPicoのデバイスアカウントを分離し、Firestore Security Rulesで読み書き可能な範囲・更新項目を制限。
- START要求に一意のIDと60秒の有効期限を持たせ、処理済みIDの再実行や期限切れ要求を抑止。
- STOP要求と対象STARTのIDを照合。
- Firestore Commit APIの `updateTime` 前提条件で、古い状態に基づく同時更新の競合を防止。
- タイマー終了・手動STOP・異常応答時の停止処理を検証。
- Wi-Fi認証情報、実デバイスのログイン情報などの非公開設定はソースから分離し、Git管理対象外とする。

## テスト・検証

| 検証項目 | 確認内容 |
| --- | --- |
| 実センサー | 温湿度・土壌水分・照度の取得、Firestoreへの保存、画面への反映 |
| LED遠隔制御 | START・手動STOP・タイマー終了の記録 |
| 実機ポンプ | 単体の送水動作確認 |
| Firestoreルール | エミュレーター試験：45/45 PASS |
| 条件付き更新 | Commit APIの前提条件検証：7/7 PASS |
| Webアプリ | Webビルド・Firebase Hosting公開・iPhoneでの表示 |

2026年12月21日の再検証：Flutter Analyzeは指摘0件、Flutter Testは1/1 PASS。現行Firestoreテストは45件のルール検証と7件のCommit検証に合格しました。旧PATCH方式では有効な更新にもHTTP 400が発生したため、Commit APIを採用しました。旧テストは比較・再現用として残しています。LED試験の履歴件数は、実際の給水回数を保証するものではありません。

## リポジトリ構成

```text
smart_farm/
├── firmware/pico/           # MicroPythonファームウェア
│   ├── main.py
│   ├── firebase.py
│   ├── sensors.py
│   ├── watering.py
│   ├── lighting.py
│   └── light_manager.py
├── lib/                     # Flutter / Dart
│   ├── main.dart
│   ├── screens/
│   └── localization/
├── assets/fonts/            # ミャンマー語表示用フォント
├── rules-tests/             # Firestoreルール・競合制御のテスト
├── test/                    # Flutterテスト
├── docs/images/             # 実機写真・アプリ画面
├── firestore.rules
├── firebase.emulator.json
├── firebase.json
└── pubspec.yaml
```

主要ファイルのみ記載しています。

## ローカル開発

Flutter SDKと、検証用のFirebaseプロジェクトが必要です。Firebaseの接続設定は自身の検証環境用に準備してください。

```sh
flutter pub get
flutter run -d chrome
```

Pico側はMicroPythonと各センサーの配線・個別設定が必要です。非公開の `firmware/pico/config.py` は各環境で用意してください。Wi-Fiや認証情報はコミットしないでください。

**注意：現在の遠隔制御はLEDテスト専用です。実際のポンプを接続して遠隔・自動制御を行わないでください。**

## 今後の課題

- [ ] ポンプ駆動回路の定格・保護・防水を確認し、実機ポンプとの統合検証を行う。
- [ ] 自動給水の条件判定と実機制御を統合し、安全な停止も含めて検証する。
- [ ] スマートフォン通知機能を実装・検証する。
- [ ] 土壌水分・照度を校正し、植物ごとの設定値を検討する。
- [ ] 長期連続運転と通信切断・再接続時の動作を検証する。

## 開発者

MYO KYAW LATT（個人開発）

実測データ・ログ・テストを使って問題を切り分け、段階的に改善することを重視しています。

## 公開版について

本リポジトリは、就職活動用のポートフォリオです。
セキュリティ保護のため、実運用環境のFirebase接続情報、
認証情報およびユーザーUIDは公開用に置き換えています。

動作確認には、ご自身のFirebase環境の設定が必要です。
