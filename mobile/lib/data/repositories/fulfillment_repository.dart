import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/phien_admin.dart';
import '../models/chuan_bi_don.dart';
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
      if (e.statusCode == 401) await _ref.read(phienAdminProvider.notifier).dangXuat();
      rethrow;
    }
  }

  /// Quét mã đơn (OD / HT-…) → xem kiện; quét tem sản phẩm → tick kiểm hàng hộp đó.
  Future<KetQuaQuetFul> quet(String ma) => _goi(
        () => _api.post('/api/fulfillment/chuan-bi', (d) => KetQuaQuetFul.fromJson(asMap(d)),
            body: {'ma': ma.trim()}),
      );

  /// Tick / bỏ tick tay một hộp (quét nhầm, tem hỏng không quét được).
  Future<KetQuaQuetFul> doiKiem(String id, bool kiemHang) => _goi(
        () => _api.post('/api/fulfillment/chuan-bi', (d) => KetQuaQuetFul.fromJson(asMap(d)),
            body: {'id': id, 'kiemHang': kiemHang}),
      );
}

final fulfillmentRepositoryProvider = Provider<FulfillmentRepository>(FulfillmentRepository.new);
