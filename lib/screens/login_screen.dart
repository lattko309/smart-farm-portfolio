import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../localization/app_language.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() =>
      _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool isLoading = false;
  bool obscurePassword = true;
  bool changingLanguage = false;

  String errorCode = '';

  // 多言語対応
  String bilingual(String ja, String my) {
    return appLanguage.isMyanmar ? my : ja;
  }

  // エラーメッセージ翻訳
  String getErrorMessage() {
    switch (errorCode) {
      case 'empty-fields':
        return bilingual(
          'メールアドレスとパスワードを入力してください',
          'အီးမေးလ်နှင့် စကားဝှက် ထည့်သွင်းပါ',
        );

      case 'invalid-email':
        return bilingual(
          'メールアドレスが正しくありません',
          'အီးမေးလ်လိပ်စာ မမှန်ကန်ပါ',
        );

      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return bilingual(
          'メールアドレスまたはパスワードが違います',
          'အီးမေးလ် သို့မဟုတ် စကားဝှက် မှားနေပါသည်',
        );

      case 'network-request-failed':
        return bilingual(
          'インターネット接続を確認してください',
          'အင်တာနက် ချိတ်ဆက်မှုကို စစ်ဆေးပါ',
        );

      case 'too-many-requests':
        return bilingual(
          '時間をおいて再試行してください',
          'ခဏစောင့်ပြီး ထပ်မံကြိုးစားပါ',
        );

      case 'language-error':
        return bilingual(
          '言語の変更に失敗しました',
          'ဘာသာစကား ပြောင်းလဲ၍ မရပါ',
        );

      case 'unknown-error':
        return bilingual(
          'エラーが発生しました',
          'အမှားတစ်ခု ဖြစ်ပေါ်ခဲ့ပါသည်',
        );

      case '':
        return '';

      default:
        return bilingual(
          'ログインに失敗しました：$errorCode',
          'အကောင့်ဝင်၍ မရပါ - $errorCode',
        );
    }
  }

  // 言語変更
  Future<void> changeLanguage(String? value) async {
    if (value == null || changingLanguage) return;

    setState(() {
      changingLanguage = true;
    });

    try {
      await appLanguage.changeLanguage(value);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        errorCode = 'language-error';
      });
    } finally {
      if (mounted) {
        setState(() {
          changingLanguage = false;
        });
      }
    }
  }

  // ログイン処理
  Future<void> login() async {
    if (isLoading) return;

    final email = emailController.text.trim();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() {
        errorCode = 'empty-fields';
      });

      return;
    }

    setState(() {
      isLoading = true;
      errorCode = '';
    });

    try {
      await FirebaseAuth.instance
          .signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      setState(() {
        errorCode = e.code;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        errorCode = 'unknown-error';
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appLanguage,
      builder: (context, child) {
        return buildLoginPage();
      },
    );
  }

  Widget buildLoginPage() {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F5EF),

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),

            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 400,
              ),

              child: Column(
                children: [
                  // 言語選択
                  Align(
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.language,
                          color: Color(0xFF166534),
                          size: 22,
                        ),

                        const SizedBox(width: 8),

                        DropdownButton<String>(
                          value: appLanguage.languageCode,

                          underline:
                              const SizedBox.shrink(),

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
                              changingLanguage
                                  ? null
                                  : changeLanguage,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // アプリアイコン
                  Container(
                    width: 90,
                    height: 90,

                    decoration: const BoxDecoration(
                      color: Color(0xFFDCFCE7),
                      shape: BoxShape.circle,
                    ),

                    child: const Icon(
                      Icons.eco,
                      size: 50,
                      color: Color(0xFF166534),
                    ),
                  ),

                  const SizedBox(height: 20),

                  const Text(
                    'Smart Farm',

                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF166534),
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    bilingual(
                      'スマート栽培システム',
                      'စမတ်စိုက်ပျိုးရေးစနစ်',
                    ),

                    textAlign: TextAlign.center,

                    style: const TextStyle(
                      color: Colors.grey,
                    ),
                  ),

                  const SizedBox(height: 30),

                  // ログインカード
                  Card(
                    color: Colors.white,
                    elevation: 0,

                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(24),
                    ),

                    child: Padding(
                      padding: const EdgeInsets.all(24),

                      child: Column(
                        children: [
                          Text(
                            bilingual(
                              'ログイン',
                              'အကောင့်ဝင်ရန်',
                            ),

                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 24),

                          // メールアドレス
                          TextField(
                            controller: emailController,

                            keyboardType:
                                TextInputType.emailAddress,

                            autofillHints: const [
                              AutofillHints.email,
                            ],

                            decoration: InputDecoration(
                              labelText: bilingual(
                                'メールアドレス',
                                'အီးမေးလ်လိပ်စာ',
                              ),

                              prefixIcon: const Icon(
                                Icons.email_outlined,
                              ),

                              border: OutlineInputBorder(
                                borderRadius:
                                    BorderRadius.circular(12),
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // パスワード
                          TextField(
                            controller: passwordController,

                            obscureText: obscurePassword,

                            autofillHints: const [
                              AutofillHints.password,
                            ],

                            onSubmitted: (_) => login(),

                            decoration: InputDecoration(
                              labelText: bilingual(
                                'パスワード',
                                'စကားဝှက်',
                              ),

                              prefixIcon: const Icon(
                                Icons.lock_outline,
                              ),

                              suffixIcon: IconButton(
                                tooltip: obscurePassword
                                    ? bilingual(
                                        'パスワードを表示',
                                        'စကားဝှက် ပြရန်',
                                      )
                                    : bilingual(
                                        'パスワードを非表示',
                                        'စကားဝှက် ဖျောက်ရန်',
                                      ),

                                icon: Icon(
                                  obscurePassword
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                ),

                                onPressed: () {
                                  setState(() {
                                    obscurePassword =
                                        !obscurePassword;
                                  });
                                },
                              ),

                              border: OutlineInputBorder(
                                borderRadius:
                                    BorderRadius.circular(12),
                              ),
                            ),
                          ),

                          // エラーメッセージ
                          if (errorCode.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(
                                top: 16,
                              ),

                              child: Text(
                                getErrorMessage(),

                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 13,
                                ),
                              ),
                            ),

                          const SizedBox(height: 24),

                          // ログインボタン
                          SizedBox(
                            width: double.infinity,
                            height: 52,

                            child: FilledButton(
                              onPressed:
                                  isLoading ? null : login,

                              style: FilledButton.styleFrom(
                                backgroundColor:
                                    const Color(0xFF166534),
                              ),

                              child: isLoading
                                  ? const SizedBox(
                                      width: 24,
                                      height: 24,

                                      child:
                                          CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      bilingual(
                                        'ログイン',
                                        'အကောင့်ဝင်မည်',
                                      ),

                                      style: const TextStyle(
                                        fontSize: 16,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  const Text(
                    'Smart Farm IoT System 🌱',

                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}