import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/phien_hop_ten.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/hop_ten.dart';
import '../../data/repositories/hop_ten_repository.dart';
import 'chung_hop_ten.dart';
import 'xem_video_ht.dart';

class ChiTietDonHTScreen extends ConsumerStatefulWidget {
  const ChiTietDonHTScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<ChiTietDonHTScreen> createState() => _ChiTietDonHTScreenState();
}

class _ChiTietDonHTScreenState extends ConsumerState<ChiTietDonHTScreen> {
  DonHT? _don;
  String? _loi;
  bool _dang = false;

  HopTenRepository get _repo => ref.read(hopTenRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _nap();
  }

  Future<void> _nap() async {
    try {
      final d = await _repo.chiTietDon(widget.id);
      if (mounted) {
        setState(() {
          _don = d;
          _loi = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loi = loiGon(e));
    }
  }

  Future<void> _lam(Future<void> Function() viec, {String? xong}) async {
    if (_dang) return;
    setState(() => _dang = true);
    try {
      await viec();
      await _nap();
      if (mounted && xong != null) showToast(context, xong);
    } catch (e) {
      if (mounted) showToast(context, loiGon(e), isError: true);
    } finally {
      if (mounted) setState(() => _dang = false);
    }
  }

  List<(String, String)> _buocDuoc(DonHT d) {
    final ds = <(String, String)>[];
    if (d.duoc('duyet')) ds.add(('daDuyet', 'Duyệt đơn'));
    if (d.duoc('boDuyet')) ds.add(('choDuyet', d.trangThai == 'huy' ? 'Khôi phục (chờ duyệt)' : 'Bỏ duyệt'));
    if (d.duoc('doiTrangThai')) {
      for (final t in trangThaiSanXuatHT) {
        if (t != d.trangThai && !(t == 'daDuyet' && d.duoc('duyet'))) ds.add((t, trangThaiDonHT[t]!));
      }
    }
    if (d.duoc('huy')) ds.add(('huy', 'Huỷ đơn'));
    return ds;
  }

  Future<void> _doiTrangThai(DonHT d) async {
    final buoc = _buocDuoc(d);
    if (buoc.isEmpty) return;
    final chon = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final (k, nhan) in buoc)
              ListTile(
                leading: Icon(Icons.circle, size: 14, color: mauTrangThaiDonHT[k]),
                title: Text(nhan, style: TextStyle(color: k == 'huy' ? AppColors.danger : null)),
                onTap: () => Navigator.pop(ctx, k),
              ),
          ],
        ),
      ),
    );
    if (chon == null || !mounted) return;
    if (chon == 'huy' &&
        !await confirmAction(context, title: 'Huỷ đơn ${d.maDon}?', message: 'Đơn huỷ sẽ không còn trong phân việc in.')) {
      return;
    }
    await _lam(() => _repo.doiTrangThai(d.id, chon), xong: 'Đã chuyển ${trangThaiDonHT[chon]}');
  }

  Future<void> _trangThaiPhu(DonHT d) async {
    final chon = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(title: const Text('Không qua xưởng phụ'), onTap: () => Navigator.pop(ctx, '')),
          for (final e in trangThaiPhuHT.entries)
            ListTile(
              title: Text(e.value),
              trailing: d.trangThaiPhu == e.key ? const Icon(Icons.check_rounded) : null,
              onTap: () => Navigator.pop(ctx, e.key),
            ),
        ]),
      ),
    );
    if (chon == null) return;
    await _lam(() => _repo.datTrangThaiPhu(d.id, chon.isEmpty ? null : chon));
  }

  Future<void> _maVanDon(DonHT d) async {
    final chon = <String>{for (final m in d.muc) if (m.maVanDon == null) m.id};
    if (chon.isEmpty) chon.addAll(d.muc.map((m) => m.id));
    final o = TextEditingController(text: d.muc.where((m) => chon.contains(m.id)).map((m) => m.maVanDon).nonNulls.firstOrNull);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Mã vận đơn (mã OD)'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                TextField(
                  controller: o,
                  autofocus: true,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(hintText: 'Để trống = xoá mã'),
                ),
                const SizedBox(height: 10),
                const Text('Áp dụng cho tên:', style: TextStyle(color: AppColors.muted)),
                for (final m in d.muc)
                  CheckboxListTile(
                    dense: true,
                    value: chon.contains(m.id),
                    onChanged: (v) => setS(() => v == true ? chon.add(m.id) : chon.remove(m.id)),
                    title: Text(m.ten),
                    subtitle: m.maVanDon == null ? null : Text(m.maVanDon!),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            FilledButton(onPressed: chon.isEmpty ? null : () => Navigator.pop(ctx, true), child: const Text('Lưu')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final ma = o.text.trim();
    await _lam(() => _repo.datMaVanDon(d.id, chon.toList(), ma.isEmpty ? null : ma), xong: 'Đã lưu mã vận đơn');
  }

  Future<void> _doiIn(MucHT m) async {
    final chon = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(title: Text(m.ten, style: const TextStyle(fontWeight: FontWeight.w800))),
          for (final k in ['cho', 'dangIn', 'xong'])
            ListTile(
              leading: Icon(Icons.circle, size: 14, color: mauTrangThaiInHT[k]),
              title: Text(m.dangLoi || m.trangThaiIn == 'inLaiXong'
                  ? {'cho': 'Chờ in lại', 'dangIn': 'Đang in lại', 'xong': 'In lại xong'}[k]!
                  : trangThaiInHT[k]!),
              onTap: () => Navigator.pop(ctx, k),
            ),
          ListTile(
            leading: const Icon(Icons.report_rounded, color: AppColors.danger),
            title: const Text('Ghi lỗi in (in lại)'),
            onTap: () => Navigator.pop(ctx, 'loi'),
          ),
          ListTile(
            leading: const Icon(Icons.refresh_rounded),
            title: const Text('Tạo lại file STL tên này'),
            onTap: () => Navigator.pop(ctx, 'taoLai'),
          ),
        ]),
      ),
    );
    if (chon == null || !mounted) return;
    if (chon == 'loi') {
      final ok = await ghiLoiIn(context, ref, m);
      if (ok) await _nap();
      return;
    }
    if (chon == 'taoLai') {
      await _lam(() => _repo.taoLaiFile(widget.id, mucId: m.id), xong: 'Đã xếp tạo lại file');
      return;
    }
    await _lam(() => _repo.doiTrangThaiIn([m.id], chon));
  }

  @override
  Widget build(BuildContext context) {
    final d = _don;
    final phien = ref.watch(phienHopTenProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(d?.maDon ?? 'Đơn hộp tên'),
        actions: [
          if (d != null && d.duoc('maVanDon'))
            IconButton(tooltip: 'Mã vận đơn', onPressed: () => _maVanDon(d), icon: const Icon(Icons.local_shipping_rounded)),
          IconButton(onPressed: _nap, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: d == null
          ? (_loi != null ? ErrorView(message: _loi!, onRetry: _nap) : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: _nap,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 40),
                children: [
                  if (_dang) const LinearProgressIndicator(),
                  SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                            child: Text(d.khach, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                          ),
                          ChipTrangThaiDon(d.trangThai),
                        ]),
                        if (d.soDienThoai != null) Text(d.soDienThoai!, style: const TextStyle(color: AppColors.muted)),
                        const SizedBox(height: 8),
                        InfoRow(label: 'Tạo lúc', value: ngayGioHT(d.createdAt)),
                        InfoRow(label: 'Số tên / hộp', value: '${d.muc.length} / ${d.soHop}'),
                        InfoRow(label: 'In xong', value: '${d.soInXong}/${d.muc.length}'),
                        if (d.tongTien != null) InfoRow(label: 'Tiền', value: tienHT(d.tongTien)),
                        InfoRow(
                          label: 'Thanh toán',
                          value: d.daThanhToan ? 'Đã thanh toán' : 'Chưa thanh toán',
                          valueColor: d.daThanhToan ? AppColors.success : AppColors.warning,
                        ),
                        if (d.trangThaiPhu != null) InfoRow(label: 'Xưởng phụ', value: trangThaiPhuHT[d.trangThaiPhu] ?? ''),
                        if (d.dsMaVanDon.isNotEmpty) InfoRow(label: 'Mã vận đơn', value: d.dsMaVanDon.join(', ')),
                        if (d.ghiChu != null) ...[
                          const SizedBox(height: 6),
                          Text('Ghi chú: ${d.ghiChu}', style: const TextStyle(height: 1.35)),
                        ],
                        const SizedBox(height: 12),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          if (_buocDuoc(d).isNotEmpty)
                            FilledButton.icon(
                              onPressed: _dang ? null : () => _doiTrangThai(d),
                              icon: const Icon(Icons.swap_horiz_rounded),
                              label: const Text('Đổi trạng thái'),
                            ),
                          if (d.duoc('thanhToan'))
                            OutlinedButton.icon(
                              onPressed: _dang
                                  ? null
                                  : () => _lam(() => _repo.datThanhToan(d.id, !d.daThanhToan),
                                      xong: d.daThanhToan ? 'Đã bỏ thanh toán' : 'Đã đánh dấu thanh toán'),
                              icon: Icon(d.daThanhToan ? Icons.money_off_rounded : Icons.payments_rounded),
                              label: Text(d.daThanhToan ? 'Bỏ thanh toán' : 'Đã thanh toán'),
                            ),
                          if (d.duoc('doiTrangThaiPhu'))
                            OutlinedButton.icon(
                              onPressed: _dang ? null : () => _trangThaiPhu(d),
                              icon: const Icon(Icons.factory_rounded),
                              label: const Text('Xưởng phụ'),
                            ),
                          if (d.duoc('taoLaiFile'))
                            OutlinedButton.icon(
                              onPressed: _dang ? null : () => _lam(() => _repo.taoLaiFile(d.id), xong: 'Đã xếp tạo lại file'),
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Tạo lại file'),
                            ),
                        ]),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text('Tên trên hộp (${d.muc.length})', style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  for (final m in d.muc) ...[
                    _TheMuc(muc: m, onTap: d.duoc('doiTrangThai') ? () => _doiIn(m) : null),
                    const SizedBox(height: 8),
                  ],
                  if (phien?.laAdmin == true) ...[
                    const SizedBox(height: 6),
                    Text('Video đóng hàng (${d.video.length})', style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    if (d.video.isEmpty)
                      const Text('Chưa có video.', style: TextStyle(color: AppColors.muted))
                    else
                      for (final v in d.video) DongVideoHT(video: v, onXoa: _nap),
                  ],
                  if (d.lichSu.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const Text('Lịch sử', style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    for (final l in d.lichSu)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: '${ngayGioHT(l.luc)}  ', style: const TextStyle(color: AppColors.muted)),
                            TextSpan(text: l.nguoiLam, style: const TextStyle(fontWeight: FontWeight.w700)),
                            TextSpan(text: ' · ${l.hanhDong}'),
                            if (l.chiTiet != null) TextSpan(text: ' — ${l.chiTiet}', style: const TextStyle(color: AppColors.muted)),
                          ]),
                          style: const TextStyle(fontSize: 13, height: 1.35),
                        ),
                      ),
                  ],
                ],
              ),
            ),
    );
  }
}

