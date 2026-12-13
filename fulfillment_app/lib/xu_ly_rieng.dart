import 'package:manage3d/core/api/api_client.dart';
import 'package:manage3d/core/scan/hang_cho_quet.dart';
import 'package:manage3d/data/models/hop_ten.dart';
import 'package:manage3d/data/models/json.dart';
import 'package:manage3d/features/hop_ten/tem_hop.dart';

/// Loại việc hàng chờ chỉ app PDA có: cất kho (kèm tự in tem ID) và thêm mã OD vào phiếu bàn giao.
void dangKyXuLyRieng() {
  boXuLyViecQuet['catKho'] = (ref, v) async {
    final api = ref.read(apiClientProvider);
    final r = await api.post('/api/hop-ten/kho/quet', asMap, body: {'ma': v.ma, 'viTri': asString(v.thamSo['viTri'])});
    final moTa = '${asString(r['ten'])} · ${tenMauHT(asString(r['mauHop']))}/${tenMauHT(asString(r['mauChu']))} · ${asString(r['maDon'])}';
    final khop = asMapList(r['khop']);
    final duoiKhop = khop.isEmpty ? '' : ' · ${khop.length} tên chờ in trùng → bấm Dùng ở Lưu kho';
    if (asBool(r['daCoTruoc'])) return KetQuaViec('${v.ma} đã cất kho trước đó — $moTa$duoiKhop', muc: 'canh', duLieu: r);

    var duoiIn = '';
    final id = asStringOrNull(r['id']);
    final so = asIntOrNull(r['so']);
    if (v.thamSo['tuInId'] == true && id != null && so != null) {
      // Tự in tem ID: lỗi máy in không làm hỏng lượt cất kho — hộp vẫn nằm trong "In bù ID" ở Lưu kho.
      try {
        final tem = await veDsTemKho([
          (so: so, ten: asString(r['ten']), mau: 'Hộp ${tenMauHT(asString(r['mauHop']))} · Chữ ${tenMauHT(asString(r['mauChu']))}'),
        ]);
        await api.post('/api/hop-ten/fulfillment/in-tem', (d) => d, body: {'tem': tem, 'moTa': 'ID kho #$so'});
        await api.post('/api/hop-ten/kho/da-in-id', (d) => d, body: {
          'ids': [id],
        });
        duoiIn = ' · 🖨 đã gửi in ID';
      } catch (e) {
        return KetQuaViec('${asString(r['soKho'])} ← $moTa · ⚠ in ID lỗi: ${'$e'.replaceFirst('Exception: ', '')}', muc: 'canh', duLieu: r);
      }
    }
    return KetQuaViec('${asString(r['soKho'])} ← $moTa$duoiIn$duoiKhop', muc: khop.isEmpty ? 'ok' : 'canh', duLieu: r);
  };

  boXuLyViecQuet['banGiaoThem'] = (ref, v) async {
    final kq = await ref
        .read(apiClientProvider)
        .patch('/api/hop-ten/ban-giao/${v.thamSo['phieuId']}', asMap, body: {'themMa': v.ma});
    final boQua = asMapList(kq['boQua']);
    if (boQua.isNotEmpty) {
      return KetQuaViec('${v.ma}: ${boQua.map((b) => b['lyDo']).join(', ')}', muc: 'canh', duLieu: kq);
    }
    return KetQuaViec('✔ Đã thêm ${v.ma} vào phiếu', duLieu: kq);
  };
}
