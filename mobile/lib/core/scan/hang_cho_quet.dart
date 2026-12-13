import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../api/api_client.dart';
import '../config/app_settings.dart';
import '../theme/app_theme.dart';

/// **Hàng chờ quét.** Bóp cò = xếp việc vào hàng rồi trả ngay — người quét không phải đứng chờ server trả lời
/// từng mã (trước đây mã quét trong lúc đang chờ bị PdaScanScope bỏ rơi, cảm giác như máy bị trễ).
///
/// Một worker gửi lần lượt từng việc (giữ đúng thứ tự quét). Mất mạng / máy chủ không tới được → việc quay về
/// "chờ" và thử lại sau (2s, 4s… tối đa 30s); máy chủ trả lỗi thật (4xx/5xx) → việc báo đỏ, chạm để gửi lại.
/// Việc chưa gửi được lưu vào máy nên tắt app vẫn không mất.
///
/// Mỗi loại việc có một hàm xử lý trong [boXuLyViecQuet]; app nào cần thêm loại riêng thì tự đăng ký vào đó.

enum TrangThaiViec { cho, dangGui, xong, canhBao, loi }

class ViecQuet {
  const ViecQuet({
    required this.id,
    required this.loai,
    required this.ma,
    required this.thamSo,
    required this.luc,
    this.trangThai = TrangThaiViec.cho,
    this.thongBao,
    this.duLieu,
    this.soLanThu = 0,
  });

  final String id;

  /// Khoá trong [boXuLyViecQuet], VD `chuanBi`, `inLabel`, `quetTem:kiemHang`.
  final String loai;
  final String ma;
  final Map<String, dynamic> thamSo;
  final DateTime luc;
  final TrangThaiViec trangThai;
  final String? thongBao;

  /// Dữ liệu server trả (màn nào cần vẽ lại theo kết quả thì đọc ở đây).
  final Map<String, dynamic>? duLieu;
  final int soLanThu;

  bool get dangCho => trangThai == TrangThaiViec.cho || trangThai == TrangThaiViec.dangGui;

  ViecQuet copyWith({TrangThaiViec? trangThai, String? thongBao, Map<String, dynamic>? duLieu, int? soLanThu}) => ViecQuet(
        id: id,
        loai: loai,
        ma: ma,
        thamSo: thamSo,
        luc: luc,
        trangThai: trangThai ?? this.trangThai,
        thongBao: thongBao ?? this.thongBao,
        duLieu: duLieu ?? this.duLieu,
        soLanThu: soLanThu ?? this.soLanThu,
      );

  Map<String, dynamic> toJson() => {'id': id, 'loai': loai, 'ma': ma, 'thamSo': thamSo, 'luc': luc.toIso8601String()};

  static ViecQuet? fromJson(Map<String, dynamic> j) {
    final id = j['id'];
    final loai = j['loai'];
    if (id is! String || loai is! String) return null;
    return ViecQuet(
      id: id,
      loai: loai,
      ma: '${j['ma'] ?? ''}',
      thamSo: (j['thamSo'] as Map?)?.cast<String, dynamic>() ?? const {},
      luc: DateTime.tryParse('${j['luc']}') ?? DateTime.now(),
    );
  }
}

/// Kết quả xử lý một việc: [muc] quyết định màu (ok xanh, canh vàng, loi đỏ).
class KetQuaViec {
  const KetQuaViec(this.thongBao, {this.muc = 'ok', this.duLieu});
  final String thongBao;
  final String muc;
  final Map<String, dynamic>? duLieu;
}

typedef XuLyViec = Future<KetQuaViec> Function(Ref ref, ViecQuet viec);

/// Hàm xử lý theo loại việc. Đăng ký ở `hang_cho_quet_xu_ly.dart` (dùng chung) và ở app Fulfillment (riêng).
final Map<String, XuLyViec> boXuLyViecQuet = {};

const _kLuu = 'hang_cho_quet_v1';
const _giuToiDa = 60;

class HangChoQuet extends Notifier<List<ViecQuet>> {
  bool _dangChay = false;
  Timer? _henThuLai;
  final _xong = StreamController<ViecQuet>.broadcast();

  /// Phát mỗi khi một việc có kết quả (xong / cảnh báo / lỗi).
  Stream<ViecQuet> get xong => _xong.stream;