class _TheMuc extends StatelessWidget {
  const _TheMuc({required this.muc, this.onTap});

  final MucHT muc;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final m = muc;
    return SectionCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(m.soLuong > 1 ? '${m.ten}  ×${m.soLuong}' : m.ten,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
            ChipTrangThaiIn(m.trangThaiIn),
          ]),
          const SizedBox(height: 4),
          MauHopChu(mauHop: m.mauHop, mauChu: m.mauChu),
          const SizedBox(height: 4),
          Wrap(spacing: 10, runSpacing: 2, children: [
            if (m.sanPham != null || m.tenSp != null)
              Text(m.tenSp ?? m.sanPham!, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
            Text('Ngăn ${m.ngan} · ${m.kieuChu == 'phang' ? 'chữ phẳng' : 'chữ lõm'}',
                style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
            if (m.thoIn != null) Text('👷 ${m.thoIn}', style: const TextStyle(fontSize: 12.5)),
            if (m.maVanDon != null) Text('📦 ${m.maVanDon}', style: const TextStyle(fontSize: 12.5)),
            if (m.tinhTrangShop == 'pending') const StatusChip(label: 'Shop Pending', color: AppColors.warning, dense: true),
            if (m.yeuCauThem.isNotEmpty) Text('+ ${m.yeuCauThem.join(', ')}', style: const TextStyle(fontSize: 12.5, color: mauHopTen)),
            if (m.kho > 0) StatusChip(label: 'Kho có ${m.kho}', color: AppColors.info, dense: true),
            if (m.trangThaiFile != 'xong')
              Text(m.trangThaiFile == 'loi' ? 'Lỗi tạo file' : m.trangThaiFile == 'daXoa' ? 'File đã xoá' : 'Đang tạo file…',
                  style: TextStyle(fontSize: 12.5, color: m.trangThaiFile == 'loi' ? AppColors.danger : AppColors.warning)),
          ]),
          if (m.soLoi > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Lỗi ${m.soLoi} lần${m.loaiLoi != null ? ' · ${loaiLoiHT[m.loaiLoi] ?? m.loaiLoi}' : ''}${m.ghiChuLoi != null ? ' — ${m.ghiChuLoi}' : ''}',
                style: const TextStyle(fontSize: 12.5, color: AppColors.danger),
              ),
            ),
          if (m.diaChi != null)
            GestureDetector(
              onLongPress: () {
                Clipboard.setData(ClipboardData(text: m.diaChi!));
                showToast(context, 'Đã chép địa chỉ');
              },
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(m.diaChi!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Hộp ghi lỗi in cho một tên (chọn loại lỗi + lý do). Trả true khi đã ghi.
Future<bool> ghiLoiIn(BuildContext context, WidgetRef ref, MucHT m) async {
  String? loai;
  final lyDo = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: Text('Ghi lỗi in · ${m.ten}'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final e in loaiLoiHT.entries)
                ChoiceChip(label: Text(e.value), selected: loai == e.key, onSelected: (_) => setS(() => loai = e.key)),
            ]),
            const SizedBox(height: 10),
            TextField(controller: lyDo, maxLength: 150, decoration: const InputDecoration(hintText: 'Lý do (không bắt buộc)')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: loai == null ? null : () => Navigator.pop(ctx, true),
            child: const Text('Ghi lỗi'),
          ),
        ],
      ),
    ),
  );
  if (ok != true || loai == null) return false;
  try {
    await ref.read(hopTenRepositoryProvider).themLoi(m.id, loai!, lyDo.text.trim());
    if (context.mounted) showToast(context, 'Đã ghi lỗi — ${m.ten} chờ in lại');
    return true;
  } catch (e) {
    if (context.mounted) showToast(context, loiGon(e), isError: true);
    return false;
  }
}
