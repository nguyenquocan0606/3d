import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:manage3d/core/auth/phien_hop_ten.dart';
import 'package:manage3d/core/theme/app_theme.dart';
import 'package:manage3d/core/widgets/common.dart';

import 'chung.dart';

const _quyen = <String, String>{
  'datDon': 'Tạo & sửa đơn của mình',
  'xemMoiDon': 'Xem đơn của mọi khách',
  'duyetDon': 'Duyệt / từ chối đơn',
  'taiFile': 'Tải file STL để in',
  'doiTrangThai': 'Đổi trạng thái in / giao',
  'phanDon': 'Phân việc in (từng tên) cho thợ',
  'thanhToan': 'Đánh dấu đã / chưa thanh toán',
  'quanLySanPham': 'Quản lý sản phẩm & bảng giá',
  'xoaDon': 'Xoá hẳn đơn (kèm file)',
  'quanLyTaiKhoan': 'Tạo tài khoản & phân quyền',
};
const _vaiTro = <String, String>{'admin': 'Quản trị', 'thoIn': 'Thợ in', 'khach': 'Khách hàng'};
const _quyenMacDinh = <String, List<String>>{
  'thoIn': ['xemMoiDon', 'taiFile', 'doiTrangThai'],
  'khach': ['datDon'],
};

/// Tài khoản & quyền của cổng Hộp tên (giống tab web).
class TaiKhoanScreen extends ConsumerStatefulWidget {
  const TaiKhoanScreen({super.key});

  @override
  ConsumerState<TaiKhoanScreen> createState() => _TaiKhoanScreenState();
}

class _TaiKhoanScreenState extends ConsumerState<TaiKhoanScreen> {
  List<Map<String, dynamic>>? _ds;
  String? _loi;

  @override
  void initState() {
    super.initState();
    _nap();
  }

  Future<void> _nap() async {
    try {
      final ds = asMapList(await ref.read(apiProvider).get('/api/hop-ten/tai-khoan'));
      if (!mounted) return;
      setState(() {
        _ds = ds;
        _loi = null;
      });
    } catch (e) {
      if (mounted) setState(() => _loi = loiGon(e));
    }
  }

