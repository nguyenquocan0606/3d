import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:manage3d/core/config/app_settings.dart';
import 'package:manage3d/core/scan/hang_cho_quet.dart';
import 'package:manage3d/core/scan/pda_scan.dart';
import 'package:manage3d/core/theme/app_theme.dart';
import 'package:manage3d/core/widgets/common.dart';
import 'package:manage3d/data/models/hop_ten.dart';
import 'package:manage3d/features/hop_ten/chi_tiet_don_ht.dart';
import 'package:manage3d/features/hop_ten/tem_hop.dart';

import 'chung.dart';

/// Lưu kho mẫu (giống tab "Lưu kho" của web): quét tem hộp dư để cất kho, hộp gom theo tên + màu kèm tên
/// đang chờ in trùng để bấm "Dùng", sửa vị trí, trả lại, xoá, nhập tay hộp không có tem.
class LuuKhoScreen extends ConsumerStatefulWidget {
  const LuuKhoScreen({super.key});

  @override
  ConsumerState<LuuKhoScreen> createState() => _LuuKhoScreenState();
}

class _LuuKhoScreenState extends ConsumerState<LuuKhoScreen> {
  String _loc = 'trongKho';
  final _tim = TextEditingController();
  final _viTri = TextEditingController();
  Map<String, dynamic>? _kq;
  String? _loi;
  StreamSubscription<ViecQuet>? _sub;
  Timer? _henNap;

  Api get _api => ref.read(apiProvider);

