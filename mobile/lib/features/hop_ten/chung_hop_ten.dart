import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/auth/phien_hop_ten.dart';
import '../../core/config/app_settings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/hop_ten.dart';
import '../../data/repositories/hop_ten_repository.dart';
import 'tem_hop.dart';

const mauHopTen = Color(0xFFEC4899);

final _ngayGio = DateFormat('dd/MM HH:mm');
final _tien = NumberFormat.decimalPattern('vi');

String ngayGioHT(DateTime? d) => d == null ? '—' : _ngayGio.format(d);
String tienHT(int? n) => n == null ? '—' : '${_tien.format(n)}đ';
String loiGon(Object e) => '$e'.replaceFirst('Exception: ', '');

/// Chấm màu hộp + chấm màu chữ cạnh nhau, kèm tên màu.
class MauHopChu extends StatelessWidget {
  const MauHopChu({super.key, required this.mauHop, required this.mauChu, this.hienTen = true});

  final String mauHop;
  final String mauChu;
  final bool hienTen;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ColorDot(hex: hexMauHT(mauHop), size: 14),
        const SizedBox(width: 3),
        ColorDot(hex: hexMauHT(mauChu), size: 14),
        if (hienTen) ...[
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '${tenMauHT(mauHop)} / ${tenMauHT(mauChu)}',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
          ),
        ],
      ],
    );
  }
}

class ChipTrangThaiDon extends StatelessWidget {
  const ChipTrangThaiDon(this.trangThai, {super.key});

  final String trangThai;

  @override
  Widget build(BuildContext context) => StatusChip(
        label: trangThaiDonHT[trangThai] ?? trangThai,
        color: mauTrangThaiDonHT[trangThai] ?? AppColors.muted,
        dense: true,
      );
}

class ChipTrangThaiIn extends StatelessWidget {
  const ChipTrangThaiIn(this.trangThai, {super.key});

  final String trangThai;

  @override
  Widget build(BuildContext context) => StatusChip(
        label: trangThaiInHT[trangThai] ?? trangThai,
        color: mauTrangThaiInHT[trangThai] ?? AppColors.muted,
        dense: true,
      );
}

/// Ô đăng nhập tài khoản cổng Hộp tên.
class DangNhapHopTenCard extends ConsumerStatefulWidget {
  const DangNhapHopTenCard({super.key});

  @override
  ConsumerState<DangNhapHopTenCard> createState() => _DangNhapHopTenCardState();
}

class _DangNhapHopTenCardState extends ConsumerState<DangNhapHopTenCard> {
  final _ten = TextEditingController();
  final _mk = TextEditingController();
  bool _dang = false;
  bool _an = true;
  String? _loi;

  @override
  void dispose() {
    _ten.dispose();
    _mk.dispose();
    super.dispose();
  }

