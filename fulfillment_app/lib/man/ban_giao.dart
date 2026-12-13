import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:manage3d/core/scan/hang_cho_quet.dart';
import 'package:manage3d/core/scan/pda_scan.dart';
import 'package:manage3d/core/theme/app_theme.dart';
import 'package:manage3d/core/widgets/common.dart';

import 'chung.dart';

/// Bàn giao theo ngày (giống tab "Bàn giao" của web): phiếu mỗi ngày, mỗi dòng một mã OD — chọn Lấy hàng /
/// Lưu kho, ghi chú, chụp ảnh. Quét label OD bằng PDA khi đang mở một phiếu = thêm mã vào phiếu đó.
class BanGiaoScreen extends ConsumerStatefulWidget {
  const BanGiaoScreen({super.key});

  @override
  ConsumerState<BanGiaoScreen> createState() => _BanGiaoScreenState();
}

class _BanGiaoScreenState extends ConsumerState<BanGiaoScreen> {
  Map<String, dynamic>? _dl;
  String? _loi;
  String _khach = '';
  bool _xemDong = false;

  Api get _api => ref.read(apiProvider);

  @override
  void initState() {
    super.initState();
    _nap();
  }

  Future<void> _nap() async {
    try {
      final dl = asMap(await _api.get('/api/hop-ten/ban-giao', {if (_khach.isNotEmpty) 'taiKhoanId': _khach}));
      if (!mounted) return;
      setState(() {
        _dl = dl;
        _loi = null;
      });
    } catch (e) {
      if (mounted) setState(() => _loi = loiGon(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final dl = _dl;
    final phieu = asMapList(dl?['phieu']);
    final mo = phieu.where((p) => asString(p['trangThai']) == 'mo').toList();
    final dong = phieu.where((p) => asString(p['trangThai']) == 'dong').toList();
    final dsKhach = asMapList(dl?['dsKhach']);
    return Scaffold(
      floatingActionButton: dl == null
          ? null
          : FloatingActionButton.extended(
              backgroundColor: mauChinh,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tạo phiếu'),
              onPressed: () async {
                final ok = await showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => _TaoPhieu(dsKhach: dsKhach, khachMacDinh: _khach),
                );
                if (ok == true) _nap();
              },
            ),
      body: KhungTai(
        dangTai: dl == null,
        loi: _loi,
        coDuLieu: dl != null,
        onTai: _nap,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
          children: [
            if (dsKhach.length > 1)
              DropdownButtonFormField<String>(
                initialValue: _khach,
                decoration: const InputDecoration(labelText: 'Khách', isDense: true),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Mọi khách')),
                  for (final k in dsKhach) DropdownMenuItem(value: asString(k['id']), child: Text(asString(k['hoTen']))),
                ],
                onChanged: (v) {
                  setState(() => _khach = v ?? '');
                  _nap();
                },
              ),
            const SizedBox(height: 10),
            if (mo.isEmpty) const EmptyView(message: 'Chưa có phiếu bàn giao nào đang mở.'),
            for (final p in mo) _ThePhieu(p: p, onDoi: _nap),
            if (dong.isNotEmpty)
              TextButton.icon(
                onPressed: () => setState(() => _xemDong = !_xemDong),
                icon: Icon(_xemDong ? Icons.expand_more_rounded : Icons.chevron_right_rounded),
                label: Text('Đã đóng (${dong.length})'),
              ),
            if (_xemDong)
              for (final p in dong) _ThePhieu(p: p, onDoi: _nap),
          ],
        ),
      ),
    );
  }
}

String _hienNgay(String ngay) {
  final d = DateTime.tryParse(ngay);
  if (d == null) return ngay;
  const thu = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
  return '${thu[d.weekday - 1]}, ${ngay.substring(8, 10)}/${ngay.substring(5, 7)}/${ngay.substring(0, 4)}';
}

class _ThePhieu extends ConsumerWidget {
  const _ThePhieu({required this.p, required this.onDoi});
  final Map<String, dynamic> p;
  final Future<void> Function() onDoi;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dong = asMapList(p['dong']);
    final soChon = dong.where((d) => d['luaChon'] != null).length;
    final daDong = asString(p['trangThai']) == 'dong';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SectionCard(
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => _ChiTietPhieu(id: asString(p['id']))))
            .then((_) => onDoi()),
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text('Bàn giao ${_hienNgay(asString(p['ngay']))}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5)),
            ),
            StatusChip(label: daDong ? 'Đã đóng' : 'Đang mở', color: daDong ? AppColors.muted : AppColors.success, dense: true),
          ]),
          const SizedBox(height: 4),
          Text('${asString(p['ma'])} · ${asString(p['tenKhach'])} · ${dong.length} mã OD · đã chọn $soChon/${dong.length}',
              style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          if (asStringOrNull(p['ghiChu']) != null)
            Padding(padding: const EdgeInsets.only(top: 4), child: Text(asString(p['ghiChu']), style: const TextStyle(color: AppColors.warning))),
        ]),
      ),
    );
  }
}