  @override
  void initState() {
    super.initState();
    _nap();
    // Cất kho đi qua hàng chờ: có kết quả thì tải lại danh sách (gom 1,5 giây khi quét nhanh).
    _sub = ref.read(hangChoQuetProvider.notifier).xong.listen((v) {
      if (v.loai != 'catKho') return;
      _henNap?.cancel();
      _henNap = Timer(const Duration(milliseconds: 1500), () {
        if (mounted) _nap();
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _henNap?.cancel();
    _tim.dispose();
    _viTri.dispose();
    super.dispose();
  }

  Future<void> _nap() async {
    try {
      final kq = asMap(await _api.get('/api/hop-ten/kho', {
        'trangThai': _loc,
        if (_tim.text.trim().isNotEmpty) 'tim': _tim.text.trim(),
      }));
      if (!mounted) return;
      setState(() {
        _kq = kq;
        _loi = null;
      });
    } catch (e) {
      if (mounted) setState(() => _loi = loiGon(e));
    }
  }

  bool get _tuInId => ref.read(sharedPreferencesProvider).getBool('fulfillment_tu_in_id') ?? true;

  /// Quét tem: xếp vào hàng chờ cất kho (kèm tự in tem ID nếu bật) rồi trả ngay.
  Future<String?> _quet(String ma) async {
    final bao = ref.read(hangChoQuetProvider.notifier).them('catKho', ma, thamSo: {'viTri': _viTri.text.trim(), 'tuInId': _tuInId});
    if (bao != null) throw Exception(bao);
    return null;
  }

  /// In tem ID cho các hộp (lô 50) rồi ghi nhận đã in — giống `inIdHop` của web.
  Future<void> _inId(List<Map<String, dynamic>> ds) async {
    if (ds.isEmpty) return;
    try {
      for (var i = 0; i < ds.length; i += 50) {
        final lo = ds.sublist(i, (i + 50).clamp(0, ds.length));
        final tem = await veDsTemKho([
          for (final h in lo)
            (so: asInt(h['so']), ten: asString(h['ten']), mau: 'Hộp ${tenMauHT(asString(h['mauHop']))} · Chữ ${tenMauHT(asString(h['mauChu']))}'),
        ]);
        await _api.post('/api/hop-ten/fulfillment/in-tem', {'tem': tem, 'moTa': 'ID kho ${lo.map((h) => '#${h['so']}').join(', ')}'});
        await _api.post('/api/hop-ten/kho/da-in-id', {'ids': [for (final h in lo) h['id']]});
      }
      if (mounted) showToast(context, 'Đã gửi ${ds.length} tem ID tới máy in tem');
    } catch (e) {
      if (mounted) showToast(context, 'In ID: ${loiGon(e)}', isError: true);
    }
    await _nap();
  }

  Future<void> _lam(Future<dynamic> Function() viec, [String? bao]) async {
    try {
      await viec();
      if (mounted && bao != null) showToast(context, bao);
      await _nap();
    } catch (e) {
      if (mounted) showToast(context, loiGon(e), isError: true);
    }
  }

  Future<void> _thao(Map<String, dynamic> h) async {
    final ten = '${asString(h['soKho'])} “${asString(h['ten'])}”';
    final trongKho = asString(h['trangThai']) == 'trongKho';
    final chon = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(ten, style: const TextStyle(fontWeight: FontWeight.w800))),
          if (trongKho) ListTile(leading: const Icon(Icons.place_rounded), title: const Text('Sửa vị trí'), onTap: () => Navigator.pop(ctx, 'viTri')),
          if (trongKho) ListTile(leading: const Icon(Icons.print_rounded), title: const Text('In lại tem ID'), onTap: () => Navigator.pop(ctx, 'inId')),
          if (!trongKho) ListTile(leading: const Icon(Icons.undo_rounded), title: const Text('Trả về kho'), onTap: () => Navigator.pop(ctx, 'traLai')),
          if (h['nguon'] is Map && !asBool(asMap(h['nguon'])['saoLuu']))
            ListTile(leading: const Icon(Icons.receipt_long_rounded), title: const Text('Mở đơn gốc'), onTap: () => Navigator.pop(ctx, 'donGoc')),
          if (h['dungCho'] is Map)
            ListTile(leading: const Icon(Icons.receipt_rounded), title: const Text('Mở đơn đã dùng'), onTap: () => Navigator.pop(ctx, 'donDung')),
          ListTile(
            leading: const Icon(Icons.delete_rounded, color: AppColors.danger),
            title: const Text('Xoá khỏi kho', style: TextStyle(color: AppColors.danger)),
            onTap: () => Navigator.pop(ctx, 'xoa'),
          ),
        ]),
      ),
    );
    if (!mounted || chon == null) return;
    switch (chon) {
      case 'inId':
        await _inId([h]);
      case 'viTri':
        final moi = await nhapChu(context, 'Vị trí cất $ten', giaTri: asStringOrNull(h['viTri']) ?? '');
        if (moi != null) await _lam(() => _api.patch('/api/hop-ten/kho', {'id': h['id'], 'viTri': moi}));
      case 'traLai':
        if (await confirmAction(context, title: 'Trả $ten về kho?', message: 'Tên đã dùng hộp này vẫn giữ In xong — sửa tay nếu cần.', confirmLabel: 'Trả lại')) {
          await _lam(() => _api.post('/api/hop-ten/kho/tra-lai', {'id': h['id']}));
        }
      case 'donGoc':
      case 'donDung':
        final lk = asMap(h[chon == 'donGoc' ? 'nguon' : 'dungCho']);
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ChiTietDonHTScreen(id: asString(lk['donId']))));
      case 'xoa':
        if (await confirmAction(context, title: 'Xoá $ten khỏi kho?', message: 'Không hoàn tác được.', confirmLabel: 'Xoá')) {
          await _lam(() => _api.delete('/api/hop-ten/kho?id=${h['id']}'));
        }
    }
  }

  Future<void> _dung(Map<String, dynamic> m) async {
    final ok = await confirmAction(
      context,
      title: 'Dùng hộp kho cho “${asString(m['ten'])}”?',
      message: '${asString(m['maDon'])} · ${asString(m['khach'])}${asStringOrNull(m['maOD']) != null ? ' · ${m['maOD']}' : ''}\nTên này sẽ sang In xong.',
      confirmLabel: 'Dùng',
    );
    if (ok) await _lam(() => _api.post('/api/hop-ten/kho/dung', {'mucId': m['id']}), 'Đã dùng hộp kho');
  }

  Future<void> _nhapTay() async {
    final kq = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _FormNhapTay(),
    );
    if (kq != null) await _lam(() => _api.post('/api/hop-ten/kho', kq), 'Đã nhập kho');
  }

  @override
  Widget build(BuildContext context) {
    final kq = _kq;
    final ds = asMapList(kq?['ds']);
    final dem = asMap(kq?['dem']);
    // Hộp trong kho gom theo tên + màu; hộp đã dùng để riêng từng dòng.
    final nhom = <String, List<Map<String, dynamic>>>{};
    for (final h in ds.where((h) => asString(h['trangThai']) == 'trongKho')) {
      nhom.putIfAbsent('${asString(h['ten']).toUpperCase()}|${h['mauHop']}|${h['mauChu']}', () => []).add(h);
    }
    final dsNhom = nhom.values.toList()
      ..sort((a, b) {
        final k = asMapList(b.first['khop']).length.compareTo(asMapList(a.first['khop']).length);
        return k != 0 ? k : asString(a.first['ten']).compareTo(asString(b.first['ten']));
      });
    final daDung = ds.where((h) => asString(h['trangThai']) == 'daDung').toList();
    final chuaInId = ds.where((h) => asString(h['trangThai']) == 'trongKho' && !asBool(h['daInId'])).toList()
      ..sort((a, b) => asInt(a['so']).compareTo(asInt(b['so'])));

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: mauChinh,
        onPressed: _nhapTay,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nhập tay'),
      ),
      body: PdaScanScope(
        onCode: _quet,
        child: KhungTai(
          dangTai: kq == null,
          loi: _loi,
          coDuLieu: kq != null,
          onTai: _nap,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
            children: [
              SectionCard(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Row(children: [
                    Icon(Icons.qr_code_scanner_rounded, color: mauChinh),
                    SizedBox(width: 8),
                    Expanded(child: Text('Bóp cò quét tem hộp để cất kho', style: TextStyle(fontWeight: FontWeight.w800))),
                  ]),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _viTri,
                    decoration: const InputDecoration(labelText: 'Vị trí cất (kệ / thùng)', isDense: true, prefixIcon: Icon(Icons.place_rounded)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: _tuInId,
                    title: const Text('Tự in tem ID khi cất kho'),
                    onChanged: (b) async {
                      await ref.read(sharedPreferencesProvider).setBool('fulfillment_tu_in_id', b);
                      setState(() {});
                    },
                  ),
                  const DanhSachHangCho(loai: ['catKho'], toiDa: 6),
                ]),
              ),
              if (chuaInId.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.print_rounded),
                    label: Text('In bù ${chuaInId.length} tem ID (${chuaInId.first['soKho']} → ${chuaInId.last['soKho']})'),
                    onPressed: () async {
                      if (await confirmAction(context, title: 'In ${chuaInId.length} tem ID?', message: 'Gửi tới máy in tem.', confirmLabel: 'In')) {
                        await _inId(chuaInId);
                      }
                    },
                  ),
                ),
              const SizedBox(height: 10),
              Row(children: [
                for (final l in const [('trongKho', 'Trong kho'), ('daDung', 'Đã dùng'), ('tatCa', 'Tất cả')])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('${l.$2}${l.$1 == 'tatCa' ? '' : ' ${asInt(dem[l.$1])}'}'),
                      selected: _loc == l.$1,
                      selectedColor: mauChinh,
                      onSelected: (_) {
                        setState(() => _loc = l.$1);
                        _nap();
                      },
                    ),
                  ),
              ]),
              const SizedBox(height: 8),
              TextField(
                controller: _tim,
                decoration: const InputDecoration(hintText: 'Tìm tên / số ID / mã đơn', prefixIcon: Icon(Icons.search_rounded), isDense: true),
                onSubmitted: (_) => _nap(),
              ),
              const SizedBox(height: 10),
              if (dsNhom.isEmpty && daDung.isEmpty) const EmptyView(message: 'Kho trống.'),
              for (final g in dsNhom) _TheNhom(g: g, onThao: _thao, onDung: _dung),
              if (daDung.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 10, 4, 6),
                  child: Text('Đã dùng', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.muted)),
                ),
                for (final h in daDung)
                  ListTile(
                    dense: true,
                    onTap: () => _thao(h),
                    title: Text('${asString(h['soKho'])} · ${asString(h['ten'])}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                        'Dùng cho ${asString(asMap(h['dungCho'])['maDon'])} · ${asString(asMap(h['dungCho'])['khach'])} · ${asStringOrNull(h['nguoiDung']) ?? ''}'),
                    trailing: mauHopChu(asString(h['mauHop']), asString(h['mauChu'])),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TheNhom extends StatelessWidget {
  const _TheNhom({required this.g, required this.onThao, required this.onDung});
  final List<Map<String, dynamic>> g;
  final void Function(Map<String, dynamic>) onThao;
  final void Function(Map<String, dynamic>) onDung;

  @override
  Widget build(BuildContext context) {
    final h0 = g.first;
    final khop = asMapList(h0['khop']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SectionCard(
        padding: const EdgeInsets.all(12),
        borderColor: khop.isNotEmpty ? AppColors.info : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text('${asString(h0['ten'])}  ×${g.length}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ),
            mauHopChu(asString(h0['mauHop']), asString(h0['mauChu'])),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final h in g)
              ActionChip(
                label: Text('${asString(h['soKho'])}${asStringOrNull(h['viTri']) != null ? ' · ${h['viTri']}' : ''}'),
                onPressed: () => onThao(h),
              ),
          ]),
          if (khop.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('${khop.length} tên đang chờ in trùng:', style: const TextStyle(color: AppColors.info, fontWeight: FontWeight.w700)),
            for (final m in khop)
              Row(children: [
                Expanded(
                  child: Text(
                    '${asString(m['maDon'])} · ${asString(m['khach'])}${asStringOrNull(m['maOD']) != null ? ' · ${m['maOD']}' : ''}'
                    '${asBool(m['ff']) ? ' · FF' : ''}${asBool(m['choDuyet']) ? ' · chờ duyệt' : ''}',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
                TextButton(onPressed: asBool(m['chanIn']) ? null : () => onDung(m), child: const Text('Dùng')),
              ]),
          ],
        ]),
      ),
    );
  }
}

