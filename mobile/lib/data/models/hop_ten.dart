/// Model cổng Hộp tên (`/api/hop-ten/*`) — bản Dart của `src/components/HopTen/chung.ts`.
library;

import 'package:flutter/material.dart';

import 'json.dart';

String maDonHT(int soDon) => 'HT-${soDon.toString().padLeft(6, '0')}';

// ── Nhãn & màu ───────────────────────────────────────────────────────────────────────────────────

const trangThaiDonHT = <String, String>{
  'choDuyet': 'Chờ duyệt',
  'daDuyet': 'Đã duyệt',
  'dangIn': 'Đang in',
  'daIn': 'In xong',
  'daGiao': 'Đã giao',
  'huy': 'Đã huỷ',
};

const mauTrangThaiDonHT = <String, Color>{
  'choDuyet': Color(0xFFF59E0B),
  'daDuyet': Color(0xFF0EA5E9),
  'dangIn': Color(0xFF8B5CF6),
  'daIn': Color(0xFF10B981),
  'daGiao': Color(0xFF94A3B8),
  'huy': Color(0xFFF43F5E),
};

/// Các bước sản xuất đổi qua lại được sau khi duyệt.
const trangThaiSanXuatHT = ['daDuyet', 'dangIn', 'daIn', 'daGiao'];

const trangThaiPhuHT = <String, String>{
  'choIn': 'Chờ in',
  'dangIn': 'Đang in',
  'daIn': 'In xong',
  'daNhan': 'Đã nhận về',
};

const trangThaiInHT = <String, String>{
  'cho': 'Chờ in',
  'dangIn': 'Đang in',
  'xong': 'In xong',
  'choInLai': 'Chờ in lại',
  'dangInLai': 'Đang in lại',
  'inLaiXong': 'In lại xong',
};

const mauTrangThaiInHT = <String, Color>{
  'cho': Color(0xFFF59E0B),
  'dangIn': Color(0xFF8B5CF6),
  'xong': Color(0xFF10B981),
  'choInLai': Color(0xFFF43F5E),
  'dangInLai': Color(0xFFD946EF),
  'inLaiXong': Color(0xFF14B8A6),
};

bool laInXongHT(String t) => t == 'xong' || t == 'inLaiXong';
bool laDangLoiHT(String t) => t == 'choInLai' || t == 'dangInLai';

const loaiLoiHT = <String, String>{
  'socNgang': 'Sọc ngang',
  'banDay': 'Bẩn / chấm đen',
  'amKeo': 'Ám keo',
  'lechLop': 'Lệch lớp',
  'chuBong': 'Chữ bong',
  'saiMau': 'Sai màu',
  'nutVo': 'Nứt / vỡ',
  'tacNhua': 'Tắc nhựa',
  'congVenh': 'Cong vênh',
  'saiTen': 'Sai tên / file',
  'khac': 'Khác',
};

const tinhTrangFulHT = <String, String>{
  'dangChay': 'Đang chạy',
  'sapTre': 'Sắp trễ',
  'quaHan': 'Quá hạn',
  'dungHen': 'Đúng hẹn',
  'tre': 'Trễ',
};

const mauTinhTrangFulHT = <String, Color>{
  'dangChay': Color(0xFF0EA5E9),
  'sapTre': Color(0xFFF59E0B),
  'quaHan': Color(0xFFF43F5E),
  'dungHen': Color(0xFF10B981),
  'tre': Color(0xFFF97316),
};

