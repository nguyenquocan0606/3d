import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:manage3d/core/auth/phien_hop_ten.dart';
import 'package:manage3d/core/config/app_settings.dart';
import 'package:manage3d/core/scan/pda_scan.dart';
import 'package:manage3d/core/scan/scan_input_mode.dart';
import 'package:manage3d/core/theme/app_theme.dart';
import 'package:manage3d/core/widgets/common.dart';

import '../phien_app.dart';
import 'chung.dart';

/// Cài đặt máy: địa chỉ máy chủ, chế độ quét (PDA / camera) + ô thử máy quét, mã thiết bị.
class CaiDatScreen extends ConsumerStatefulWidget {
  const CaiDatScreen({super.key});

  @override
  ConsumerState<CaiDatScreen> createState() => _CaiDatScreenState();
}

class _CaiDatScreenState extends ConsumerState<CaiDatScreen> {
  late final _url = TextEditingController(text: ref.read(appSettingsProvider).baseUrl);
  late final _ma = TextEditingController(text: ref.read(maThietBiProvider));

  @override
  void dispose() {
    _url.dispose();
    _ma.dispose();
    super.dispose();
  }

  Future<void> _luu() async {
    await ref.read(appSettingsProvider.notifier).update(baseUrl: _url.text);
    if (!mounted) return;
    await luuMaThietBi(ref, _ma.text == maThietBiBuild ? '' : _ma.text);
    await ref.read(phienHopTenProvider.notifier).dangXuat();
    ref.invalidate(phienAppProvider);
    if (mounted) {
      showToast(context, 'Đã lưu, đang vào lại…');
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appSettingsProvider);
    final p = ref.watch(phienHopTenProvider);
    return PdaScanScope(
      // Màn cài đặt cũng nhận mã để thử máy quét (kết quả hiện ở ô thử bên dưới).
      onCode: (m) async => 'Nhận mã: $m',
      child: Scaffold(
        appBar: AppBar(title: const Text('Cài đặt')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Máy chủ', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            TextField(controller: _url, decoration: const InputDecoration(labelText: 'Địa chỉ máy chủ', hintText: 'http://192.168.x.x:3000')),
            TextButton(
              onPressed: () => _url.text = AppSettings.serverAddress,
              child: const Text('Dùng địa chỉ mặc định của xưởng'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _ma,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Mã thiết bị (HOP_TEN_APP_TOKEN)', helperText: 'Để nguyên nếu app đã được build kèm mã'),
            ),
            const SizedBox(height: 10),
            FilledButton(onPressed: _luu, style: FilledButton.styleFrom(backgroundColor: mauChinh), child: const Text('Lưu & vào lại')),
            const Divider(height: 32),
            const Text('Máy quét', style: TextStyle(fontWeight: FontWeight.w800)),
            RadioGroup<ScanInputMode>(
              groupValue: s.scanInputMode,
              onChanged: (v) => ref.read(appSettingsProvider.notifier).setScanInputMode(v!),
              child: Column(children: [
                for (final m in ScanInputMode.values)
                  RadioListTile<ScanInputMode>(value: m, title: Text(m.label), subtitle: Text(m.description)),
              ]),
            ),
            const SizedBox(height: 6),
            ValueListenableBuilder<PdaScanProbe>(
              valueListenable: pdaScanProbe,
              builder: (_, pr, __) => SectionCard(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Thử máy quét: bóp cò vào một mã bất kỳ', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text('Mã cuối: ${pr.lastCode ?? '—'}', style: const TextStyle(fontFamily: 'monospace', fontSize: 16)),
                  if (pr.pending.isNotEmpty)
                    Text('Đang gõ dở: "${pr.pending}" — nếu đứng mãi ở đây, bật hậu tố Enter trong cài đặt máy quét của PDA',
                        style: const TextStyle(color: AppColors.warning, fontSize: 12.5)),
                ]),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'PDA hỗ trợ 2 kiểu: (1) bàn phím — đầu đọc gõ mã + Enter, chạy ở mọi máy; '
              '(2) broadcast — app nghe sẵn Urovo, iData, Chainway, Honeywell, Newland, Sunmi, Seuic, Zebra. '
              'Máy lạ: trong cài đặt máy quét đặt action "click.quocan.fulfillment.SCAN", extra "data".',
              style: TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.4),
            ),
            const Divider(height: 32),
            Text('Đang dùng tài khoản: ${p?.tenHien ?? '—'} (${p?.tenDangNhap ?? ''})', style: const TextStyle(color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}
