import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/phien_admin.dart';
import '../../core/scan/pda_scan.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/chuan_bi_don.dart';
import '../../data/repositories/fulfillment_repository.dart';
import '../bao_gia/dang_nhap_admin.dart';
import '../scanner/scanner_screen.dart';

/// Chuẩn bị đơn FF (fulfillment hộp tên).
///
/// Một ô quét cho cả hai loại mã:
///  - **Mã đơn** (mã OD trên label, hoặc `HT-000123`) → hiện kiện: từng hộp, trạng thái in, đã kiểm chưa,
///    kiện đã sẵn sàng chưa. Chỉ xem.
///  - **Mã sản phẩm** (tem hộp `<OD>-01`, hoặc số tem 8 chữ số) → tick kiểm hàng hộp đó và hiện cả kiện
///    của nó; quét đủ hộp thì kiện chuyển "Sẵn sàng".
///
/// Dùng chung cột "Kiểm hàng" với tab Fulfillment trên web.
class ChuanBiDonScreen extends ConsumerStatefulWidget {
  const ChuanBiDonScreen({super.key});

  @override
  ConsumerState<ChuanBiDonScreen> createState() => _ChuanBiDonScreenState();
}

class _ChuanBiDonScreenState extends ConsumerState<ChuanBiDonScreen> {
  final _ma = TextEditingController();
  KienFul? _kien;
  String? _vuaQuetId;
  bool _dang = false;
  String? _loi;

  @override
  void dispose() {
    _ma.dispose();
    super.dispose();
  }

  /// Quét / nhập một mã. Trả câu báo cho màn quét; ném lỗi để màn quét báo đỏ.
  Future<String?> _quet(String ma) async {
    final m = ma.trim();
    if (m.isEmpty) return null;
    setState(() {
      _dang = true;
      _loi = null;
    });
    final truoc = _kien;
    try {
      final kq = await ref.read(fulfillmentRepositoryProvider).quet(m);
      final kien = kq.kien;
      if (!mounted) return null;
      setState(() {
        _kien = kien;
        _vuaQuetId = kq.vuaQuet?.id;
      });
      final tienDo = '${kien.xong}/${kien.tong}';
      final hop = kq.vuaQuet;
      if (hop == null) return '${kien.maHien} — ${kien.nhanTrangThai} ($tienDo)';
      if (hop.daGiao) throw Exception('${hop.ten}: đơn đã giao rồi.');
      if (hop.daQuetTruoc) {
        throw Exception('${hop.ten} đã quét rồi — ${kien.maHien} ${kien.nhanTrangThai.toLowerCase()} ($tienDo)');
      }
      final vuaDu = kien.sanSang && !(truoc?.sanSang == true && truoc?.maHien == kien.maHien);
      if (vuaDu) {
        HapticFeedback.heavyImpact();
        return '✔ ${hop.ten} — ĐỦ HÀNG, đơn ${kien.maHien} SẴN SÀNG';
      }
      return '✔ ${hop.ten} — $tienDo';
    } catch (e) {
      if (mounted) setState(() => _loi = '$e'.replaceFirst('Exception: ', ''));
      rethrow;
    } finally {
      if (mounted) setState(() => _dang = false);
    }
  }

  Future<void> _quetTuO(String ma) async {
    try {
      final bao = await _quet(ma);
      if (bao != null && mounted) showToast(context, bao);
      _ma.clear();
    } catch (_) {
      // Lỗi đã hiện ở thẻ đỏ.
    }
  }

