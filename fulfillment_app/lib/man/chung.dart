import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:manage3d/core/api/api_client.dart';
import 'package:manage3d/core/auth/phien_hop_ten.dart';
import 'package:manage3d/core/config/app_settings.dart';
import 'package:manage3d/core/theme/app_theme.dart';
import 'package:manage3d/core/widgets/common.dart';
import 'package:manage3d/data/models/hop_ten.dart';
import 'package:manage3d/data/models/json.dart';

export 'package:manage3d/data/models/json.dart';

const mauChinh = Color(0xFFEC4899);

/// Gọi thẳng API `/api/hop-ten/*` (phiên đã gắn sẵn qua cookie ở dioProvider). Trả `data` dạng thô.
class Api {
  Api(this._c);
  final ApiClient _c;

  Future<dynamic> get(String path, [Map<String, dynamic>? q]) => _c.get(path, (d) => d, query: q);
  Future<dynamic> post(String path, [Object? body]) => _c.post(path, (d) => d, body: body ?? const {});
  Future<dynamic> patch(String path, [Object? body]) => _c.patch(path, (d) => d, body: body ?? const {});
  Future<dynamic> delete(String path, [Object? body]) => _c.delete(path, (d) => d, body: body);
}

final apiProvider = Provider<Api>((ref) => Api(ref.watch(apiClientProvider)));

String loiGon(Object e) => '$e'.replaceFirst('Exception: ', '');

/// Chấm màu hộp + màu chữ + tên màu.
Widget mauHopChu(String mauHop, String mauChu, {double co = 13}) => Row(mainAxisSize: MainAxisSize.min, children: [
      ColorDot(hex: hexMauHT(mauHop), size: co),
      const SizedBox(width: 3),
      ColorDot(hex: hexMauHT(mauChu), size: co),
      const SizedBox(width: 6),
      Flexible(
        child: Text('${tenMauHT(mauHop)} / ${tenMauHT(mauChu)}',
            overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
      ),
    ]);

/// Dòng nhật ký quét: xanh = được, vàng = cảnh báo, đỏ = lỗi.
class DongNhatKy {
  DongNhatKy(this.loai, this.chu) : luc = DateTime.now();
  final String loai; // ok | canh | loi
  final String chu;
  final DateTime luc;
}

class NhatKyQuet extends StatelessWidget {
  const NhatKyQuet(this.ds, {super.key});
  final List<DongNhatKy> ds;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      for (var i = 0; i < ds.length; i++)
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 6),
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: i == 0 ? 12 : 8),
          decoration: BoxDecoration(
            color: _mau(ds[i].loai).withValues(alpha: i == 0 ? .22 : .1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _mau(ds[i].loai).withValues(alpha: .6)),
          ),
          child: Text(
            '${ds[i].loai == 'ok' ? '✓' : ds[i].loai == 'canh' ? '⚠' : '✕'}  ${ds[i].chu}',
            style: TextStyle(fontSize: i == 0 ? 15 : 13, fontWeight: i == 0 ? FontWeight.w800 : FontWeight.w500),
          ),
        ),
    ]);
  }

  static Color _mau(String loai) => loai == 'ok'
      ? AppColors.success
      : loai == 'canh'
          ? AppColors.warning
          : AppColors.danger;
}

/// Rung + báo theo kết quả quét — người cầm PDA thường không nhìn màn hình.
void rungBao(String loai) {
  if (loai == 'loi') {
    HapticFeedback.heavyImpact();
    SystemSound.play(SystemSoundType.alert);
  } else {
    HapticFeedback.mediumImpact();
  }
}

/// Hộp thoại nhập một dòng chữ.
Future<String?> nhapChu(BuildContext context, String tieuDe, {String giaTri = '', String? goiY, bool so = false}) {
  final c = TextEditingController(text: giaTri);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tieuDe),
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: so ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(hintText: goiY),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Thôi')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Lưu')),
      ],
    ),
  );
}

/// Khung tải + lỗi + kéo làm mới dùng chung cho các màn danh sách.
class KhungTai extends StatelessWidget {
  const KhungTai({super.key, required this.dangTai, required this.loi, required this.coDuLieu, required this.onTai, required this.child});
  final bool dangTai;
  final String? loi;
  final bool coDuLieu;
  final Future<void> Function() onTai;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!coDuLieu && loi != null) return ErrorView(message: loi!, onRetry: onTai);
    if (!coDuLieu) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(onRefresh: onTai, child: child);
  }
}

/// Header cho `Image.network` tới `/api/hop-ten/*` (ảnh bàn giao…) — không đi qua Dio nên phải gắn cookie tay.
Map<String, String> headerAnh(WidgetRef ref) {
  final p = ref.read(phienHopTenProvider);
  final s = ref.read(appSettingsProvider);
  return {
    if (p != null) 'Cookie': '$tenCookieHopTen=${p.token}',
    if (s.apiKey.isNotEmpty) 'X-API-Key': s.apiKey,
  };
}

String urlDayDu(WidgetRef ref, String path) => '${ref.read(appSettingsProvider).baseUrl}$path';

final _fNgayGio = DateFormat('dd/MM HH:mm');
final _fTien = NumberFormat.decimalPattern('vi');
String ngayGio(dynamic s) {
  final d = asDate(s);
  return d == null ? '' : _fNgayGio.format(d.toLocal());
}

String tien(dynamic n) => n == null ? '—' : '${_fTien.format(asInt(n))}đ';

/// Nhãn trạng thái hộp — chép `TRANG_THAI_HOP` ở src/utils/hop-ten.ts.
const trangThaiHop = <String, String>{
  'choDuyet': 'Chờ duyệt',
  'chuaIn': 'Chưa in',
  'dangIn': 'Đang in',
  'daIn': 'Đã in',
  'guiXuong': 'Đã gửi xưởng in',
  'xuongDangIn': 'Xưởng đang in',
  'xuongInXong': 'Xưởng in xong',
  'daNhan': 'Đã nhận hàng',
  'inLoi': 'In lỗi',
  'dangChuanBi': 'Đang chuẩn bị đơn',
  'daDong': 'Đã đóng hàng',
  'daGiao': 'Đã giao',
};
