import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/phien_hop_ten.dart';
import '../models/hop_ten.dart';
import '../models/json.dart';

/// Gọi cổng Hộp tên `/api/hop-ten/*` (đơn, phân việc in, fulfillment, đóng hàng có quay video).
/// Server trả 401 thì xoá phiên để màn quay về ô đăng nhập.
class HopTenRepository {
  HopTenRepository(this._ref);

  final Ref _ref;

  ApiClient get _api => _ref.read(apiClientProvider);

  Future<T> _goi<T>(Future<T> Function() viec) async {
    try {
      return await viec();
    } on ApiException catch (e) {
      if (e.statusCode == 401) await _ref.read(phienHopTenProvider.notifier).dangXuat();
      rethrow;
    }
  }

  Future<T> _post<T>(String path, T Function(dynamic) parse, [Object? body]) =>
      _goi(() => _api.post(path, parse, body: body ?? const {}));

  static dynamic _bo(dynamic d) => d;

  // ── Đơn ──

  Future<DsDonHT> danhSachDon({
    String? trangThai,
    String? tim,
    int trang = 1,
    String thanhToan = 'chua',
    String? thoIn,
  }) =>
      _goi(() => _api.get('/api/hop-ten/don', (d) => DsDonHT.fromJson(asMap(d)), query: {
            'trang': trang,
            'thanhToan': thanhToan,
            'kemKhach': 1,
            if (trangThai != null && trangThai.isNotEmpty) 'trangThai': trangThai,
            if (tim != null && tim.trim().isNotEmpty) 'tim': tim.trim(),
            if (thoIn != null && thoIn.isNotEmpty) 'thoIn': thoIn,
          }));

  Future<DonHT> chiTietDon(String id) =>
      _goi(() => _api.get('/api/hop-ten/don/${Uri.encodeComponent(id)}', (d) => DonHT.fromJson(asMap(d))));

  Future<DonHT> doiTrangThai(String id, String trangThai) =>
      _post('/api/hop-ten/don/$id/trang-thai', (d) => DonHT.fromJson(asMap(d)), {'trangThai': trangThai});

  Future<void> datThanhToan(String id, bool da) =>
      _post('/api/hop-ten/don/$id/thanh-toan', _bo, {'daThanhToan': da});

  Future<void> datTrangThaiPhu(String id, String? phu) =>
      _post('/api/hop-ten/don/$id/trang-thai-phu', _bo, {'trangThaiPhu': phu});

  Future<DonHT> datMaVanDon(String id, List<String> mucIds, String? ma) => _post(
      '/api/hop-ten/don/$id/ma-van-don', (d) => DonHT.fromJson(asMap(d)), {'mucIds': mucIds, 'maVanDon': ma});

  Future<void> doiNhieuDon(List<String> ids, Map<String, dynamic> thaoTac) =>
      _post('/api/hop-ten/don/doi-nhieu', _bo, {'ids': ids, ...thaoTac});

  Future<void> taoLaiFile(String donId, {String? mucId}) =>
      _post('/api/hop-ten/don/$donId/tao-lai', _bo, {if (mucId != null) 'mucId': mucId});

  // ── Phân việc in ──

  Future<DsViecHT> danhSachViec({String trangThaiIn = 'chuaXong', String? thoIn, String? tim}) =>
      _goi(() => _api.get('/api/hop-ten/viec', (d) => DsViecHT.fromJson(asMap(d)), query: {
            'trangThaiIn': trangThaiIn,
            if (thoIn != null && thoIn.isNotEmpty) 'thoIn': thoIn,
            if (tim != null && tim.trim().isNotEmpty) 'tim': tim.trim(),
          }));

  Future<void> phanViec(List<String> ids, String? thoInId) =>
      _post('/api/hop-ten/viec/phan', _bo, {'ids': ids, 'thoInId': thoInId});

