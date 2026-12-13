import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:manage3d/core/theme/app_theme.dart';
import 'package:manage3d/core/widgets/common.dart';

import 'chung.dart';

/// Phiếu xuất kho (giống tab web): chốt hộp đã giao / đã đóng trong khoảng thời gian để thu COD với khách.
/// Danh sách phiếu, tạo phiếu (xem trước), gộp phiếu, chi tiết: tách tên, đánh dấu thanh toán, QR chuyển khoản.
class PhieuXuatKhoScreen extends ConsumerStatefulWidget {
  const PhieuXuatKhoScreen({super.key});

  @override
  ConsumerState<PhieuXuatKhoScreen> createState() => _PhieuXuatKhoScreenState();
}

class _PhieuXuatKhoScreenState extends ConsumerState<PhieuXuatKhoScreen> {
  List<Map<String, dynamic>>? _ds;
  List<Map<String, dynamic>> _dsKhach = [];
  String? _loi;
  final Set<String> _chon = {};

  Api get _api => ref.read(apiProvider);

  @override
  void initState() {
    super.initState();
    _nap();
  }

  Future<void> _nap() async {
    try {
      final r = asMap(await _api.get('/api/hop-ten/phieu-xuat-kho'));
      if (!mounted) return;
      setState(() {
        _ds = asMapList(r['ds']);
        _dsKhach = asMapList(r['dsKhach']);
        _loi = null;
        _chon.removeWhere((id) => !_ds!.any((p) => p['id'] == id));
      });
    } catch (e) {
      if (mounted) setState(() => _loi = loiGon(e));
    }
  }

