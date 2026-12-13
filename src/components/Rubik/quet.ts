/**
 * Logic quét cục Rubik bằng camera (không phụ thuộc React): phân loại màu ô, ghép 6 mặt thành thế khối,
 * kiểm tra thế có hợp lệ không (lắp được bằng tay), và chuẩn bị chuỗi cho bộ giải Kociemba.
 */
import { type Mat, MAT, PHAP_TUYEN, type TrangThai, type V3, apCongThuc, hangCot, khoiMoi, luoiMat, matCuaPhapTuyen, xoayChuan } from './cube';

export type RGB = [number, number, number];
export type Luoi = Mat[][];

/* ---------------- Màu ---------------- */

function sangLab([r, g, b]: RGB): [number, number, number] {
  const lin = (v: number) => {
    const c = v / 255;
    return c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
  };
  const [R, G, B] = [lin(r), lin(g), lin(b)];
  const x = (R * 0.4124 + G * 0.3576 + B * 0.1805) / 0.95047;
  const y = R * 0.2126 + G * 0.7152 + B * 0.0722;
  const z = (R * 0.0193 + G * 0.1192 + B * 0.9505) / 1.08883;
  const f = (t: number) => (t > 0.008856 ? Math.cbrt(t) : 7.787 * t + 16 / 116);
  const [fx, fy, fz] = [f(x), f(y), f(z)];
  return [116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)];
}

/** Khoảng cách màu: coi nhẹ độ sáng (camera hay tối/chói không đều), coi trọng sắc. */
function khoangCach(a: RGB, b: RGB): number {
  const [l1, a1, b1] = sangLab(a);
  const [l2, a2, b2] = sangLab(b);
  return Math.hypot((l1 - l2) * 0.45, a1 - a2, b1 - b2);
}

/** Màu ô điển hình qua camera điện thoại — được thay dần bằng màu tâm thật sau mỗi lần chụp. */
const MAU_MAC_DINH: Record<Mat, RGB> = {
  U: [220, 215, 30],
  D: [225, 228, 230],
  F: [40, 190, 70],
  B: [30, 90, 200],
  R: [245, 110, 20],
  L: [200, 25, 40],
};

export type BangMau = Record<Mat, RGB>;

const KHOA_CAN = 'rubik.canMau';
const laRgb = (v: unknown): v is RGB => Array.isArray(v) && v.length === 3 && v.every((x) => typeof x === 'number' && x >= 0 && x <= 255);

/** Bảng màu đã cân (lưu trong máy), không có thì null. */
export function docBangMau(): BangMau | null {
  try {
    const v = JSON.parse(localStorage.getItem(KHOA_CAN) ?? 'null') as Record<string, unknown> | null;
    if (v && MAT.every((m) => laRgb(v[m]))) return v as BangMau;
  } catch {
    /* chưa cân / trình duyệt chặn lưu */
  }
  return null;
}
export function luuBangMau(b: BangMau) {
  try {
    localStorage.setItem(KHOA_CAN, JSON.stringify(b));
  } catch {
    /* bỏ qua */
  }
}
export function xoaBangMau() {
  try {
    localStorage.removeItem(KHOA_CAN);
  } catch {
    /* bỏ qua */
  }
}

/** Bảng màu bắt đầu một phiên quét: bảng đã cân nếu có, không thì màu mặc định. */
export const bangMauMoi = (): BangMau => docBangMau() ?? { ...MAU_MAC_DINH };
export const bangMacDinh = (): BangMau => ({ ...MAU_MAC_DINH });

/** Thứ tự cân màu: trắng trước (dễ nhất), rồi các màu có sắc. */
export const THU_TU_CAN: Mat[] = ['D', 'U', 'F', 'B', 'R', 'L'];

