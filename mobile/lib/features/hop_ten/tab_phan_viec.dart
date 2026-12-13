import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/phien_hop_ten.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/hop_ten.dart';
import '../../data/repositories/hop_ten_repository.dart';
import 'chi_tiet_don_ht.dart';
import 'chung_hop_ten.dart';

/// Tab Phân việc in — từng tên (mục) cần in: phân cho thợ, đổi trạng thái in, ghi lỗi in lại.
class TabPhanViecHT extends ConsumerStatefulWidget {
  const TabPhanViecHT({super.key});

  @override
  ConsumerState<TabPhanViecHT> createState() => _TabPhanViecHTState();
}

const _locTrangThai = <String, String>{
  'chuaXong': 'Chưa xong',
  'cho': 'Chờ in',
  'dangIn': 'Đang in',
  'loi': 'Lỗi / in lại',
  'xong': 'In xong',
  'tatCa': 'Tất cả',
};

class _TabPhanViecHTState extends ConsumerState<TabPhanViecHT> with AutomaticKeepAliveClientMixin {
  final _tim = TextEditingController();
  Timer? _hoan;
  String _tt = 'chuaXong';
  String _tho = '';
  (String, String)? _nhomMau;
  DsViecHT? _kq;
  bool _dang = false;
  String? _loi;
  final Set<String> _chon = {};