  @override
  List<ViecQuet> build() {
    ref.onDispose(() {
      _henThuLai?.cancel();
      _xong.close();
    });
    final raw = ref.read(sharedPreferencesProvider).getString(_kLuu);
    final ds = <ViecQuet>[];
    if (raw != null) {
      try {
        for (final x in jsonDecode(raw) as List) {
          final v = ViecQuet.fromJson((x as Map).cast<String, dynamic>());
          if (v != null) ds.add(v);
        }
      } catch (_) {}
    }
    if (ds.isNotEmpty) Future.microtask(_chay);
    return ds;
  }

  int get soDangCho => state.where((v) => v.dangCho).length;

  /// Xếp một việc. Trả câu cảnh báo nếu bỏ qua (mã này cùng loại đang nằm trong hàng chưa gửi).
  String? them(String loai, String ma, {Map<String, dynamic> thamSo = const {}, bool choPhepTrung = false}) {
    final m = ma.trim();
    if (m.isEmpty) return null;
    if (!choPhepTrung && state.any((v) => v.dangCho && v.loai == loai && v.ma == m && _cungThamSo(v.thamSo, thamSo))) {
      return '$m đang chờ gửi rồi';
    }
    final v = ViecQuet(id: const Uuid().v4(), loai: loai, ma: m, thamSo: thamSo, luc: DateTime.now());
    _dat([v, ...state]);
    _chay();
    return null;
  }

  bool _cungThamSo(Map<String, dynamic> a, Map<String, dynamic> b) => jsonEncode(a) == jsonEncode(b);

  /// Gửi lại việc lỗi.
  void thuLai(String id) {
    _dat([for (final v in state) v.id == id ? v.copyWith(trangThai: TrangThaiViec.cho, thongBao: 'Gửi lại…', soLanThu: 0) : v]);
    _chay();
  }

  void xoa(String id) => _dat(state.where((v) => v.id != id || v.trangThai == TrangThaiViec.dangGui).toList());

  void xoaDaXong() => _dat(state.where((v) => v.dangCho || v.trangThai == TrangThaiViec.loi).toList());

  /// Đợi đến khi không còn việc nào (thoả [loc]) đang chờ — VD trước khi kết thúc phiên đóng hàng.
  Future<void> choXong({bool Function(ViecQuet v)? loc, Duration toiDa = const Duration(seconds: 20)}) async {
    final het = DateTime.now().add(toiDa);
    while (state.any((v) => v.dangCho && (loc == null || loc(v))) && DateTime.now().isBefore(het)) {
      _chay();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  void _dat(List<ViecQuet> ds) {
    // Giữ việc chưa xong + tối đa _giuToiDa việc đã có kết quả gần nhất.
    var daXong = 0;
    final gon = <ViecQuet>[];
    for (final v in ds) {
      if (v.dangCho || daXong++ < _giuToiDa) gon.add(v);
    }
    state = gon;
    final cho = gon.where((v) => v.dangCho).map((v) => v.toJson()).toList();
    ref.read(sharedPreferencesProvider).setString(_kLuu, jsonEncode(cho));
  }

  void _capNhat(ViecQuet moi) => _dat([for (final v in state) v.id == moi.id ? moi : v]);

  Future<void> _chay() async {
    if (_dangChay) return;
    _dangChay = true;
    _henThuLai?.cancel();
    try {
      for (;;) {
        // Cũ nhất trước — đúng thứ tự quét.
        final cho = state.where((v) => v.trangThai == TrangThaiViec.cho).toList();
        if (cho.isEmpty) break;
        final viec = cho.last.copyWith(trangThai: TrangThaiViec.dangGui);
        _capNhat(viec);
        final xuLy = boXuLyViecQuet[viec.loai];
        if (xuLy == null) {
          _ketThuc(viec, const KetQuaViec('App không biết xử lý việc này', muc: 'loi'));
          continue;
        }
        try {
          _ketThuc(viec, await xuLy(ref, viec));
        } on ApiException catch (e) {
          if (e.statusCode == null && viec.soLanThu < 12) {
            // Không tới được máy chủ: để lại, thử lại sau.
            final lan = viec.soLanThu + 1;
            _capNhat(viec.copyWith(trangThai: TrangThaiViec.cho, thongBao: 'Chưa gửi được (${e.message}) — tự thử lại', soLanThu: lan));
            final giay = (1 << lan.clamp(1, 5)).clamp(2, 30);
            _henThuLai = Timer(Duration(seconds: giay), _chay);
            break;
          }
          _ketThuc(viec, KetQuaViec(e.message, muc: 'loi'));
        } catch (e) {
          _ketThuc(viec, KetQuaViec('$e'.replaceFirst('Exception: ', ''), muc: 'loi'));
        }
      }
    } finally {
      _dangChay = false;
    }
  }

  void _ketThuc(ViecQuet viec, KetQuaViec kq) {
    final tt = switch (kq.muc) {
      'loi' => TrangThaiViec.loi,
      'canh' => TrangThaiViec.canhBao,
      _ => TrangThaiViec.xong,
    };
    final moi = viec.copyWith(trangThai: tt, thongBao: kq.thongBao, duLieu: kq.duLieu);
    _capNhat(moi);
    if (tt == TrangThaiViec.loi) {
      HapticFeedback.heavyImpact();
      SystemSound.play(SystemSoundType.alert);
    } else if (tt == TrangThaiViec.canhBao) {
      HapticFeedback.vibrate();
    }
    if (!_xong.isClosed) _xong.add(moi);
  }
}

final hangChoQuetProvider = NotifierProvider<HangChoQuet, List<ViecQuet>>(HangChoQuet.new);

/// Danh sách việc trong hàng chờ của một màn (lọc theo [loai]): mới nhất trên cùng, chạm việc lỗi để gửi lại,
/// vuốt để xoá.
class DanhSachHangCho extends ConsumerWidget {
  const DanhSachHangCho({super.key, required this.loai, this.toiDa = 15, this.tenViec, this.nut});

  /// Lọc theo loại việc (so đầu chuỗi: `quetTem` khớp mọi `quetTem:*`).
  final List<String> loai;
  final int toiDa;
  final String Function(ViecQuet v)? tenViec;

  /// Nút thêm ở cuối dòng (VD "In lại"); null = không có.
  final Widget? Function(ViecQuet v)? nut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ds = ref.watch(hangChoQuetProvider).where((v) => loai.any(v.loai.startsWith)).take(toiDa).toList();
    if (ds.isEmpty) return const SizedBox.shrink();
    final soCho = ds.where((v) => v.dangCho).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Text(soCho > 0 ? 'Đang gửi $soCho mã…' : 'Đã gửi hết', style: TextStyle(fontWeight: FontWeight.w800, color: soCho > 0 ? AppColors.info : AppColors.success)),
          const Spacer(),
          TextButton(onPressed: () => ref.read(hangChoQuetProvider.notifier).xoaDaXong(), child: const Text('Dọn')),
        ]),
      ),
      for (var i = 0; i < ds.length; i++) _DongViec(v: ds[i], dauTien: i == 0, tenViec: tenViec, nut: nut?.call(ds[i])),
    ]);
  }
}

