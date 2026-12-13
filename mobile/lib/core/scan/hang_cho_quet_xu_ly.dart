import '../../data/models/json.dart';
import '../../data/repositories/hop_ten_repository.dart';
import '../api/api_client.dart';
import '../config/che_do_app.dart';
import 'hang_cho_quet.dart';

/// Đường API Chuẩn bị đơn / In label: app chính dùng phiên admin web, app PDA dùng phiên cổng Hộp tên.
String get duongChuanBi => cheDoAppPda ? '/api/hop-ten/fulfillment/chuan-bi' : '/api/fulfillment/chuan-bi';
String get duongInLabel => cheDoAppPda ? '/api/hop-ten/fulfillment/in-label' : '/api/fulfillment/in-label';

const _tenQuetTem = {'inXong': 'in xong', 'kiemHang': 'kiểm hàng', 'giaoHang': 'giao hàng'};

/// Đăng ký các loại việc dùng chung cho hàng chờ quét. Gọi một lần lúc mở app (idempotent).
void dangKyXuLyHangCho() {
  // Quét tem ở tab Fulfillment / màn Quét: in xong · kiểm hàng · giao hàng.
  for (final che in _tenQuetTem.keys) {
    boXuLyViecQuet['quetTem:$che'] = (ref, v) async {
      final kq = await ref.read(hopTenRepositoryProvider).quetTem(v.ma, che);
      final viec = _tenQuetTem[che]!;
      final od = kq.maOD != null ? ' · ${kq.maOD}' : '';
      if (kq.daQuetTruoc) return KetQuaViec('${kq.ten} đã $viec rồi (${kq.xong}/${kq.tong})$od', muc: 'canh');
      final du = kq.tong > 0 && kq.xong >= kq.tong;
      return KetQuaViec('✔ ${kq.ten} — $viec ${kq.xong}/${kq.tong}$od${du ? '  ĐỦ KIỆN' : ''}');
    };
  }

  // Chuẩn bị đơn FF: tick kiểm hàng + tự in label kiện chưa in.
  boXuLyViecQuet['chuanBi'] = (ref, v) async {
    final d = await ref.read(apiClientProvider).post(duongChuanBi, asMap, body: {'ma': v.ma, 'tuInLabel': true});
    final kien = asMap(d['kien']);
    final hop = asMap(d['vuaQuet']);
    final label = asMap(d['label']);
    final tienDo = '${asInt(kien['xong'])}/${asInt(kien['tong'])}';
    final ma = asStringOrNull(kien['maOD']) ?? v.ma;
    final duoi = [
      if (asBool(label['vuaGui'])) '🖨 đã gửi in label',
      if (asStringOrNull(label['loi']) != null) '⚠ label: ${label['loi']}',
    ].join(' · ');
    String noi(String s) => duoi.isEmpty ? s : '$s · $duoi';
    if (hop.isEmpty) return KetQuaViec(noi('$ma — ${asString(kien['nhanTrangThai'])} ($tienDo)'), duLieu: d);
    if (asBool(hop['daGiao'])) return KetQuaViec(noi('${hop['ten']}: đơn đã giao rồi'), muc: 'canh', duLieu: d);
    if (asBool(hop['daQuetTruoc'])) return KetQuaViec(noi('${hop['ten']} đã quét rồi — $ma ($tienDo)'), muc: 'canh', duLieu: d);
    final du = asString(kien['trangThai']) == 'sanSang';
    return KetQuaViec(
      noi('✔ ${hop['ten']} — $ma $tienDo${du ? ' · ĐỦ HÀNG' : ''}'),
      muc: asStringOrNull(label['loi']) != null ? 'canh' : 'ok',
      duLieu: d,
    );
  };

  // In label FF (luôn in — dùng cho màn In label và nút "In lại"). Không đứng chờ máy in.
  boXuLyViecQuet['inLabel'] = (ref, v) async {
    final d = await ref.read(apiClientProvider).post(duongInLabel, asMap, body: {'ma': v.ma, 'cho': false});
    if (asString(d['trangThai']) == 'loi') return KetQuaViec(asString(d['message']), muc: 'loi', duLieu: d);
    final inLai = asBool(d['daInTruoc']) ? ' (in lại)' : '';
    return KetQuaViec('🖨 ${asString(d['message'])}$inLai', duLieu: d);
  };

  // Tick tem trong phiên đóng hàng (quay video). Màn đóng hàng tự tick trước trên máy, server xác nhận sau.
  boXuLyViecQuet['dongHang'] = (ref, v) async {
    final kq = await ref.read(hopTenRepositoryProvider).quetTrongPhien(asString(v.thamSo['phienId']), v.ma);
    final d = {'loai': kq.loai, 'ten': kq.ten, 'ghiChu': kq.ghiChu, 'phienId': v.thamSo['phienId']};
    return switch (kq.loai) {
      'khop' => KetQuaViec('✔ ${kq.ten}', duLieu: d),
      'trung' => KetQuaViec('${kq.ten} đã quét rồi', muc: 'canh', duLieu: d),
      'saiDon' => KetQuaViec('✖ SAI KIỆN: ${kq.ten} thuộc ${kq.ghiChu ?? 'kiện khác'} — bỏ ra!', muc: 'loi', duLieu: d),
      'boQua' => KetQuaViec('Label kiện', duLieu: d),
      _ => KetQuaViec('Mã lạ: ${kq.ma}', muc: 'canh', duLieu: d),
    };
  };
}
