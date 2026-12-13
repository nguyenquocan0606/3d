import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/scan/hang_cho_quet.dart';
import '../../core/scan/pda_scan.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/hop_ten.dart';
import '../../data/repositories/hop_ten_repository.dart';
import '../scanner/scanner_screen.dart';
import 'chung_hop_ten.dart';
import 'hang_doi_video.dart';
import 'tem_hop.dart';

/// Đóng hàng có quay video bằng điện thoại — bản di động của trang `/dong-hang` trên web.
///
/// Luồng một kiện:
///  1. Quét **label** (mã OD / HT-…) bằng camera, máy PDA hoặc gõ tay → server mở phiên đóng hàng.
///  2. App tự bắt đầu quay video (camera sau, có tiếng). Trong lúc quay, quét **tem hộp** bằng PDA hoặc
///     chạm vào từng hộp trong danh sách để tick — tem của kiện khác báo đỏ "bỏ nhầm".
///  3. Bấm **Hoàn tất** (hoặc PDA quét lại label) → dừng quay, chốt phiên; video vào hàng đợi gửi về
///     máy chủ (gắn với phiên + mã OD, xem lại được ở web và ở app).
class DongHangScreen extends ConsumerStatefulWidget {
  const DongHangScreen({super.key});

  @override
  ConsumerState<DongHangScreen> createState() => _DongHangScreenState();
}

class _DongHangScreenState extends ConsumerState<DongHangScreen> with WidgetsBindingObserver {
  CameraController? _cam;
  List<CameraDescription> _dsCam = const [];
  int _chiSoCam = 0;
  String? _loiCam;
  bool _dangMoCam = false;

  MoPhienHT? _kien;
  PhienDongHangHT? _phien;
  bool _dangQuay = false;
  DateTime? _batDau;
  Timer? _dongHo;
  bool _dangXuLy = false;
  final _o = TextEditingController();

  /// Mã vừa quét + màu báo (xanh khớp / đỏ sai / vàng trùng).
  (String, Color)? _bao;
  Timer? _tatBao;

  HopTenRepository get _repo => ref.read(hopTenRepositoryProvider);

  /// Hộp đã tick trên máy nhưng server chưa xác nhận (đang nằm trong hàng chờ).
  final Set<String> _tickCho = {};
  StreamSubscription<ViecQuet>? _sub;