class _DongViec extends ConsumerWidget {
  const _DongViec({required this.v, required this.dauTien, this.tenViec, this.nut});
  final ViecQuet v;
  final bool dauTien;
  final String Function(ViecQuet v)? tenViec;
  final Widget? nut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (mau, icon) = switch (v.trangThai) {
      TrangThaiViec.cho => (AppColors.muted, Icons.schedule_rounded),
      TrangThaiViec.dangGui => (AppColors.info, Icons.cloud_upload_rounded),
      TrangThaiViec.xong => (AppColors.success, Icons.check_circle_rounded),
      TrangThaiViec.canhBao => (AppColors.warning, Icons.warning_amber_rounded),
      TrangThaiViec.loi => (AppColors.danger, Icons.error_rounded),
    };
    final chu = v.thongBao ?? (v.dangCho ? '${v.ma} — đang chờ gửi' : v.ma);
    return Dismissible(
      key: ValueKey(v.id),
      direction: v.trangThai == TrangThaiViec.dangGui ? DismissDirection.none : DismissDirection.endToStart,
      onDismissed: (_) => ref.read(hangChoQuetProvider.notifier).xoa(v.id),
      child: GestureDetector(
        onTap: v.trangThai == TrangThaiViec.loi ? () => ref.read(hangChoQuetProvider.notifier).thuLai(v.id) : null,
        child: Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: dauTien ? 12 : 8),
          decoration: BoxDecoration(
            color: mau.withValues(alpha: dauTien ? .2 : .09),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: mau.withValues(alpha: .55)),
          ),
          child: Row(children: [
            Icon(icon, color: mau, size: dauTien ? 24 : 18),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(chu, style: TextStyle(fontSize: dauTien ? 15 : 13, fontWeight: dauTien ? FontWeight.w800 : FontWeight.w500)),
                if (tenViec != null || v.trangThai == TrangThaiViec.loi)
                  Text(
                    [if (tenViec != null) tenViec!(v), if (v.trangThai == TrangThaiViec.loi) 'chạm để gửi lại'].join(' · '),
                    style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
                  ),
              ]),
            ),
            if (nut != null) nut!,
          ]),
        ),
      ),
    );
  }
}