/// Bảng màu nhựa — khớp `MAU_HOP_TEN` trong `src/utils/hop-ten.ts` (khoá lưu DB).
const mauNhuaHT = <String, (String, String)>{
  'trang': ('White', '#f2f2f2'),
  'kem': ('White', '#f0e7d7'),
  'den': ('Black', '#020202'),
  'skin': ('Skin', '#ebd5c3'),
  'do': ('Red', '#af0105'),
  'vang': ('Yellow', '#fae317'),
  'xanhDuong': ('Blue', '#0d2a8c'),
  'xam': ('Gray', '#8b8b86'),
  'green': ('Green', '#099849'),
  'cam': ('Orange', '#f95634'),
  'tim': ('Purple', '#55247a'),
  'hongDam': ('Pink', '#e55c8b'),
  'lakeBlue': ('Lake Blue', '#0d7ce0'),
  'forestGreen': ('Forest Green', '#334c33'),
  'peanutBrown': ('Brown', '#d45d08'),
  'lemon': ('Lemon', '#2ac46e'),
  'xanhDuongPastel': ('Cyan', '#15b2ca'),
  'nauGo': ('Brown', '#924a43'),
  'wooden': ('Wooden', '#bd9c7f'),
  'darkGrey': ('Dark Grey', '#5d5d57'),
  'skyBlue': ('Sky Blue', '#2cbfe9'),
  'timPastel': ('Taro Purple', '#ae8bd8'),
  'hongPastel': ('Sakura Pink', '#e8afbf'),
  'cyanGreen': ('Cyan Green', '#40ceca'),
  'emeraldGreen': ('Emerald Green', '#15b2a1'),
  'transparent': ('Transparent Color', '#dedfda'),
  'darkSkin': ('Dark Skin', '#cea47d'),
  'carrotOrange': ('Carrot Orange', '#ed8e3a'),
  'roseRed': ('Fluorescent rose red', '#e43eb8'),
  'lightPink': ('Light Pink', '#f6cdc4'),
  'lightBlue': ('Light Blue', '#a8d4f0'),
  'matchaGreen': ('Xanh matcha', '#9caf6a'),
  'silkDarkPurple': ('Tím đậm', '#4e2370'),
};

String tenMauHT(String ma) => mauNhuaHT[ma]?.$1 ?? ma;
String hexMauHT(String ma) => mauNhuaHT[ma]?.$2 ?? '#f6a3b8';

// ── Tên (mục) trong đơn ──────────────────────────────────────────────────────────────────────────

class MucHT {
  const MucHT({
    required this.id,
    required this.thuTu,
    required this.ten,
    required this.soLuong,
    required this.mauHop,
    required this.mauChu,
    required this.ngan,
    required this.kieuChu,
    required this.sanPham,
    required this.donGia,
    required this.trangThaiFile,
    required this.thoInId,
    required this.thoIn,
    required this.trangThaiIn,
    required this.soLoi,
    required this.loaiLoi,
    required this.ghiChuLoi,
    required this.maVanDon,
    required this.tinhTrangShop,
    required this.tenSp,
    required this.tenShop,
    required this.diaChi,
    required this.yeuCauThem,
    required this.kho,
    this.don,
  });

  final String id;
  final int thuTu;
  final String ten;
  final int soLuong;
  final String mauHop;
  final String mauChu;
  final String ngan;
  final String kieuChu;
  final String? sanPham;
  final int? donGia;
  final String trangThaiFile;
  final String? thoInId;
  final String? thoIn;
  final String trangThaiIn;
  final int soLoi;
  final String? loaiLoi;
  final String? ghiChuLoi;
  final String? maVanDon;
  final String tinhTrangShop;
  final String? tenSp;
  final String? tenShop;
  final String? diaChi;
  final List<String> yeuCauThem;
  final int kho;

  /// Chỉ có ở danh sách Phân việc: đơn chứa tên này.
  final DonCuaViecHT? don;

  bool get inXong => laInXongHT(trangThaiIn);
  bool get dangLoi => laDangLoiHT(trangThaiIn);
  bool get chanIn => tinhTrangShop == 'pending' && (trangThaiIn == 'cho' || trangThaiIn == 'choInLai');

