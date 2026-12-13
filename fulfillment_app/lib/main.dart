import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:manage3d/core/config/app_settings.dart';
import 'package:manage3d/core/config/che_do_app.dart';
import 'package:manage3d/core/scan/hang_cho_quet_xu_ly.dart';
import 'package:manage3d/core/scan/pda_scan.dart';
import 'package:manage3d/core/scan/scan_input_mode.dart';
import 'package:manage3d/core/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'man/khung_chinh.dart';
import 'pda_broadcast.dart';
import 'xu_ly_rieng.dart';

/// App Fulfillment nội bộ cho Custom Box (hộp tên): chạy trên máy PDA của xưởng, không cần đăng nhập.
/// Dùng lại màn Hộp tên của app `mobile/` (path dependency `manage3d`), thêm các màn còn thiếu so với web.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('vi_VN');
  // Không đăng nhập web: Chuẩn bị đơn / In label đi đường /api/hop-ten/fulfillment/* bằng phiên app.
  cheDoAppPda = true;
  // Hàng chờ quét: mọi lần quét xếp vào hàng, gửi dần về máy chủ.
  dangKyXuLyHangCho();
  dangKyXuLyRieng();
  final prefs = await SharedPreferences.getInstance();
  // Máy PDA: mặc định nhận mã từ đầu đọc (bóp cò ở màn nào mã vào màn đó), không phải mở camera.
  if (!prefs.containsKey('scan_input_mode')) await prefs.setString('scan_input_mode', ScanInputMode.pda.name);
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  PdaBroadcast.batDau();
  runApp(ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: const FulfillmentApp(),
  ));
}

class FulfillmentApp extends StatelessWidget {
  const FulfillmentApp({super.key});

  @override
  Widget build(BuildContext context) {
    return PdaScanListener(
      child: MaterialApp(
        title: 'Fulfillment',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.dark,
        locale: const Locale('vi', 'VN'),
        supportedLocales: const [Locale('vi', 'VN'), Locale('en', 'US')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const KhungChinh(),
      ),
    );
  }
}
