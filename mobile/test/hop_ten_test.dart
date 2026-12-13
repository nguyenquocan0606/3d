import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:manage3d/data/models/hop_ten.dart';
import 'package:manage3d/features/hop_ten/tem_hop.dart';

void main() {
  test('mã vạch tem OD toàn số bỏ dấu gạch', () {
    expect(vachTemOD('4243656860-01'), '424365686001');
    expect(vachTemOD('ABC-01'), 'ABC-01');
    expect(vachTemOD('00001234'), '00001234');
  });

  test('mỗi hộp một tem, xếp theo số tem, chưa có OD thì in số tem', () {
    final ds = dsNoiDungTem(const [
      HopCanIn(soTem: 5, ten: 'EMMA', soLuong: 2, tenSp: 'Hộp 3 ngăn', maTem: 'OD9-02'),
      HopCanIn(soTem: 3, ten: 'LUCAS', soLuong: 1, tenSp: null, maTem: null),
    ]);
    expect(ds.map((t) => t.ten), ['LUCAS', 'EMMA', 'EMMA']);
    expect(ds[0].ma, '00000003');
    expect(ds[1].sp, 'Hộp 3 ngăn · 1/2');
    expect(ds[2].ma, 'OD9-02');
  });

  test('đọc phiên đóng hàng', () {
    final ph = PhienDongHangHT.fromJson({
      'id': 'p1',
      'trangThai': 'dangDong',
      'maBatDau': 'OD9',
      'maVanDon': 'OD9',
      'muc': [
        {'id': 'a', 'ten': 'EMMA', 'soLuong': 1, 'maTem': 'OD9-01', 'mauHop': 'hongPastel', 'mauChu': 'hongDam', 'ngan': '1:1', 'yeuCau': ['Đính đá'], 'daQuet': true},
        {'id': 'b', 'ten': 'LUCAS', 'soLuong': 1, 'maTem': 'OD9-02', 'mauHop': 'trang', 'mauChu': 'den', 'ngan': '1', 'daQuet': false},
      ],
    });
    expect(ph.soDaQuet, 1);
    expect(ph.du, isFalse);
    expect(ph.muc.first.yeuCau, ['Đính đá']);
    expect(tenMauHT('hongPastel'), 'Sakura Pink');
  });

  testWidgets('vẽ tem hộp ra bitmap 9600 byte có vạch đen', (tester) async {
    final ds = await tester.runAsync(() => veDsTemHop(const [NoiDungTemHop(ten: 'BẢO NGỌC', sp: 'Hộp 2 ngăn', ma: '4243656860-01')]));
    final b = base64Decode(ds!.single);
    expect(b.length, 9600);
    expect(b.any((x) => x != 0xFF), isTrue);
  });
}
