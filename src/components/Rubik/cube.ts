/**
 * Mô phỏng khối Rubik 3x3 theo toạ độ: mỗi ô màu (sticker) có vị trí khối con `p` (-1..1) và pháp tuyến `n`.
 * Trục: x sang phải (R), y lên trên (U), z ra trước (F). Màu = mặt ban đầu của ô (U D F B R L).
 * Quy ước màu học CFOP: vàng trên, trắng dưới, xanh lá trước.
 */

export type Mat = 'U' | 'D' | 'F' | 'B' | 'R' | 'L';
export type V3 = [number, number, number];
export type O = { p: V3; n: V3; c: Mat };
export type TrangThai = O[];

export const MAT: Mat[] = ['U', 'R', 'F', 'D', 'L', 'B'];
export const PHAP_TUYEN: Record<Mat, V3> = { U: [0, 1, 0], D: [0, -1, 0], R: [1, 0, 0], L: [-1, 0, 0], F: [0, 0, 1], B: [0, 0, -1] };

export const MAU: Record<Mat, string> = {
  U: '#facc15',
  D: '#f8fafc',
  F: '#16a34a',
  B: '#2563eb',
  R: '#f97316',
  L: '#dc2626',
};
export const TEN_MAU: Record<Mat, string> = { U: 'vàng', D: 'trắng', F: 'xanh lá', B: 'xanh dương', R: 'cam', L: 'đỏ' };

export function matCuaPhapTuyen(n: V3): Mat {
  if (n[1] === 1) return 'U';
  if (n[1] === -1) return 'D';
  if (n[0] === 1) return 'R';
  if (n[0] === -1) return 'L';
  if (n[2] === 1) return 'F';
  return 'B';
}

export function khoiMoi(): TrangThai {
  const ds: TrangThai = [];
  for (const m of MAT) {
    const n = PHAP_TUYEN[m];
    for (let a = -1; a <= 1; a++)
      for (let b = -1; b <= 1; b++) {
        const p: V3 = [0, 0, 0];
        const truc = n.findIndex((v) => v !== 0);
        const khac = [0, 1, 2].filter((i) => i !== truc);
        p[truc] = n[truc];
        p[khac[0]] = a;
        p[khac[1]] = b;
        ds.push({ p, n: [...n] as V3, c: m });
      }
  }
  return ds;
}

/** Quay 90°·k quanh trục (0=x,1=y,2=z) theo chiều dương (tay phải). */
function quay(v: V3, truc: number, k: number): V3 {
  let [x, y, z] = v;
  const lan = ((k % 4) + 4) % 4;
  for (let i = 0; i < lan; i++) {
    if (truc === 0) [y, z] = [-z, y];
    else if (truc === 1) [x, z] = [z, -x];
    else [x, y] = [-y, x];
  }
  return [x, y, z];
}

type DinhNghia = { truc: number; lop: (v: number) => boolean; chieu: number };
// chieu = số lần quay +90° quanh trục dương ứng với 1 lần quay "thuận" của bước đó.
const BUOC: Record<string, DinhNghia> = {
  R: { truc: 0, lop: (v) => v === 1, chieu: -1 },
  L: { truc: 0, lop: (v) => v === -1, chieu: 1 },
  M: { truc: 0, lop: (v) => v === 0, chieu: 1 },
  r: { truc: 0, lop: (v) => v >= 0, chieu: -1 },
  l: { truc: 0, lop: (v) => v <= 0, chieu: 1 },
  x: { truc: 0, lop: () => true, chieu: -1 },
  U: { truc: 1, lop: (v) => v === 1, chieu: -1 },
  D: { truc: 1, lop: (v) => v === -1, chieu: 1 },
  E: { truc: 1, lop: (v) => v === 0, chieu: 1 },
  u: { truc: 1, lop: (v) => v >= 0, chieu: -1 },
  d: { truc: 1, lop: (v) => v <= 0, chieu: 1 },
  y: { truc: 1, lop: () => true, chieu: -1 },
  F: { truc: 2, lop: (v) => v === 1, chieu: -1 },
  B: { truc: 2, lop: (v) => v === -1, chieu: 1 },
  S: { truc: 2, lop: (v) => v === 0, chieu: -1 },
  f: { truc: 2, lop: (v) => v >= 0, chieu: -1 },
  b: { truc: 2, lop: (v) => v <= 0, chieu: 1 },
  z: { truc: 2, lop: () => true, chieu: -1 },
};