  factory MucHT.fromJson(Map<String, dynamic> j) => MucHT(
        id: asString(j['id']),
        thuTu: asInt(j['thuTu']),
        ten: asString(j['ten']),
        soLuong: asInt(j['soLuong'], 1),
        mauHop: asString(j['mauHop']),
        mauChu: asString(j['mauChu']),
        ngan: asString(j['ngan']),
        kieuChu: asString(j['kieuChu']),
        sanPham: asStringOrNull(asMap(j['sanPham'])['ten']),
        donGia: asIntOrNull(j['donGia']),
        trangThaiFile: asString(j['trangThaiFile']),
        thoInId: asStringOrNull(j['thoInId']),
        thoIn: asStringOrNull(asMap(j['thoIn'])['hoTen']),
        trangThaiIn: asString(j['trangThaiIn'], 'cho'),
        soLoi: asInt(j['soLoi']),
        loaiLoi: asStringOrNull(j['loaiLoi']),
        ghiChuLoi: asStringOrNull(j['ghiChuLoi']),
        maVanDon: asStringOrNull(j['maVanDon']),
        tinhTrangShop: asString(j['tinhTrangShop'], 'available'),
        tenSp: asStringOrNull(j['tenSp']),
        tenShop: asStringOrNull(j['tenShop']),
        diaChi: asStringOrNull(j['diaChi']),
        yeuCauThem: asMapList(j['yeuCauThem']).map((y) => asString(asMap(y['tuyChon'])['ten'])).toList(),
        kho: asInt(j['kho']),
        don: j['don'] is Map ? DonCuaViecHT.fromJson(asMap(j['don'])) : null,
      );
}

class DonCuaViecHT {
  const DonCuaViecHT({required this.id, required this.soDon, required this.trangThai, required this.khach});

  final String id;
  final int soDon;
  final String trangThai;
  final String khach;

  String get maDon => maDonHT(soDon);

  factory DonCuaViecHT.fromJson(Map<String, dynamic> j) => DonCuaViecHT(
        id: asString(j['id']),
        soDon: asInt(j['soDon']),
        trangThai: asString(j['trangThai']),
        khach: asString(asMap(j['taiKhoan'])['hoTen']),
      );
}

// ── Đơn ──────────────────────────────────────────────────────────────────────────────────────────

class DonHT {
  const DonHT({
    required this.id,
    required this.soDon,
    required this.ghiChu,
    required this.trangThai,
    required this.trangThaiPhu,
    required this.daThanhToan,
    required this.createdAt,
    required this.khach,
    required this.soDienThoai,
    required this.muc,
    required this.duocPhep,
    this.lichSu = const [],
    this.video = const [],
  });

  final String id;
  final int soDon;
  final String? ghiChu;
  final String trangThai;
  final String? trangThaiPhu;
  final bool daThanhToan;
  final DateTime? createdAt;
  final String khach;
  final String? soDienThoai;
  final List<MucHT> muc;
  final Map<String, bool> duocPhep;
  final List<LichSuHT> lichSu;
  final List<VideoHT> video;

  String get maDon => maDonHT(soDon);
  int get soHop => muc.fold(0, (s, m) => s + m.soLuong);
  int get soInXong => muc.where((m) => m.inXong).length;
  bool duoc(String k) => duocPhep[k] == true;
  int? get tongTien {
    var t = 0;
    for (final m in muc) {
      if (m.donGia == null) return null;
      t += m.donGia! * m.soLuong;
    }
    return t;
  }

  List<String> get dsMaVanDon => {for (final m in muc) if (m.maVanDon != null) m.maVanDon!}.toList();

  factory DonHT.fromJson(Map<String, dynamic> j) {
    final tk = asMap(j['taiKhoan']);
    return DonHT(
      id: asString(j['id']),
      soDon: asInt(j['soDon']),
      ghiChu: asStringOrNull(j['ghiChu']),
      trangThai: asString(j['trangThai']),
      trangThaiPhu: asStringOrNull(j['trangThaiPhu']),
      daThanhToan: asBool(j['daThanhToan']),
      createdAt: asDate(j['createdAt']),
      khach: asString(tk['hoTen']),
      soDienThoai: asStringOrNull(tk['soDienThoai']),
      muc: asList(j['muc'], MucHT.fromJson),
      duocPhep: asMap(j['duocPhep']).map((k, v) => MapEntry(k, v == true)),
      lichSu: asList(j['lichSu'], LichSuHT.fromJson),
      video: asList(j['videoDongHang'], VideoHT.fromJson),
    );
  }
}

