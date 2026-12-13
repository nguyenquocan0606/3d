import 'dart:async';

import 'package:flutter/services.dart';
import 'package:manage3d/core/scan/pda_scan.dart';

/// Nghe mã từ đầu đọc PDA ở chế độ broadcast intent (MainActivity.kt) và giao vào hệ [PdaScanScope] của app
/// — cùng đường với mã gõ phím. Chế độ bàn phím (keyboard wedge) đã có [PdaScanListener] lo.
class PdaBroadcast {
  static const _kenh = EventChannel('fulfillment/pda_scan');
  static StreamSubscription<dynamic>? _sub;

  static void batDau() {
    _sub ??= _kenh.receiveBroadcastStream().listen(
      (ma) {
        if (ma is String) guiMaPdaTuNgoai(ma);
      },
      onError: (_) {},
    );
  }
}