  Future<void> _moCamera() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ScannerScreen(
          title: 'Chuẩn bị đơn FF',
          hint: 'Quét mã đơn để xem, quét tem sản phẩm để kiểm',
          continuous: true,
          onCode: _quet,
        ),
      ),
    );
  }

  Future<void> _doiKiem(HopKien hop) async {
    final boKiem = hop.daKiem;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(boKiem ? 'Bỏ kiểm hộp này?' : 'Đánh dấu đã kiểm?'),
        content: Text('${hop.ten} (${hop.maTem})'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Thôi')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(boKiem ? 'Bỏ kiểm' : 'Đã kiểm'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final kq = await ref.read(fulfillmentRepositoryProvider).doiKiem(hop.id, !boKiem);
      if (!mounted) return;
      setState(() {
        _kien = kq.kien;
        _vuaQuetId = hop.id;
      });
    } catch (e) {
      if (mounted) showToast(context, '$e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phien = ref.watch(phienAdminProvider);
    if (phien == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chuẩn bị đơn FF')),
        body: const DangNhapAdminCard(
          tieuDe: 'Đăng nhập admin để chuẩn bị đơn',
          moTa: 'Đơn fulfillment có thông tin khách nên chỉ tài khoản admin của bản web mới xem được. '
              'Đăng nhập một lần, máy nhớ 30 ngày.',
        ),
      );
    }
    return PdaScanScope(onCode: _quet, child: _khung(context));
  }

  Widget _khung(BuildContext context) {
    final kien = _kien;
    return Scaffold(
      appBar: AppBar(title: const Text('Chuẩn bị đơn FF')),
      body: RefreshIndicator(
        onRefresh: () async {
          final k = _kien;
          if (k == null) return;
          // Quét lại mã đơn = tải lại, không tick gì.
          await _quetTuO(k.maOD ?? k.don.first);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ma,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      hintText: 'Mã đơn hoặc mã sản phẩm',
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
              'Quét mã đơn → xem sản phẩm. Quét tem sản phẩm → đánh dấu đã có hàng; đủ hết thì đơn chuyển Sẵn sàng.',
              style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.35),
            ),
            const SizedBox(height: 14),
            if (_dang) const LinearProgressIndicator(minHeight: 2),
            if (_loi != null) ...[
              const SizedBox(height: 8),
              SectionCard(
                borderColor: AppColors.danger.withValues(alpha: 0.4),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, color: AppColors.danger),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_loi!)),
                  ],
                ),
              ),
            ],
            if (kien == null && _loi == null && !_dang)
              const Padding(
                padding: EdgeInsets.only(top: 60),
                child: EmptyView(
                  icon: Icons.inventory_2_rounded,
                  message: 'Quét mã đơn hoặc tem sản phẩm để bắt đầu',
                ),
              ),
            if (kien != null) ...[
              const SizedBox(height: 8),
              _TheKien(kien: kien),
              const SizedBox(height: 14),
              for (final hop in kien.muc) ...[
                _DongHop(
                  hop: hop,
                  vuaQuet: hop.id == _vuaQuetId,
                  onTap: hop.daGiao ? null : () => _doiKiem(hop),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

Color _mauTrangThai(TrangThaiKien t) => switch (t) {
      TrangThaiKien.sanSang => AppColors.success,
      TrangThaiKien.dangChuanBi => AppColors.warning,
      TrangThaiKien.daGiao => AppColors.info,
    };

class _TheKien extends StatelessWidget {
  const _TheKien({required this.kien});

  final KienFul kien;

  @override
  Widget build(BuildContext context) {
    final mau = _mauTrangThai(kien.trangThai);
    final tiLe = kien.tong == 0 ? 0.0 : kien.xong / kien.tong;
    return SectionCard(
      borderColor: mau.withValues(alpha: 0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kien.khach.isEmpty ? '—' : kien.khach,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    SelectableText(
                      kien.maOD != null ? 'Mã đơn: ${kien.maOD}' : 'Chưa có mã OD',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                    ),
                    if (kien.don.isNotEmpty)
                      Text(
                        kien.don.join(' · '),
                        style: const TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                  ],
                ),
              ),
              StatusChip(
                label: kien.nhanTrangThai,
                color: mau,
                icon: switch (kien.trangThai) {
                  TrangThaiKien.sanSang => Icons.check_circle_rounded,
                  TrangThaiKien.dangChuanBi => Icons.hourglass_top_rounded,
                  TrangThaiKien.daGiao => Icons.local_shipping_rounded,
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${kien.xong}',
                style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: mau),
              ),
              Text(
                ' / ${kien.tong} sản phẩm đã có',
                style: const TextStyle(fontSize: 15, color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: tiLe,
              minHeight: 10,
              backgroundColor: AppColors.border,
              valueColor: AlwaysStoppedAnimation(mau),
            ),
          ),
        ],
      ),
    );
  }
}

class _DongHop extends StatelessWidget {
  const _DongHop({required this.hop, required this.vuaQuet, this.onTap});

  final HopKien hop;
  final bool vuaQuet;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final mau = hop.daKiem ? AppColors.success : AppColors.muted;
    final chiTiet = [
      if (hop.sanPham != null) hop.sanPham!,
      'Hộp ${hop.mauHop} · chữ ${hop.mauChu}',
    ].join(' — ');
    return SectionCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderColor: vuaQuet
          ? AppColors.indigoLight
          : hop.daKiem
              ? AppColors.success.withValues(alpha: 0.35)
              : null,
      child: Row(
        children: [
          Icon(
            hop.daKiem ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            color: mau,
            size: 26,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hop.soLuong > 1 ? '${hop.ten}  ×${hop.soLuong}' : hop.ten,
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(chiTiet, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    StatusChip(label: hop.maTem, color: AppColors.muted, dense: true),
                    StatusChip(
                      label: hop.nhanTrangThaiIn,
                      color: hop.inXong ? AppColors.success : AppColors.warning,
                      dense: true,
                    ),
                    if (hop.daGiao) const StatusChip(label: 'Đã giao', color: AppColors.info, dense: true),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