class LichSuHT {
  const LichSuHT({required this.nguoiLam, required this.hanhDong, required this.chiTiet, required this.luc});

  final String nguoiLam;
  final String hanhDong;
  final String? chiTiet;
  final DateTime? luc;

  factory LichSuHT.fromJson(Map<String, dynamic> j) => LichSuHT(
        nguoiLam: asString(j['tenNguoiLam']),
        hanhDong: asString(j['hanhDong']),
        chiTiet: asStringOrNull(j['chiTiet']),
        luc: asDate(j['createdAt']),
      );
}

class VideoHT {
  const VideoHT({
    required this.id,
    required this.donId,
    required this.nguoiQuay,
    required this.kichThuoc,
    required this.soGiay,
    required this.trangThai,
    required this.batDauLuc,
    required this.maVanDon,
    required this.nguon,
    this.soDon,
    this.khach,
  });

  final String id;
  final String donId;
  final String nguoiQuay;
  final int kichThuoc;
  final int? soGiay;
  final String trangThai;
  final DateTime? batDauLuc;
  final String? maVanDon;
  final String? nguon;
  final int? soDon;
  final String? khach;

  bool get xong => trangThai == 'xong';

  String get moTa {
    final mb = (kichThuoc / 1024 / 1024).toStringAsFixed(1);
    final thoiLuong = soGiay == null ? '' : '${soGiay! ~/ 60}:${(soGiay! % 60).toString().padLeft(2, '0')} · ';
    return '$thoiLuong$mb MB${nguon != null ? ' · $nguon' : ''}';
  }

  factory VideoHT.fromJson(Map<String, dynamic> j) {
    final don = asMap(j['don']);
    return VideoHT(
      id: asString(j['id']),
      donId: asString(j['donId']),
      nguoiQuay: asString(j['tenNguoiQuay']),
      kichThuoc: asInt(j['kichThuoc']),
      soGiay: asIntOrNull(j['soGiay']),
      trangThai: asString(j['trangThai']),
      batDauLuc: asDate(j['batDauLuc']),
      maVanDon: asStringOrNull(j['maVanDon']),
      nguon: asStringOrNull(j['nguon']),
      soDon: asIntOrNull(don['soDon']),
      khach: asStringOrNull(asMap(don['taiKhoan'])['hoTen']),
    );
  }
}

class ThoInHT {
  const ThoInHT({required this.id, required this.hoTen, required this.dangLam, required this.hop});

  final String id;
  final String hoTen;
  final int dangLam;
  final int hop;

  factory ThoInHT.fromJson(Map<String, dynamic> j) => ThoInHT(
        id: asString(j['id']),
        hoTen: asString(j['hoTen']),
        dangLam: asInt(j['dangLam']),
        hop: asInt(j['hop']),
      );
}

class DsDonHT {
  const DsDonHT({required this.tong, required this.trang, required this.moiTrang, required this.dem, required this.ds, required this.thoIn});

  final int tong;
  final int trang;
  final int moiTrang;
  final Map<String, int> dem;
  final List<DonHT> ds;
  final List<ThoInHT> thoIn;

  int get soTrang => moiTrang <= 0 ? 1 : ((tong + moiTrang - 1) ~/ moiTrang).clamp(1, 9999);

  factory DsDonHT.fromJson(Map<String, dynamic> j) => DsDonHT(
        tong: asInt(j['tong']),
        trang: asInt(j['trang'], 1),
        moiTrang: asInt(j['moiTrang'], 30),
        dem: asMap(j['dem']).map((k, v) => MapEntry(k, asInt(v))),
        ds: asList(j['ds'], DonHT.fromJson),
        thoIn: asList(j['thoIn'], ThoInHT.fromJson),
      );
}

// ── Phân việc ────────────────────────────────────────────────────────────────────────────────────

class NhomMauHT {
  const NhomMauHT({required this.mauHop, required this.mauChu, required this.ten, required this.hop});

  final String mauHop;
  final String mauChu;
  final int ten;
  final int hop;

