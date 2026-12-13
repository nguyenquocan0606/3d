/// Tem hàng hộp tên 40×30 mm — bản Dart của `veTem` trong `src/components/HopTen/in-tem.ts`.
///
/// Mỗi hộp một tem (số lượng 2 → 2 tem): tên to, dòng sản phẩm nhỏ, mã vạch Code 128 của
/// `<OD>-<thứ tự>` (OD toàn số thì bỏ dấu gạch cho vạch to), chữ mã ở dưới. Vẽ ra bitmap rồi gửi
/// `/api/hop-ten/fulfillment/in-tem` — máy in tem ESP32 của xưởng in ra.
library;

import 'package:barcode/barcode.dart';
import 'package:flutter/material.dart';

import '../labels/custom_label.dart';

class NoiDungTemHop {
  const NoiDungTemHop({required this.ten, required this.sp, required this.ma});

  final String ten;
  final String sp;

  /// Chữ in dưới mã vạch: `<OD>-<thứ tự>`, chưa có OD thì số tem 8 chữ số.
  final String ma;
}

/// Một hộp cần in tem.
class HopCanIn {
  const HopCanIn({required this.soTem, required this.ten, required this.soLuong, required this.tenSp, required this.maTem});

  final int soTem;
  final String ten;
  final int soLuong;
  final String? tenSp;
  final String? maTem;
}

List<NoiDungTemHop> dsNoiDungTem(List<HopCanIn> ds) {
  final xep = [...ds]..sort((a, b) => a.soTem.compareTo(b.soTem));
  return [
    for (final m in xep)
      for (var i = 0; i < m.soLuong; i++)
        NoiDungTemHop(
          ten: m.ten,
          sp: '${m.tenSp ?? ''}${m.soLuong > 1 ? '${m.tenSp != null && m.tenSp!.isNotEmpty ? ' · ' : ''}${i + 1}/${m.soLuong}' : ''}',
          ma: m.maTem ?? m.soTem.toString().padLeft(8, '0'),
        ),
  ];
}

String vachTemOD(String maTem) => RegExp(r'^\d+-\d{2}$').hasMatch(maTem) ? maTem.replaceFirst('-', '') : maTem;

void _chu(Canvas c, String chu, double y, double co, bool dam, {double rongToiDa = kLabelWidth - 16}) {
  var size = co;
  TextPainter tp;
  while (true) {
    tp = TextPainter(
      text: TextSpan(
        text: chu,
        style: TextStyle(
          color: Colors.black,
          fontSize: size,
          fontWeight: dam ? FontWeight.w800 : FontWeight.w500,
          fontFamily: 'Arial',
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    if (tp.width <= rongToiDa || size <= 10) break;
    size -= 1;
  }
  tp.paint(c, Offset((kLabelWidth - tp.width) / 2, y));
}

void veTemHop(Canvas c, NoiDungTemHop t) {
  c.drawRect(const Rect.fromLTWH(0, 0, kLabelWidth * 1.0, kLabelHeight * 1.0), Paint()..color = Colors.white);
  _chu(c, t.ten, 12, 34, true);
  if (t.sp.isNotEmpty) _chu(c, t.sp, 52, 17, false);

  // Mã vạch: module nguyên số dot (vạch sắc, dễ quét), rộng tối đa 36 mm (288 dot), cao 100 dot.
  final bc = Barcode.code128();
  final du = vachTemOD(t.ma);
  try {
    final thu = bc.make(du, width: 10000, height: 100, drawText: false).whereType<BarcodeBar>().toList();
    final nhoNhat = thu.map((e) => e.width).reduce((a, b) => a < b ? a : b);
    final soModule = (10000 / nhoNhat).round();
    final mod = (288 ~/ soModule).clamp(1, 20);
    final rong = (soModule * mod).toDouble();
    final x0 = ((kLabelWidth - rong) / 2).roundToDouble();
    final muc = Paint()..color = Colors.black;
    for (final e in bc.make(du, width: rong, height: 100, drawText: false)) {
      if (e is BarcodeBar && e.black) {
        c.drawRect(Rect.fromLTWH(x0 + e.left.roundToDouble(), 76 + e.top, e.width.roundToDouble(), e.height), muc);
      }
    }
  } catch (_) {
    // Mã có ký tự Code 128 không mã được: bỏ vạch, vẫn in chữ mã.
  }
  _chu(c, t.ma, 184, 26, true);
}

/// Vẽ toàn bộ tem → danh sách bitmap base64 gửi máy in.
Future<List<String>> veDsTemHop(List<NoiDungTemHop> ds) async {
  final ra = <String>[];
  for (final t in ds) {
    ra.add(await veTemBase64((c) => veTemHop(c, t)));
  }
  return ra;
}

/// Xem trước một tem trong app (vẽ đúng hàm in).
class XemTruocTemHop extends StatelessWidget {
  const XemTruocTemHop({super.key, required this.tem, this.rong = 200});

  final NoiDungTemHop tem;
  final double rong;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: rong,
        height: rong * kLabelHeight / kLabelWidth,
        child: FittedBox(
          child: CustomPaint(
            size: const Size(kLabelWidth * 1.0, kLabelHeight * 1.0),
            painter: _TemPainter(tem),
          ),
        ),
      ),
    );
  }
}

class _TemPainter extends CustomPainter {
  _TemPainter(this.tem);

  final NoiDungTemHop tem;

  @override
  void paint(Canvas canvas, Size size) => veTemHop(canvas, tem);

  @override
  bool shouldRepaint(_TemPainter old) => old.tem != tem;
}

/// Tem ID hộp kho mẫu — bản Dart của `veTemKho` (src/components/HopTen/in-tem.ts): số ID thật to, gạch ngang,
/// tên hộp, màu hộp / chữ.
void veTemKho(Canvas c, {required int so, required String ten, required String mau}) {
  c.drawRect(const Rect.fromLTWH(0, 0, kLabelWidth * 1.0, kLabelHeight * 1.0), Paint()..color = Colors.white);
  var co = 210.0;
  TextPainter tp;
  while (true) {
    tp = TextPainter(
      text: TextSpan(
        text: '$so',
        style: TextStyle(color: Colors.black, fontSize: co, fontWeight: FontWeight.w900, fontFamily: 'Arial', height: 1),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    if (tp.width <= kLabelWidth - 10 || co <= 40) break;
    co -= 4;
  }
  final chan = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  tp.paint(c, Offset((kLabelWidth - tp.width) / 2, 156 - chan));
  c.drawRect(const Rect.fromLTWH(10, 164, kLabelWidth - 20.0, 3), Paint()..color = Colors.black);
  _chu(c, ten, 172, 36, true);
  _chu(c, mau, 212, 22, false);
}

/// Vẽ tem ID kho → bitmap base64 gửi `/api/hop-ten/fulfillment/in-tem`.
Future<List<String>> veDsTemKho(List<({int so, String ten, String mau})> ds) async => [
      for (final t in ds) await veTemBase64((c) => veTemKho(c, so: t.so, ten: t.ten, mau: t.mau)),
    ];