/**
 * Ghi nhận màu thật của một màu (vd tâm vừa chụp) — trộn với giá trị cũ để không nhảy quá gắt. Chỉ học khi ô
 * đó đọc ra đúng màu `m`: chụp nhầm mặt (vd bấm tay lúc tâm là xanh dương mà đang chờ vàng) thì bỏ qua, không
 * làm hỏng bảng màu cho các lần đọc sau.
 */
export function hocMau(bang: BangMau, m: Mat, rgb: RGB, ty = 0.7): BangMau {
  if (phanLoai(rgb, bang).m !== m) return bang;
  const cu = bang[m];
  return { ...bang, [m]: cu.map((v, i) => Math.round(v * (1 - ty) + rgb[i] * ty)) as RGB };
}

function hsv([r, g, b]: RGB): [number, number, number] {
  const mx = Math.max(r, g, b);
  const mn = Math.min(r, g, b);
  const d = mx - mn;
  let h = 0;
  if (d) {
    if (mx === r) h = ((g - b) / d) % 6;
    else if (mx === g) h = (b - r) / d + 2;
    else h = (r - g) / d + 4;
    h *= 60;
    if (h < 0) h += 360;
  }
  return [h, mx ? d / mx : 0, mx / 255];
}

/** Phân loại một ô. `tinCay` 0..1 (1 = chắc chắn). */
const lechHue = (a: number, b: number) => {
  const d = Math.abs(a - b) % 360;
  return d > 180 ? 360 - d : d;
};
/** Dưới ngưỡng bão hoà này coi là ô trắng (không có sắc). */
const S_TRANG = 0.28;

/**
 * Khoảng cách màu cho ô Rubik: hai màu đều có sắc thì so chủ yếu theo sắc độ (hue) — ổn định khi sáng/tối thay đổi
 * và tách được màu neon (vàng chanh ~62°, xanh lá chanh ~100°, cam ~20°, đỏ ~3°). Có màu nhạt sắc (trắng) thì so Lab
 * kèm độ bão hoà.
 */
export function khoangCachSac(a: RGB, b: RGB): number {
  const [ha, sa] = hsv(a);
  const [hb, sb] = hsv(b);
  if (sa >= S_TRANG && sb >= S_TRANG) return lechHue(ha, hb) + khoangCach(a, b) * 0.08;
  return khoangCach(a, b) * 0.5 + Math.abs(sa - sb) * 160;
}

/**
 * Ngưỡng bão hoà tách trắng / có sắc, tính theo bảng màu: trắng đã cân hơi ngả màu (đèn vàng) hoặc có màu nhạt
 * (xanh dương dưới đèn) thì ngưỡng dịch theo. Bảng mặc định cho ra `S_TRANG`.
 */
export function nguongTrang(bang: BangMau): number {
  const sTrang = hsv(bang.D)[1];
  const sMin = Math.min(...(['U', 'F', 'B', 'R', 'L'] as Mat[]).map((m) => hsv(bang[m])[1]));
  return Math.max(0.12, Math.min(S_TRANG, sTrang + (sMin - sTrang) * 0.4));
}

/** Bảng màu vừa cân có dùng được không: 5 màu có sắc phải khác sắc độ rõ, trắng phải nhạt hơn hẳn. */
export function kiemTraCanMau(bang: BangMau): string | null {
  const SAC: Mat[] = ['U', 'F', 'B', 'R', 'L'];
  const TEN: Record<Mat, string> = { U: 'vàng', D: 'trắng', F: 'xanh lá', B: 'xanh dương', R: 'cam', L: 'đỏ' };
  for (const m of SAC) if (hsv(bang[m])[1] < hsv(bang.D)[1] + 0.12) return `Ô ${TEN[m]} nhạt gần như ô trắng — thêm sáng (bật đèn) rồi cân lại.`;
  for (let i = 0; i < SAC.length; i++)
    for (let j = i + 1; j < SAC.length; j++)
      if (lechHue(hsv(bang[SAC[i]])[0], hsv(bang[SAC[j]])[0]) < 6)
        return `Màu ${TEN[SAC[i]]} và ${TEN[SAC[j]]} đọc ra gần như nhau — kiểm tra đúng ô rồi cân lại.`;
  return null;
}