  HopTenRepository get _repo => ref.read(hopTenRepositoryProvider);

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _nap();
  }

  @override
  void dispose() {
    _tim.dispose();
    _hoan?.cancel();
    super.dispose();
  }

  Future<void> _nap() async {
    setState(() {
      _dang = true;
      _loi = null;
    });
    try {
      final kq = await _repo.danhSachViec(trangThaiIn: _tt, thoIn: _tho, tim: _tim.text);
      if (!mounted) return;
      setState(() {
        _kq = kq;
        _chon.retainWhere((id) => kq.ds.any((m) => m.id == id));
      });
    } catch (e) {
      if (mounted) setState(() => _loi = loiGon(e));
    } finally {
      if (mounted) setState(() => _dang = false);
    }
  }

  List<MucHT> get _hien {
    final ds = _kq?.ds ?? const <MucHT>[];
    final n = _nhomMau;
    return n == null ? ds : ds.where((m) => m.mauHop == n.$1 && m.mauChu == n.$2).toList();
  }

  Future<void> _lam(Future<void> Function() viec, String xong) async {
    try {
      await viec();
      if (mounted) showToast(context, xong);
      setState(_chon.clear);
      await _nap();
    } catch (e) {
      if (mounted) showToast(context, loiGon(e), isError: true);
    }
  }

  Future<void> _phan(List<String> ids) async {
    final dsTho = _kq?.thoIn ?? const <ThoInHT>[];
    final chon = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(title: Text('Phân ${ids.length} tên cho…', style: const TextStyle(fontWeight: FontWeight.w800))),
          for (final t in dsTho)
            ListTile(
              leading: const Icon(Icons.engineering_rounded),
              title: Text(t.hoTen),
              subtitle: Text('Đang làm ${t.dangLam} tên · ${t.hop} hộp'),
              onTap: () => Navigator.pop(ctx, t.id),
            ),
          ListTile(
            leading: const Icon(Icons.person_off_rounded),
            title: const Text('Bỏ phân (chưa phân)'),
            onTap: () => Navigator.pop(ctx, ''),
          ),
        ]),
      ),
    );
    if (chon == null) return;
    await _lam(() => _repo.phanViec(ids, chon.isEmpty ? null : chon), 'Đã phân ${ids.length} tên');
  }

  Future<void> _doiTT(List<String> ids, String tt) =>
      _lam(() => _repo.doiTrangThaiIn(ids, tt), '${ids.length} tên → ${trangThaiInHT[tt]}');

  Future<void> _moMuc(MucHT m) async {
    final duocPhan = _kq?.duocPhan == true;
    final chon = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(
            title: Text(m.soLuong > 1 ? '${m.ten} ×${m.soLuong}' : m.ten, style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: MauHopChu(mauHop: m.mauHop, mauChu: m.mauChu),
          ),
          for (final k in ['cho', 'dangIn', 'xong'])
            if (k != m.trangThaiIn)
              ListTile(
                leading: Icon(Icons.circle, size: 14, color: mauTrangThaiInHT[k]),
                title: Text(trangThaiInHT[k]!),
                onTap: () => Navigator.pop(ctx, k),
              ),
          if (duocPhan)
            ListTile(leading: const Icon(Icons.engineering_rounded), title: const Text('Phân cho thợ'), onTap: () => Navigator.pop(ctx, 'phan')),
          ListTile(
            leading: const Icon(Icons.report_rounded, color: AppColors.danger),
            title: const Text('Ghi lỗi in (in lại)'),
            onTap: () => Navigator.pop(ctx, 'loi'),
          ),
          if (m.dangLoi)
            ListTile(leading: const Icon(Icons.undo_rounded), title: const Text('Huỷ lỗi ghi nhầm'), onTap: () => Navigator.pop(ctx, 'huyLoi')),
          if (m.don != null && ref.read(phienHopTenProvider)?.laThoIn != true)
            ListTile(leading: const Icon(Icons.receipt_long_rounded), title: Text('Mở đơn ${m.don!.maDon}'), onTap: () => Navigator.pop(ctx, 'don')),
        ]),
      ),
    );
    if (chon == null || !mounted) return;
    switch (chon) {
      case 'phan':
        await _phan([m.id]);
      case 'loi':
        if (await ghiLoiIn(context, ref, m)) await _nap();
      case 'huyLoi':
        await _lam(() => _repo.huyLoi(m.id), 'Đã huỷ lỗi');
      case 'don':
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ChiTietDonHTScreen(id: m.don!.id)));
        await _nap();
      default:
        await _doiTT([m.id], chon);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final kq = _kq;
    final laTho = ref.watch(phienHopTenProvider)?.laThoIn == true;
    final ds = _hien;
    final chonHet = ds.isNotEmpty && ds.every((m) => _chon.contains(m.id));
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: _nap,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                    child: TextField(
                      controller: _tim,
                      onChanged: (_) {
                        _hoan?.cancel();
                        _hoan = Timer(const Duration(milliseconds: 450), _nap);
                      },
                      decoration: const InputDecoration(
                        isDense: true,
                        prefixIcon: Icon(Icons.search_rounded),
                        hintText: 'Tìm tên, mã vận đơn, HT-…',
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: Row(children: [
                      for (final e in _locTrangThai.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(e.value + _demTT(kq, e.key)),
                            selected: _tt == e.key,
                            onSelected: (_) {
                              setState(() => _tt = e.key);
                              _nap();
                            },
                          ),
                        ),
                    ]),
                  ),
                ),
                if (!laTho && kq != null)
                  SliverToBoxAdapter(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                      child: Row(children: [
                        for (final (k, nhan) in [('', 'Mọi thợ'), ('toi', 'Của tôi'), ('chua', 'Chưa phân'), ('daPhan', 'Đã phân')])
                          _chipTho(k, nhan),
                        for (final t in kq.thoIn) _chipTho(t.id, '${t.hoTen} (${t.dangLam})'),
                      ]),
                    ),
                  ),
                if (kq != null && kq.nhomMau.isNotEmpty)
                  SliverToBoxAdapter(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
                      child: Row(children: [
                        for (final n in kq.nhomMau.take(30))
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: FilterChip(
                              avatar: MauHopChu(mauHop: n.mauHop, mauChu: n.mauChu, hienTen: false),
                              label: Text('${n.hop} hộp'),
                              selected: _nhomMau == (n.mauHop, n.mauChu),
                              onSelected: (v) => setState(() => _nhomMau = v ? (n.mauHop, n.mauChu) : null),
                            ),
                          ),
                      ]),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(children: [
                      Text('${ds.length} tên · ${ds.fold<int>(0, (s, m) => s + m.soLuong)} hộp',
                          style: const TextStyle(color: AppColors.muted)),
                      const Spacer(),
                      if (ds.isNotEmpty)
                        TextButton(
                          onPressed: () => setState(() => chonHet ? _chon.clear() : _chon.addAll(ds.map((m) => m.id))),
                          child: Text(chonHet ? 'Bỏ chọn' : 'Chọn hết'),
                        ),
                    ]),
                  ),
                ),
                if (_loi != null && kq == null)
                  SliverFillRemaining(child: ErrorView(message: _loi!, onRetry: _nap))
                else if (kq == null)
                  const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
                else if (ds.isEmpty)
                  const SliverFillRemaining(child: EmptyView(icon: Icons.task_alt_rounded, message: 'Không có tên nào cần in.'))
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, AppSize.listBottomInset),
                    sliver: SliverList.separated(
                      itemCount: ds.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (_, i) => _TheViec(
                        muc: ds[i],
                        chon: _chon.contains(ds[i].id),
                        onChon: (v) => setState(() => v ? _chon.add(ds[i].id) : _chon.remove(ds[i].id)),
                        onTap: () => _chon.isNotEmpty
                            ? setState(() => _chon.contains(ds[i].id) ? _chon.remove(ds[i].id) : _chon.add(ds[i].id))
                            : _moMuc(ds[i]),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_dang && kq != null) const LinearProgressIndicator(minHeight: 2),
        if (_chon.isNotEmpty)
          Material(
            color: AppColors.surfaceAlt,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(children: [
                  Text('${_chon.length} đã chọn', style: const TextStyle(fontWeight: FontWeight.w700)),
                  const Spacer(),
                  if (kq?.duocPhan == true)
                    TextButton.icon(onPressed: () => _phan(_chon.toList()), icon: const Icon(Icons.engineering_rounded), label: const Text('Phân')),
                  PopupMenuButton<String>(
                    onSelected: (t) => _doiTT(_chon.toList(), t),
                    itemBuilder: (_) => [
                      for (final k in ['cho', 'dangIn', 'xong']) PopupMenuItem(value: k, child: Text(trangThaiInHT[k]!)),
                    ],
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                      child: Row(children: [Icon(Icons.swap_horiz_rounded), SizedBox(width: 4), Text('Trạng thái')]),
                    ),
                  ),
                  IconButton(onPressed: () => setState(_chon.clear), icon: const Icon(Icons.close_rounded)),
                ]),
              ),
            ),
          ),
      ],
    );
  }

  String _demTT(DsViecHT? kq, String k) {
    if (kq == null) return '';
    int dem(Iterable<String> ks) => ks.fold(0, (s, x) => s + (kq.dem[x]?.$1 ?? 0));
    final n = switch (k) {
      'chuaXong' => dem(['cho', 'dangIn', 'choInLai', 'dangInLai']),
      'loi' => dem(['choInLai', 'dangInLai']),
      'xong' => dem(['xong', 'inLaiXong']),
      'tatCa' => dem(kq.dem.keys),
      _ => dem([k]),
    };
    return n > 0 ? ' · $n' : '';
  }

  Widget _chipTho(String k, String nhan) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(
          label: Text(nhan),
          selected: _tho == k,
          onSelected: (_) {
            setState(() => _tho = k);
            _nap();
          },
        ),
      );
}