class _FormNhapTay extends StatefulWidget {
  const _FormNhapTay();

  @override
  State<_FormNhapTay> createState() => _FormNhapTayState();
}

class _FormNhapTayState extends State<_FormNhapTay> {
  final _ten = TextEditingController();
  final _sl = TextEditingController(text: '1');
  final _viTri = TextEditingController();
  final _ghiChu = TextEditingController();
  String? _mauHop;
  String? _mauChu;

  @override
  Widget build(BuildContext context) {
    final mau = mauNhuaHT.keys.toList();
    DropdownButtonFormField<String> chonMau(String nhan, String? gt, ValueChanged<String?> doi) => DropdownButtonFormField<String>(
          initialValue: gt,
          decoration: InputDecoration(labelText: nhan, isDense: true),
          items: [
            for (final m in mau)
              DropdownMenuItem(
                value: m,
                child: Row(children: [ColorDot(hex: hexMauHT(m), size: 14), const SizedBox(width: 8), Text(tenMauHT(m))]),
              ),
          ],
          onChanged: doi,
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Nhập tay hộp vào kho', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 10),
          TextField(controller: _ten, decoration: const InputDecoration(labelText: 'Tên trên hộp'), textCapitalization: TextCapitalization.characters),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: chonMau('Màu hộp', _mauHop, (v) => setState(() => _mauHop = v))),
            const SizedBox(width: 8),
            Expanded(child: chonMau('Màu chữ', _mauChu, (v) => setState(() => _mauChu = v))),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            SizedBox(width: 90, child: TextField(controller: _sl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Số hộp'))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _viTri, decoration: const InputDecoration(labelText: 'Vị trí'))),
          ]),
          const SizedBox(height: 8),
          TextField(controller: _ghiChu, decoration: const InputDecoration(labelText: 'Ghi chú')),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: mauChinh, minimumSize: const Size.fromHeight(48)),
            onPressed: _ten.text.trim().isEmpty && _mauHop == null
                ? null
                : () {
                    if (_ten.text.trim().isEmpty || _mauHop == null || _mauChu == null) {
                      showToast(context, 'Nhập tên và chọn đủ 2 màu', isError: true);
                      return;
                    }
                    Navigator.pop(context, {
                      'ten': _ten.text.trim(),
                      'mauHop': _mauHop,
                      'mauChu': _mauChu,
                      'soLuong': int.tryParse(_sl.text) ?? 1,
                      'viTri': _viTri.text.trim(),
                      'ghiChu': _ghiChu.text.trim(),
                    });
                  },
            child: const Text('Nhập kho'),
          ),
        ]),
      ),
    );
  }
}