export function phanLoai(rgb: RGB, bang: BangMau): { m: Mat; tinCay: number } {
  const [, s, v] = hsv(rgb);
  const nguong = nguongTrang(bang);
  // Trắng: gần như không có sắc (đèn vàng làm trắng hơi ngả vàng nhưng vẫn nhạt sắc).
  if (s < nguong && v > 0.3) return { m: 'D', tinCay: Math.min(1, (nguong - s) / nguong + 0.3) };
  const ds = (['U', 'F', 'B', 'R', 'L'] as Mat[]).map((m) => ({ m, d: khoangCachSac(rgb, bang[m]) })).sort((a, b) => a.d - b.d);
  const tinCay = Math.max(0, Math.min(1, 1 - ds[0].d / (ds[1].d || 1)));
  return { m: ds[0].m, tinCay };
}

/**
 * Gán màu cho cả 54 ô khi đã có đủ 6 mặt: mỗi màu đúng 9 ô, lấy màu tâm thật làm chuẩn — cách này
 * tách cam/đỏ tốt hơn nhiều so với so từng ô với bảng màu cố định.
 */
export function ganMauTheoTam(raw: Record<Mat, RGB[][]>): Record<Mat, Luoi> {
  const tam = Object.fromEntries(MAT.map((m) => [m, raw[m][1][1]])) as Record<Mat, RGB>;
  const ra = Object.fromEntries(MAT.map((m) => [m, [[], [], []] as Mat[][]])) as Record<Mat, Luoi>;
  const conLai: Record<Mat, number> = { U: 8, D: 8, F: 8, B: 8, R: 8, L: 8 };
  const cap: { mat: Mat; h: number; c: number; m: Mat; d: number }[] = [];
  for (const mat of MAT)
    for (let h = 0; h < 3; h++)
      for (let c = 0; c < 3; c++) {
        if (h === 1 && c === 1) {
          ra[mat][h][c] = mat;
          continue;
        }
        for (const m of MAT) {
          const d = khoangCachSac(raw[mat][h][c], tam[m]);
          cap.push({ mat, h, c, m, d });
        }
      }
  cap.sort((a, b) => a.d - b.d);
  const xong = new Set<string>();
  for (const e of cap) {
    const k = `${e.mat}${e.h}${e.c}`;
    if (xong.has(k) || conLai[e.m] <= 0) continue;
    ra[e.mat][e.h][e.c] = e.m;
    conLai[e.m]--;
    xong.add(k);
  }
  return ra;
}

/* ---------------- Lưới mặt ↔ thế khối ---------------- */

/** Xoay lưới 90° theo chiều kim đồng hồ `k` lần. */
export function xoayLuoi<T>(g: T[][], k = 1): T[][] {
  let r = g;
  for (let i = 0; i < ((k % 4) + 4) % 4; i++) r = [0, 1, 2].map((h) => [0, 1, 2].map((c) => r[2 - c][h]));
  return r;
}

/**
 * Ghép 6 mặt thành thế khối. Hướng đọc mỗi mặt (khớp `hangCot`): 4 mặt bên đọc khi mặt trên (U) ở phía trên;
 * mặt U đọc khi mặt trước (F) ở cạnh dưới; mặt D đọc khi mặt trước ở cạnh trên.
 */
export function tuLuoi(luoi: Record<Mat, Luoi>): TrangThai {
  return khoiMoi().map((o) => {
    const [h, c] = hangCot(o);
    return { p: o.p, n: o.n, c: luoi[matCuaPhapTuyen(o.n)][h][c] };
  });
}

/** Chuỗi 54 ô theo quy ước Kociemba (U R F D L B, mỗi mặt đọc theo hàng). */
export const chuoiMat = (s: TrangThai) => (['U', 'R', 'F', 'D', 'L', 'B'] as Mat[]).map((f) => luoiMat(s, f).flat().join('')).join('');

