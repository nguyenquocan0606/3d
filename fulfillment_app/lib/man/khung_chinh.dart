import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:manage3d/core/theme/app_theme.dart';
import 'package:manage3d/core/widgets/common.dart';
import 'package:manage3d/features/fulfillment/chuan_bi_don_screen.dart';
import 'package:manage3d/features/fulfillment/in_label_screen.dart';
import 'package:manage3d/features/hop_ten/hang_doi_video.dart';
import 'package:manage3d/features/hop_ten/hop_ten_screen.dart';
import 'package:manage3d/features/hop_ten/tab_don.dart';
import 'package:manage3d/features/hop_ten/tab_fulfillment.dart';
import 'package:manage3d/features/hop_ten/tab_phan_viec.dart';

import '../phien_app.dart';
import 'ban_giao.dart';
import 'cai_dat.dart';
import 'chung.dart';
import 'luu_kho.dart';
import 'phieu_xuat_kho.dart';
import 'quet.dart';
import 'san_pham.dart';
import 'tai_khoan.dart';
import 'tao_don.dart';

/// Khung chính: tự vào phiên bằng mã thiết bị rồi hiện 5 tab dưới đáy. Không có màn đăng nhập.
class KhungChinh extends ConsumerWidget {
  const KhungChinh({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phien = ref.watch(phienAppProvider);
    return phien.when(
      data: (_) => const _CacTab(),
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator(color: mauChinh))),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Fulfillment'), actions: [
          IconButton(
            icon: const Icon(Icons.settings_rounded),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CaiDatScreen())),
          ),
        ]),
        body: ErrorView(message: loiGon(e), onRetry: () async => ref.invalidate(phienAppProvider)),
      ),
    );
  }
}

class _CacTab extends ConsumerStatefulWidget {
  const _CacTab();

  @override
  ConsumerState<_CacTab> createState() => _CacTabState();
}

class _CacTabState extends ConsumerState<_CacTab> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    // Video đóng hàng quay dở từ lần trước: gửi tiếp.
    Future.microtask(() => ref.read(hangDoiVideoProvider.notifier).guiTiep());
  }

  static const _ten = ['Quét', 'Đơn hàng', 'Fulfillment', 'Đóng hàng', 'Thêm'];

  @override
  Widget build(BuildContext context) {
    final body = switch (_tab) {
      0 => const QuetScreen(),
      1 => const TabDonHT(),
      2 => const TabFulfillmentHT(),
      3 => const TabDongHangHT(),
      _ => const _MenuThem(),
    };
    return Scaffold(
      appBar: _tab == 0 ? null : AppBar(title: Text(_ten[_tab])),
      body: SafeArea(top: _tab == 0, child: body),
      floatingActionButton: _tab == 1
          ? FloatingActionButton.extended(
              backgroundColor: mauChinh,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tạo đơn'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const TaoDonScreen())),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        indicatorColor: mauChinh.withValues(alpha: .25),
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.qr_code_scanner_rounded), label: 'Quét'),
          NavigationDestination(icon: Icon(Icons.receipt_long_rounded), label: 'Đơn'),
          NavigationDestination(icon: Icon(Icons.timer_rounded), label: 'Fulfillment'),
          NavigationDestination(icon: Icon(Icons.videocam_rounded), label: 'Đóng hàng'),
          NavigationDestination(icon: Icon(Icons.apps_rounded), label: 'Thêm'),
        ],
      ),
    );
  }
}

class _MenuThem extends StatelessWidget {
  const _MenuThem();

  @override
  Widget build(BuildContext context) {
    void mo(String tieuDe, Widget man, {bool coKhung = true}) => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => coKhung ? Scaffold(appBar: AppBar(title: Text(tieuDe)), body: man) : man,
        ));
    final muc = <(IconData, String, String, VoidCallback)>[
      (Icons.fact_check_rounded, 'Chuẩn bị đơn FF', 'Quét tem hộp → đã có hàng, kiện chưa in label thì tự in', () => mo('', const ChuanBiDonScreen(), coKhung: false)),
      (Icons.local_printshop_rounded, 'In label FF', 'Quét tem / mã OD → in label vận chuyển 75×100', () => mo('', const InLabelScreen(), coKhung: false)),
      (Icons.assignment_ind_rounded, 'Phân việc in', 'Chia tên cho thợ, đổi trạng thái in, ghi lỗi', () => mo('Phân việc in', const TabPhanViecHT())),
      (Icons.handshake_rounded, 'Bàn giao', 'Bàn giao theo ngày: lấy hàng / lưu kho từng mã OD', () => mo('Bàn giao', const BanGiaoScreen())),
      (Icons.output_rounded, 'Phiếu xuất kho', 'Chốt hộp đã giao để thanh toán COD', () => mo('Phiếu xuất kho', const PhieuXuatKhoScreen())),
      (Icons.warehouse_rounded, 'Lưu kho', 'Quét cất hộp dư vào kho, dùng cho đơn trùng tên', () => mo('Lưu kho', const LuuKhoScreen())),
      (Icons.sell_rounded, 'Sản phẩm & giá', 'Loại hộp, giá, yêu cầu thêm', () => mo('Sản phẩm & giá', const SanPhamScreen(), coKhung: false)),
      (Icons.group_rounded, 'Tài khoản & quyền', 'Khách, thợ in, quyền từng người', () => mo('Tài khoản & quyền', const TaiKhoanScreen())),
      (Icons.settings_rounded, 'Cài đặt', 'Máy chủ, máy quét PDA, mã thiết bị', () => mo('Cài đặt', const CaiDatScreen(), coKhung: false)),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        for (final m in muc)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SectionCard(
              onTap: m.$4,
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Icon(m.$1, color: mauChinh, size: 28),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(m.$2, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                    const SizedBox(height: 2),
                    Text(m.$3, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
              ]),
            ),
          ),
      ],
    );
  }
}
