import 'json.dart';

/// Trạng thái app "In label FF" trên máy Windows (`GET /api/fulfillment/in-label`).
class MayInLabel {
  const MayInLabel({required this.online, this.ten, this.mayIn, this.lanCuoi});

  final bool online;
  final String? ten;
  final String? mayIn;
  final DateTime? lanCuoi;

  factory MayInLabel.fromJson(Map<String, dynamic> j) => MayInLabel(
        online: asBool(j['online']),
        ten: asStringOrNull(j['ten']),
        mayIn: asStringOrNull(j['mayIn']),
        lanCuoi: DateTime.tryParse(asString(j['lanCuoi']))?.toLocal(),
      );
}

class HopLabel {
  const HopLabel({required this.ten, required this.soLuong, this.tenSp});

  final String ten;
  final int soLuong;
  final String? tenSp;

  factory HopLabel.fromJson(Map<String, dynamic> j) =>
      HopLabel(ten: asString(j['ten']), soLuong: asInt(j['soLuong'], 1), tenSp: asStringOrNull(j['tenSp']));
}

/// Kết quả quét → in label (`POST /api/fulfillment/in-label`).
class KetQuaInLabel {
  const KetQuaInLabel({
    required this.id,
    required this.maOD,
    required this.trangThai,
    required this.message,
    required this.daInTruoc,
    required this.hop,
    required this.may,
    this.loi,
    this.khach,
  });

  final String id;
  final String maOD;

  /// cho | dang-in | xong | loi
  final String trangThai;
  final String message;
  final String? loi;
  final bool daInTruoc;
  final String? khach;
  final List<HopLabel> hop;
  final MayInLabel may;

  bool get xong => trangThai == 'xong';
  bool get coLoi => trangThai == 'loi';

  factory KetQuaInLabel.fromJson(Map<String, dynamic> j) => KetQuaInLabel(
        id: asString(j['id']),
        maOD: asString(j['maOD']),
        trangThai: asString(j['trangThai'], 'cho'),
        message: asString(j['message']),
        loi: asStringOrNull(j['loi']),
        daInTruoc: asBool(j['daInTruoc']),
        khach: asStringOrNull(j['khach']),
        hop: asList(j['hop'], HopLabel.fromJson),
        may: MayInLabel.fromJson(asMap(j['may'])),
      );
}