  static const _gioiHan = Duration(minutes: 30);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WakelockPlus.enable();
    _moCam();
    _sub = ref.read(hangChoQuetProvider.notifier).xong.listen(_coKetQua);
  }

  /// Server trả lời một tem đã xếp hàng: khớp thì thôi (đã tick trước), sai kiện / mã lạ thì báo to.
  void _coKetQua(ViecQuet v) {
    if (v.loai != 'dongHang' || !mounted) return;
    final ph = _phien;
    if (ph == null || v.thamSo['phienId'] != ph.id) return;
    final mucId = v.thamSo['mucId'];
    if (mucId is String) _tickCho.remove(mucId);
    if (v.trangThai == TrangThaiViec.loi || (v.duLieu?['loai'] != 'khop' && v.duLieu?['loai'] != 'trung')) {
      if (mucId is String) setState(() => _phien = _datTick(ph, mucId, false));
      _baoNhanh(v.thongBao ?? v.ma, v.trangThai == TrangThaiViec.loi ? AppColors.danger : AppColors.warning);
    }
  }

  PhienDongHangHT _datTick(PhienDongHangHT ph, String mucId, bool daQuet) => PhienDongHangHT(
        id: ph.id,
        trangThai: ph.trangThai,
        maBatDau: ph.maBatDau,
        maVanDon: ph.maVanDon,
        batDauLuc: ph.batDauLuc,
        muc: [
          for (final m in ph.muc)
            m.id == mucId
                ? HopPhienHT(
                    id: m.id,
                    ten: m.ten,
                    soLuong: m.soLuong,
                    maTem: m.maTem,
                    mauHop: m.mauHop,
                    mauChu: m.mauChu,
                    tenSp: m.tenSp,
                    ngan: m.ngan,
                    yeuCau: m.yeuCau,
                    daQuet: daQuet,
                  )
                : m,
        ],
      );

  String _chuan(String s) => s.replaceAll(RegExp(r'[\s-]+'), '').toUpperCase();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    WakelockPlus.disable();
    _dongHo?.cancel();
    _tatBao?.cancel();
    _sub?.cancel();
    _o.dispose();
    _cam?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      // Bị gọi điện / tắt màn hình giữa chừng: giữ được đoạn đã quay, phiên chốt "dừng".
      if (_dangQuay && state == AppLifecycleState.paused) unawaited(_dung(huy: true, lyDo: 'App bị chuyển nền giữa chừng'));
      if (!_dangQuay && state == AppLifecycleState.paused) {
        _cam?.dispose();
        _cam = null;
      }
    } else if (state == AppLifecycleState.resumed && _cam == null && mounted) {
      _moCam();
    }
  }

  Future<void> _moCam() async {
    if (_dangMoCam) return;
    _dangMoCam = true;
    try {
      if (_dsCam.isEmpty) {
        _dsCam = await availableCameras();
        final sau = _dsCam.indexWhere((c) => c.lensDirection == CameraLensDirection.back);
        _chiSoCam = sau < 0 ? 0 : sau;
      }
      if (_dsCam.isEmpty) throw Exception('Máy không có camera');
      final c = CameraController(_dsCam[_chiSoCam], ResolutionPreset.high, enableAudio: true);
      await c.initialize();
      try {
        await c.prepareForVideoRecording();
      } catch (_) {}
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _cam = c;
        _loiCam = null;
      });
    } on CameraException catch (e) {
      if (mounted) {
        setState(() => _loiCam = e.code == 'CameraAccessDenied' || e.code == 'AudioAccessDenied'
            ? 'Chưa cho phép camera / micro. Vào Cài đặt của máy → app → bật Camera và Micro.'
            : 'Không mở được camera: ${e.description ?? e.code}');
      }
    } catch (e) {
      if (mounted) setState(() => _loiCam = loiGon(e));
    } finally {
      _dangMoCam = false;
    }
  }

  Future<void> _doiCam() async {
    if (_dangQuay || _dsCam.length < 2) return;
    final cu = _cam;
    setState(() {
      _cam = null;
      _chiSoCam = (_chiSoCam + 1) % _dsCam.length;
    });
    await cu?.dispose();
    await _moCam();
  }

  void _baoNhanh(String chu, Color mau) {
    _tatBao?.cancel();
    setState(() => _bao = (chu, mau));
    _tatBao = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _bao = null);
    });
  }

  // ── Bắt đầu kiện ──

  Future<void> _quetLabelBangCamera() async {
    final cu = _cam;
    setState(() => _cam = null);
    await cu?.dispose();
    if (!mounted) return;
    final ma = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const ScannerScreen(title: 'Quét label kiện', hint: 'Quét mã vạch / QR mã OD trên label')),
    );
    await _moCam();
    if (ma != null && ma.trim().isNotEmpty) await _batDauKien(ma);
  }

  Future<void> _batDauKien(String ma) async {
    if (_dangXuLy || _kien != null) return;
    final cam = _cam;
    if (cam == null || !cam.value.isInitialized) {
      showToast(context, _loiCam ?? 'Camera chưa sẵn sàng', isError: true);
      return;
    }
    setState(() => _dangXuLy = true);
    try {
      final kien = await _repo.moPhien(ma);
      await cam.startVideoRecording();
      HapticFeedback.heavyImpact();
      if (!mounted) return;
      setState(() {
        _kien = kien;
        _phien = kien.phien;
        _dangQuay = true;
        _batDau = DateTime.now();
        _o.clear();
      });
      _dongHo = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {});
        final bd = _batDau;
        if (bd != null && DateTime.now().difference(bd) >= _gioiHan) {
          unawaited(_dung(huy: true, lyDo: 'Quay quá ${_gioiHan.inMinutes} phút'));
        }
      });
    } catch (e) {
      if (mounted) _baoNhanh(loiGon(e), AppColors.danger);
      HapticFeedback.vibrate();
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  // ── Trong lúc đóng ──

  /// Mã từ PDA / ô nhập: chưa có kiện → bắt đầu; đang đóng → tick tem, quét lại label = hoàn tất.
  Future<String?> _nhanMa(String ma) async {
    final m = ma.trim();
    if (m.isEmpty) return null;
    if (_kien == null) {
      await _batDauKien(m);
      return null;
    }
    final ph = _phien!;
    final chuan = m.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    if (chuan == ph.maBatDau || chuan == ph.maVanDon) {
      await _hoanTat();
      return null;
    }
    await _tick(m);
    return null;
  }

  /// Tick tem: khớp một hộp của kiện → tick ngay trên máy, gửi server qua hàng chờ (không đứng đợi).
  /// Mã không khớp hộp nào thì vẫn gửi — server trả "sai kiện" / "mã lạ" sẽ báo đỏ khi có kết quả.
  Future<void> _tick(String ma) async {
    final ph = _phien;
    if (ph == null) return;
    final c = _chuan(ma);
    final khop = ph.muc.where((m) => _chuan(m.maTem) == c).firstOrNull;
    if (khop != null && khop.daQuet) {
      _baoNhanh('${khop.ten} đã quét rồi', AppColors.warning);
      return;
    }
    ref.read(hangChoQuetProvider.notifier).them('dongHang', ma, thamSo: {'phienId': ph.id, if (khop != null) 'mucId': khop.id});
    if (khop == null) {
      _baoNhanh('Đang kiểm mã $ma…', AppColors.info);
      return;
    }
    _tickCho.add(khop.id);
    final p2 = _datTick(ph, khop.id, true);
    setState(() => _phien = p2);
    HapticFeedback.mediumImpact();
    _baoNhanh('✔ ${khop.ten} (${p2.soDaQuet}/${p2.muc.length})${p2.du ? ' — ĐỦ HÀNG' : ''}', AppColors.success);
  }

  Future<void> _nhapTay() async {
    final o = TextEditingController();
    final ma = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nhập mã tem'),
        content: TextField(
          controller: o,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(ctx, o.text), child: const Text('Gửi')),
        ],
      ),
    );
    if (ma != null) await _nhanMa(ma);
  }

  Future<void> _hoanTat() async {
    final ph = _phien;
    if (ph == null || _dangXuLy) return;
    final thieu = ph.muc.where((m) => !m.daQuet).toList();
    if (thieu.isNotEmpty) {
      final ok = await confirmAction(
        context,
        title: 'Còn thiếu ${thieu.length}/${ph.muc.length} hộp',
        message: 'Chưa quét: ${thieu.map((m) => m.ten).join(', ')}.\n\nVẫn kết thúc kiện này?',
        confirmLabel: 'Kết thúc',
      );
      if (!ok) return;
    }
    await _dung();
  }

  Future<void> _huy() async {
    final ok = await confirmAction(
      context,
      title: 'Dừng không hoàn tất?',
      message: 'Phiên đóng hàng ghi là "dừng". Video đã quay vẫn được gửi lên máy chủ để làm bằng chứng.',
      confirmLabel: 'Dừng',
    );
    if (ok) await _dung(huy: true, lyDo: 'Bấm dừng trên điện thoại');
  }

  Future<void> _dung({bool huy = false, String? lyDo}) async {
    final kien = _kien;
    final ph = _phien;
    final cam = _cam;
    if (kien == null || ph == null || !_dangQuay) return;
    setState(() {
      _dangXuLy = true;
      _dangQuay = false;
    });
    _dongHo?.cancel();
    final soGiay = _batDau == null ? 0 : DateTime.now().difference(_batDau!).inSeconds;
    XFile? file;
    try {
      if (cam != null && cam.value.isRecordingVideo) file = await cam.stopVideoRecording();
    } catch (e) {
      if (mounted) showToast(context, 'Không lưu được video: ${loiGon(e)}', isError: true);
    }
    final quay = file;
    if (quay != null) {
      final file = quay;
      try {
        final thuMuc = Directory(p.join((await getApplicationDocumentsDirectory()).path, 'dong_hang'));
        await thuMuc.create(recursive: true);
        final dich = p.join(thuMuc.path, '${const Uuid().v4()}${p.extension(file.path).isEmpty ? '.mp4' : p.extension(file.path)}');
        try {
          await File(file.path).rename(dich);
        } catch (_) {
          await File(file.path).copy(dich);
          await File(file.path).delete().catchError((_) => File(file.path));
        }
        await ref.read(hangDoiVideoProvider.notifier).them(VideoCho(
              id: const Uuid().v4(),
              duongDan: dich,
              donId: kien.donId,
              nhan: '${ph.maHien} · ${kien.khach}',
              soGiay: soGiay,
              taoLuc: DateTime.now(),
              maVanDon: ph.maVanDon,
              phienId: ph.id,
            ));
      } catch (e) {
        if (mounted) showToast(context, 'Lỗi lưu video vào hàng đợi: ${loiGon(e)}', isError: true);
      }
    }
    // Tem đã tick trên máy nhưng còn trong hàng chờ → gửi hết trước khi chốt phiên.
    await ref.read(hangChoQuetProvider.notifier).choXong(loc: (v) => v.loai == 'dongHang' && v.thamSo['phienId'] == ph.id);
    String cau;
    Color mau;
    try {
      if (huy) {
        await _repo.ketThucPhien(ph.id, huy: true, lyDo: lyDo);
        cau = 'Đã dừng ${ph.maHien} — video đang gửi về máy chủ';
        mau = AppColors.warning;
      } else {
        final (_, thieu) = await _repo.ketThucPhien(ph.id, ma: ph.maBatDau);
        cau = thieu.isEmpty
            ? '✔ Đóng xong ${ph.maHien} — đủ ${ph.muc.length} hộp'
            : 'Đóng xong ${ph.maHien} — THIẾU ${thieu.length}: ${thieu.join(', ')}';
        mau = thieu.isEmpty ? AppColors.success : AppColors.warning;
        HapticFeedback.heavyImpact();
      }
    } catch (e) {
      cau = 'Video đã lưu, nhưng chốt phiên lỗi: ${loiGon(e)}';
      mau = AppColors.danger;
    }
    if (!mounted) return;
    setState(() {
      _kien = null;
      _phien = null;
      _batDau = null;
      _dangXuLy = false;
    });
    _baoNhanh(cau, mau);
    try {
      await _cam?.prepareForVideoRecording();
    } catch (_) {}
  }

  Future<void> _inTemKien() async {
    final ph = _phien;
    if (ph == null) return;
    // Mã tem `<OD>-NN` → không có số tem trong phiên; dùng thứ tự danh sách để sắp.
    await inTemHop(context, ref, [
      for (final (i, m) in ph.muc.indexed)
        HopCanIn(soTem: i, ten: m.ten, soLuong: m.soLuong, tenSp: m.tenSp, maTem: m.maTem),
    ]);
  }

  // ── Giao diện ──

  @override
  Widget build(BuildContext context) {
    final cam = _cam;
    final hangDoi = ref.watch(hangDoiVideoProvider);
    return PopScope(
      canPop: !_dangQuay,
      onPopInvokedWithResult: (daPop, _) {
        if (!daPop) showToast(context, 'Đang quay — bấm Hoàn tất hoặc Dừng trước khi thoát', isError: true);
      },
      child: PdaScanScope(
        onCode: _nhanMa,
        showFeedback: false,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              if (cam != null && cam.value.isInitialized)
                Center(child: CameraPreview(cam))
              else
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: _loiCam != null
                        ? Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(_loiCam!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                            const SizedBox(height: 12),
                            OutlinedButton(onPressed: _moCam, child: const Text('Thử lại')),
                          ])
                        : const CircularProgressIndicator(),
                  ),
                ),
              SafeArea(
                child: Column(children: [
                  _thanhTren(hangDoi),
                  if (_bao != null) _oBao(_bao!),
                  const Spacer(),
                  if (_kien == null) _bangBatDau() else _bangDangDong(),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _thanhTren(TrangThaiHangDoi hd) {
    final bd = _batDau;
    final giay = bd == null ? 0 : DateTime.now().difference(bd).inSeconds;
    final dangGui = hd.ds.where((v) => v.id == hd.dangGuiId).firstOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
      child: Row(children: [
        IconButton(
          color: Colors.white,
          onPressed: _dangQuay ? null : () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.close_rounded),
        ),
        if (_dangQuay)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(999)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.fiber_manual_record_rounded, size: 12, color: Colors.white),
              const SizedBox(width: 4),
              Text('${giay ~/ 60}:${(giay % 60).toString().padLeft(2, '0')}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            ]),
          )
        else
          const Text('Đóng hàng', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
        const Spacer(),
        if (hd.ds.isNotEmpty)
          ActionChip(
            avatar: hd.dangGui
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.cloud_upload_rounded, size: 16),
            label: Text(dangGui != null && dangGui.tongDoan > 0
                ? '${hd.ds.length} video · ${(dangGui.doanDaGui * 100 / dangGui.tongDoan).round()}%'
                : '${hd.ds.length} video chờ gửi'),
            onPressed: () => moHangDoiVideo(context),
          ),
        if (!_dangQuay && _dsCam.length > 1)
          IconButton(color: Colors.white, onPressed: _doiCam, icon: const Icon(Icons.cameraswitch_rounded)),
      ]),
    );
  }

  Widget _oBao((String, Color) b) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: b.$2.withValues(alpha: 0.92), borderRadius: BorderRadius.circular(14)),
        child: Text(b.$1, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
      );

  Widget _bangBatDau() => Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Quét label của kiện để bắt đầu quay',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 4),
          const Text('Camera / máy PDA / gõ mã OD hoặc HT-…',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, fontSize: 12.5)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _o,
                style: const TextStyle(color: Colors.white),
                textCapitalization: TextCapitalization.characters,
                onSubmitted: _batDauKien,
                decoration: const InputDecoration(isDense: true, hintText: 'Mã OD / HT-…'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: _dangXuLy ? null : () => _batDauKien(_o.text),
              icon: const Icon(Icons.play_arrow_rounded),
            ),
          ]),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _dangXuLy ? null : _quetLabelBangCamera,
            style: FilledButton.styleFrom(backgroundColor: mauHopTen, minimumSize: const Size.fromHeight(52)),
            icon: _dangXuLy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.qr_code_scanner_rounded),
            label: const Text('Quét label bằng camera'),
          ),
        ]),
      );

  Widget _bangDangDong() {
    final kien = _kien!;
    final ph = _phien!;
    return Container(
      margin: const EdgeInsets.all(10),
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.48),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.72), borderRadius: BorderRadius.circular(18)),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 4),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ph.maHien, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                Text('${kien.khach} · ${kien.maDon}', style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
              ]),
            ),
            Text('${ph.soDaQuet}/${ph.muc.length}',
                style: TextStyle(color: ph.du ? AppColors.success : Colors.white, fontWeight: FontWeight.w900, fontSize: 22)),
            IconButton(color: Colors.white70, tooltip: 'In tem kiện', onPressed: _inTemKien, icon: const Icon(Icons.print_rounded)),
            IconButton(color: Colors.white70, tooltip: 'Nhập mã', onPressed: _nhapTay, icon: const Icon(Icons.keyboard_rounded)),
          ]),
        ),
        if (kien.ghiChu != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text('Ghi chú: ${kien.ghiChu}', style: const TextStyle(color: AppColors.warning, fontSize: 12.5)),
          ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            children: [
              for (final m in ph.muc)
                ListTile(
                  dense: true,
                  onTap: m.daQuet ? null : () => _tick(m.maTem),
                  leading: Icon(
                    m.daQuet ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    color: m.daQuet ? AppColors.success : Colors.white54,
                  ),
                  title: Text(m.soLuong > 1 ? '${m.ten}  ×${m.soLuong}' : m.ten,
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15, decoration: m.daQuet ? TextDecoration.lineThrough : null)),
                  subtitle: Row(children: [
                    MauHopChu(mauHop: m.mauHop, mauChu: m.mauChu, hienTen: false),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        [m.maTem, if (m.tenSp != null) m.tenSp!, 'ngăn ${m.ngan}', ...m.yeuCau].join(' · '),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white60, fontSize: 12),
                      ),
                    ),
                  ]),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
          child: Row(children: [
            OutlinedButton.icon(
              onPressed: _dangXuLy ? null : _huy,
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white70, minimumSize: const Size(0, 52)),
              icon: const Icon(Icons.stop_rounded),
              label: const Text('Dừng'),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: _dangXuLy ? null : _hoanTat,
                style: FilledButton.styleFrom(
                  backgroundColor: ph.du ? AppColors.success : mauHopTen,
                  minimumSize: const Size.fromHeight(52),
                ),
                icon: _dangXuLy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.check_rounded),
                label: Text(ph.du ? 'Hoàn tất — đủ hàng' : 'Hoàn tất'),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Bảng hàng đợi video chờ gửi: tiến độ, lỗi, gửi lại, bỏ.
Future<void> moHangDoiVideo(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => const _HangDoiSheet(),
    );

class _HangDoiSheet extends ConsumerWidget {
  const _HangDoiSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hd = ref.watch(hangDoiVideoProvider);
    final n = ref.read(hangDoiVideoProvider.notifier);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Text('Video chờ gửi (${hd.ds.length})', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const Spacer(),
            if (!hd.dangGui && hd.ds.isNotEmpty)
              TextButton.icon(onPressed: n.guiTiep, icon: const Icon(Icons.refresh_rounded), label: const Text('Gửi lại')),
          ]),
          if (hd.ds.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Mọi video đã gửi về máy chủ.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
            ),
          for (final v in hd.ds)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: hd.dangGuiId == v.id
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : Icon(v.loi != null ? Icons.error_rounded : Icons.schedule_rounded,
                      color: v.loi != null ? AppColors.danger : AppColors.muted),
              title: Text(v.nhan, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                [
                  ngayGioHT(v.taoLuc),
                  '${v.soGiay ~/ 60}:${(v.soGiay % 60).toString().padLeft(2, '0')}',
                  if (v.tongDoan > 0) 'đã gửi ${v.doanDaGui}/${v.tongDoan} đoạn',
                  if (v.loi != null) v.loi!,
                ].join(' · '),
                style: TextStyle(color: v.loi != null ? AppColors.danger : null),
              ),
              trailing: hd.dangGuiId == v.id
                  ? null
                  : IconButton(
                      tooltip: 'Bỏ video này',
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () async {
                        if (await confirmAction(context,
                            title: 'Bỏ video chưa gửi?', message: 'File trên điện thoại bị xoá, máy chủ sẽ không có video này.')) {
                          await n.boQua(v.id);
                        }
                      },
                    ),
            ),
        ]),
      ),
    );
  }
}
