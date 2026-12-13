import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../config/app_settings.dart';
import 'phien_admin.dart' show hanCuaToken;

/// Phiên đăng nhập cổng **Hộp tên** (customboxname) — hệ tài khoản riêng, khác admin bản web.
///
/// Mọi route `/api/hop-ten/*` tự kiểm cookie `phien_hop_ten` (xem `src/services/hop-ten.service.ts`).
/// App đăng nhập bằng đúng route của web, giữ giá trị cookie rồi gửi kèm header `Cookie` ở mọi request
/// (xem [dioProvider]). Vai trò + quyền lấy từ `/api/hop-ten/auth/toi` để ẩn / hiện tab giống web.
class PhienHopTen {
  const PhienHopTen({
    required this.token,
    required this.id,
    required this.tenDangNhap,
    required this.hoTen,
    required this.vaiTro,
    required this.quyen,
    required this.fulfillment,
    required this.hetHan,
  });

  final String token;
  final String id;
  final String tenDangNhap;
  final String hoTen;

  /// `admin` | `thoIn` | `khach`.
  final String vaiTro;
  final List<String> quyen;
  final bool fulfillment;
  final DateTime? hetHan;

  bool get laAdmin => vaiTro == 'admin';
  bool get laThoIn => vaiTro == 'thoIn';
  bool get conHan => hetHan == null || hetHan!.isAfter(DateTime.now());

  /// Admin luôn đủ quyền — giống `coQuyen` của web.
  bool coQuyen(String q) => laAdmin || quyen.contains(q);

  String get tenHien => hoTen.trim().isNotEmpty ? hoTen.trim() : tenDangNhap;

  PhienHopTen copyWith({String? hoTen, String? vaiTro, List<String>? quyen, bool? fulfillment}) => PhienHopTen(
        token: token,
        id: id,
        tenDangNhap: tenDangNhap,
        hoTen: hoTen ?? this.hoTen,
        vaiTro: vaiTro ?? this.vaiTro,
        quyen: quyen ?? this.quyen,
        fulfillment: fulfillment ?? this.fulfillment,
        hetHan: hetHan,
      );

  Map<String, dynamic> toJson() => {
        'token': token,
        'id': id,
        'tenDangNhap': tenDangNhap,
        'hoTen': hoTen,
        'vaiTro': vaiTro,
        'quyen': quyen,
        'fulfillment': fulfillment,
        'hetHan': hetHan?.toIso8601String(),
      };

  static PhienHopTen? fromJson(Map<String, dynamic> j) {
    final token = j['token'];
    if (token is! String || token.isEmpty) return null;
    return PhienHopTen(
      token: token,
      id: (j['id'] as String?) ?? '',
      tenDangNhap: (j['tenDangNhap'] as String?) ?? '',
      hoTen: (j['hoTen'] as String?) ?? '',
      vaiTro: (j['vaiTro'] as String?) ?? 'khach',
      quyen: ((j['quyen'] as List?) ?? const []).map((e) => '$e').toList(),
      fulfillment: j['fulfillment'] == true,
      hetHan: DateTime.tryParse((j['hetHan'] as String?) ?? ''),
    );
  }
}

const tenCookieHopTen = 'phien_hop_ten';
const _kPhienHopTen = 'phien_hop_ten';

String? _tokenHopTen(List<String>? setCookie) {
  for (final dong in setCookie ?? const <String>[]) {
    final dau = dong.split(';').first.trim();
    if (dau.startsWith('$tenCookieHopTen=')) {
      final giaTri = Uri.decodeComponent(dau.substring(tenCookieHopTen.length + 1));
      if (giaTri.isNotEmpty) return giaTri;
    }
  }
  return null;
}

