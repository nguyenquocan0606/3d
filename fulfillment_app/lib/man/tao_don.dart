import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:manage3d/core/scan/pda_scan.dart';
import 'package:manage3d/core/theme/app_theme.dart';
import 'package:manage3d/core/widgets/common.dart';
import 'package:manage3d/data/models/hop_ten.dart';
import 'package:manage3d/features/hop_ten/chi_tiet_don_ht.dart';

import 'chung.dart';

/// Chép từ `src/utils/hop-ten.ts` (LOAI_HOP, KIEU_HOP, KIEU_CHU). Server kiểm lại mọi giá trị.
const _loaiHop = {'ten': 'Hộp tên', 'caoX2': 'Hộp tên cao x2 (2 dòng)', 'nhieuNgan': 'Hộp nhiều ngăn (≤ 9 ký tự)'};
const _kieuHop = {
  'chuan': 'Chữ in đậm',
  'chuanCao': 'Chữ in đậm cao hơn hộp 10 mm (HOA)',
  'vietTayTim': 'Viết tay + 2 tim',
  'vietTayNoTim': 'Viết tay + nơ trái, tim phải',
  'vietTayVuongMien': 'Viết tay + vương miện',
  'vietTayNoTimHoa': 'Viết tay + nơ, tim & hoa',
  'vanSong': 'In đậm viền lõm + vân sóng',
};
const _kieuChu = {'lom': 'Lõm 1 mm', 'phang': 'Phẳng'};
const _nganGoiY = ['1:1:1', '1:1', '1', '2:1', '1:2:1', '1:1:1:1'];

class _Dong {
  final ten = TextEditingController();
  final sl = TextEditingController(text: '1');
  final maOD = TextEditingController();
  final tenSp = TextEditingController();
  final tenShop = TextEditingController();
  final diaChi = TextEditingController();
  final ngan = TextEditingController(text: '1:1:1');
  String? sanPhamId;
  String loaiHop = 'ten';
  String kieuHop = 'chuan';
  String kieuChu = 'lom';
  String mauHop = mauNhuaHT.keys.first;
  String mauChu = mauNhuaHT.keys.first;
  final Set<String> yeuCau = {};
  bool moRong = false;

  Map<String, dynamic> toJson() => {
        'ten': ten.text.trim(),
        'soLuong': int.tryParse(sl.text) ?? 1,
        if (sanPhamId != null) 'sanPhamId': sanPhamId,
        'loaiHop': loaiHop,
        'kieuHop': kieuHop,
        'kieuChu': kieuChu,
        'mauHop': mauHop,
        'mauChu': mauChu,
        'ngan': ngan.text.trim(),
        'yeuCauThem': yeuCau.toList(),
        if (maOD.text.trim().isNotEmpty) 'maVanDon': maOD.text.trim(),
        if (tenSp.text.trim().isNotEmpty) 'tenSp': tenSp.text.trim(),
        if (tenShop.text.trim().isNotEmpty) 'tenShop': tenShop.text.trim(),
        if (diaChi.text.trim().isNotEmpty) 'diaChi': diaChi.text.trim(),
      };

  _Dong saoChep() {
    final d = _Dong()
      ..sanPhamId = sanPhamId
      ..loaiHop = loaiHop
      ..kieuHop = kieuHop
      ..kieuChu = kieuChu
      ..mauHop = mauHop
      ..mauChu = mauChu;
    d.ngan.text = ngan.text;
    d.yeuCau.addAll(yeuCau);
    d.maOD.text = maOD.text;
    d.tenShop.text = tenShop.text;
    d.diaChi.text = diaChi.text;
    return d;
  }

  void dispose() {
    for (final c in [ten, sl, maOD, tenSp, tenShop, diaChi, ngan]) {
      c.dispose();
    }
  }
}

/// Tạo đơn hộp tên (lên đơn hộ khách). Bóp cò PDA vào label OD = điền mã OD cho tên đang sửa.
class TaoDonScreen extends ConsumerStatefulWidget {
  const TaoDonScreen({super.key});

  @override
  ConsumerState<TaoDonScreen> createState() => _TaoDonScreenState();
}

class _TaoDonScreenState extends ConsumerState<TaoDonScreen> {
  List<Map<String, dynamic>> _khach = [];
  List<Map<String, dynamic>> _sanPham = [];
  List<Map<String, dynamic>> _yeuCau = [];
  String? _khachId;
  final _ghiChu = TextEditingController();
  final List<_Dong> _dong = [_Dong()];
  int _dangSua = 0;
  bool _dangGui = false;
  String? _loi;