  Future<void> doiTrangThaiIn(List<String> ids, String trangThaiIn) =>
      _post('/api/hop-ten/viec/trang-thai', _bo, {'ids': ids, 'trangThaiIn': trangThaiIn});

  Future<void> themLoi(String id, String loai, String lyDo) =>
      _post('/api/hop-ten/viec/them-loi', _bo, {'id': id, 'loai': loai, 'lyDo': lyDo});

  Future<void> huyLoi(String id) => _post('/api/hop-ten/viec/huy-loi', _bo, {'id': id});

  // ── Fulfillment ──

  Future<BaoCaoFulHT> baoCaoFul({String? thang, String? khachId, String? ten}) =>
      _goi(() => _api.get('/api/hop-ten/fulfillment', (d) => BaoCaoFulHT.fromJson(asMap(d)), query: {
            if (thang != null) 'thang': thang,
            if (khachId != null && khachId.isNotEmpty) 'taiKhoanId': khachId,
            if (ten != null && ten.trim().isNotEmpty) 'ten': ten.trim(),
          }));

  Future<void> kiemHang(List<String> ids, bool kiem) =>
      _post('/api/hop-ten/fulfillment/kiem-hang', _bo, {'ids': ids, 'kiemHang': kiem});

  /// Quét tem hàng: `loai` = `inXong` (ghi in xong) | `kiemHang` (chuẩn bị đơn) | `giaoHang`.
  Future<KetQuaQuetTemHT> quetTem(String ma, String loai) => _post(
      '/api/hop-ten/fulfillment/quet-tem', (d) => KetQuaQuetTemHT.fromJson(asMap(d)), {'ma': ma.trim(), 'loai': loai});

  /// Trạng thái máy in tem ESP32: (online, sẵn sàng, số lệnh chờ).
  Future<(bool, bool, int)> trangThaiMayInTem() => _goi(() => _api.get('/api/hop-ten/fulfillment/in-tem', (d) {
        final m = asMap(d);
        return (asBool(m['online']), asBool(m['mayInSanSang']), asInt(m['soLenhCho']));
      }));

  /// Gửi tem bitmap (base64, 9600 byte mỗi tem) tới máy in tem — chia lô 100 như web.
  Future<String> inTem(List<String> tem, String moTa) async {
    var cau = '';
    for (var i = 0; i < tem.length; i += 100) {
      cau = await _post('/api/hop-ten/fulfillment/in-tem', (d) => asString(asMap(d)['message']),
          {'tem': tem.sublist(i, (i + 100).clamp(0, tem.length)), 'moTa': moTa});
    }
    return tem.length > 100 ? 'Đã gửi ${tem.length} tem tới máy in tem' : cau;
  }

  // ── Đóng hàng ──

  Future<MoPhienHT> moPhien(String ma) =>
      _post('/api/hop-ten/dong-hang/phien', (d) => MoPhienHT.fromJson(asMap(d)), {'dsMa': [ma.trim()], 'camRtsp': []});

  Future<QuetPhienHT> quetTrongPhien(String phienId, String ma) =>
      _post('/api/hop-ten/dong-hang/phien/$phienId/quet', (d) => QuetPhienHT.fromJson(asMap(d)), {'ma': ma.trim()});

  /// Kết thúc phiên: [ma] = label của kiện; [huy] = dừng không hoàn tất (vẫn giữ video).
  /// Trả (phiên, danh sách tên còn thiếu).
  Future<(PhienDongHangHT, List<String>)> ketThucPhien(String phienId, {String? ma, bool huy = false, String? lyDo}) =>
      _post('/api/hop-ten/dong-hang/phien/$phienId/ket-thuc', (d) {
        final m = asMap(d);
        return (
          PhienDongHangHT.fromJson(asMap(m['phien'])),
          (m['thieu'] is List ? m['thieu'] as List : const []).map((e) => '$e').toList(),
        );
      }, {if (ma != null) 'ma': ma, if (huy) 'huy': true, if (lyDo != null) 'lyDo': lyDo});

