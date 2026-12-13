import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/phien_hop_ten.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/hop_ten.dart';
import '../../data/repositories/hop_ten_repository.dart';
import 'chung_hop_ten.dart';
import 'dong_hang_screen.dart';
import 'hang_doi_video.dart';
import 'tab_don.dart';
import 'tab_fulfillment.dart';
import 'tab_phan_viec.dart';
import 'xem_video_ht.dart';

/// Hộp tên (customboxname) trên điện thoại: đơn, phân việc in, fulfillment, đóng hàng quay video.
/// Tab hiện theo vai trò / quyền của tài khoản — giống trang `/hop-ten` của web.
class HopTenScreen extends ConsumerStatefulWidget {
  const HopTenScreen({super.key, this.tabDau});

  /// `don` | `phanViec` | `fulfillment` | `dongHang`.
  final String? tabDau;

  @override
  ConsumerState<HopTenScreen> createState() => _HopTenScreenState();
}

class _HopTenScreenState extends ConsumerState<HopTenScreen> {
  @override
  void initState() {
    super.initState();
    // Nạp lại quyền mỗi lần mở (admin có thể vừa đổi quyền trên web).
    Future.microtask(() => ref.read(phienHopTenProvider.notifier).lamMoi());
    // Video quay dở từ lần trước: gửi tiếp.
    Future.microtask(() => ref.read(hangDoiVideoProvider.notifier).guiTiep());
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(phienHopTenProvider);
    if (p == null) {
      return Scaffold(appBar: AppBar(title: const Text('Hộp tên')), body: const DangNhapHopTenCard());
    }
    final tabs = <(String, String, IconData, Widget)>[
      if (!p.laThoIn) ('don', 'Đơn hàng', Icons.receipt_long_rounded, const TabDonHT()),
      if (p.coQuyen('phanDon') || p.coQuyen('doiTrangThai') || p.laThoIn)
        ('phanViec', 'Phân việc', Icons.assignment_ind_rounded, const TabPhanViecHT()),
      if (p.laAdmin || p.fulfillment) ('fulfillment', 'Fulfillment', Icons.timer_rounded, const TabFulfillmentHT()),
      if (p.laAdmin) ('dongHang', 'Đóng hàng', Icons.videocam_rounded, const TabDongHangHT()),
    ];
    final dau = tabs.indexWhere((t) => t.$1 == widget.tabDau);
    return DefaultTabController(
      key: ValueKey(tabs.map((t) => t.$1).join()),
      length: tabs.length,
      initialIndex: dau < 0 ? 0 : dau,
      child: Scaffold(
        appBar: AppBar(
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Hộp tên'),
            Text(
              '${p.tenHien} · ${p.laAdmin ? 'Quản trị' : p.laThoIn ? 'Thợ in' : 'Khách'}',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ]),
          actions: [
            IconButton(
              tooltip: 'Đăng xuất Hộp tên',
              icon: const Icon(Icons.logout_rounded),
              onPressed: () async {
                if (await confirmAction(context, title: 'Đăng xuất Hộp tên?', message: 'Phải đăng nhập lại để dùng.', confirmLabel: 'Đăng xuất')) {
                  await ref.read(phienHopTenProvider.notifier).dangXuat();
                }
              },
            ),
          ],
          bottom: tabs.length > 1
              ? TabBar(
                  isScrollable: tabs.length > 3,
                  tabAlignment: tabs.length > 3 ? TabAlignment.start : null,
                  indicatorColor: mauHopTen,
                  labelColor: mauHopTen,
                  tabs: [for (final t in tabs) Tab(icon: Icon(t.$3, size: 20), text: t.$2, height: 56)],
                )
              : null,
        ),
        body: tabs.isEmpty
            ? const EmptyView(message: 'Tài khoản này chưa có quyền nào dùng được trên app.')
            : TabBarView(children: [for (final t in tabs) t.$4]),
      ),
    );
  }
}

/// Tab Đóng hàng: nút mở màn quay, hàng đợi video, phiên gần đây kèm video từng phiên.
class TabDongHangHT extends ConsumerStatefulWidget {
  const TabDongHangHT({super.key});

  @override
  ConsumerState<TabDongHangHT> createState() => _TabDongHangHTState();
}

class _TabDongHangHTState extends ConsumerState<TabDongHangHT> with AutomaticKeepAliveClientMixin {
  List<PhienGanDayHT>? _ds;
  String? _loi;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _nap();
  }

  Future<void> _nap() async {
    try {
      final ds = await ref.read(hopTenRepositoryProvider).phienGanDay();
      if (mounted) {
        setState(() {
          _ds = ds;
          _loi = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loi = loiGon(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final hd = ref.watch(hangDoiVideoProvider);
    ref.listen(hangDoiVideoProvider, (truoc, sau) {
      // Một video vừa gửi xong → tải lại danh sách để thấy ngay.
      if ((truoc?.ds.length ?? 0) > sau.ds.length) _nap();
    });
    final ds = _ds;
    return RefreshIndicator(
      onRefresh: _nap,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, AppSize.listBottomInset),
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: mauHopTen, minimumSize: const Size.fromHeight(60)),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const DongHangScreen()));
              _nap();
            },
            icon: const Icon(Icons.videocam_rounded, size: 26),
            label: const Text('Bắt đầu đóng hàng (quay video)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 8),
          const Text(
            'Quét label kiện → app tự quay video, quét / chạm từng tem hộp để tick đủ hàng → Hoàn tất. '
            'Video tự gửi về máy chủ, mất mạng thì giữ lại gửi sau.',
            style: TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.4),
          ),
          if (hd.ds.isNotEmpty) ...[
            const SizedBox(height: 10),
            SectionCard(
              onTap: () => moHangDoiVideo(context),
              padding: const EdgeInsets.all(12),
              borderColor: hd.ds.any((v) => v.loi != null) ? AppColors.danger : null,
              child: Row(children: [
                hd.dangGui
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : const Icon(Icons.cloud_upload_rounded, color: AppColors.warning),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${hd.ds.length} video chưa gửi xong${hd.ds.any((v) => v.loi != null) ? ' · có lỗi, bấm để xem' : ''}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ]),
            ),
          ],
          const SizedBox(height: 16),
          const Text('Phiên đóng hàng gần đây', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (ds == null && _loi != null)
            ErrorView(message: _loi!, onRetry: _nap)
          else if (ds == null)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
          else if (ds.isEmpty)
            const Text('Chưa có phiên nào.', style: TextStyle(color: AppColors.muted))
          else
            for (final ph in ds)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SectionCard(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(ph.ma, style: const TextStyle(fontWeight: FontWeight.w800))),
                      StatusChip(
                        label: ph.trangThai == 'xong' ? 'Xong' : ph.trangThai == 'huy' ? 'Dừng' : 'Đang đóng',
                        color: ph.trangThai == 'xong'
                            ? AppColors.success
                            : ph.trangThai == 'huy'
                                ? AppColors.warning
                                : AppColors.info,
                        dense: true,
                      ),
                    ]),
                    Text('${ph.khach} · ${maDonHT(ph.soDon)} · ${ngayGioHT(ph.batDauLuc)} · ${ph.nguoiDong}',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                    if (ph.ghiChu != null) Text(ph.ghiChu!, style: const TextStyle(fontSize: 12.5)),
                    if (ph.video.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text('Chưa có video', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                      )
                    else
                      for (final v in ph.video) DongVideoHT(video: v, onXoa: _nap),
                  ]),
                ),
              ),
        ],
      ),
    );
  }
}