/// Chi tiết một phiếu: danh sách mã OD + thao tác phiếu. PDA quét label OD → thêm mã vào phiếu.
class _ChiTietPhieu extends ConsumerStatefulWidget {
  const _ChiTietPhieu({required this.id});
  final String id;

  @override
  ConsumerState<_ChiTietPhieu> createState() => _ChiTietPhieuState();
}

class _ChiTietPhieuState extends ConsumerState<_ChiTietPhieu> {
  Map<String, dynamic>? _p;
  String? _loi;
  bool _dang = false;
  StreamSubscription<ViecQuet>? _sub;
  Timer? _henNap;

  Api get _api => ref.read(apiProvider);

  @override
  void initState() {
    super.initState();
    _nap();
    _sub = ref.read(hangChoQuetProvider.notifier).xong.listen((v) {
      if (v.loai != 'banGiaoThem' || v.thamSo['phieuId'] != widget.id) return;
      _henNap?.cancel();
      _henNap = Timer(const Duration(milliseconds: 1200), () {
        if (mounted) _nap();
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _henNap?.cancel();
    super.dispose();
  }

  Future<void> _nap() async {
    try {
      final dl = asMap(await _api.get('/api/hop-ten/ban-giao'));
      final p = asMapList(dl['phieu']).where((x) => asString(x['id']) == widget.id).firstOrNull;
      if (!mounted) return;
      setState(() {
        _p = p;
        _loi = p == null ? 'Phiếu không còn' : null;
      });
    } catch (e) {
      if (mounted) setState(() => _loi = loiGon(e));
    }
  }

  Future<void> _goiPhieu(Map<String, dynamic> body) async {
    setState(() => _dang = true);
    try {
      final kq = asMap(await _api.patch('/api/hop-ten/ban-giao/${widget.id}', body));
      final boQua = asMapList(kq['boQua']);
      if (mounted) {
        if (body['gomChuaThanhToan'] == true) {
          showToast(context, 'Đã gom thêm ${asInt(kq['soThem'])} mã chưa thanh toán');
        } else if (body['themMa'] != null && boQua.isEmpty) {
          showToast(context, 'Đã thêm ${body['themMa']}');
        }
        if (boQua.isNotEmpty) {
          showToast(context, 'Bỏ qua: ${boQua.map((b) => '${b['ma']} (${b['lyDo']})').join(', ')}', isError: true);
        }
      }
      await _nap();
    } catch (e) {
      if (mounted) showToast(context, loiGon(e), isError: true);
    } finally {
      if (mounted) setState(() => _dang = false);
    }
  }

  /// PDA quét label OD → xếp vào hàng chờ thêm mã, không đợi server.
  Future<String?> _quet(String ma) async {
    if (_p == null || asString(_p!['trangThai']) == 'dong') throw Exception('Phiếu đã đóng — mở lại để thêm mã');
    final bao = ref.read(hangChoQuetProvider.notifier).them('banGiaoThem', ma, thamSo: {'phieuId': widget.id});
    if (bao != null) throw Exception(bao);
    rungBao('ok');
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    final dong = asMapList(p?['dong']);
    final daDong = p != null && asString(p['trangThai']) == 'dong';
    return PdaScanScope(
      onCode: _quet,
      showFeedback: false,
      child: Scaffold(
        appBar: AppBar(
          title: Text(p == null ? 'Phiếu bàn giao' : 'Bàn giao ${_hienNgay(asString(p['ngay']))}'),
          actions: [
            if (p != null)
              PopupMenuButton<String>(
                onSelected: (v) async {
                  switch (v) {
                    case 'them':
                      final ma = await nhapChu(context, 'Thêm mã OD', goiY: 'Nhiều mã cách nhau dấu cách / xuống dòng');
                      if (ma != null && ma.trim().isNotEmpty) await _goiPhieu({'themMa': ma});
                    case 'gom':
                      await _goiPhieu({'gomChuaThanhToan': true});
                    case 'dong':
                      final chua = dong.where((d) => d['luaChon'] == null).length;
                      if (chua == 0 ||
                          await confirmAction(context, title: 'Còn $chua mã chưa chọn', message: 'Vẫn đóng phiếu?', confirmLabel: 'Đóng phiếu')) {
                        await _goiPhieu({'dong': true});
                      }
                    case 'moLai':
                      await _goiPhieu({'dong': false});
                    case 'xoa':
                      if (await confirmAction(context, title: 'Xoá phiếu ${p['ma']}?', message: 'Các mã OD sẽ vào phiếu khác được.', confirmLabel: 'Xoá')) {
                        try {
                          await _api.delete('/api/hop-ten/ban-giao/${widget.id}');
                          if (context.mounted) Navigator.pop(context);
                        } catch (e) {
                          if (context.mounted) showToast(context, loiGon(e), isError: true);
                        }
                      }
                  }
                },
                itemBuilder: (_) => [
                  if (!daDong) const PopupMenuItem(value: 'them', child: Text('Thêm mã OD')),
                  if (!daDong) const PopupMenuItem(value: 'gom', child: Text('Gom mã đã đóng chưa thanh toán')),
                  if (!daDong) const PopupMenuItem(value: 'dong', child: Text('Đóng phiếu')),
                  if (daDong) const PopupMenuItem(value: 'moLai', child: Text('Mở lại phiếu')),
                  const PopupMenuItem(value: 'xoa', child: Text('Xoá phiếu')),
                ],
              ),
          ],
        ),
        body: KhungTai(
          dangTai: p == null,
          loi: _loi,
          coDuLieu: p != null,
          onTai: _nap,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
            children: [
              if (_dang) const LinearProgressIndicator(color: mauChinh),
              if (p != null) ...[
                Text('${asString(p['ma'])} · ${asString(p['tenKhach'])} · ${dong.length} mã OD',
                    style: const TextStyle(color: AppColors.muted)),
                if (!daDong)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: Text('Bóp cò quét label OD để thêm mã vào phiếu.', style: TextStyle(color: mauChinh, fontWeight: FontWeight.w700)),
                  ),
                const DanhSachHangCho(loai: ['banGiaoThem'], toiDa: 5),
                const SizedBox(height: 6),
                for (var i = 0; i < dong.length; i++) _DongMa(d: dong[i], stt: i + 1, suaDuoc: true, xoaDuoc: !daDong, onDoi: _nap),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DongMa extends ConsumerStatefulWidget {
  const _DongMa({required this.d, required this.stt, required this.suaDuoc, required this.xoaDuoc, required this.onDoi});
  final Map<String, dynamic> d;
  final int stt;
  final bool suaDuoc;
  final bool xoaDuoc;
  final Future<void> Function() onDoi;

  @override
  ConsumerState<_DongMa> createState() => _DongMaState();
}

class _DongMaState extends ConsumerState<_DongMa> {
  late String? _luaChon = asStringOrNull(widget.d['luaChon']);
  late final _ghiChu = TextEditingController(text: asStringOrNull(widget.d['ghiChu']) ?? '');
  late List<Map<String, dynamic>> _anh = asMapList(widget.d['anh']);
  bool _taiAnh = false;

  String get _id => asString(widget.d['id']);
  Api get _api => ref.read(apiProvider);

  @override
  void dispose() {
    _ghiChu.dispose();
    super.dispose();
  }

  Future<bool> _luu(Map<String, dynamic> body) async {
    try {
      final kq = asMap(await _api.patch('/api/hop-ten/ban-giao/dong/$_id', body));
      final kho = asMap(kq['kho']);
      if (mounted && asInt(kho['soCat']) > 0) {
        showToast(context, 'Đã cất ${kho['soCat']} hộp vào Lưu kho (${asList(kho['maKho'], (m) => m).join(', ')})');
      } else if (mounted && asInt(kho['soRut']) > 0) {
        showToast(context, 'Đã rút ${kho['soRut']} hộp khỏi Lưu kho');
      }
      return true;
    } catch (e) {
      if (mounted) showToast(context, loiGon(e), isError: true);
      return false;
    }
  }

  Future<void> _chon(String k) async {
    final cu = _luaChon;
    final moi = _luaChon == k ? null : k;
    setState(() => _luaChon = moi);
    if (!await _luu({'luaChon': moi})) setState(() => _luaChon = cu);
  }

  Future<void> _chupAnh(ImageSource nguon) async {
    final f = await ImagePicker().pickImage(source: nguon, maxWidth: 2000, imageQuality: 85);
    if (f == null) return;
    setState(() => _taiAnh = true);
    try {
      final bytes = await f.readAsBytes();
      final kq = asMap(await _api.post(
        '/api/hop-ten/ban-giao/dong/$_id/anh',
        FormData.fromMap({'anh': MultipartFile.fromBytes(bytes, filename: f.name.isEmpty ? 'anh.jpg' : f.name)}),
      ));
      if (mounted) setState(() => _anh = asMapList(kq['anh']));
    } catch (e) {
      if (mounted) showToast(context, loiGon(e), isError: true);
    } finally {
      if (mounted) setState(() => _taiAnh = false);
    }
  }

  Future<void> _xoaAnh(String anhId) async {
    if (!await confirmAction(context, title: 'Xoá ảnh này?', message: '', confirmLabel: 'Xoá')) return;
    try {
      final kq = asMap(await _api.delete('/api/hop-ten/ban-giao/dong/$_id/anh/$anhId'));
      if (mounted) setState(() => _anh = asMapList(kq['anh']));
    } catch (e) {
      if (mounted) showToast(context, loiGon(e), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.d;
    final daDongHang = asBool(d['daDong']);
    final hop = asMapList(d['hop']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SectionCard(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('${widget.stt}. ', style: const TextStyle(color: AppColors.muted)),
            Expanded(child: Text(asString(d['maOD']), style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w800, fontSize: 15))),
            Text('${asInt(d['soHop'])} hộp · ${daDongHang ? 'Đã đóng hàng' : 'Chưa đóng đủ'}',
                style: TextStyle(fontSize: 12, color: daDongHang ? AppColors.success : AppColors.warning)),
            if (widget.xoaDuoc)
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () async {
                  if (!await confirmAction(context, title: 'Bỏ ${d['maOD']} khỏi phiếu?', message: '', confirmLabel: 'Bỏ')) return;
                  try {
                    await _api.delete('/api/hop-ten/ban-giao/dong/$_id');
                  } catch (e) {
                    if (context.mounted) showToast(context, loiGon(e), isError: true);
                  }
                  await widget.onDoi();
                },
              ),
          ]),
          if (hop.isNotEmpty)
            Text(hop.map((h) => '${asString(h['ten'])}${asInt(h['soLuong']) > 1 ? ' ×${h['soLuong']}' : ''}').join(' · '),
                style: const TextStyle(fontSize: 12.5)),
          if (asStringOrNull(d['tenSp']) != null) Text(asString(d['tenSp']), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          const SizedBox(height: 8),
          Row(children: [
            for (final k in const [('layHang', 'Lấy hàng'), ('luuKho', 'Lưu kho')])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(k.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
                  selected: _luaChon == k.$1,
                  selectedColor: k.$1 == 'layHang' ? AppColors.success : AppColors.info,
                  onSelected: widget.suaDuoc ? (_) => _chon(k.$1) : null,
                ),
              ),
          ]),
          const SizedBox(height: 6),
          TextField(
            controller: _ghiChu,
            enabled: widget.suaDuoc,
            decoration: const InputDecoration(hintText: 'Ghi chú…', isDense: true),
            onSubmitted: (v) => _luu({'ghiChu': v}),
            onTapOutside: (_) {
              if (_ghiChu.text.trim() != (asStringOrNull(d['ghiChu']) ?? '')) _luu({'ghiChu': _ghiChu.text});
              FocusScope.of(context).unfocus();
            },
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final a in _anh)
              GestureDetector(
                onLongPress: () => _xoaAnh(asString(a['id'])),
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (_) => Dialog(
                    child: InteractiveViewer(
                      child: Image.network(urlDayDu(ref, '/api/hop-ten/ban-giao/dong/$_id/anh/${a['id']}'), headers: headerAnh(ref)),
                    ),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    urlDayDu(ref, '/api/hop-ten/ban-giao/dong/$_id/anh/${a['id']}'),
                    headers: headerAnh(ref),
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox(width: 64, height: 64, child: Icon(Icons.broken_image_rounded)),
                  ),
                ),
              ),
            if (widget.suaDuoc)
              _taiAnh
                  ? const SizedBox(width: 64, height: 64, child: Center(child: CircularProgressIndicator()))
                  : PopupMenuButton<ImageSource>(
                      onSelected: _chupAnh,
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: ImageSource.camera, child: Text('Chụp ảnh')),
                        PopupMenuItem(value: ImageSource.gallery, child: Text('Chọn ảnh')),
                      ],
                      child: Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(8)),
                        child: const Icon(Icons.add_a_photo_rounded, color: AppColors.muted),
                      ),
                    ),
          ]),
          if (asStringOrNull(d['nguoiSua']) != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('${d['nguoiSua']} · ${ngayGio(d['suaLuc'])}', style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
            ),
        ]),
      ),
    );
  }
}

