import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:manage3d/core/auth/phien_hop_ten.dart';
import 'package:manage3d/core/config/app_settings.dart';

/// Mã thiết bị nhúng lúc build: `flutter build apk --dart-define=HOP_TEN_APP_TOKEN=...`
/// (giá trị `HOP_TEN_APP_TOKEN` trong `.env` của máy chủ). Đổi được trong Cài đặt nếu máy chủ đổi mã.
const maThietBiBuild = String.fromEnvironment('HOP_TEN_APP_TOKEN');
const _kMaThietBi = 'fulfillment_ma_thiet_bi';

final maThietBiProvider = Provider<String>((ref) {
  final luu = ref.watch(sharedPreferencesProvider).getString(_kMaThietBi);
  return (luu != null && luu.isNotEmpty) ? luu : maThietBiBuild;
});

Future<void> luuMaThietBi(WidgetRef ref, String ma) async {
  final prefs = ref.read(sharedPreferencesProvider);
  if (ma.trim().isEmpty) {
    await prefs.remove(_kMaThietBi);
  } else {
    await prefs.setString(_kMaThietBi, ma.trim());
  }
  ref.invalidate(maThietBiProvider);
}

/// Bảo đảm luôn có phiên Hộp tên — không bao giờ hiện màn đăng nhập. Còn phiên hợp lệ (> 1 ngày) thì dùng
/// tiếp, sắp hết / chưa có thì xin phiên mới bằng mã thiết bị.
final phienAppProvider = FutureProvider<PhienHopTen>((ref) async {
  final hienTai = ref.read(phienHopTenProvider);
  final conLau = hienTai != null &&
      (hienTai.hetHan == null || hienTai.hetHan!.isAfter(DateTime.now().add(const Duration(days: 1))));
  if (conLau) {
    // Kiểm lại với máy chủ (tài khoản bị khoá / đổi quyền) nhưng không chặn khi mất mạng.
    await ref.read(phienHopTenProvider.notifier).lamMoi();
    final sau = ref.read(phienHopTenProvider);
    if (sau != null) return sau;
  }
  final ma = ref.read(maThietBiProvider);
  if (ma.isEmpty) {
    throw Exception('App chưa có mã thiết bị. Vào Cài đặt nhập mã HOP_TEN_APP_TOKEN của máy chủ.');
  }
  return ref.read(phienHopTenProvider.notifier).vaoBangThietBi(ma);
});
