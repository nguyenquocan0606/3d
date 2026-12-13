import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:manage3d/core/scan/pda_scan.dart';

/// Nghe mã từ đầu đọc PDA ở chế độ broadcast intent (MainActivity.kt) và giao vào hệ [PdaScanScope] của app
/// — cùng đường với mã gõ phím. Chế độ bàn phím (keyboard wedge) đã có [PdaScanListener] lo.
class PdaBroadcast {
  static const _kenh = EventChannel('fulfillment/pda_scan');
  static StreamSubscription<dynamic>? _sub;

  static void batDau() {
    // Broadcast intent chỉ có trên Android (máy PDA). iPhone chỉ quét bằng camera / máy quét bluetooth kiểu bàn phím.
    if (!Platform.isAndroid) return;
    _sub ??= _kenh.receiveBroadcastStream().listen(
      (ma) {
        if (ma is String) guiMaPdaTuNgoai(ma);
      },
      onError: (_) {},
    );
  }
}