class _TaoPhieu extends ConsumerStatefulWidget {
  const _TaoPhieu({required this.dsKhach, required this.khachMacDinh});
  final List<Map<String, dynamic>> dsKhach;
  final String khachMacDinh;

  @override
  ConsumerState<_TaoPhieu> createState() => _TaoPhieuState();
}

class _TaoPhieuState extends ConsumerState<_TaoPhieu> {
  late String _khach = widget.khachMacDinh.isNotEmpty
      ? widget.khachMacDinh
      : (widget.dsKhach.length == 1 ? asString(widget.dsKhach.first['id']) : '');
  String _ngay = DateTime.now().toUtc().add(const Duration(hours: 7)).toIso8601String().substring(0, 10);
  final _dsMa = TextEditingController();
  final _ghiChu = TextEditingController();
  Map<String, dynamic>? _goiY;
  bool _dang = false;

  Api get _api => ref.read(apiProvider);

  @override
  void initState() {
    super.initState();
    _napGoiY();
  }

  Future<void> _napGoiY() async {
    if (_khach.isEmpty) return;
    try {
      final g = asMap(await _api.get('/api/hop-ten/ban-giao/goi-y', {'taiKhoanId': _khach, 'ngay': _ngay}));
      if (mounted) setState(() => _goiY = g);
    } catch (_) {}
  }