  Api get _api => ref.read(apiProvider);

  @override
  void initState() {
    super.initState();
    _nap();
  }

  @override
  void dispose() {
    _ghiChu.dispose();
    for (final d in _dong) {
      d.dispose();
    }
    super.dispose();
  }

  Future<void> _nap() async {
    try {
      final r = await Future.wait([
        _api.get('/api/hop-ten/don', {'kemKhach': 1, 'trang': 1}),
        _api.get('/api/hop-ten/san-pham'),
        _api.get('/api/hop-ten/yeu-cau-them'),
      ]);
      if (!mounted) return;
      setState(() {
        _khach = asMapList(asMap(r[0])['khach']);
        _sanPham = asMapList(r[1]).where((s) => asBool(s['hoatDong'], true)).toList();
        _yeuCau = asMapList(r[2]).where((s) => asBool(s['hoatDong'], true)).toList();
        _dong.first.sanPhamId ??= _sanPham.isEmpty ? null : asString(_sanPham.first['id']);
      });
    } catch (e) {
      if (mounted) setState(() => _loi = loiGon(e));
    }
  }

  Future<String?> _quet(String ma) async {
    if (_dong.isEmpty) return null;
    final d = _dong[_dangSua.clamp(0, _dong.length - 1)];
    setState(() => d.maOD.text = ma.trim());
    return 'Tên ${_dangSua + 1}: mã OD $ma';
  }