class _TheViec extends StatelessWidget {
  const _TheViec({required this.muc, required this.chon, required this.onChon, required this.onTap});

  final MucHT muc;
  final bool chon;
  final ValueChanged<bool> onChon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = muc;
    return SectionCard(
      onTap: onTap,
      borderColor: chon ? mauHopTen : null,
      padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
      child: Row(children: [
        Checkbox(value: chon, onChanged: (v) => onChon(v == true)),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(m.soLuong > 1 ? '${m.ten}  ×${m.soLuong}' : m.ten,
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
              ),
              ChipTrangThaiIn(m.trangThaiIn),
            ]),
            const SizedBox(height: 4),
            MauHopChu(mauHop: m.mauHop, mauChu: m.mauChu),
            const SizedBox(height: 3),
            Wrap(spacing: 10, runSpacing: 2, children: [
              if (m.don != null) Text(m.don!.maDon, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
              if (m.don != null && m.don!.khach.isNotEmpty) Text(m.don!.khach, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
              Text(m.thoIn != null ? '👷 ${m.thoIn}' : 'Chưa phân',
                  style: TextStyle(fontSize: 12.5, color: m.thoIn != null ? null : AppColors.warning)),
              if (m.sanPham != null) Text(m.sanPham!, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
              if (m.yeuCauThem.isNotEmpty) Text('+ ${m.yeuCauThem.join(', ')}', style: const TextStyle(fontSize: 12.5, color: mauHopTen)),
              if (m.kho > 0) StatusChip(label: 'Kho có ${m.kho}', color: AppColors.info, dense: true),
              if (m.soLoi > 0)
                Text('Lỗi ${m.soLoi}${m.loaiLoi != null ? ' · ${loaiLoiHT[m.loaiLoi]}' : ''}',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.danger)),
            ]),
          ]),
        ),
      ]),
    );
  }
}