/** Tách công thức thành từng bước: "R U2 R' (Rw)" → ["R","U2","R'","r"]. */
export function tachBuoc(alg: string): string[] {
  const ds: string[] = [];
  const re = /([RLUDFBMESrludfbxyz])(w?)(2'|2|'|’)?/g;
  const sach = alg.replace(/[()[\]]/g, ' ');
  let m: RegExpExecArray | null;
  while ((m = re.exec(sach))) {
    let mat = m[1];
    if (m[2] === 'w') mat = mat.toLowerCase();
    const hau = (m[3] ?? '').replace('’', "'").replace("2'", '2');
    ds.push(mat + hau);
  }
  return ds;
}

export function soLanCuaBuoc(b: string): { mat: string; k: number } {
  const mat = b[0];
  const k = b.endsWith('2') ? 2 : b.endsWith("'") ? -1 : 1;
  return { mat, k };
}

/** Trục, lớp bị quay và góc (độ, chiều dương tay phải quanh trục) của một bước — dùng cho hoạt hình. */
export function thongTinBuoc(b: string): { truc: number; lop: (v: number) => boolean; goc: number } | null {
  const { mat, k } = soLanCuaBuoc(b);
  const d = BUOC[mat];
  return d ? { truc: d.truc, lop: d.lop, goc: 90 * d.chieu * k } : null;
}

export function apBuoc(s: TrangThai, b: string): TrangThai {
  const { mat, k } = soLanCuaBuoc(b);
  const d = BUOC[mat];
  if (!d) return s;
  const lan = d.chieu * k;
  return s.map((o) => (d.lop(o.p[d.truc]) ? { p: quay(o.p, d.truc, lan), n: quay(o.n, d.truc, lan), c: o.c } : o));
}

export function apCongThuc(s: TrangThai, alg: string | string[]): TrangThai {
  const ds = typeof alg === 'string' ? tachBuoc(alg) : alg;
  return ds.reduce(apBuoc, s);
}

export function dao(b: string): string {
  if (b.endsWith('2')) return b;
  if (b.endsWith("'")) return b.slice(0, -1);
  return b + "'";
}

export function congThucNguoc(alg: string): string {
  return tachBuoc(alg).reverse().map(dao).join(' ');
}

/** Màu tâm của một mặt. */
export function mauTam(s: TrangThai, m: Mat): Mat {
  const n = PHAP_TUYEN[m];
  return s.find((o) => o.p.every((v, i) => v === n[i]) && o.n.every((v, i) => v === n[i]))!.c;
}

const XOAY_KHOI = ['', 'x', 'x2', "x'", 'z', "z'"].flatMap((a) => ['', 'y', 'y2', "y'"].map((b) => `${a} ${b}`.trim()));

/** Phép xoay cả khối đưa tâm vàng lên trên, tâm xanh lá ra trước. */
export function xoayChuan(s: TrangThai): string {
  return XOAY_KHOI.find((r) => {
    const t = apCongThuc(s, r);
    return mauTam(t, 'U') === 'U' && mauTam(t, 'F') === 'F';
  }) ?? '';
}

export function chuanHoa(s: TrangThai): TrangThai {
  return apCongThuc(s, xoayChuan(s));
}

/** Ô có màu đúng mặt nó đang nằm. */
export const dungCho = (o: O) => o.c === matCuaPhapTuyen(o.n);

export const khoa = (o: { p: V3; n: V3 }) => `${o.p.join(',')}|${o.n.join(',')}`;

export function oTai(s: TrangThai, p: V3, n: V3): O | undefined {
  return s.find((o) => o.p[0] === p[0] && o.p[1] === p[1] && o.p[2] === p[2] && o.n[0] === n[0] && o.n[1] === n[1] && o.n[2] === n[2]);
}

/** Vị trí (hàng, cột) của ô trên lưới 3x3 của mặt nó đang nằm (nhìn thẳng vào mặt). */
export function hangCot(o: { p: V3; n: V3 }): [number, number] {
  const [x, y, z] = o.p;
  switch (matCuaPhapTuyen(o.n)) {
    case 'U':
      return [z + 1, x + 1];
    case 'D':
      return [1 - z, x + 1];
    case 'F':
      return [1 - y, x + 1];
    case 'B':
      return [1 - y, 1 - x];
    case 'R':
      return [1 - y, 1 - z];
    case 'L':
      return [1 - y, z + 1];
  }
}