  Future<void> _gui() async {
    if (_khachId == null) {
      showToast(context, 'Chọn khách', isError: true);
      return;
    }
    if (_dong.any((d) => d.ten.text.trim().isEmpty)) {
      showToast(context, 'Còn tên trống', isError: true);
      return;
    }
    setState(() {
      _dangGui = true;
      _loi = null;
    });
    try {
      final don = asMap(await _api.post('/api/hop-ten/don', {
        'taiKhoanId': _khachId,
        'ghiChu': _ghiChu.text.trim(),
        'muc': [for (final d in _dong) d.toJson()],
      }));
      if (!mounted) return;
      showToast(context, 'Đã tạo ${maDonHT(asInt(don['soDon']))}');
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => ChiTietDonHTScreen(id: asString(don['id']))));
    } catch (e) {
      if (mounted) setState(() => _loi = loiGon(e));
    } finally {
      if (mounted) setState(() => _dangGui = false);
    }
  }

  Widget _chonMau(String nhan, String gt, ValueChanged<String> doi) => DropdownButtonFormField<String>(
        initialValue: gt,
        isExpanded: true,
        decoration: InputDecoration(labelText: nhan, isDense: true),
        items: [
          for (final m in mauNhuaHT.keys)
            DropdownMenuItem(
              value: m,
              child: Row(children: [
                ColorDot(hex: hexMauHT(m), size: 14),
                const SizedBox(width: 8),
                Flexible(child: Text(tenMauHT(m), overflow: TextOverflow.ellipsis)),
              ]),
            ),
        ],
        onChanged: (v) => doi(v!),
      );

  Widget _dropdown(String nhan, String gt, Map<String, String> ds, ValueChanged<String> doi) => DropdownButtonFormField<String>(
        initialValue: gt,
        isExpanded: true,
        decoration: InputDecoration(labelText: nhan, isDense: true),
        items: [for (final e in ds.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
        onChanged: (v) => doi(v!),
      );

  Widget _theDong(int i) {
    final d = _dong[i];
    final dangSua = i == _dangSua;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SectionCard(
        onTap: () => setState(() => _dangSua = i),
        borderColor: dangSua ? mauChinh : null,
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Text('Tên ${i + 1}', style: TextStyle(fontWeight: FontWeight.w800, color: dangSua ? mauChinh : null)),
            const Spacer(),
            IconButton(
              tooltip: 'Nhân bản (giữ màu, kiểu, mã OD)',
              icon: const Icon(Icons.copy_rounded, size: 20),
              onPressed: () => setState(() {
                _dong.insert(i + 1, d.saoChep());
                _dangSua = i + 1;
              }),
            ),
            if (_dong.length > 1)
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.danger),
                onPressed: () => setState(() {
                  _dong.removeAt(i).dispose();
                  _dangSua = _dangSua.clamp(0, _dong.length - 1);
                }),
              ),
          ]),
          Row(children: [
            Expanded(
              child: TextField(
                controller: d.ten,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Tên khắc', isDense: true),
                onTap: () => setState(() => _dangSua = i),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 70,
              child: TextField(controller: d.sl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'SL', isDense: true)),
            ),
          ]),
          const SizedBox(height: 8),
          if (_sanPham.length > 1) ...[
            DropdownButtonFormField<String>(
              initialValue: d.sanPhamId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Sản phẩm', isDense: true),
              items: [
                for (final s in _sanPham)
                  DropdownMenuItem(value: asString(s['id']), child: Text('${s['ten']} · ${tien(s['donGia'])}', overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => d.sanPhamId = v),
            ),
            const SizedBox(height: 8),
          ],
          Row(children: [
            Expanded(child: _chonMau('Màu hộp', d.mauHop, (v) => setState(() => d.mauHop = v))),
            const SizedBox(width: 8),
            Expanded(child: _chonMau('Màu chữ', d.mauChu, (v) => setState(() => d.mauChu = v))),
          ]),
          const SizedBox(height: 8),
          _dropdown('Loại hộp', d.loaiHop, _loaiHop, (v) => setState(() => d.loaiHop = v)),
          const SizedBox(height: 8),
          _dropdown('Kiểu chữ trên hộp', d.kieuHop, _kieuHop, (v) => setState(() => d.kieuHop = v)),
          if (d.loaiHop != 'nhieuNgan') ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _dropdown('Mặt chữ', d.kieuChu, _kieuChu, (v) => setState(() => d.kieuChu = v))),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(controller: d.ngan, decoration: const InputDecoration(labelText: 'Ngăn (tỉ lệ)', isDense: true, hintText: '1:1:1')),
              ),
            ]),
            Wrap(spacing: 6, children: [
              for (final n in _nganGoiY)
                ActionChip(label: Text(n), visualDensity: VisualDensity.compact, onPressed: () => setState(() => d.ngan.text = n)),
            ]),
          ],
          if (_yeuCau.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 4, children: [
              for (final y in _yeuCau)
                FilterChip(
                  label: Text('${y['ten']}${y['donGia'] != null ? ' +${tien(y['donGia'])}' : ''}'),
                  selected: d.yeuCau.contains(asString(y['id'])),
                  onSelected: (b) => setState(() => b ? d.yeuCau.add(asString(y['id'])) : d.yeuCau.remove(asString(y['id']))),
                ),
            ]),
          ],
          TextButton.icon(
            onPressed: () => setState(() => d.moRong = !d.moRong),
            icon: Icon(d.moRong ? Icons.expand_less_rounded : Icons.expand_more_rounded),
            label: Text(d.maOD.text.isEmpty ? 'Mã OD / thông tin shop (fulfillment)' : 'Mã OD: ${d.maOD.text}'),
          ),
          if (d.moRong) ...[
            TextField(controller: d.maOD, decoration: const InputDecoration(labelText: 'Mã OD (bóp cò vào label để điền)', isDense: true)),
            const SizedBox(height: 6),
            TextField(controller: d.tenSp, decoration: const InputDecoration(labelText: 'Tên sản phẩm (trên label)', isDense: true)),
            const SizedBox(height: 6),
            TextField(controller: d.tenShop, decoration: const InputDecoration(labelText: 'Tên shop', isDense: true)),
            const SizedBox(height: 6),
            TextField(controller: d.diaChi, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Địa chỉ giao', isDense: true)),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PdaScanScope(
      onCode: _quet,
      child: Scaffold(
        appBar: AppBar(title: const Text('Tạo đơn hộp tên')),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: mauChinh, minimumSize: const Size.fromHeight(52)),
              onPressed: _dangGui ? null : _gui,
              icon: const Icon(Icons.send_rounded),
              label: Text(_dangGui ? 'Đang tạo…' : 'Tạo đơn (${_dong.length} tên)'),
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          children: [
            DropdownButtonFormField<String>(
              initialValue: _khachId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Khách'),
              items: [
                for (final k in _khach)
                  DropdownMenuItem(value: asString(k['id']), child: Text('${k['hoTen']} (${k['tenDangNhap']})', overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _khachId = v),
            ),
            const SizedBox(height: 8),
            TextField(controller: _ghiChu, decoration: const InputDecoration(labelText: 'Ghi chú đơn')),
            const SizedBox(height: 12),
            for (var i = 0; i < _dong.length; i++) _theDong(i),
            OutlinedButton.icon(
              onPressed: () => setState(() {
                final moi = _dong.isEmpty ? _Dong() : _dong.last.saoChep();
                moi.maOD.clear();
                moi.tenSp.clear();
                _dong.add(moi);
                _dangSua = _dong.length - 1;
              }),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Thêm tên'),
            ),
            if (_loi != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_loi!, style: const TextStyle(color: AppColors.danger))),
          ],
        ),
      ),
    );
  }
}