  factory NhomMauHT.fromJson(Map<String, dynamic> j) => NhomMauHT(
        mauHop: asString(j['mauHop']),
        mauChu: asString(j['mauChu']),
        ten: asInt(j['ten']),
        hop: asInt(j['hop']),
      );
}

class DsViecHT {
  const DsViecHT({required this.ds, required this.dem, required this.nhomMau, required this.duocPhan, required this.thoIn});

  final List<MucHT> ds;

  /// trangThaiIn → (số tên, số hộp).
  final Map<String, (int, int)> dem;
  final List<NhomMauHT> nhomMau;
  final bool duocPhan;
  final List<ThoInHT> thoIn;

  factory DsViecHT.fromJson(Map<String, dynamic> j) => DsViecHT(
        ds: asList(j['ds'], MucHT.fromJson),
        dem: asMap(j['dem']).map((k, v) => MapEntry(k, (asInt(asMap(v)['ten']), asInt(asMap(v)['hop'])))),
        nhomMau: asList(j['nhomMau'], NhomMauHT.fromJson),
        duocPhan: asBool(j['duocPhan']),
        thoIn: asList(j['thoIn'], ThoInHT.fromJson),
      );
}

// ── Fulfillment ──────────────────────────────────────────────────────────────────────────────────

class HopFulHT {
  const HopFulHT({
    required this.id,
    required this.soTem,
    required this.ten,
    required this.soLuong,
    required this.mauHop,
    required this.mauChu,
    required this.tenSp,
    required this.tenShop,
    required this.diaChi,
    required this.inXong,
    required this.chanIn,
    required this.kiemHang,
    required this.coDa,
    required this.maTem,
    required this.kho,
  });

  final String id;
  final int soTem;
  final String ten;
  final int soLuong;
  final String mauHop;
  final String mauChu;
  final String? tenSp;
  final String? tenShop;
  final String? diaChi;
  final bool inXong;
  final bool chanIn;
  final bool kiemHang;
  final bool coDa;

  /// `<OD>-<thứ tự>`; null = chưa có mã OD (tem in số tem 8 chữ số).
  final String? maTem;
  final int kho;

  String get maTrenTem => maTem ?? soTem.toString().padLeft(8, '0');

  factory HopFulHT.fromJson(Map<String, dynamic> j) => HopFulHT(
        id: asString(j['id']),
        soTem: asInt(j['soTem']),
        ten: asString(j['ten']),
        soLuong: asInt(j['soLuong'], 1),
        mauHop: asString(j['mauHop']),
        mauChu: asString(j['mauChu']),
        tenSp: asStringOrNull(j['tenSp']),
        tenShop: asStringOrNull(j['tenShop']),
        diaChi: asStringOrNull(j['diaChi']),
        inXong: asBool(j['inXong']),
        chanIn: asBool(j['chanIn']),
        kiemHang: asBool(j['kiemHang']),
        coDa: asBool(j['coDa']),
        maTem: asStringOrNull(j['maTem']),
        kho: asInt(j['kho']),
      );
}

class KienFulHT {
  const KienFulHT({
    required this.id,
    required this.maOD,
    required this.dsDon,
    required this.khach,
    required this.taoLuc,
    required this.han,
    required this.dongLuc,
    required this.tinhTrang,
    required this.soNgayTre,
    required this.cod,
    required this.soHop,
    required this.dsMuc,
    required this.daThanhToan,
    required this.ngoaiFul,
    required this.tuSaoLuu,
  });

  final String id;
  final String? maOD;

  /// (id đơn, mã HT-…).
  final List<(String, String)> dsDon;
  final String khach;
  final DateTime? taoLuc;
  final DateTime? han;
  final DateTime? dongLuc;
  final String tinhTrang;
  final int soNgayTre;
  final int cod;
  final int soHop;
  final List<HopFulHT> dsMuc;
  final bool daThanhToan;
  final bool ngoaiFul;
  final bool tuSaoLuu;

  String get maHien => maOD ?? dsDon.map((d) => d.$2).join(', ');
  int get soInXong => dsMuc.where((m) => m.inXong).length;
  int get soKiem => dsMuc.where((m) => m.kiemHang).length;
  bool get daDong => dongLuc != null;

