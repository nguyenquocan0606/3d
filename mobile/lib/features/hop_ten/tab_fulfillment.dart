import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/scan/hang_cho_quet.dart';
import '../../core/scan/pda_scan.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/hop_ten.dart';
import '../../data/repositories/hop_ten_repository.dart';
import '../scanner/scanner_screen.dart';
import 'chi_tiet_don_ht.dart';
import 'chung_hop_ten.dart';
import 'tem_hop.dart';

/// Tab Fulfillment — kiện theo mã OD trong tháng: hạn đóng hàng, in / kiểm từng hộp, in tem hộp.
class TabFulfillmentHT extends ConsumerStatefulWidget {
  const TabFulfillmentHT({super.key});

  @override
  ConsumerState<TabFulfillmentHT> createState() => _TabFulfillmentHTState();
}

class _TabFulfillmentHTState extends ConsumerState<TabFulfillmentHT> with AutomaticKeepAliveClientMixin {
  late String _thang;
  String _khach = '';
  String _loc = 'chuaDong';
  String _tim = '';
  BaoCaoFulHT? _bc;
  String? _loi;
  bool _dang = false;
  final Set<String> _chon = {};
  final Set<String> _mo = {};

  /// Chế độ PDA: `kiemHang` (chuẩn bị đơn) | `inXong` | `giaoHang` — giống ô "Quét tem hàng" trên web.
  String _cheDoQuet = 'kiemHang';

  HopTenRepository get _repo => ref.read(hopTenRepositoryProvider);

  @override
  bool get wantKeepAlive => true;

