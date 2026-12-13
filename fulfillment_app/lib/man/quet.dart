import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:manage3d/core/config/app_settings.dart';
import 'package:manage3d/core/scan/hang_cho_quet.dart';
import 'package:manage3d/core/scan/pda_scan.dart';
import 'package:manage3d/core/scan/scan_input_mode.dart';
import 'package:manage3d/core/theme/app_theme.dart';
import 'package:manage3d/core/widgets/common.dart';
import 'package:manage3d/data/models/hop_ten.dart';
import 'package:manage3d/data/repositories/hop_ten_repository.dart';
import 'package:manage3d/features/hop_ten/chi_tiet_don_ht.dart';
import 'package:manage3d/features/scanner/scanner_screen.dart';

import 'chung.dart';

/// Chế độ của màn Quét — mỗi lần bóp cò làm đúng một việc. [loai] = loại việc trong hàng chờ (null = Tra đơn,
/// chạy thẳng vì phải mở màn đơn).
enum CheDoQuet {
  chuanBi('Chuẩn bị đơn', Icons.fact_check_rounded, 'chuanBi', 'Quét tem hộp → đã có hàng; kiện chưa in label thì tự in'),
  traDon('Tra đơn', Icons.search_rounded, null, 'Quét label OD / tem hộp → mở đơn'),
  inXong('In xong', Icons.print_rounded, 'quetTem:inXong', 'Quét tem hộp vừa in xong (hàng xưởng phụ về = đã nhận)'),
  giaoHang('Giao hàng', Icons.local_shipping_rounded, 'quetTem:giaoHang', 'Quét tem hộp lúc giao cho khách / ĐVVC'),
  inLabel('In label', Icons.local_printshop_rounded, 'inLabel', 'Quét tem / mã OD → in label vận chuyển (luôn in)'),
  catKho('Cất kho', Icons.warehouse_rounded, 'catKho', 'Quét tem hộp dư để cất vào kho mẫu');

  const CheDoQuet(this.ten, this.icon, this.loai, this.moTa);
  final String ten;
  final IconData icon;
  final String? loai;
  final String moTa;
}

final cheDoQuetProvider = StateProvider<CheDoQuet>((ref) => CheDoQuet.chuanBi);
const _kTuInId = 'fulfillment_tu_in_id';

/// Màn chính của máy PDA: chọn việc, bóp cò liên tục — mã vào hàng chờ, app gửi dần về máy chủ.
class QuetScreen extends ConsumerStatefulWidget {
  const QuetScreen({super.key});

  @override
  ConsumerState<QuetScreen> createState() => _QuetScreenState();
}

class _QuetScreenState extends ConsumerState<QuetScreen> {
  final _ma = TextEditingController();
  final _viTri = TextEditingController();
  final List<DongNhatKy> _traDon = [];
  bool _dangTra = false;

  @override
  void dispose() {
    _ma.dispose();
    _viTri.dispose();
    super.dispose();
  }

  bool get _tuInId => ref.read(sharedPreferencesProvider).getBool(_kTuInId) ?? true;

  Future<String?> _xuLy(String ma) async {
    final m = ma.trim();
    if (m.isEmpty) return null;
    final c = ref.read(cheDoQuetProvider);
    if (c.loai == null) {
      await _traDonNgay(m);
      return null;
    }
    final bao = ref.read(hangChoQuetProvider.notifier).them(
          c.loai!,
          m,
          thamSo: c == CheDoQuet.catKho ? {'viTri': _viTri.text.trim(), 'tuInId': _tuInId} : const {},
          choPhepTrung: c == CheDoQuet.inLabel,
        );
    if (bao != null) {
      rungBao('canh');
      if (mounted) showToast(context, bao, isError: true);
    }
    return null;
  }