  factory KienFulHT.fromJson(Map<String, dynamic> j) => KienFulHT(
        id: asString(j['id']),
        maOD: asStringOrNull(j['maOD']),
        dsDon: asMapList(j['dsDon']).map((d) => (asString(d['id']), asString(d['maDon']))).toList(),
        khach: asString(j['khach']),
        taoLuc: asDate(j['taoLuc']),
        han: asDate(j['han']),
        dongLuc: asDate(j['dongLuc']),
        tinhTrang: asString(j['tinhTrang']),
        soNgayTre: asInt(j['soNgayTre']),
        cod: asInt(j['cod']),
        soHop: asInt(j['soHop']),
        dsMuc: asList(j['dsMuc'], HopFulHT.fromJson),
        daThanhToan: asBool(j['daThanhToan']),
        ngoaiFul: asBool(j['ngoaiFul']),
        tuSaoLuu: asBool(j['tuSaoLuu']),
      );
}

class BaoCaoFulHT {
  const BaoCaoFulHT({
    required this.thang,
    required this.laAdmin,
    required this.dsKhach,
    required this.tongHop,
    required this.codConNo,
    required this.phiConLai,
    required this.ds,
    required this.saoLuu,
  });

  final String thang;
  final bool laAdmin;

  /// (id, họ tên).
  final List<(String, String)> dsKhach;
  final Map<String, dynamic> tongHop;
  final int codConNo;
  final int phiConLai;
  final List<KienFulHT> ds;
  final List<KienFulHT> saoLuu;

  factory BaoCaoFulHT.fromJson(Map<String, dynamic> j) {
    final tt = asMap(j['thanhToan']);
    return BaoCaoFulHT(
      thang: asString(j['thang']),
      laAdmin: asBool(j['laAdmin']),
      dsKhach: asMapList(j['dsKhach']).map((k) => (asString(k['id']), asString(k['hoTen']))).toList(),
      tongHop: asMap(j['tongHop']),
      codConNo: asInt(tt['codConNo']),
      phiConLai: asInt(tt['phiConLai']),
      ds: asList(j['ds'], KienFulHT.fromJson),
      saoLuu: asList(j['saoLuu'], KienFulHT.fromJson),
    );
  }
}

class KetQuaQuetTemHT {
  const KetQuaQuetTemHT({required this.ten, required this.maOD, required this.khach, required this.daQuetTruoc, required this.xong, required this.tong});

  final String ten;
  final String? maOD;
  final String khach;
  final bool daQuetTruoc;
  final int xong;
  final int tong;

  factory KetQuaQuetTemHT.fromJson(Map<String, dynamic> j) {
    final td = asMap(j['tienDo']);
    return KetQuaQuetTemHT(
      ten: asString(j['ten']),
      maOD: asStringOrNull(j['maOD']),
      khach: asString(j['khach']),
      daQuetTruoc: asBool(j['daQuetTruoc']),
      xong: asInt(td['xong']),
      tong: asInt(td['tong']),
    );
  }
}

// ── Đóng hàng (phiên + video) ────────────────────────────────────────────────────────────────────

class HopPhienHT {
  const HopPhienHT({
    required this.id,
    required this.ten,
    required this.soLuong,
    required this.maTem,
    required this.mauHop,
    required this.mauChu,
    required this.tenSp,
    required this.ngan,
    required this.yeuCau,
    required this.daQuet,
  });

  final String id;
  final String ten;
  final int soLuong;
  final String maTem;
  final String mauHop;
  final String mauChu;
  final String? tenSp;
  final String ngan;
  final List<String> yeuCau;
  final bool daQuet;

  factory HopPhienHT.fromJson(Map<String, dynamic> j) => HopPhienHT(
        id: asString(j['id']),
        ten: asString(j['ten']),
        soLuong: asInt(j['soLuong'], 1),
        maTem: asString(j['maTem']),
        mauHop: asString(j['mauHop']),
        mauChu: asString(j['mauChu']),
        tenSp: asStringOrNull(j['tenSp']),
        ngan: asString(j['ngan']),
        yeuCau: (j['yeuCau'] is List ? j['yeuCau'] as List : const []).map((e) => '$e').toList(),
        daQuet: asBool(j['daQuet']),
      );
}

