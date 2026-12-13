import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:manage3d/core/theme/app_theme.dart';
import 'package:manage3d/core/widgets/common.dart';

import 'chung.dart';

/// Sản phẩm & giá + Yêu cầu thêm (giống tab web). Đổi giá → đơn chưa thanh toán nhận giá mới.
class SanPhamScreen extends StatelessWidget {
  const SanPhamScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Sản phẩm & giá'),
          bottom: const TabBar(
            indicatorColor: mauChinh,
            labelColor: mauChinh,
            tabs: [Tab(text: 'Sản phẩm'), Tab(text: 'Yêu cầu thêm')],
          ),
        ),
        body: const TabBarView(children: [
          _BangDanhMuc(url: '/api/hop-ten/san-pham', nhanGia: 'Giá / hộp', ngung: 'Ngừng bán', ban: 'Bán lại'),
          _BangDanhMuc(url: '/api/hop-ten/yeu-cau-them', nhanGia: 'Giá thêm / hộp', ngung: 'Ngừng nhận', ban: 'Nhận lại'),
        ]),
      ),
    );
  }
}

class _BangDanhMuc extends ConsumerStatefulWidget {
  const _BangDanhMuc({required this.url, required this.nhanGia, required this.ngung, required this.ban});
  final String url;
  final String nhanGia;
  final String ngung;
  final String ban;

  @override
  ConsumerState<_BangDanhMuc> createState() => _BangDanhMucState();
}

class _BangDanhMucState extends ConsumerState<_BangDanhMuc> with AutomaticKeepAliveClientMixin {
  List<Map<String, dynamic>>? _ds;
  String? _loi;

  @override
  bool get wantKeepAlive => true;

  Api get _api => ref.read(apiProvider);

  @override
  void initState() {
    super.initState();
    _nap();
  }

  Future<void> _nap() async {
    try {
      final ds = asMapList(await _api.get(widget.url));
      if (!mounted) return;
      setState(() {
        _ds = ds;
        _loi = null;
      });
    } catch (e) {
      if (mounted) setState(() => _loi = loiGon(e));
    }
  }

  Future<void> _lam(Future<dynamic> Function() fn) async {
    try {
      final kq = await fn();
      if (!mounted) return;
      if (kq is List) {
        setState(() => _ds = asMapList(kq));
      } else {
        final m = asMap(kq);
        setState(() => _ds = asMapList(m['ds']));
        if (asInt(m['capNhat']) > 0) showToast(context, 'Đã áp giá mới cho ${m['capNhat']} tên trong đơn chưa thanh toán');
      }
    } catch (e) {
      if (mounted) showToast(context, loiGon(e), isError: true);
    }
  }

  Future<void> _sua(Map<String, dynamic>? sp) async {
    final body = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FormSanPham(sp: sp, nhanGia: widget.nhanGia),
    );
    if (body == null) return;
    await _lam(() => sp == null ? _api.post(widget.url, body) : _api.patch('${widget.url}/${sp['id']}', body));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final ds = _ds;
    return Scaffold(
      floatingActionButton: FloatingActionButton(backgroundColor: mauChinh, onPressed: () => _sua(null), child: const Icon(Icons.add_rounded)),
      body: KhungTai(
        dangTai: ds == null,
        loi: _loi,
        coDuLieu: ds != null,
        onTai: _nap,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
          children: [
            if (ds != null && ds.isEmpty) const EmptyView(message: 'Chưa có mục nào.'),
            for (final sp in ds ?? const <Map<String, dynamic>>[])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SectionCard(
                  onTap: () => _sua(sp),
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(asString(sp['ten']),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              decoration: asBool(sp['hoatDong'], true) ? null : TextDecoration.lineThrough,
                            )),
                        if (asStringOrNull(sp['moTa']) != null)
                          Text(asString(sp['moTa']), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                        Text(sp['donGia'] == null ? 'Chưa đặt giá' : tien(sp['donGia']),
                            style: const TextStyle(fontWeight: FontWeight.w700, color: mauChinh)),
                      ]),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (v) async {
                        if (v == 'ban') {
                          await _lam(() => _api.patch('${widget.url}/${sp['id']}', {'hoatDong': !asBool(sp['hoatDong'], true)}));
                        } else if (await confirmAction(context, title: 'Xoá “${sp['ten']}”?', message: '', confirmLabel: 'Xoá')) {
                          await _lam(() => _api.delete('${widget.url}/${sp['id']}'));
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'ban', child: Text(asBool(sp['hoatDong'], true) ? widget.ngung : widget.ban)),
                        const PopupMenuItem(value: 'xoa', child: Text('Xoá')),
                      ],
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

class _FormSanPham extends StatefulWidget {
  const _FormSanPham({required this.sp, required this.nhanGia});
  final Map<String, dynamic>? sp;
  final String nhanGia;

  @override
  State<_FormSanPham> createState() => _FormSanPhamState();
}

class _FormSanPhamState extends State<_FormSanPham> {
  late final _ten = TextEditingController(text: asString(widget.sp?['ten']));
  late final _moTa = TextEditingController(text: asString(widget.sp?['moTa']));
  late final _gia = TextEditingController(text: widget.sp?['donGia'] == null ? '' : '${widget.sp!['donGia']}');
  late final _thuTu = TextEditingController(text: '${asInt(widget.sp?['thuTu'])}');

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(widget.sp == null ? 'Thêm mới' : 'Sửa', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 10),
        TextField(controller: _ten, decoration: const InputDecoration(labelText: 'Tên')),
        const SizedBox(height: 8),
        TextField(controller: _moTa, decoration: const InputDecoration(labelText: 'Mô tả')),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _gia,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: '${widget.nhanGia} (đ, trống = chưa tính)'),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(width: 90, child: TextField(controller: _thuTu, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Thứ tự'))),
        ]),
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: mauChinh, minimumSize: const Size.fromHeight(48)),
          onPressed: () {
            final g = _gia.text.replaceAll(RegExp(r'[^\d]'), '');
            Navigator.pop(context, {
              'ten': _ten.text.trim(),
              'moTa': _moTa.text.trim(),
              'donGia': g.isEmpty ? null : int.parse(g),
              'thuTu': int.tryParse(_thuTu.text) ?? 0,
            });
          },
          child: const Text('Lưu'),
        ),
      ]),
    );
  }
}
