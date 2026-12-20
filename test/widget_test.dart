import 'package:flutter_test/flutter_test.dart';
import 'package:smart_farm/localization/app_strings.dart';

void main() {
  test('Japanese default language test', () {
    expect(AppStrings.tr('home'), 'ホーム');
    expect(AppStrings.tr('settings'), '設定');
  });
}