  void _mo(String id) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => _ChiTietPhieuXK(id: id)))
      .then((_) => _nap());

  Future<void> _gop() async {
    if (!await confirmAction(context, title: 'Gộp ${_chon.length} phiếu?', message: 'Các phiếu phải cùng khách.', confirmLabel: 'Gộp')) return;
    try {
      final r = asMap(await _api.post('/api/hop-ten/phieu-xuat-kho/gop', {'ids': _chon.toList()}));
      _chon.clear();
      await _nap();
      if (mounted) {
        showToast(context, 'Đã gộp thành ${r['ma']}');
        _mo(asString(r['id']));
      }
    } catch (e) {
      if (mounted) showToast(context, loiGon(e), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ds = _ds;
    return Scaffold(
      floatingActionButton: ds == null
          ? null
          : _chon.length >= 2
              ? FloatingActionButton.extended(
                  backgroundColor: AppColors.info,
                  onPressed: _gop,
                  icon: const Icon(Icons.merge_rounded),
                  label: Text('Gộp ${_chon.length} phiếu'),
                )
              : FloatingActionButton.extended(
                  backgroundColor: mauChinh,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Tạo phiếu'),
                  onPressed: () async {
                    final id = await showModalBottomSheet<String>(
                      context: context,
                      isScrollControlled: true,
                      showDragHandle: true,
                      builder: (_) => _TaoPhieuXK(dsKhach: _dsKhach),
                    );
                    await _nap();
                    if (id != null) _mo(id);
                  },
                ),
      body: KhungTai(
        dangTai: ds == null,
        loi: _loi,
        coDuLieu: ds != null,
        onTai: _nap,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
          children: [
            if (ds != null && ds.isEmpty) const EmptyView(message: 'Chưa có phiếu xuất kho nào.'),
            for (final p in ds ?? const <Map<String, dynamic>>[]) _theP(p),
          ],
        ),
      ),
    );
  }

  Widget _theP(Map<String, dynamic> p) {
    final th = asMap(p['tongHop']);
    final du = asInt(th['codDaThanhToan']) >= asInt(th['cod']);
    final id = asString(p['id']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SectionCard(
        onTap: () => _mo(id),
        padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
        child: Row(children: [
          Checkbox(
            value: _chon.contains(id),
            onChanged: (v) => setState(() => v == true ? _chon.add(id) : _chon.remove(id)),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(asString(p['ma']), style: const TextStyle(fontWeight: FontWeight.w900))),
                StatusChip(label: du ? 'Đã thanh toán' : 'Chưa thanh toán', color: du ? AppColors.success : AppColors.warning, dense: true),
              ]),
              Text('${asString(p['tenKhach'])} · ${ngayGio(p['tuLuc'])} → ${ngayGio(p['denLuc'])}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
              Text('${asInt(th['soKien'])} kiện · ${asInt(th['soHop'])} hộp · COD ${tien(th['cod'])}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
      ),
    );
  }
}

String _isoVN(DateTime d) => d.toUtc().toIso8601String();

class _TaoPhieuXK extends ConsumerStatefulWidget {
  const _TaoPhieuXK({required this.dsKhach});
  final List<Map<String, dynamic>> dsKhach;

  @override
  ConsumerState<_TaoPhieuXK> createState() => _TaoPhieuXKState();
}

class _TaoPhieuXKState extends ConsumerState<_TaoPhieuXK> {
  late String _khach = widget.dsKhach.length == 1 ? asString(widget.dsKhach.first['id']) : '';
  DateTime _tu = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  DateTime _den = DateTime.now();
  final _ghiChu = TextEditingController();
  Map<String, dynamic>? _xem;
  String? _loi;
  bool _dang = false;

  Api get _api => ref.read(apiProvider);

  Future<void> _xemTruoc() async {
    if (_khach.isEmpty) return;
    try {
      final r = asMap(await _api.post('/api/hop-ten/phieu-xuat-kho/xem-truoc', {'taiKhoanId': _khach, 'tu': _isoVN(_tu), 'den': _isoVN(_den)}));
      if (!mounted) return;
      setState(() {
        _xem = r;
        _loi = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _xem = null;
        _loi = loiGon(e);
      });
    }
  }

  Future<DateTime?> _chonLuc(DateTime gt) async {
    final d = await showDatePicker(context: context, initialDate: gt, firstDate: DateTime(2025), lastDate: DateTime.now());
    if (d == null || !mounted) return null;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(gt));
    return DateTime(d.year, d.month, d.day, t?.hour ?? 0, t?.minute ?? 0);
  }

  @override
  Widget build(BuildContext context) {
    final x = _xem;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          const Text('Tạo phiếu xuất kho', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 10),
          if (widget.dsKhach.length != 1)
            DropdownButtonFormField<String>(
              initialValue: _khach.isEmpty ? null : _khach,
              decoration: const InputDecoration(labelText: 'Khách'),
              items: [for (final k in widget.dsKhach) DropdownMenuItem(value: asString(k['id']), child: Text(asString(k['hoTen'])))],
              onChanged: (v) {
                setState(() => _khach = v ?? '');
                _xemTruoc();
              },
            ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  final d = await _chonLuc(_tu);
                  if (d != null) {
                    setState(() => _tu = d);
                    _xemTruoc();
                  }
                },
                child: Text('Từ ${ngayGio(_tu.toIso8601String())}'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  final d = await _chonLuc(_den);
                  if (d != null) {
                    setState(() => _den = d);
                    _xemTruoc();
                  }
                },
                child: Text('Đến ${ngayGio(_den.toIso8601String())}'),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          TextField(controller: _ghiChu, decoration: const InputDecoration(labelText: 'Ghi chú')),
          const SizedBox(height: 8),
          if (_loi != null) Text(_loi!, style: const TextStyle(color: AppColors.danger)),
          if (x != null)
            Text(
              '${asInt(x['soDong'])} tên · ${asInt(x['soHop'])} hộp · COD ${tien(x['cod'])}'
              '${asInt(x['soHopCuChuaVaoPhieu']) > 0 ? '\n⚠ ${x['soHopCuChuaVaoPhieu']} hộp cũ hơn mốc "từ" chưa vào phiếu nào' : ''}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: mauChinh, minimumSize: const Size.fromHeight(48)),
            onPressed: _dang || _khach.isEmpty
                ? null
                : () async {
                    setState(() => _dang = true);
                    try {
                      final r = asMap(await _api.post('/api/hop-ten/phieu-xuat-kho',
                          {'taiKhoanId': _khach, 'tu': _isoVN(_tu), 'den': _isoVN(DateTime.now().difference(_den).inMinutes < 1 ? DateTime.now() : _den), 'ghiChu': _ghiChu.text.trim()}));
                      if (context.mounted) Navigator.pop(context, asString(r['id']));
                    } catch (e) {
                      if (mounted) setState(() => _loi = loiGon(e));
                    } finally {
                      if (mounted) setState(() => _dang = false);
                    }
                  },
            child: Text(_dang ? 'Đang tạo…' : 'Tạo phiếu'),
          ),
        ]),
      ),
    );
  }
}

