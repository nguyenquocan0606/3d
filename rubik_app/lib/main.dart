import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

/// Trang học / giải Rubik trên web. App chỉ là vỏ: mọi tính năng (camera nhận diện, lời giải, khối 3D)
/// nằm ở trang `/rubik` nên sửa web là app có luôn. Đổi địa chỉ khi build: `--dart-define=RUBIK_URL=...`.
const kDiaChi = String.fromEnvironment(
  'RUBIK_URL',
  defaultValue: 'https://manage.mochilab3d.com/rubik?tab=giai',
);

const kNen = Color(0xFF070A14);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: kNen,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: kNen,
  ));
  runApp(const AppRubik());
}

class AppRubik extends StatelessWidget {
  const AppRubik({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rubik',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: kNen,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFD946EF), brightness: Brightness.dark),
      ),
      home: const ManWeb(),
    );
  }
}

class ManWeb extends StatefulWidget {
  const ManWeb({super.key});

  @override
  State<ManWeb> createState() => _ManWebState();
}

class _ManWebState extends State<ManWeb> {
  late final WebViewController _web;
  int _tienDo = 0;
  String? _loi;

  @override
  void initState() {
    super.initState();
    // iOS: video camera phải phát ngay trong trang (không bật toàn màn hình), không cần chạm.
    final thamSo = WebViewPlatform.instance is WebKitWebViewPlatform
        ? WebKitWebViewControllerCreationParams(
            allowsInlineMediaPlayback: true,
            mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
          )
        : const PlatformWebViewControllerCreationParams();
    _web = WebViewController.fromPlatformCreationParams(thamSo, onPermissionRequest: _xinQuyen)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(kNen)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) => setState(() => _tienDo = p),
        onPageStarted: (_) => setState(() => _loi = null),
        onWebResourceError: (e) {
          if (e.isForMainFrame ?? true) setState(() => _loi = e.description);
        },
      ));
    final nen = _web.platform;
    if (nen is AndroidWebViewController) {
      // Video camera trong trang tự phát, không cần chạm.
      nen.setMediaPlaybackRequiresUserGesture(false);
    }
    _web.loadRequest(Uri.parse(kDiaChi));
    // Android: xin quyền camera sớm để lúc trang mở camera không phải hỏi giữa chừng.
    // iOS: WebKit tự hiện hộp hỏi quyền (chữ lấy từ NSCameraUsageDescription trong Info.plist).
    if (Platform.isAndroid) Permission.camera.request();
  }

  /// Trang web xin camera (getUserMedia) → xin quyền Android rồi cho phép.
  Future<void> _xinQuyen(WebViewPermissionRequest yeuCau) async {
    final canCamera = yeuCau.types.contains(WebViewPermissionResourceType.camera);
    if (!canCamera) {
      await yeuCau.deny();
      return;
    }
    if (!Platform.isAndroid) {
      // iOS: cho trang dùng camera, hệ điều hành tự hỏi người dùng lần đầu.
      await yeuCau.grant();
      return;
    }
    final trangThai = await Permission.camera.request();
    if (trangThai.isGranted) {
      await yeuCau.grant();
    } else {
      await yeuCau.deny();
      if (trangThai.isPermanentlyDenied && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Chưa cho phép camera — mở Cài đặt để bật.'),
          action: SnackBarAction(label: 'Cài đặt', onPressed: openAppSettings),
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (daPop, _) async {
        if (daPop) return;
        if (await _web.canGoBack()) {
          await _web.goBack();
        } else {
          await SystemNavigator.pop();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              WebViewWidget(controller: _web),
              if (_tienDo < 100)
                LinearProgressIndicator(
                  value: _tienDo / 100,
                  minHeight: 2,
                  backgroundColor: Colors.transparent,
                ),
              if (_loi != null) _ManLoi(loi: _loi!, onThuLai: () => _web.reload()),
            ],
          ),
        ),
      ),
    );
  }
}

class _ManLoi extends StatelessWidget {
  const _ManLoi({required this.loi, required this.onThuLai});

  final String loi;
  final VoidCallback onThuLai;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: kNen,
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.wifi_off_rounded, size: 48, color: Colors.white38),
          const SizedBox(height: 12),
          const Text('Không tải được trang Rubik', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text('App cần mạng internet.\n$loi', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60)),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: onThuLai, icon: const Icon(Icons.refresh), label: const Text('Thử lại')),
        ],
      ),
    );
  }
}
