import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/config/app_settings.dart';
import '../../data/repositories/hop_ten_repository.dart';

/// Một video đóng hàng quay xong trên điện thoại, chờ gửi về máy chủ.
///
/// Quay xong là ghi vào hàng đợi trước rồi mới gửi — mất mạng / tắt app giữa chừng thì file vẫn nằm
/// trong thư mục của app, lần sau mở app tự gửi tiếp từ đoạn đã gửi được (server bỏ qua đoạn trùng).
class VideoCho {
  const VideoCho({
    required this.id,
    required this.duongDan,
    required this.donId,
    required this.nhan,
    required this.soGiay,
    required this.taoLuc,
    this.maVanDon,
    this.phienId,
    this.videoId,
    this.doanDaGui = 0,
    this.tongDoan = 0,
    this.loi,
  });

  final String id;
  final String duongDan;
  final String donId;

  /// Mô tả hiện trong danh sách, vd "OD123… · Nguyễn A".
  final String nhan;
  final int soGiay;
  final DateTime taoLuc;
  final String? maVanDon;
  final String? phienId;

  /// Id video trên server, có sau lần gửi đầu.
  final String? videoId;
  final int doanDaGui;
  final int tongDoan;
  final String? loi;

  VideoCho copyWith({String? videoId, int? doanDaGui, int? tongDoan, String? loi, bool xoaLoi = false}) => VideoCho(
        id: id,
        duongDan: duongDan,
        donId: donId,
        nhan: nhan,
        soGiay: soGiay,
        taoLuc: taoLuc,
        maVanDon: maVanDon,
        phienId: phienId,
        videoId: videoId ?? this.videoId,
        doanDaGui: doanDaGui ?? this.doanDaGui,
        tongDoan: tongDoan ?? this.tongDoan,
        loi: xoaLoi ? null : (loi ?? this.loi),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'duongDan': duongDan,
        'donId': donId,
        'nhan': nhan,
        'soGiay': soGiay,
        'taoLuc': taoLuc.toIso8601String(),
        'maVanDon': maVanDon,
        'phienId': phienId,
        'videoId': videoId,
        'doanDaGui': doanDaGui,
        'tongDoan': tongDoan,
        'loi': loi,
      };

  factory VideoCho.fromJson(Map<String, dynamic> j) => VideoCho(
        id: '${j['id']}',
        duongDan: '${j['duongDan']}',
        donId: '${j['donId']}',
        nhan: '${j['nhan'] ?? ''}',
        soGiay: (j['soGiay'] as num?)?.toInt() ?? 0,
        taoLuc: DateTime.tryParse('${j['taoLuc']}') ?? DateTime.now(),
        maVanDon: j['maVanDon'] as String?,
        phienId: j['phienId'] as String?,
        videoId: j['videoId'] as String?,
        doanDaGui: (j['doanDaGui'] as num?)?.toInt() ?? 0,
        tongDoan: (j['tongDoan'] as num?)?.toInt() ?? 0,
        loi: j['loi'] as String?,
      );
}

class TrangThaiHangDoi {
  const TrangThaiHangDoi({this.ds = const [], this.dangGuiId});

  final List<VideoCho> ds;
  final String? dangGuiId;

  bool get dangGui => dangGuiId != null;
}

const _kHangDoi = 'hop_ten_video_cho';

class HangDoiVideoNotifier extends Notifier<TrangThaiHangDoi> {
  bool _dangChay = false;

  @override
  TrangThaiHangDoi build() {
    final raw = ref.read(sharedPreferencesProvider).getString(_kHangDoi);
    var ds = <VideoCho>[];
    if (raw != null) {
      try {
        ds = (jsonDecode(raw) as List)
            .whereType<Map>()
            .map((e) => VideoCho.fromJson(e.cast<String, dynamic>()))
            .where((v) => File(v.duongDan).existsSync())
            .toList();
      } catch (_) {}
    }
    if (ds.isNotEmpty) Future.microtask(guiTiep);
    return TrangThaiHangDoi(ds: ds);
  }