  List<String> _tach(String s) => s.split(RegExp(r'[\s,;]+')).where((x) => x.isNotEmpty).toList();

  Future<void> _tao() async {
    setState(() => _dang = true);
    try {
      final dsMa = _tach(_dsMa.text);
      final kq = asMap(await _api.post('/api/hop-ten/ban-giao', {
        'taiKhoanId': _khach,
        'ngay': _ngay,
        'dsMa': dsMa.isEmpty ? asList(_goiY?['dsMa'], (m) => m).map((e) => '$e').toList() : dsMa,
        'ghiChu': _ghiChu.text.trim(),
      }));
      final boQua = asMapList(kq['boQua']);
      if (mounted) {
        showToast(context,
            'Đã tạo ${kq['ma']} (${asInt(kq['soDong'])} mã)${boQua.isEmpty ? '' : '. Bỏ qua: ${boQua.map((b) => '${b['ma']} — ${b['lyDo']}').join('; ')}'}');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) showToast(context, loiGon(e), isError: true);
    } finally {
      if (mounted) setState(() => _dang = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = _goiY;
    final goiYMa = asList(g?['dsMa'], (m) => m).map((e) => '$e').toList();
    final chuaTT = asList(g?['chuaThanhToan'], (m) => m).map((e) => '$e').toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          const Text('Tạo phiếu bàn giao', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _khach.isEmpty ? null : _khach,
            decoration: const InputDecoration(labelText: 'Khách'),
            items: [for (final k in widget.dsKhach) DropdownMenuItem(value: asString(k['id']), child: Text(asString(k['hoTen'])))],
            onChanged: (v) {
              setState(() => _khach = v ?? '');
              _napGoiY();
            },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.event_rounded),
            label: Text('Ngày: ${_hienNgay(_ngay)}'),
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: DateTime.parse(_ngay),
                firstDate: DateTime(2025),
                lastDate: DateTime.now().add(const Duration(days: 30)),
              );
              if (d != null) {
                setState(() => _ngay = d.toIso8601String().substring(0, 10));
                _napGoiY();
              }
            },
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _dsMa,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: 'Mã OD (mỗi mã một dòng)',
              hintText: goiYMa.isNotEmpty ? 'Để trống = lấy ${goiYMa.length} mã đã đóng hàng ngày này' : null,
            ),
          ),
          if (g != null) ...[
            const SizedBox(height: 6),
            Text(
              'Ngày này có ${goiYMa.length} mã OD đã đóng hàng chưa vào phiếu nào'
              '${asInt(g['soDaCoPhieu']) > 0 ? ' (${g['soDaCoPhieu']} mã khác đã ở phiếu trước)' : ''}.',
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
            if (chuaTT.isNotEmpty)
              TextButton(
                onPressed: () => setState(() => _dsMa.text = {..._tach(_dsMa.text), ...chuaTT}.join('\n')),
                child: Text('Gom ${chuaTT.length} mã đã đóng gói chưa thanh toán (mọi ngày)'),
              ),
          ],
          const SizedBox(height: 8),
          TextField(controller: _ghiChu, decoration: const InputDecoration(labelText: 'Ghi chú phiếu')),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: mauChinh, minimumSize: const Size.fromHeight(48)),
            onPressed: _dang || _khach.isEmpty ? null : _tao,
            child: Text(_dang ? 'Đang tạo…' : 'Tạo phiếu'),
          ),
        ]),
      ),
    );
  }
}