class PhienHopTenNotifier extends Notifier<PhienHopTen?> {
  @override
  PhienHopTen? build() {
    final raw = ref.watch(sharedPreferencesProvider).getString(_kPhienHopTen);
    if (raw == null) return null;
    try {
      final p = PhienHopTen.fromJson((jsonDecode(raw) as Map).cast<String, dynamic>());
      return p != null && p.conHan ? p : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _luu(PhienHopTen p) async {
    await ref.read(sharedPreferencesProvider).setString(_kPhienHopTen, jsonEncode(p.toJson()));
    state = p;
  }

  Future<PhienHopTen> dangNhap(String tenDangNhap, String matKhau) async {
    final dio = ref.read(dioProvider);
    final Response<dynamic> res;
    try {
      res = await dio.post<dynamic>(
        '/api/hop-ten/auth/dang-nhap',
        data: {'tenDangNhap': tenDangNhap.trim(), 'matKhau': matKhau},
        // Không gửi cookie phiên cũ khi đăng nhập lại.
        options: Options(extra: {'boQuaCookieHopTen': true}),
      );
    } on DioException catch (e) {
      throw ApiException(
        e.type == DioExceptionType.connectionError || e.type == DioExceptionType.connectionTimeout
            ? 'Không kết nối được máy chủ. Kiểm tra địa chỉ trong Cài đặt và VPN/Wi-Fi.'
            : (e.message ?? 'Không đăng nhập được.'),
      );
    }
    final body = res.data;
    if (body is! Map || body['status'] != 'success') {
      throw ApiException(
        (body is Map ? body['message'] as String? : null) ?? 'Không đăng nhập được.',
        statusCode: res.statusCode,
      );
    }
    final token = _tokenHopTen(res.headers['set-cookie']);
    if (token == null) throw ApiException('Máy chủ không trả phiên đăng nhập (thiếu cookie).');
    final toi = await _layToi(token);
    final p = PhienHopTen(
      token: token,
      id: '${toi['id'] ?? ''}',
      tenDangNhap: (toi['tenDangNhap'] as String?) ?? tenDangNhap.trim(),
      hoTen: (toi['hoTen'] as String?) ?? '',
      vaiTro: (toi['vaiTro'] as String?) ?? 'khach',
      quyen: ((toi['quyen'] as List?) ?? const []).map((e) => '$e').toList(),
      fulfillment: toi['fulfillment'] == true,
      hetHan: hanCuaToken(token),
    );
    await _luu(p);
    return p;
  }

  /// App Fulfillment nội bộ (PDA): xin phiên bằng mã thiết bị thay cho mật khẩu — server cấp phiên của tài
  /// khoản `HOP_TEN_APP_TAI_KHOAN` (xem `src/app/api/hop-ten/auth/thiet-bi/route.ts`).
  Future<PhienHopTen> vaoBangThietBi(String maThietBi) async {
    final Response<dynamic> res;
    try {
      res = await ref.read(dioProvider).post<dynamic>(
            '/api/hop-ten/auth/thiet-bi',
            options: Options(headers: {'Authorization': 'Bearer $maThietBi'}, extra: {'boQuaCookieHopTen': true}),
          );
    } on DioException catch (e) {
      throw ApiException(
        e.type == DioExceptionType.connectionError || e.type == DioExceptionType.connectionTimeout
            ? 'Không kết nối được máy chủ. Kiểm tra địa chỉ trong Cài đặt và Wi-Fi.'
            : (e.message ?? 'Không vào được.'),
      );
    }
    final body = res.data;
    if (body is! Map || body['status'] != 'success') {
      throw ApiException(
        (body is Map ? body['message'] as String? : null) ?? 'Không vào được.',
        statusCode: res.statusCode,
      );
    }
    final token = _tokenHopTen(res.headers['set-cookie']);
    if (token == null) throw ApiException('Máy chủ không trả phiên (thiếu cookie).');
    final toi = await _layToi(token);
    final p = PhienHopTen(
      token: token,
      id: '${toi['id'] ?? ''}',
      tenDangNhap: (toi['tenDangNhap'] as String?) ?? '',
      hoTen: (toi['hoTen'] as String?) ?? '',
      vaiTro: (toi['vaiTro'] as String?) ?? 'khach',
      quyen: ((toi['quyen'] as List?) ?? const []).map((e) => '$e').toList(),
      fulfillment: toi['fulfillment'] == true,
      hetHan: hanCuaToken(token),
    );
    await _luu(p);
    return p;
  }

  Future<Map<String, dynamic>> _layToi(String token) async {
    final res = await ref.read(dioProvider).get<dynamic>(
          '/api/hop-ten/auth/toi',
          options: Options(headers: {'Cookie': '$tenCookieHopTen=$token'}, extra: {'boQuaCookieHopTen': true}),
        );
    final body = res.data;
    if (body is! Map || body['status'] != 'success') {
      throw ApiException((body is Map ? body['message'] as String? : null) ?? 'Không đọc được tài khoản.');
    }
    return ((body['data'] as Map?) ?? const {}).cast<String, dynamic>();
  }

  /// Nạp lại vai trò / quyền (admin vừa đổi quyền trên web). Hết phiên thì đăng xuất.
  Future<void> lamMoi() async {
    final p = state;
    if (p == null) return;
    try {
      final toi = await _layToi(p.token);
      await _luu(p.copyWith(
        hoTen: toi['hoTen'] as String?,
        vaiTro: toi['vaiTro'] as String?,
        quyen: ((toi['quyen'] as List?) ?? const []).map((e) => '$e').toList(),
        fulfillment: toi['fulfillment'] == true,
      ));
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.message.contains('Chưa đăng nhập')) await dangXuat();
    } catch (_) {
      // Mất mạng: giữ phiên cũ.
    }
  }

  Future<void> dangXuat() async {
    await ref.read(sharedPreferencesProvider).remove(_kPhienHopTen);
    state = null;
  }
}

final phienHopTenProvider = NotifierProvider<PhienHopTenNotifier, PhienHopTen?>(PhienHopTenNotifier.new);
