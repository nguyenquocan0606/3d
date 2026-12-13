import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/config/che_do_app.dart';
import '../../core/auth/phien_admin.dart';
import '../../core/scan/hang_cho_quet_xu_ly.dart';
import '../models/chuan_bi_don.dart';
import '../models/in_label.dart';
import '../models/json.dart';

/// Chuẩn bị đơn fulfillment hộp tên — `/api/fulfillment/chuan-bi` của bản web, đòi phiên admin.
/// Server trả 401 thì xoá phiên đã lưu để màn quay về ô đăng nhập.
class FulfillmentRepository {
  FulfillmentRepository(this._ref);

  final Ref _ref;

  ApiClient get _api => _ref.read(apiClientProvider);

  Future<T> _goi<T>(Future<T> Function() viec) async {
    try {
      return await viec();
    } on ApiException catch (e) {
      if (e.statusCode == 401 && !cheDoAppPda) await _ref.read(phienAdminProvider.notifier).dangXuat();
      rethrow;
    }
  }

  /// Quét mã đơn (OD / HT-…) → xem kiện; quét tem sản phẩm → tick kiểm hàng hộp đó.
  Future<KetQuaQuetFul> quet(String ma) => _goi(
        () => _api.post(duongChuanBi, (d) => KetQuaQuetFul.fromJson(asMap(d)),
            body: {'ma': ma.trim()}),
      );

  /// Tick / bỏ tick tay một hộp (quét nhầm, tem hỏng không quét được).
  Future<KetQuaQuetFul> doiKiem(String id, bool kiemHang) => _goi(
        () => _api.post(duongChuanBi, (d) => KetQuaQuetFul.fromJson(asMap(d)),
            body: {'id': id, 'kiemHang': kiemHang}),
      );

  /// Quét tem hộp / mã OD / HT-… → in label vận chuyển 75×100 qua app Windows "In label FF".
  /// Server chờ máy in tối đa ~10 giây nên để timeout rộng.
  Future<KetQuaInLabel> inLabel(String ma) => _goi(
        () => _api.post(duongInLabel, (d) => KetQuaInLabel.fromJson(asMap(d)),
            body: {'ma': ma.trim()}, receiveTimeout: const Duration(seconds: 40)),
      );

  /// App Windows có đang chạy không.
  Future<MayInLabel> mayInLabel() =>
      _goi(() => _api.get(duongInLabel, (d) => MayInLabel.fromJson(asMap(d))));
}

final fulfillmentRepositoryProvider = Provider<FulfillmentRepository>(FulfillmentRepository.new);