class PhienDongHangHT {
  const PhienDongHangHT({
    required this.id,
    required this.trangThai,
    required this.maBatDau,
    required this.maVanDon,
    required this.batDauLuc,
    required this.muc,
  });

  final String id;

  /// `dangDong` | `xong` | `huy`.
  final String trangThai;
  final String maBatDau;
  final String? maVanDon;
  final DateTime? batDauLuc;
  final List<HopPhienHT> muc;

  int get soDaQuet => muc.where((m) => m.daQuet).length;
  bool get du => muc.isNotEmpty && soDaQuet == muc.length;
  String get maHien => maVanDon ?? maBatDau;

  factory PhienDongHangHT.fromJson(Map<String, dynamic> j) => PhienDongHangHT(
        id: asString(j['id']),
        trangThai: asString(j['trangThai']),
        maBatDau: asString(j['maBatDau']),
        maVanDon: asStringOrNull(j['maVanDon']),
        batDauLuc: asDate(j['batDauLuc']),
        muc: asList(j['muc'], HopPhienHT.fromJson),
      );
}

/// Kết quả `POST /dong-hang/phien`: đơn tìm được + phiên vừa mở.
class MoPhienHT {
  const MoPhienHT({required this.donId, required this.maDon, required this.khach, required this.ghiChu, required this.phien});

  final String donId;
  final String maDon;
  final String khach;
  final String? ghiChu;
  final PhienDongHangHT phien;

  factory MoPhienHT.fromJson(Map<String, dynamic> j) {
    final don = asMap(j['don']);
    return MoPhienHT(
      donId: asString(don['id']),
      maDon: maDonHT(asInt(don['soDon'])),
      khach: asString(asMap(don['taiKhoan'])['hoTen']),
      ghiChu: asStringOrNull(don['ghiChu']),
      phien: PhienDongHangHT.fromJson(asMap(j['phien'])),
    );
  }
}

/// Kết quả quét một mã trong phiên: `boQua` | `khop` | `trung` | `saiDon` | `la`.
class QuetPhienHT {
  const QuetPhienHT({required this.loai, required this.ma, required this.ten, required this.ghiChu, required this.phien});

  final String loai;
  final String ma;
  final String? ten;
  final String? ghiChu;
  final PhienDongHangHT? phien;

  factory QuetPhienHT.fromJson(Map<String, dynamic> j) => QuetPhienHT(
        loai: asString(j['loai']),
        ma: asString(j['ma']),
        ten: asStringOrNull(j['ten']),
        ghiChu: asStringOrNull(j['ghiChu']),
        phien: j['phien'] is Map ? PhienDongHangHT.fromJson(asMap(j['phien'])) : null,
      );
}

class PhienGanDayHT {
  const PhienGanDayHT({
    required this.id,
    required this.ma,
    required this.soDon,
    required this.khach,
    required this.nguoiDong,
    required this.trangThai,
    required this.batDauLuc,
    required this.soSanPham,
    required this.ghiChu,
    required this.video,
  });

  final String id;
  final String ma;
  final int soDon;
  final String khach;
  final String nguoiDong;
  final String trangThai;
  final DateTime? batDauLuc;
  final int soSanPham;
  final String? ghiChu;
  final List<VideoHT> video;

  factory PhienGanDayHT.fromJson(Map<String, dynamic> j) => PhienGanDayHT(
        id: asString(j['id']),
        ma: asStringOrNull(j['maVanDon']) ?? asString(j['maBatDau']),
        soDon: asInt(j['soDon']),
        khach: asString(j['khach']),
        nguoiDong: asString(j['tenNguoiDong']),
        trangThai: asString(j['trangThai']),
        batDauLuc: asDate(j['batDauLuc']),
        soSanPham: asInt(j['soSanPham']),
        ghiChu: asStringOrNull(j['ghiChu']),
        video: asList(j['video'], VideoHT.fromJson),
      );
}
