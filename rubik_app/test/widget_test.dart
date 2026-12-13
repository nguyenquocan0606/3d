import 'package:flutter_test/flutter_test.dart';
import 'package:rubik_app/main.dart';

void main() {
  test('địa chỉ mặc định mở tab giải cục trên https', () {
    expect(kDiaChi, startsWith('https://'));
    expect(kDiaChi, contains('/rubik'));
  });
}