  StreamSubscription<ViecQuet>? _sub;
  Timer? _henNap;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _thang = '${n.year}-${n.month.toString().padLeft(2, '0')}';
    _nap();
    // Quét đi qua hàng chờ: có kết quả thì tải lại bảng — gom lại 1,5 giây cho khỏi tải liên tục khi quét nhanh.
    _sub = ref.read(hangChoQuetProvider.notifier).xong.listen((v) {
      if (!v.loai.startsWith('quetTem:')) return;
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
    super.dispose();
  }

  Future<void> _nap() async {
    setState(() {
      _dang = true;
      _loi = null;
    });
    try {
      final bc = await _repo.baoCaoFul(thang: _thang, khachId: _khach);
      if (mounted) setState(() => _bc = bc);
    } catch (e) {
      if (mounted) setState(() => _loi = loiGon(e));
    } finally {
      if (mounted) setState(() => _dang = false);
    }
  }

  void _doiThang(int buoc) {
    final p = _thang.split('-').map(int.parse).toList();
    final d = DateTime(p[0], p[1] + buoc);
    setState(() {
      _thang = '${d.year}-${d.month.toString().padLeft(2, '0')}';
      _chon.clear();
    });
    _nap();
  }

  List<KienFulHT> get _hien {
    final ds = _bc?.ds ?? const <KienFulHT>[];
    final t = _tim.trim().toUpperCase();
    return ds.where((k) {
      if (_loc == 'chuaDong' && k.daDong) return false;
      if (_loc == 'daDong' && !k.daDong) return false;
      if (_loc == 'quaHan' && k.tinhTrang != 'quaHan' && k.tinhTrang != 'sapTre') return false;
      if (t.isEmpty) return true;
      return k.maHien.toUpperCase().contains(t) ||
          k.khach.toUpperCase().contains(t) ||
          k.dsMuc.any((m) => m.ten.toUpperCase().contains(t));
    }).toList()
      ..sort((a, b) => (a.han ?? DateTime(2100)).compareTo(b.han ?? DateTime(2100)));
  }

  String get _tenViec => switch (_cheDoQuet) {
        'giaoHang' => 'giao hàng',
        'inXong' => 'in xong',
        _ => 'chuẩn bị đơn',
      };

  /// Xếp mã vào hàng chờ rồi trả ngay — kết quả hiện ở danh sách ngay dưới nút chọn chế độ.
  Future<String?> _quet(String ma) async {
    final bao = ref.read(hangChoQuetProvider.notifier).them('quetTem:$_cheDoQuet', ma);
    if (bao != null) throw Exception(bao);
    return null;
  }

  Future<void> _moQuet() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ScannerScreen(
        title: 'Quét tem · $_tenViec',
        hint: 'Quét mã vạch trên tem hộp (OD-01) hoặc label OD',
        continuous: true,
        onCode: (m) async {
          await _quet(m);
          return 'Đã xếp $m';
        },
      ),
    ));
  }

  List<HopCanIn> _hopCua(Iterable<KienFulHT> ds) => [
        for (final k in ds)
          for (final m in k.dsMuc)
            HopCanIn(soTem: m.soTem, ten: m.ten, soLuong: m.soLuong, tenSp: m.tenSp, maTem: m.maTem),
      ];

  Future<void> _inTemTheoTen() async {
    final kq = await showModalBottomSheet<List<HopCanIn>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _TimTenInTem(repo: _repo, khachId: _khach),
    );
    if (kq != null && kq.isNotEmpty && mounted) await inTemHop(context, ref, kq);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final bc = _bc;
    final ds = _hien;
    final admin = bc?.laAdmin == true;
    return PdaScanScope(
      enabled: admin,
      showFeedback: false,
      onCode: _quet,
      child: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: _nap,
              child: CustomScrollView(slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 6, 8, 0),
                    child: Row(children: [
                      IconButton(onPressed: () => _doiThang(-1), icon: const Icon(Icons.chevron_left_rounded)),
                      Text('Tháng ${_thang.substring(5)}/${_thang.substring(0, 4)}',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      IconButton(onPressed: () => _doiThang(1), icon: const Icon(Icons.chevron_right_rounded)),
                      const Spacer(),
                      if (admin && bc!.dsKhach.length > 1)
                        DropdownButton<String>(
                          value: _khach,
                          underline: const SizedBox(),
                          items: [
                            const DropdownMenuItem(value: '', child: Text('Mọi khách')),
                            for (final (id, ten) in bc.dsKhach) DropdownMenuItem(value: id, child: Text(ten)),
                          ],
                          onChanged: (v) {
                            setState(() => _khach = v ?? '');
                            _nap();
                          },
                        ),
                    ]),
                  ),
                ),
                if (bc != null) SliverToBoxAdapter(child: _TongHop(bc: bc)),
                if (admin)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: Row(children: [
                        Expanded(
                          child: SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(value: 'kiemHang', label: Text('Chuẩn bị'), icon: Icon(Icons.fact_check_rounded)),
                              ButtonSegment(value: 'inXong', label: Text('In xong'), icon: Icon(Icons.print_rounded)),
                              ButtonSegment(value: 'giaoHang', label: Text('Giao hàng'), icon: Icon(Icons.local_shipping_rounded)),
                            ],
                            selected: {_cheDoQuet},
                            showSelectedIcon: false,
                            onSelectionChanged: (s) => setState(() => _cheDoQuet = s.first),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton.filled(onPressed: _moQuet, icon: const Icon(Icons.qr_code_scanner_rounded)),
                      ]),
                    ),
                  ),
                if (admin)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: DanhSachHangCho(loai: ['quetTem:'], toiDa: 4),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    child: TextField(
                      onChanged: (v) => setState(() => _tim = v),
                      decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.search_rounded), hintText: 'Lọc mã OD, khách, tên…'),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
                    child: Row(children: [
                      for (final (k, nhan) in [('chuaDong', 'Chưa đóng'), ('quaHan', 'Sắp trễ / quá hạn'), ('daDong', 'Đã đóng'), ('tatCa', 'Tất cả')])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(label: Text(nhan), selected: _loc == k, onSelected: (_) => setState(() => _loc = k)),
                        ),
                      if (admin)
                        ActionChip(
                          avatar: const Icon(Icons.label_rounded, size: 16),
                          label: const Text('In tem theo tên'),
                          onPressed: _inTemTheoTen,
                        ),
                    ]),
                  ),
                ),
                if (_loi != null && bc == null)
                  SliverFillRemaining(child: ErrorView(message: _loi!, onRetry: _nap))
                else if (bc == null)
                  const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
                else if (ds.isEmpty)
                  const SliverFillRemaining(child: EmptyView(icon: Icons.inventory_2_rounded, message: 'Không có kiện nào.'))
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, AppSize.listBottomInset),
                    sliver: SliverList.separated(
                      itemCount: ds.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final k = ds[i];
                        return _TheKien(
                          kien: k,
                          admin: admin,
                          mo: _mo.contains(k.id),
                          chon: _chon.contains(k.id),
                          onMo: () => setState(() => _mo.contains(k.id) ? _mo.remove(k.id) : _mo.add(k.id)),
                          onChon: admin ? (v) => setState(() => v ? _chon.add(k.id) : _chon.remove(k.id)) : null,
                          onKiem: (m, v) async {
                            try {
                              await _repo.kiemHang([m.id], v);
                              await _nap();
                            } catch (e) {
                              if (context.mounted) showToast(context, loiGon(e), isError: true);
                            }
                          },
                          onInTem: () => inTemHop(context, ref, _hopCua([k]), moTa: '${k.maHien} · ${k.khach}'),
                          onMoDon: (id) async {
                            await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ChiTietDonHTScreen(id: id)));
                            await _nap();
                          },
                        );
                      },
                    ),
                  ),
              ]),
            ),
          ),
          if (_dang && bc != null) const LinearProgressIndicator(minHeight: 2),
          if (_chon.isNotEmpty)
            Material(
              color: AppColors.surfaceAlt,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: Row(children: [
                    Text('${_chon.length} kiện', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const Spacer(),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: mauHopTen),
                      onPressed: () async {
                        final ok = await inTemHop(context, ref, _hopCua((bc?.ds ?? []).where((k) => _chon.contains(k.id))));
                        if (ok) setState(_chon.clear);
                      },
                      icon: const Icon(Icons.print_rounded),
                      label: const Text('In tem hộp'),
                    ),
                    IconButton(onPressed: () => setState(_chon.clear), icon: const Icon(Icons.close_rounded)),
                  ]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TongHop extends StatelessWidget {
  const _TongHop({required this.bc});

  final BaoCaoFulHT bc;

  @override
  Widget build(BuildContext context) {
    final t = bc.tongHop;
    int so(String k) => (t[k] as num?)?.toInt() ?? 0;
    final tyLe = t['tyLe'] as num?;
    Widget o(String nhan, String gt, Color mau) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            decoration: BoxDecoration(color: mau.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
            child: Column(children: [
              Text(gt, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: mau)),
              Text(nhan, style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
            ]),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(children: [
        Row(children: [
          o('Đơn', '${so('soDon')}', AppColors.indigoLight),
          const SizedBox(width: 6),
          o('Đang chạy', '${so('dangChay') + so('sapTre')}', AppColors.info),
          const SizedBox(width: 6),
          o('Quá hạn', '${so('quaHan')}', AppColors.danger),
          const SizedBox(width: 6),
          o('Đúng hẹn', '${so('dungHen')}', AppColors.success),
          const SizedBox(width: 6),
          o('Trễ', '${so('tre')}', AppColors.warning),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
            child: Text(
              'Tỷ lệ đúng hẹn: ${tyLe == null ? '—' : '${tyLe.toStringAsFixed(1)}%'} · COD ${tienHT(so('tongCod'))}'
              '${bc.codConNo > 0 ? ' · còn nợ ${tienHT(bc.codConNo)}' : ''}',
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
          ),
        ]),
      ]),
    );
  }
}

class _TheKien extends StatelessWidget {
  const _TheKien({
    required this.kien,
    required this.admin,
    required this.mo,
    required this.chon,
    required this.onMo,
    required this.onChon,
    required this.onKiem,
    required this.onInTem,
    required this.onMoDon,
  });

  final KienFulHT kien;
  final bool admin;
  final bool mo;
  final bool chon;
  final VoidCallback onMo;
  final ValueChanged<bool>? onChon;
  final void Function(HopFulHT m, bool v) onKiem;
  final VoidCallback onInTem;
  final void Function(String donId) onMoDon;

  @override
  Widget build(BuildContext context) {
    final k = kien;
    final mau = mauTinhTrangFulHT[k.tinhTrang] ?? AppColors.muted;
    return SectionCard(
      onTap: onMo,
      borderColor: chon ? mauHopTen : null,
      padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (onChon != null) Checkbox(value: chon, onChanged: (v) => onChon!(v == true)) else const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(k.maHien, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                ),
                StatusChip(
                  label: '${tinhTrangFulHT[k.tinhTrang] ?? k.tinhTrang}${k.soNgayTre > 0 ? ' ${k.soNgayTre}n' : ''}',
                  color: mau,
                  dense: true,
                ),
              ]),
              const SizedBox(height: 3),
              Text(
                '${k.khach} · ${k.dsMuc.length} tên / ${k.soHop} hộp · in ${k.soInXong}/${k.dsMuc.length} · kiểm ${k.soKiem}/${k.dsMuc.length}',
                style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
              ),
              Text(
                k.daDong ? 'Đóng ${ngayGioHT(k.dongLuc)}' : 'Hạn ${ngayGioHT(k.han)}',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: k.daDong ? AppColors.success : mau),
              ),
              if (!mo)
                Text(k.dsMuc.map((m) => m.soLuong > 1 ? '${m.ten} ×${m.soLuong}' : m.ten).join(', '),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
            ]),
          ),
        ]),
        if (mo) ...[
          const Divider(height: 14),
          for (final m in k.dsMuc)
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 4),
              child: Row(children: [
                Icon(m.inXong ? Icons.print_rounded : Icons.print_disabled_rounded,
                    size: 18, color: m.inXong ? AppColors.success : (m.chanIn ? AppColors.warning : AppColors.muted)),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(m.soLuong > 1 ? '${m.ten} ×${m.soLuong}' : m.ten, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Row(children: [
                      MauHopChu(mauHop: m.mauHop, mauChu: m.mauChu, hienTen: false),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '${m.maTrenTem}${m.coDa ? ' · đính đá' : ''}${m.kho > 0 ? ' · kho ${m.kho}' : ''}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: AppColors.muted),
                        ),
                      ),
                    ]),
                  ]),
                ),
                if (admin)
                  Checkbox(value: m.kiemHang, onChanged: (v) => onKiem(m, v == true))
                else
                  Icon(m.kiemHang ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                      color: m.kiemHang ? AppColors.success : AppColors.muted),
              ]),
            ),
          Wrap(spacing: 8, children: [
            if (admin)
              TextButton.icon(onPressed: onInTem, icon: const Icon(Icons.print_rounded), label: const Text('In tem hộp')),
            if (admin && k.maOD != null)
              TextButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: k.maOD!));
                  showToast(context, 'Đã chép ${k.maOD}');
                },
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Chép mã OD'),
              ),
            for (final (id, ma) in k.dsDon)
              TextButton(onPressed: () => onMoDon(id), child: Text(ma)),
          ]),
        ],
      ]),
    );
  }
}