/** Lưới màu của một mặt (hàng × cột). */
export function luoiMat(s: TrangThai, m: Mat): Mat[][] {
  const g: Mat[][] = [[], [], []];
  for (const o of s) {
    if (matCuaPhapTuyen(o.n) !== m) continue;
    const [h, c] = hangCot(o);
    g[h][c] = o.c;
  }
  return g;
}

/**
 * Tầng trên nhìn từ trên xuống: 9 ô mặt U + 12 ô cạnh tầng trên (B trái→phải nhìn từ trên, R trên→dưới,
 * F phải→trái, L dưới→trên — đi vòng theo chiều kim đồng hồ). Dùng làm "dấu vân tay" OLL/PLL.
 */
export const VI_TRI_TANG_TREN: { p: V3; n: V3 }[] = (() => {
  const ds: { p: V3; n: V3 }[] = [];
  for (let z = -1; z <= 1; z++) for (let x = -1; x <= 1; x++) ds.push({ p: [x, 1, z], n: [0, 1, 0] });
  for (const x of [-1, 0, 1]) ds.push({ p: [x, 1, -1], n: [0, 0, -1] });
  for (const z of [-1, 0, 1]) ds.push({ p: [1, 1, z], n: [1, 0, 0] });
  for (const x of [1, 0, -1]) ds.push({ p: [x, 1, 1], n: [0, 0, 1] });
  for (const z of [1, 0, -1]) ds.push({ p: [-1, 1, z], n: [-1, 0, 0] });
  return ds;
})();

export function mauTangTren(s: TrangThai): Mat[] {
  return VI_TRI_TANG_TREN.map((v) => oTai(s, v.p, v.n)!.c);
}

/** Hai tầng dưới (F2L) đã xong chưa. */
export function f2lXong(s: TrangThai) {
  return s.every((o) => o.p[1] === 1 || dungCho(o));
}

export function daGiai(s: TrangThai) {
  return s.every(dungCho);
}

/** Tên vị trí khối con, vd [1,1,1] → "UFR". */
export function tenViTri(p: V3): string {
  return [p[1] === 1 ? 'U' : p[1] === -1 ? 'D' : '', p[2] === 1 ? 'F' : p[2] === -1 ? 'B' : '', p[0] === 1 ? 'R' : p[0] === -1 ? 'L' : ''].join('');
}

/** F2L ô FR: vị trí + hướng của góc trắng-xanh-cam và cạnh xanh-cam, dạng chuỗi so khớp. */
export function dauF2L(s: TrangThai): string | null {
  const theoKhoi = new Map<string, O[]>();
  for (const o of s) {
    const k = o.p.join(',');
    theoKhoi.set(k, [...(theoKhoi.get(k) ?? []), o]);
  }
  let goc = '';
  let canh = '';
  for (const ds of theoKhoi.values()) {
    const mau = ds.map((o) => o.c).sort().join('');
    if (mau === 'DFR') {
      const w = ds.find((o) => o.c === 'D')!;
      goc = `${tenViTri(w.p)}:${matCuaPhapTuyen(w.n)}`;
    }
    if (mau === 'FR' && ds.length === 2) {
      const g = ds.find((o) => o.c === 'F')!;
      canh = `${tenViTri(g.p)}:${matCuaPhapTuyen(g.n)}`;
    }
  }
  return goc && canh ? `${goc}/${canh}` : null;
}

/** Ngoài cặp ô FR, các phần F2L còn lại (cross + 3 ô kia) đã đúng chỗ; cặp FR và mảnh tầng vàng chỉ nằm ở tầng trên hoặc ô FR. */
export function hopLeF2L(s: TrangThai) {
  const laCap = (_o: O, ds: O[]) => {
    const mau = ds.map((x) => x.c).sort().join('');
    return mau === 'DFR' || mau === 'FR';
  };
  const theoKhoi = new Map<string, O[]>();
  for (const o of s) {
    const k = o.p.join(',');
    theoKhoi.set(k, [...(theoKhoi.get(k) ?? []), o]);
  }
  for (const ds of theoKhoi.values()) {
    const p = ds[0].p;
    const laCapFR = laCap(ds[0], ds);
    const oSlotFR = p[0] === 1 && p[2] === 1 && p[1] <= 0;
    const coVang = ds.some((o) => o.c === 'U');
    if (laCapFR || coVang) {
      if (!(p[1] === 1 || oSlotFR)) return false;
    } else if (!ds.every(dungCho)) return false;
  }
  return true;
}