class _ChiTietPhieuXK extends ConsumerStatefulWidget {
  const _ChiTietPhieuXK({required this.id});
  final String id;

  @override
  ConsumerState<_ChiTietPhieuXK> createState() => _ChiTietPhieuXKState();
}

class _ChiTietPhieuXKState extends ConsumerState<_ChiTietPhieuXK> {
  Map<String, dynamic>? _p;
  String? _loi;
  final Set<String> _chon = {};

  Api get _api => ref.read(apiProvider);

  @override
  void initState() {
    super.initState();
    _nap();
  }

  Future<void> _nap() async {
    try {
      final p = asMap(await _api.get('/api/hop-ten/phieu-xuat-kho/${widget.id}'));
      if (!mounted) return;
      setState(() {
        _p = p;
        _loi = null;
      });
    } catch (e) {
      if (mounted) setState(() => _loi = loiGon(e));
    }
  }

  Future<void> _lam(Future<void> Function() fn) async {
    try {
      await fn();
      await _nap();
    } catch (e) {
      if (mounted) showToast(context, loiGon(e), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final th = asMap(p?['tongHop']);
    final dong = asMapList(p?['dong']);
    final kien = <String, List<Map<String, dynamic>>>{};
    for (final d in dong) {
      kien.putIfAbsent(asStringOrNull(d['maOD']) ?? asString(d['maDon']), () => []).add(d);
    }
    final con = asInt(th['cod']) - asInt(th['codDaThanhToan']);
    final ck = asMap(p?['chuyenKhoan']);
    final qr = ck.isNotEmpty && con > 0 && asString(ck['nganHang']).isNotEmpty
        ? 'https://img.vietqr.io/image/${Uri.encodeComponent(asString(ck['nganHang']))}-${Uri.encodeComponent(asString(ck['soTaiKhoan']))}-qr_only.png'
            '?amount=$con&accountName=${Uri.encodeQueryComponent(asString(ck['chuTaiKhoan']))}'
        : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(p == null ? 'Phiếu xuất kho' : asString(p['ma'])),
        actions: [
          if (p != null)
            PopupMenuButton<String>(
              onSelected: (v) async {
                switch (v) {
                  case 'da':
                  case 'chua':
                    if (await confirmAction(context,
                        title: v == 'da' ? 'Đánh dấu ĐÃ thanh toán mọi hộp?' : 'Bỏ đánh dấu thanh toán?', message: '', confirmLabel: 'Đồng ý')) {
                      await _lam(() async => _api.post('/api/hop-ten/phieu-xuat-kho/${widget.id}/thanh-toan', {'daThanhToan': v == 'da'}));
                    }
                  case 'ghiChu':
                    final g = await nhapChu(context, 'Ghi chú phiếu', giaTri: asStringOrNull(p['ghiChu']) ?? '');
                    if (g != null) await _lam(() async => _api.patch('/api/hop-ten/phieu-xuat-kho/${widget.id}', {'ghiChu': g}));
                  case 'xoa':
                    if (await confirmAction(context, title: 'Xoá phiếu?', message: 'Các hộp sẽ trả lại để vào phiếu khác.', confirmLabel: 'Xoá')) {
                      try {
                        await _api.delete('/api/hop-ten/phieu-xuat-kho/${widget.id}');
                        if (context.mounted) Navigator.pop(context);
                      } catch (e) {
                        if (context.mounted) showToast(context, loiGon(e), isError: true);
                      }
                    }
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'da', child: Text('Đã thanh toán tất cả')),
                PopupMenuItem(value: 'chua', child: Text('Bỏ thanh toán tất cả')),
                PopupMenuItem(value: 'ghiChu', child: Text('Sửa ghi chú')),
                PopupMenuItem(value: 'xoa', child: Text('Xoá phiếu')),
              ],
            ),
        ],
      ),
      floatingActionButton: _chon.isEmpty
          ? null
          : FloatingActionButton.extended(
              backgroundColor: AppColors.info,
              icon: const Icon(Icons.content_cut_rounded),
              label: Text('Tách ${_chon.length} tên'),
              onPressed: () async {
                if (!await confirmAction(context, title: 'Tách ${_chon.length} tên sang phiếu mới?', message: '', confirmLabel: 'Tách')) return;
                await _lam(() async {
                  final r = asMap(await _api.post('/api/hop-ten/phieu-xuat-kho/${widget.id}/tach', {'dongIds': _chon.toList()}));
                  setState(_chon.clear);
                  if (context.mounted) showToast(context, 'Đã tách sang ${r['ma']}');
                });
              },
            ),
      body: KhungTai(
        dangTai: p == null,
        loi: _loi,
        coDuLieu: p != null,
        onTai: _nap,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
          children: [
            if (p != null)
              SectionCard(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(asString(p['tenKhach']), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  Text('${ngayGio(p['tuLuc'])} → ${ngayGio(p['denLuc'])} · tạo bởi ${asString(p['nguoiTao'])}',
                      style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                  if (asStringOrNull(p['ghiChu']) != null) Text(asString(p['ghiChu']), style: const TextStyle(color: AppColors.warning)),
                  const SizedBox(height: 8),
                  Text('${asInt(th['soKien'])} kiện · ${asInt(th['soHop'])} hộp', style: const TextStyle(fontWeight: FontWeight.w700)),
                  for (final l in asMapList(th['theoLoai']))
                    Text('• ${asString(l['ten'])}: ${asInt(l['soHop'])} hộp · ${tien(l['cod'])}', style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 6),
                  Text('COD ${tien(th['cod'])} · đã trả ${tien(th['codDaThanhToan'])} · còn ${tien(con)}',
                      style: TextStyle(fontWeight: FontWeight.w900, color: con > 0 ? AppColors.warning : AppColors.success)),
                  if (qr != null) ...[
                    const SizedBox(height: 10),
                    Center(child: Container(color: Colors.white, padding: const EdgeInsets.all(6), child: Image.network(qr, width: 200, height: 200))),
                    Center(child: Text('${ck['nganHang']} · ${ck['soTaiKhoan']} · ${ck['chuTaiKhoan']}', style: const TextStyle(fontSize: 12))),
                  ],
                ]),
              ),
            const SizedBox(height: 10),
            for (final e in kien.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SectionCard(
                  padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Checkbox(
                        value: e.value.every((d) => _chon.contains(d['id'])),
                        onChanged: (v) => setState(() {
                          for (final d in e.value) {
                            v == true ? _chon.add(asString(d['id'])) : _chon.remove(d['id']);
                          }
                        }),
                      ),
                      Expanded(child: Text(e.key, style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w800))),
                      Text(tien(e.value.fold<int>(0, (s, d) => s + asInt(d['cod']))), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ]),
                    for (final d in e.value)
                      CheckboxListTile(
                        dense: true,
                        value: _chon.contains(d['id']),
                        onChanged: (v) => setState(() => v == true ? _chon.add(asString(d['id'])) : _chon.remove(d['id'])),
                        title: Text('${asString(d['ten'])}${asInt(d['soLuong']) > 1 ? ' ×${d['soLuong']}' : ''}',
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          mauHopChu(asString(d['mauHop']), asString(d['mauChu'])),
                          Text(
                            '${asString(d['maTem'])} · ${trangThaiHop[asString(d['trangThaiHop'])] ?? asString(d['trangThaiHop'])} · ${tien(d['cod'])}'
                            '${asStringOrNull(d['thanhToanLuc']) != null ? ' · đã TT' : ''}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ]),
                      ),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
