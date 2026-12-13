import 'json.dart';

/// Một hộp (một tên) trong kiện fulfillment hộp tên.
class HopKien {
  const HopKien({
    required this.id,
    required this.maTem,
    required this.ten,
    required this.soLuong,
    required this.sanPham,
    required this.mauHop,
    required this.mauChu,
    required this.maDon,
    required this.nhanTrangThaiDon,
    required this.nhanTrangThaiIn,
    required this.inXong,
    required this.daKiem,
    required this.kiemHangLuc,
    required this.daGiao,
  });

  final String id;
  final String maTem;
  final String ten;
  final int soLuong;
  final String? sanPham;
  final String mauHop;
  final String mauChu;
  final String maDon;
  final String nhanTrangThaiDon;
  final String nhanTrangThaiIn;
  final bool inXong;
  final bool daKiem;
  final DateTime? kiemHangLuc;
  final bool daGiao;

  factory HopKien.fromJson(Map<String, dynamic> j) => HopKien(
        id: asString(j['id']),
        maTem: asString(j['maTem']),
        ten: asString(j['ten']),
        soLuong: asInt(j['soLuong'], 1),
        sanPham: asStringOrNull(j['sanPham']),
        mauHop: asString(j['mauHop']),
        mauChu: asString(j['mauChu']),
        maDon: asString(j['maDon']),
        nhanTrangThaiDon: asString(j['nhanTrangThaiDon']),
        nhanTrangThaiIn: asString(j['nhanTrangThaiIn']),
        inXong: asBool(j['inXong']),
        daKiem: asBool(j['daKiem']),
        kiemHangLuc: asDate(j['kiemHangLuc']),
        daGiao: asBool(j['daGiao']),
      );
}

/// Trạng thái kiện: đủ hàng / còn thiếu / mọi đơn đã giao.
enum TrangThaiKien { sanSang, dangChuanBi, daGiao }

/// Một kiện = các hộp chung một mã OD (hoặc các hộp chưa có mã OD của một đơn HT).
class KienFul {
  const KienFul({
    required this.maOD,
    required this.khach,
    required this.don,
    required this.trangThai,
    required this.nhanTrangThai,
    required this.xong,
    required this.tong,
    required this.muc,
  });

  final String? maOD;
  final String khach;
  final List<String> don;
  final TrangThaiKien trangThai;
  final String nhanTrangThai;
  final int xong;
  final int tong;
  final List<HopKien> muc;

  bool get sanSang => trangThai == TrangThaiKien.sanSang;

  /// Tên hiện trên đầu thẻ: mã OD, không có thì các mã HT.
  String get maHien => maOD ?? don.join(', ');

  factory KienFul.fromJson(Map<String, dynamic> j) => KienFul(
        maOD: asStringOrNull(j['maOD']),
        khach: asString(j['khach']),
        don: (j['don'] is List) ? [for (final x in j['don'] as List) asString(x)] : const [],
        trangThai: switch (asString(j['trangThai'])) {
          'sanSang' => TrangThaiKien.sanSang,
          'daGiao' => TrangThaiKien.daGiao,
          _ => TrangThaiKien.dangChuanBi,
        },
        nhanTrangThai: asString(j['nhanTrangThai']),
        xong: asInt(j['xong']),
        tong: asInt(j['tong']),
        muc: asList(j['muc'], HopKien.fromJson),
      );
}

/// Hộp vừa quét (khi quét mã sản phẩm).
class HopVuaQuet {
  const HopVuaQuet({
    required this.id,
    required this.ten,
    required this.maTem,
    required this.daQuetTruoc,
    required this.daGiao,
  });

  final String id;
  final String ten;
  final String maTem;
  final bool daQuetTruoc;
  final bool daGiao;

  factory HopVuaQuet.fromJson(Map<String, dynamic> j) => HopVuaQuet(
        id: asString(j['id']),
        ten: asString(j['ten']),
        maTem: asString(j['maTem']),
        daQuetTruoc: asBool(j['daQuetTruoc']),
        daGiao: asBool(j['daGiao']),
      );
}

/// Kết quả một lần quét: [laMaDon] = quét mã đơn (chỉ xem), ngược lại quét mã sản phẩm.
class KetQuaQuetFul {
  const KetQuaQuetFul({required this.laMaDon, required this.kien, this.vuaQuet, this.label});

  final bool laMaDon;
  final KienFul kien;
  final HopVuaQuet? vuaQuet;

  /// Label vận chuyển của kiện (null = kiện chưa có mã OD).
  final TinhTrangLabelKien? label;

  factory KetQuaQuetFul.fromJson(Map<String, dynamic> j) => KetQuaQuetFul(
        laMaDon: asString(j['loai']) == 'don',
        kien: KienFul.fromJson(asMap(j['kien'])),
        vuaQuet: j['vuaQuet'] == null ? null : HopVuaQuet.fromJson(asMap(j['vuaQuet'])),
        label: j['label'] is Map ? TinhTrangLabelKien.fromJson(asMap(j['label'])) : null,
      );
}

/// Label kiện: đã in, đang chờ máy in, vừa gửi lệnh ở lượt quét này, lỗi khi xếp lệnh.
class TinhTrangLabelKien {
  const TinhTrangLabelKien({required this.daIn, required this.dangCho, required this.vuaGui, this.loi});

  final bool daIn;
  final bool dangCho;
  final bool vuaGui;
  final String? loi;

  factory TinhTrangLabelKien.fromJson(Map<String, dynamic> j) => TinhTrangLabelKien(
        daIn: asBool(j['daIn']),
        dangCho: asBool(j['dangCho']),
        vuaGui: asBool(j['vuaGui']),
        loi: asStringOrNull(j['loi']),
      );
}