  Future<void> _luu(List<VideoCho> ds, {String? dangGuiId}) async {
    state = TrangThaiHangDoi(ds: ds, dangGuiId: dangGuiId);
    await ref.read(sharedPreferencesProvider).setString(_kHangDoi, jsonEncode(ds.map((v) => v.toJson()).toList()));
  }

  void _capNhat(VideoCho v, {bool dangGui = true}) {
    final ds = [for (final x in state.ds) x.id == v.id ? v : x];
    unawaited(_luu(ds, dangGuiId: dangGui ? v.id : null));
  }

  Future<void> them(VideoCho v) async {
    await _luu([...state.ds, v], dangGuiId: state.dangGuiId);
    unawaited(guiTiep());
  }

  Future<void> boQua(String id) async {
    final v = state.ds.where((x) => x.id == id).firstOrNull;
    if (v == null || state.dangGuiId == id) return;
    try {
      await File(v.duongDan).delete();
    } catch (_) {}
    await _luu(state.ds.where((x) => x.id != id).toList(), dangGuiId: state.dangGuiId);
  }

  /// Gửi lần lượt mọi video trong hàng đợi. Gọi nhiều lần an toàn (chỉ một vòng chạy).
  Future<void> guiTiep() async {
    if (_dangChay) return;
    _dangChay = true;
    try {
      final repo = ref.read(hopTenRepositoryProvider);
      for (final goc in [...state.ds]) {
        final timThay = state.ds.where((x) => x.id == goc.id).firstOrNull;
        if (timThay == null) continue;
        var v = timThay;
        final file = File(v.duongDan);
        if (!file.existsSync()) {
          await _luu(state.ds.where((x) => x.id != v.id).toList());
          continue;
        }
        _capNhat(v = v.copyWith(xoaLoi: true));
        try {
          if (v.videoId == null) {
            final id = await repo.batDauVideo(
              donId: v.donId,
              mime: 'video/mp4',
              maVanDon: v.maVanDon,
              phienId: v.phienId,
            );
            _capNhat(v = v.copyWith(videoId: id, doanDaGui: 0));
          }
          var tu = v.doanDaGui;
          for (var lan = 0; lan < 2; lan++) {
            try {
              await repo.guiFileVideo(v.videoId!, file, tuDoan: tu, tienDo: (xong, tong) {
                _capNhat(v = v.copyWith(doanDaGui: xong, tongDoan: tong));
              });
              break;
            } on ApiException catch (e) {
              // Server báo thiếu đoạn k (app ghi tiến độ chậm hơn thực tế) → gửi lại từ k.
              final k = RegExp(r'Thiếu đoạn (\d+)').firstMatch(e.message);
              if (k == null || lan > 0) rethrow;
              tu = int.parse(k.group(1)!);
            }
          }
          await repo.xongVideo(v.videoId!, v.soGiay);
          try {
            await file.delete();
          } catch (_) {}
          await _luu(state.ds.where((x) => x.id != v.id).toList());
        } catch (e) {
          final cau = '$e'.replaceFirst('Exception: ', '');
          // Lần trước đã gửi đủ + chốt xong mà chưa kịp xoá khỏi hàng đợi → coi như xong.
          if (cau.contains('Video đã kết thúc')) {
            try {
              await file.delete();
            } catch (_) {}
            await _luu(state.ds.where((x) => x.id != v.id).toList());
            continue;
          }
          // Video đã bị xoá trên server → mở video mới khi gửi lại.
          final lamLai = cau.contains('Không tìm thấy video');
          final moi = lamLai
              ? VideoCho.fromJson({...v.toJson(), 'videoId': null, 'doanDaGui': 0, 'loi': cau})
              : v.copyWith(loi: cau);
          await _luu([for (final x in state.ds) x.id == moi.id ? moi : x]);
        }
      }
    } finally {
      _dangChay = false;
      state = TrangThaiHangDoi(ds: state.ds);
    }
  }
}

final hangDoiVideoProvider = NotifierProvider<HangDoiVideoNotifier, TrangThaiHangDoi>(HangDoiVideoNotifier.new);