  Future<void> _dangNhap() async {
    if (_ten.text.trim().isEmpty || _mk.text.isEmpty) {
      setState(() => _loi = 'Nhập tên đăng nhập và mật khẩu');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _dang = true;
      _loi = null;
    });
    try {
      final p = await ref.read(phienHopTenProvider.notifier).dangNhap(_ten.text, _mk.text);
      if (mounted) showToast(context, 'Xin chào ${p.tenHien}');
    } catch (e) {
      if (mounted) setState(() => _loi = loiGon(e));
    } finally {
      if (mounted) setState(() => _dang = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mayChu = ref.watch(appSettingsProvider).baseUrl;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
      children: [
        const Icon(Icons.inventory_2_rounded, size: 48, color: mauHopTen),
        const SizedBox(height: 14),
        const Text(
          'Đăng nhập Hộp tên',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        const Text(
          'Dùng tài khoản của cổng customboxname (admin / thợ in / khách fulfillment). '
          'Quyền xem đơn, phân việc, fulfillment, đóng hàng theo đúng tài khoản trên web.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted, height: 1.4),
        ),
        const SizedBox(height: 22),
        SectionCard(
          child: AutofillGroup(
            child: Column(
              children: [
                TextField(
                  controller: _ten,
                  autofillHints: const [AutofillHints.username],
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  decoration: const InputDecoration(labelText: 'Tên đăng nhập', prefixIcon: Icon(Icons.person_rounded)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _mk,
                  obscureText: _an,
                  autofillHints: const [AutofillHints.password],
                  onSubmitted: (_) => _dangNhap(),
                  decoration: InputDecoration(
                    labelText: 'Mật khẩu',
                    prefixIcon: const Icon(Icons.key_rounded),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _an = !_an),
                      icon: Icon(_an ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                    ),
                  ),
                ),
                if (_loi != null) ...[
                  const SizedBox(height: 12),
                  Text(_loi!, style: const TextStyle(color: AppColors.danger, height: 1.35)),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _dang ? null : _dangNhap,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(AppSize.touchTarget),
                    backgroundColor: mauHopTen,
                  ),
                  icon: _dang
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.login_rounded),
                  label: const Text('Đăng nhập'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text('Máy chủ: $mayChu', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
      ],
    );
  }
}

/// Xem trước + gửi tem hộp tới máy in tem ESP32. Trả true khi đã gửi.
Future<bool> inTemHop(BuildContext context, WidgetRef ref, List<HopCanIn> ds, {String? moTa}) async {
  final tem = dsNoiDungTem(ds);
  if (tem.isEmpty) {
    showToast(context, 'Không có hộp nào để in tem.', isError: true);
    return false;
  }
  final repo = ref.read(hopTenRepositoryProvider);
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _SheetInTem(tem: tem, repo: repo),
  );
  if (ok != true || !context.mounted) return false;
  try {
    final bitmap = await veDsTemHop(tem);
    final nhan = moTa ?? '${tem.length} tem: ${tem.map((t) => t.ten).toSet().take(5).join(', ')}';
    final cau = await repo.inTem(bitmap, nhan);
    if (context.mounted) showToast(context, cau);
    return true;
  } catch (e) {
    if (context.mounted) showToast(context, loiGon(e), isError: true);
    return false;
  }
}

class _SheetInTem extends StatefulWidget {
  const _SheetInTem({required this.tem, required this.repo});

  final List<NoiDungTemHop> tem;
  final HopTenRepository repo;

  @override
  State<_SheetInTem> createState() => _SheetInTemState();
}

class _SheetInTemState extends State<_SheetInTem> {
  (bool, bool, int)? _may;
  String? _loiMay;

  @override
  void initState() {
    super.initState();
    widget.repo.trangThaiMayInTem().then((v) {
      if (mounted) setState(() => _may = v);
    }).catchError((Object e) {
      if (mounted) setState(() => _loiMay = loiGon(e));
    });
  }

  @override
  Widget build(BuildContext context) {
    final may = _may;
    final (chu, mau) = _loiMay != null
        ? ('Không đọc được máy in tem: $_loiMay', AppColors.warning)
        : may == null
            ? ('Đang kiểm tra máy in tem…', AppColors.muted)
            : may.$1
                ? (may.$2 ? 'Máy in tem online, sẵn sàng' : 'Máy in tem online nhưng chưa sẵn sàng (hết giấy / mở nắp?)',
                    may.$2 ? AppColors.success : AppColors.warning)
                : ('Máy in tem OFFLINE — lệnh sẽ xếp hàng, có mạng lại tự in${may.$3 > 0 ? ' (${may.$3} lệnh chờ)' : ''}',
                    AppColors.warning);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('In ${widget.tem.length} tem hộp (40×30 mm)',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Row(children: [
              Icon(Icons.print_rounded, size: 16, color: mau),
              const SizedBox(width: 6),
              Expanded(child: Text(chu, style: TextStyle(color: mau, fontSize: 13))),
            ]),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.45),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final t in widget.tem.take(60)) XemTruocTemHop(tem: t, rong: 150)],
                ),
              ),
            ),
            if (widget.tem.length > 60)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('… và ${widget.tem.length - 60} tem nữa', style: const TextStyle(color: AppColors.muted)),
              ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(AppSize.touchTarget),
                backgroundColor: mauHopTen,
              ),
              icon: const Icon(Icons.print_rounded),
              label: Text('Gửi ${widget.tem.length} tem tới máy in'),
            ),
          ],
        ),
      ),
    );
  }
}