/* ---------------- Kiểm tra hợp lệ ---------------- */

const DOI_DIEN: Record<Mat, Mat> = { U: 'D', D: 'U', F: 'B', B: 'F', R: 'L', L: 'R' };
const cong = (a: V3, b: V3): V3 => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
const tich = (a: V3, b: V3): V3 => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const vo = (a: V3, b: V3) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const truc = (n: V3) => n.findIndex((v) => v !== 0);

function chanLe(hoanVi: number[]): number {
  const tham = new Array(hoanVi.length).fill(false);
  let le = 0;
  for (let i = 0; i < hoanVi.length; i++) {
    if (tham[i]) continue;
    let j = i;
    let dai = 0;
    while (!tham[j]) {
      tham[j] = true;
      j = hoanVi[j];
      dai++;
    }
    le += dai - 1;
  }
  return le % 2;
}

/**
 * Thế khối có lắp được không. Trả null nếu hợp lệ, ngược lại là câu báo lỗi dễ hiểu.
 * Kiểm: đủ 9 ô mỗi màu, 6 tâm khác nhau, từng mảnh góc/cạnh có thật, xoắn góc, lật cạnh, hoán vị chẵn lẻ.
 */
export function kiemTra(s: TrangThai): string | null {
  const dem: Record<string, number> = {};
  for (const o of s) dem[o.c] = (dem[o.c] ?? 0) + 1;
  const thieu = MAT.filter((m) => dem[m] !== 9);
  if (thieu.length) return 'Mỗi màu phải có đúng 9 ô — kiểm tra lại các ô đọc sai màu.';

  const theoKhoi = new Map<string, typeof s>();
  for (const o of s) {
    const k = o.p.join(',');
    theoKhoi.set(k, [...(theoKhoi.get(k) ?? []), o]);
  }
  const tam = [...theoKhoi.values()].filter((ds) => ds.length === 1);
  if (new Set(tam.map((ds) => ds[0].c)).size !== 6) return 'Hai mặt có cùng màu tâm — chụp lại mặt bị trùng.';
  // Đưa về vàng trên – xanh lá trước để so mảnh với vị trí nhà của nó.
  s = apCongThuc(s, xoayChuan(s));
  if (!s.every((o) => o.p.filter((v) => v !== 0).length !== 1 || o.c === matCuaPhapTuyen(o.n)))
    return 'Màu tâm các mặt không khớp cục chuẩn (vàng đối trắng, xanh lá đối xanh dương, cam đối đỏ).';
  theoKhoi.clear();
  for (const o of s) {
    const k = o.p.join(',');
    theoKhoi.set(k, [...(theoKhoi.get(k) ?? []), o]);
  }

  const viTriGoc: string[] = [];
  const viTriCanh: string[] = [];
  const nhaGoc: string[] = [];
  const nhaCanh: string[] = [];
  let xoan = 0;
  let lat = 0;
  for (const [k, ds] of theoKhoi) {
    if (ds.length === 1) continue;
    const mau = ds.map((o) => o.c);
    if (new Set(mau).size !== mau.length || mau.some((m) => mau.includes(DOI_DIEN[m])))
      return 'Có mảnh mang hai màu không thể đi cùng nhau — kiểm tra lại màu.';
    const nha = mau.reduce<V3>((t, m) => cong(t, PHAP_TUYEN[m]), [0, 0, 0]).join(',');
    const p = ds[0].p;
    if (ds.length === 3) {
      viTriGoc.push(k);
      nhaGoc.push(nha);
      const ud = ds.find((o) => o.c === 'U' || o.c === 'D')!;
      const ny: V3 = [0, p[1], 0];
      if (truc(ud.n) !== 1) {
        const khac = ds.filter((o) => truc(o.n) !== 1).map((o) => o.n);
        const ke = khac.find((n) => vo(tich(ny, n), p) > 0)!;
        xoan += ud.n.every((v, i) => v === ke[i]) ? 1 : 2;
      }
    } else {
      viTriCanh.push(k);
      nhaCanh.push(nha);
      const chinh = ds.find((o) => o.c === 'U' || o.c === 'D') ?? ds.find((o) => o.c === 'F' || o.c === 'B')!;
      const can = p[1] !== 0 ? 1 : 2;
      if (truc(chinh.n) !== can) lat++;
    }
  }
  const dungMot = (vt: string[], nha: string[]) => new Set(nha).size === nha.length && nha.every((n) => vt.includes(n));
  if (!dungMot(viTriGoc, nhaGoc) || !dungMot(viTriCanh, nhaCanh)) return 'Có mảnh bị lặp hoặc không tồn tại — kiểm tra lại màu.';
  if (xoan % 3) return 'Một góc bị xoắn (không lắp được) — thường do đọc sai màu một ô ở góc.';
  if (lat % 2) return 'Một cạnh bị lật (không lắp được) — thường do đọc sai màu một ô ở cạnh.';
  const pg = chanLe(viTriGoc.map((_, i) => viTriGoc.indexOf(nhaGoc[i])));
  const pc = chanLe(viTriCanh.map((_, i) => viTriCanh.indexOf(nhaCanh[i])));
  if (pg !== pc) return 'Hai mảnh bị đổi chỗ cho nhau (không lắp được) — kiểm tra lại màu.';
  return null;
}