/// Tìm hộp theo tên ở mọi tháng (kể cả bản sao lưu Pending) để in lại tem.
class _TimTenInTem extends StatefulWidget {
  const _TimTenInTem({required this.repo, required this.khachId});

  final HopTenRepository repo;
  final String khachId;

  @override
  State<_TimTenInTem> createState() => _TimTenInTemState();
}

class _TimTenInTemState extends State<_TimTenInTem> {
  final _o = TextEditingController();
  List<(KienFulHT, HopFulHT)> _kq = [];
  final Set<String> _chon = {};
  bool _dang = false;
  String? _loi;

  @override
  void dispose() {
    _o.dispose();
    super.dispose();
  }

  Future<void> _tim() async {
    if (_o.text.trim().length < 2) return;
    setState(() {
      _dang = true;
      _loi = null;
    });
    try {
      final bc = await widget.repo.baoCaoFul(ten: _o.text, khachId: widget.khachId);
      setState(() {
        _kq = [for (final k in [...bc.ds, ...bc.saoLuu]) for (final m in k.dsMuc) (k, m)];
        _chon.clear();
      });
    } catch (e) {
      setState(() => _loi = loiGon(e));
    } finally {
      if (mounted) setState(() => _dang = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('In tem theo tên', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          TextField(
            controller: _o,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _tim(),
            decoration: InputDecoration(
              hintText: 'Gõ tên trên hộp (≥ 2 ký tự)',
              suffixIcon: IconButton(onPressed: _tim, icon: const Icon(Icons.search_rounded)),
            ),
          ),
          if (_dang) const LinearProgressIndicator(),
          if (_loi != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_loi!, style: const TextStyle(color: AppColors.danger))),
          Expanded(
            child: ListView(children: [
              for (final (k, m) in _kq)
                CheckboxListTile(
                  value: _chon.contains(m.id),
                  onChanged: (v) => setState(() => v == true ? _chon.add(m.id) : _chon.remove(m.id)),
                  title: Text(m.soLuong > 1 ? '${m.ten} ×${m.soLuong}' : m.ten, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${m.maTrenTem} · ${k.khach} · ${ngayGioHT(k.taoLuc)}${k.tuSaoLuu ? ' · sao lưu' : ''}'),
                ),
            ]),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: mauHopTen, minimumSize: const Size.fromHeight(AppSize.touchTarget)),
            onPressed: _chon.isEmpty
                ? null
                : () => Navigator.pop(context, [
                      for (final (_, m) in _kq)
                        if (_chon.contains(m.id))
                          HopCanIn(soTem: m.soTem, ten: m.ten, soLuong: m.soLuong, tenSp: m.tenSp, maTem: m.maTem),
                    ]),
            icon: const Icon(Icons.print_rounded),
            label: Text('In tem ${_chon.length} hộp'),
          ),
        ]),
      ),
    );
  }
}