  Future<void> _traDonNgay(String ma) async {
    if (_dangTra) return;
    setState(() => _dangTra = true);
    void ghi(String loai, String chu) {
      rungBao(loai);
      setState(() {
        _traDon.insert(0, DongNhatKy(loai, chu));
        if (_traDon.length > 10) _traDon.removeLast();
      });
    }

    try {
      final repo = ref.read(hopTenRepositoryProvider);
      Future<DsDonHT> tim(String t) => repo.danhSachDon(tim: t, thanhToan: 'tatCa');
      var ds = await tim(ma);
      if (ds.ds.isEmpty) {
        // Tem hộp `<OD>-01` / `<OD>01` → bỏ số thứ tự, tìm theo mã OD.
        final gach = RegExp(r'^(.+)-(\d{2})$').firstMatch(ma);
        final rut = gach != null ? gach.group(1)! : (RegExp(r'^\d{5,}$').hasMatch(ma) ? ma.substring(0, ma.length - 2) : null);
        if (rut != null) ds = await tim(rut);
      }
      if (ds.ds.isEmpty) {
        ghi('loi', '$ma: không tìm thấy đơn');
        return;
      }
      final d = ds.ds.first;
      ghi(ds.ds.length == 1 ? 'ok' : 'canh',
          '${maDonHT(d.soDon)} · ${d.khach} · ${trangThaiDonHT[d.trangThai] ?? d.trangThai}${ds.ds.length > 1 ? ' (+${ds.ds.length - 1} đơn khác)' : ''}');
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ChiTietDonHTScreen(id: d.id)));
    } catch (e) {
      ghi('loi', '$ma: ${loiGon(e)}');
    } finally {
      if (mounted) setState(() => _dangTra = false);
    }
  }

  void _inLai(String ma) {
    ref.read(hangChoQuetProvider.notifier).them('inLabel', ma, choPhepTrung: true);
    showToast(context, 'Đã xếp lệnh in lại label $ma');
  }

  Future<void> _moCamera() async {
    final c = ref.read(cheDoQuetProvider);
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ScannerScreen(
        title: 'Quét · ${c.ten}',
        hint: c.moTa,
        continuous: c != CheDoQuet.traDon,
        onCode: (m) async {
          await _xuLy(m);
          return c == CheDoQuet.traDon ? null : 'Đã xếp $m';
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final cheDo = ref.watch(cheDoQuetProvider);
    final pda = ref.watch(appSettingsProvider).scanInputMode == ScanInputMode.pda;
    final soCho = ref.watch(hangChoQuetProvider).where((v) => v.dangCho).length;
    return PdaScanScope(
      onCode: _xuLy,
      showFeedback: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in CheDoQuet.values)
              ChoiceChip(
                avatar: Icon(c.icon, size: 18, color: c == cheDo ? Colors.white : AppColors.muted),
                label: Text(c.ten, style: const TextStyle(fontWeight: FontWeight.w700)),
                selected: c == cheDo,
                selectedColor: mauChinh,
                onSelected: (_) => ref.read(cheDoQuetProvider.notifier).state = c,
              ),
          ]),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: mauChinh.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: mauChinh.withValues(alpha: .5), width: 1.5),
            ),
            child: Column(children: [
              _dangTra
                  ? const SizedBox(width: 48, height: 48, child: CircularProgressIndicator(color: mauChinh))
                  : Icon(cheDo.icon, size: 48, color: mauChinh),
              const SizedBox(height: 8),
              Text(cheDo.ten.toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text(cheDo.moTa, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 6),
              Text(pda ? 'Bóp cò liên tục — app tự gửi dần' : 'Bấm nút camera để quét',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: mauChinh)),
              if (soCho > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('$soCho mã đang chờ gửi', style: const TextStyle(color: AppColors.info, fontWeight: FontWeight.w700)),
                ),
            ]),
          ),
          if (cheDo == CheDoQuet.catKho) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _viTri,
              decoration: const InputDecoration(
                labelText: 'Vị trí cất (kệ / thùng) — áp cho các hộp quét tiếp',
                prefixIcon: Icon(Icons.place_rounded),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _tuInId,
              title: const Text('Tự in tem ID khi cất kho'),
              onChanged: (b) async {
                await ref.read(sharedPreferencesProvider).setBool(_kTuInId, b);
                setState(() {});
              },
            ),
          ],
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _ma,
                decoration: const InputDecoration(hintText: 'Hoặc gõ mã rồi Enter', prefixIcon: Icon(Icons.keyboard_rounded)),
                textInputAction: TextInputAction.done,
                onSubmitted: (v) {
                  _ma.clear();
                  _xuLy(v);
                },
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              style: IconButton.styleFrom(backgroundColor: mauChinh, minimumSize: const Size(52, 52)),
              onPressed: _moCamera,
              icon: const Icon(Icons.photo_camera_rounded),
              tooltip: 'Quét bằng camera',
            ),
          ]),
          const SizedBox(height: 14),
          if (cheDo == CheDoQuet.traDon)
            _traDon.isEmpty
                ? const EmptyView(message: 'Chưa tra mã nào.')
                : NhatKyQuet(_traDon)
          else
            DanhSachHangCho(
              loai: [cheDo.loai!],
              toiDa: 25,
              nut: (v) {
                if (v.dangCho || (cheDo != CheDoQuet.chuanBi && cheDo != CheDoQuet.inLabel)) return null;
                final od = cheDo == CheDoQuet.chuanBi ? asStringOrNull(asMap(v.duLieu?['kien'])['maOD']) : asStringOrNull(v.duLieu?['maOD']);
                if (od == null) return null;
                return TextButton(onPressed: () => _inLai(od), child: const Text('In lại'));
              },
            ),
        ],
      ),
    );
  }
}