/**
 * Hai mặt trên/dưới hay bị chụp lệch hướng. Thế không hợp lệ thì thử xoay U, D (16 cách) — cách nào ra thế
 * hợp lệ thì dùng. Trả lưới đã sửa (hoặc nguyên lưới cũ nếu không cứu được) và lỗi còn lại.
 */
export function suaHuongUD(luoi: Record<Mat, Luoi>): { luoi: Record<Mat, Luoi>; loi: string | null; daSua: boolean } {
  const loi0 = kiemTra(tuLuoi(luoi));
  if (!loi0) return { luoi, loi: null, daSua: false };
  for (let u = 0; u < 4; u++)
    for (let d = 0; d < 4; d++) {
      if (!u && !d) continue;
      const thu = { ...luoi, U: xoayLuoi(luoi.U, u), D: xoayLuoi(luoi.D, d) };
      if (!kiemTra(tuLuoi(thu))) return { luoi: thu, loi: null, daSua: true };
    }
  return { luoi, loi: loi0, daSua: false };
}

/* ---------------- Ảnh chụp một phần (chế độ học) ---------------- */

export type OThay = { p: V3; n: V3; c: Mat };

/** Các ô của mặt `mat` đọc từ lưới chụp (hướng đọc như `tuLuoi`). */
export function oTuLuoi(mat: Mat, g: Luoi): OThay[] {
  return khoiMoi()
    .filter((o) => matCuaPhapTuyen(o.n) === mat)
    .map((o) => {
      const [h, c] = hangCot(o);
      return { p: o.p, n: o.n, c: g[h][c] };
    });
}

const VONG: Mat[] = ['F', 'R', 'B', 'L'];

/** Đổi tên màu các mặt bên sao cho màu `truoc` thành xanh lá (F) — cầm mặt nào ra trước cũng được. */
export function doiVeXanhTruoc(ds: OThay[], truoc: Mat): OThay[] {
  const k = VONG.indexOf(truoc);
  if (k < 0) return ds;
  return ds.map((o) => (VONG.includes(o.c) ? { ...o, c: VONG[(VONG.indexOf(o.c) - k + 4) % 4] } : o));
}

/** Màu mặt bên kế tiếp khi xoay cả khối sang trái (mặt phải ra trước), vàng vẫn ở trên. */
export const matKe = (m: Mat): Mat => VONG[(VONG.indexOf(m) + 1) % 4];
