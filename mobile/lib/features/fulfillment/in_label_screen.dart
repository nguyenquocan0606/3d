import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/phien_admin.dart';
import '../../core/config/che_do_app.dart';
import '../../core/scan/hang_cho_quet.dart';
import '../../core/scan/pda_scan.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/in_label.dart';
import '../../data/repositories/fulfillment_repository.dart';
import '../bao_gia/dang_nhap_admin.dart';
import '../scanner/scanner_screen.dart';

/// In label FF: quét tem sản phẩm (`<OD>-01`, số tem 8 chữ số), mã OD hoặc `HT-…` → server vẽ label vận
/// chuyển 75×100 mm của cả kiện → app "In label FF" trên máy Windows in ra máy in label.
class InLabelScreen extends ConsumerStatefulWidget {
  const InLabelScreen({super.key});

  @override
  ConsumerState<InLabelScreen> createState() => _InLabelScreenState();
}

class _InLabelScreenState extends ConsumerState<InLabelScreen> {
  final _ma = TextEditingController();
  MayInLabel? _may;
  Timer? _hen;
  StreamSubscription<ViecQuet>? _sub;

  /// Mã OD vừa in → lúc in. Quét trùng một kiện trong vài giây (quét 2 hộp cùng kiện, súng quét bắn đúp)
  /// thì bỏ qua để khỏi ra 2 label. Nút "In lại" không bị chặn.
  final Map<String, DateTime> _vuaIn = {};
  static const _chongTrung = Duration(seconds: 15);

  @override
  void initState() {
    super.initState();
    _taiMay();
    _hen = Timer.periodic(const Duration(seconds: 15), (_) => _taiMay());
    _sub = ref.read(hangChoQuetProvider.notifier).xong.listen((v) {
      if (v.loai != 'inLabel' || v.duLieu == null) return;
      final od = v.duLieu!['maOD'];
      if (od is String) _vuaIn[od] = DateTime.now();
      final may = v.duLieu!['may'];
      if (may is Map && mounted) setState(() => _may = MayInLabel.fromJson(may.cast<String, dynamic>()));
    });
  }

  @override
  void dispose() {
    _hen?.cancel();
    _sub?.cancel();
    _ma.dispose();
    super.dispose();
  }

  Future<void> _taiMay() async {
    if (ref.read(phienAdminProvider) == null && !cheDoAppPda) return;
    try {
      final m = await ref.read(fulfillmentRepositoryProvider).mayInLabel();
      if (mounted) setState(() => _may = m);
    } catch (_) {
      // Mất mạng thì giữ trạng thái cũ, lần sau hỏi lại.
    }
  }

  /// Quét liên tục: xếp vào hàng chờ rồi trả ngay. Cùng kiện vừa in trong 15 giây thì bỏ qua.
  Future<String?> _quet(String ma, {bool inLai = false}) async {
    final m = ma.trim().toUpperCase();
    if (m.isEmpty) return null;
    if (!inLai) {
      final bayGio = DateTime.now();
      _vuaIn.removeWhere((_, t) => bayGio.difference(t) > _chongTrung);
      for (final od in _vuaIn.keys) {
        if (m == od || m.startsWith('$od-') || (m.length == od.length + 2 && m.startsWith(od))) {
          throw Exception('Label $od vừa in — bấm "In lại" nếu muốn in thêm');
        }
      }
    }
    final bao = ref.read(hangChoQuetProvider.notifier).them('inLabel', m, choPhepTrung: inLai);
    if (bao != null) throw Exception(bao);
    return null;
  }

  Future<void> _quetTuO(String ma) async {
    try {
      await _quet(ma);
    } catch (e) {
      if (mounted) showToast(context, '$e'.replaceFirst('Exception: ', ''), isError: true);
    }
    _ma.clear();
  }

  Future<void> _moCamera() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ScannerScreen(
          title: 'In label FF',
          hint: 'Quét tem sản phẩm để in label vận chuyển',
          continuous: true,
          onCode: (m) async {
            await _quet(m);
            return 'Đã xếp $m';
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final phien = ref.watch(phienAdminProvider);
    if (phien == null && !cheDoAppPda) {
      return Scaffold(
        appBar: AppBar(title: const Text('In label FF')),
        body: const DangNhapAdminCard(
          tieuDe: 'Đăng nhập admin để in label',
          moTa: 'Label vận chuyển có địa chỉ khách nên chỉ tài khoản admin của bản web mới in được. '
              'Đăng nhập một lần, máy nhớ 30 ngày.',
        ),
      );
    }
    return PdaScanScope(onCode: _quet, child: _khung(context));
  }

  Widget _khung(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('In label FF')),
      body: RefreshIndicator(
        onRefresh: _taiMay,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            _TheMayIn(may: _may),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ma,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      hintText: 'Mã sản phẩm hoặc mã đơn',
                      prefixIcon: Icon(Icons.qr_code_rounded),
                      isDense: true,
                    ),
                    onSubmitted: _quetTuO,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Quét bằng camera',
                  onPressed: _moCamera,
                  icon: const Icon(Icons.qr_code_scanner_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Quét tem trên hộp (hoặc mã OD / HT-…) → in label vận chuyển 75×100 của cả kiện. Quét liên tục được, '
              'app tự gửi dần về máy chủ.',
              style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.35),
            ),
            const SizedBox(height: 14),
            DanhSachHangCho(
              loai: const ['inLabel'],
              toiDa: 30,
              nut: (v) => v.dangCho
                  ? null
                  : TextButton.icon(
                      onPressed: () => _quet(asStringOrNullDynamic(v.duLieu?['maOD']) ?? v.ma, inLai: true),
                      icon: const Icon(Icons.replay_rounded, size: 18),
                      label: const Text('In lại'),
                    ),
            ),
            if (ref.watch(hangChoQuetProvider).every((v) => v.loai != 'inLabel'))
              const Padding(
                padding: EdgeInsets.only(top: 60),
                child: EmptyView(icon: Icons.local_shipping_rounded, message: 'Quét tem sản phẩm để in label'),
              ),
          ],
        ),
      ),
    );
  }
}

String? asStringOrNullDynamic(dynamic v) => v is String && v.isNotEmpty ? v : null;

class _TheMayIn extends StatelessWidget {
  const _TheMayIn({required this.may});

  final MayInLabel? may;

  @override
  Widget build(BuildContext context) {
    final m = may;
    final online = m?.online ?? false;
    final mau = m == null ? AppColors.muted : (online ? AppColors.success : AppColors.danger);
    final chiTiet = m == null
        ? 'Đang kiểm tra…'
        : online
            ? [if (m.mayIn != null && m.mayIn!.isNotEmpty) m.mayIn!, if (m.ten != null) 'máy ${m.ten}'].join(' · ')
            : 'App "In label FF" trên máy Windows chưa chạy — label sẽ xếp hàng, bật lên là tự in.';
    return SectionCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderColor: mau.withValues(alpha: 0.4),
      child: Row(
        children: [
          Icon(online ? Icons.print_rounded : Icons.print_disabled_rounded, color: mau, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m == null ? 'Máy in label' : (online ? 'Máy in label sẵn sàng' : 'Máy in label offline'),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: mau),
                ),
                const SizedBox(height: 2),
                Text(chiTiet, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