  Future<void> _mo(Map<String, dynamic>? tk) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FormTaiKhoan(tk: tk),
    );
    if (ok == true) _nap();
  }

  @override
  Widget build(BuildContext context) {
    final ds = _ds;
    return Scaffold(
      floatingActionButton: FloatingActionButton(backgroundColor: mauChinh, onPressed: () => _mo(null), child: const Icon(Icons.person_add_rounded)),
      body: KhungTai(
        dangTai: ds == null,
        loi: _loi,
        coDuLieu: ds != null,
        onTai: _nap,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
          children: [
            for (final t in ds ?? const <Map<String, dynamic>>[])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SectionCard(
                  onTap: () => _mo(t),
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(asString(t['hoTen']), style: const TextStyle(fontWeight: FontWeight.w800))),
                      StatusChip(
                        label: _vaiTro[asString(t['vaiTro'])] ?? asString(t['vaiTro']),
                        color: asString(t['vaiTro']) == 'admin' ? mauChinh : AppColors.info,
                        dense: true,
                      ),
                    ]),
                    Text(
                      '${asString(t['tenDangNhap'])}${asStringOrNull(t['soDienThoai']) != null ? ' · ${t['soDienThoai']}' : ''}'
                      '${asBool(t['xuongPhu']) ? ' · XƯỞNG PHỤ' : ''}${asBool(t['hoatDong'], true) ? '' : ' · ĐÃ KHOÁ'}',
                      style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
                    ),
                    Text('${asInt(t['soDon'])} đơn${asInt(t['conNo']) > 0 ? ' · còn nợ ${tien(t['conNo'])}' : ''}',
                        style: const TextStyle(fontSize: 12.5)),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FormTaiKhoan extends ConsumerStatefulWidget {
  const _FormTaiKhoan({required this.tk});
  final Map<String, dynamic>? tk;

  @override
  ConsumerState<_FormTaiKhoan> createState() => _FormTaiKhoanState();
}

class _FormTaiKhoanState extends ConsumerState<_FormTaiKhoan> {
  late final _tenDN = TextEditingController(text: asString(widget.tk?['tenDangNhap']));
  late final _hoTen = TextEditingController(text: asString(widget.tk?['hoTen']));
  late final _sdt = TextEditingController(text: asString(widget.tk?['soDienThoai']));
  final _mk = TextEditingController();
  late String _vai = asString(widget.tk?['vaiTro'], 'khach');
  late final Set<String> _q = {...asList(widget.tk?['quyen'], (m) => m).map((e) => '$e'), if (widget.tk == null) 'datDon'};
  late bool _hoatDong = asBool(widget.tk?['hoatDong'], true);
  late bool _xuongPhu = asBool(widget.tk?['xuongPhu']);
  bool _dang = false;
  String? _loi;

  Future<void> _gui() async {
    setState(() {
      _dang = true;
      _loi = null;
    });
    final body = {
      'hoTen': _hoTen.text.trim(),
      'soDienThoai': _sdt.text.trim(),
      'vaiTro': _vai,
      'quyen': _q.toList(),
      'hoatDong': _hoatDong,
      'xuongPhu': _xuongPhu,
      'matKhau': _mk.text,
    };
    try {
      final api = ref.read(apiProvider);
      if (widget.tk != null) {
        await api.patch('/api/hop-ten/tai-khoan/${widget.tk!['id']}', body);
      } else {
        await api.post('/api/hop-ten/tai-khoan', {...body, 'tenDangNhap': _tenDN.text.trim()});
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _loi = loiGon(e));
    } finally {
      if (mounted) setState(() => _dang = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chinhMinh = widget.tk != null && widget.tk!['id'] == ref.read(phienHopTenProvider)?.id;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(widget.tk == null ? 'Tạo tài khoản' : 'Sửa ${widget.tk!['tenDangNhap']}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 10),
          if (widget.tk == null) ...[
            TextField(controller: _tenDN, decoration: const InputDecoration(labelText: 'Tên đăng nhập (không dấu)')),
            const SizedBox(height: 8),
          ],
          TextField(controller: _hoTen, decoration: const InputDecoration(labelText: 'Họ tên / tên shop')),
          const SizedBox(height: 8),
          TextField(controller: _sdt, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Số điện thoại')),
          const SizedBox(height: 8),
          TextField(
            controller: _mk,
            decoration: InputDecoration(labelText: widget.tk == null ? 'Mật khẩu (từ 6 ký tự)' : 'Mật khẩu mới (trống = giữ nguyên)'),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            for (final v in _vaiTro.entries)
              ChoiceChip(
                label: Text(v.value),
                selected: _vai == v.key,
                selectedColor: mauChinh,
                onSelected: chinhMinh
                    ? null
                    : (_) => setState(() {
                          _vai = v.key;
                          _q
                            ..clear()
                            ..addAll(_quyenMacDinh[v.key] ?? _quyen.keys);
                        }),
              ),
          ]),
          if (_vai != 'admin')
            for (final q in _quyen.entries)
              CheckboxListTile(
                dense: true,
                value: _q.contains(q.key),
                title: Text(q.value),
                onChanged: (b) => setState(() => b == true ? _q.add(q.key) : _q.remove(q.key)),
              ),
          SwitchListTile(value: _xuongPhu, title: const Text('Thợ / xưởng in phụ'), onChanged: (b) => setState(() => _xuongPhu = b)),
          SwitchListTile(
            value: _hoatDong,
            title: const Text('Đang hoạt động'),
            onChanged: chinhMinh ? null : (b) => setState(() => _hoatDong = b),
          ),
          if (_loi != null) Text(_loi!, style: const TextStyle(color: AppColors.danger)),
          const SizedBox(height: 8),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: mauChinh, minimumSize: const Size.fromHeight(48)),
            onPressed: _dang ? null : _gui,
            child: Text(_dang ? 'Đang lưu…' : 'Lưu'),
          ),
        ]),
      ),
    );
  }
}