  Future<List<PhienGanDayHT>> phienGanDay() =>
      _goi(() => _api.get('/api/hop-ten/dong-hang/phien', (d) => asList(d, PhienGanDayHT.fromJson)));

  Future<List<VideoHT>> videoGanDay() =>
      _goi(() => _api.get('/api/hop-ten/dong-hang', (d) => asList(d, VideoHT.fromJson)));

  /// Mở video mới trên server. Trả id video.
  Future<String> batDauVideo({
    required String donId,
    required String mime,
    String? maVanDon,
    String? phienId,
    String nguon = 'Điện thoại',
  }) =>
      _post('/api/hop-ten/dong-hang/video', (d) => asString(asMap(d)['id']), {
        'donId': donId,
        'mime': mime,
        if (maVanDon != null) 'maVanDon': maVanDon,
        if (phienId != null) 'phienId': phienId,
        'nguon': nguon,
      });

  /// Gửi file video theo từng đoạn (tối đa 30 MB/đoạn ở server; app gửi 4 MB để mạng yếu đỡ đứt).
  /// Server bỏ qua đoạn gửi lại nên [tuDoan] cho phép tiếp tục từ chỗ đứt.
  Future<void> guiFileVideo(
    String videoId,
    File file, {
    int tuDoan = 0,
    void Function(int doanXong, int tongDoan)? tienDo,
  }) async {
    const co = 4 * 1024 * 1024;
    final dio = _ref.read(dioProvider);
    final dai = await file.length();
    final tong = (dai + co - 1) ~/ co;
    final raf = await file.open();
    try {
      for (var i = tuDoan; i < tong; i++) {
        await raf.setPosition(i * co);
        final Uint8List bytes = await raf.read(co);
        Response<dynamic> res;
        var lan = 0;
        while (true) {
          try {
            res = await dio.post<dynamic>(
              '/api/hop-ten/dong-hang/video/$videoId/doan',
              queryParameters: {'thuTu': i},
              data: Stream.fromIterable([bytes]),
              options: Options(
                headers: {
                  Headers.contentTypeHeader: 'application/octet-stream',
                  Headers.contentLengthHeader: bytes.length,
                },
                sendTimeout: const Duration(minutes: 3),
                receiveTimeout: const Duration(minutes: 2),
              ),
            );
            break;
          } on DioException {
            if (++lan >= 4) rethrow;
            await Future<void>.delayed(Duration(seconds: 2 * lan));
          }
        }
        final body = res.data;
        if (body is! Map || body['status'] != 'success') {
          throw ApiException(
            (body is Map ? body['message'] as String? : null) ?? 'Gửi đoạn video lỗi (${res.statusCode})',
            statusCode: res.statusCode,
          );
        }
        tienDo?.call(i + 1, tong);
      }
    } finally {
      await raf.close();
    }
  }

  Future<void> xongVideo(String videoId, int soGiay) =>
      _post('/api/hop-ten/dong-hang/video/$videoId/xong', _bo, {'soGiay': soGiay});

  Future<void> xoaVideo(String videoId) =>
      _goi(() => _api.delete('/api/hop-ten/dong-hang/video/$videoId', _bo));

  /// URL + header để trình phát video tự gửi cookie (route đòi admin).
  (String, Map<String, String>) nguonXemVideo(String videoId) {
    final dio = _ref.read(dioProvider);
    final p = _ref.read(phienHopTenProvider);
    final base = dio.options.baseUrl.replaceFirst(RegExp(r'/+$'), '');
    return (
      '$base/api/hop-ten/dong-hang/video/$videoId',
      {
        if (p != null) 'Cookie': '$tenCookieHopTen=${p.token}',
        if (dio.options.headers['X-API-Key'] != null) 'X-API-Key': '${dio.options.headers['X-API-Key']}',
      },
    );
  }
}

final hopTenRepositoryProvider = Provider<HopTenRepository>(HopTenRepository.new);
