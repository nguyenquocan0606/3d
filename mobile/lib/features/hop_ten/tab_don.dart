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

/// Tab Đơn hàng — danh sách đơn hộp tên, lọc trạng thái / thanh toán / tìm.
class TabDonHT extends ConsumerStatefulWidget {
  const TabDonHT({super.key});

  @override
  ConsumerState<TabDonHT> createState() => _TabDonHTState();
}

class _TabDonHTState extends ConsumerState<TabDonHT> with AutomaticKeepAliveClientMixin {
  final _tim = TextEditingController();
  Timer? _hoan;
  String _trangThai = '';
  String _thanhToan = 'chua';
  bool _dang = false;
  String? _loi;
  DsDonHT? _kq;
  final List<DonHT> _ds = [];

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

  Future<void> _nap({bool them = false}) async {
    setState(() {
      _dang = true;
      _loi = null;
    });
    try {
      final kq = await ref.read(hopTenRepositoryProvider).danhSachDon(
            trangThai: _trangThai,
            tim: _tim.text,
            thanhToan: _thanhToan,
            trang: them ? (_kq?.trang ?? 0) + 1 : 1,
          );
      if (!mounted) return;
      setState(() {
        _kq = kq;
        if (!them) _ds.clear();
        _ds.addAll(kq.ds);
      });
    } catch (e) {
      if (mounted) setState(() => _loi = loiGon(e));
    } finally {
      if (mounted) setState(() => _dang = false);
    }
  }

  void _doiTim(String _) {
    _hoan?.cancel();
    _hoan = Timer(const Duration(milliseconds: 450), _nap);
  }

  Future<void> _mo(DonHT d) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ChiTietDonHTScreen(id: d.id)));
    if (mounted) unawaited(_nap());
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final kq = _kq;
    final khach = ref.watch(phienHopTenProvider)?.vaiTro == 'khach';
    final tongDem = kq?.dem.values.fold<int>(0, (s, v) => s + v) ?? 0;
    return RefreshIndicator(
      onRefresh: _nap,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: TextField(
                controller: _tim,
                onChanged: _doiTim,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _nap(),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search_rounded),
                  hintText: khach ? 'Tìm tên, mã vận đơn, HT-…' : 'Tìm tên, khách, mã vận đơn, HT-…',
                  suffixIcon: _tim.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear_rounded),
                          onPressed: () {
                            _tim.clear();
                            _nap();
                          },
                        ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  _chip('Tất cả', '', tongDem),
                  for (final e in trangThaiDonHT.entries) _chip(e.value, e.key, kq?.dem[e.key] ?? 0),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'chua', label: Text('Chưa TT')),
                  ButtonSegment(value: 'da', label: Text('Đã TT')),
                  ButtonSegment(value: 'tatCa', label: Text('Tất cả')),
                ],
                selected: {_thanhToan},
                showSelectedIcon: false,
                onSelectionChanged: (s) {
                  setState(() => _thanhToan = s.first);
                  _nap();
                },
              ),
            ),
          ),
          if (_loi != null && _ds.isEmpty)
            SliverFillRemaining(child: ErrorView(message: _loi!, onRetry: _nap))
          else if (_ds.isEmpty && _dang)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
          else if (_ds.isEmpty)
            const SliverFillRemaining(
              child: EmptyView(icon: Icons.inbox_rounded, message: 'Không có đơn nào — thử đổi bộ lọc.'),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              sliver: SliverList.separated(
                itemCount: _ds.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) => _TheDon(don: _ds[i], onTap: () => _mo(_ds[i])),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, AppSize.listBottomInset),
                child: kq != null && _ds.length < kq.tong
                    ? OutlinedButton(
                        onPressed: _dang ? null : () => _nap(them: true),
                        child: Text(_dang ? 'Đang tải…' : 'Xem thêm (${_ds.length}/${kq.tong})'),
                      )
                    : Text('${_ds.length} đơn', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _chip(String nhan, String k, int dem) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(
          label: Text('$nhan${dem > 0 ? ' · $dem' : ''}'),
          selected: _trangThai == k,
          onSelected: (_) {
            setState(() => _trangThai = k);
            _nap();
          },
        ),
      );
}

class _TheDon extends StatelessWidget {
  const _TheDon({required this.don, required this.onTap});

  final DonHT don;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ma = don.dsMaVanDon;
    return SectionCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(don.maDon, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(don.khach,
                    overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
              ),
              ChipTrangThaiDon(don.trangThai),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            don.muc.map((m) => m.soLuong > 1 ? '${m.ten} ×${m.soLuong}' : m.ten).join(', '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('${don.muc.length} tên · ${don.soHop} hộp', style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
              Text('In ${don.soInXong}/${don.muc.length}',
                  style: TextStyle(
                      fontSize: 12.5,
                      color: don.soInXong == don.muc.length ? AppColors.success : AppColors.muted,
                      fontWeight: FontWeight.w600)),
              if (don.daThanhToan)
                const StatusChip(label: 'Đã TT', color: AppColors.success, dense: true)
              else if (don.tongTien != null)
                Text(tienHT(don.tongTien), style: const TextStyle(fontSize: 12.5, color: AppColors.warning)),
              if (don.trangThaiPhu != null)
                StatusChip(label: 'Phụ: ${trangThaiPhuHT[don.trangThaiPhu] ?? ''}', color: AppColors.info, dense: true),
              if (don.muc.any((m) => m.dangLoi))
                const StatusChip(label: 'Có lỗi in', color: AppColors.danger, dense: true),
              if (ma.isNotEmpty)
                Text('📦 ${ma.join(', ')}', style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
              Text(ngayGioHT(don.createdAt), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            ],
          ),
        ],
      ),
    );
  }
}
