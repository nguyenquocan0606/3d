import {
  type Mat,
  type TrangThai,
  type V3,
  oTai,
  apCongThuc,
  congThucNguoc,
  dauF2L,
  khoiMoi,
  mauTangTren,
  xoayChuan,
} from './cube';
import { F2L, OLL, PLL, type TruongHop } from './du-lieu';

export type Loai = 'f2l' | 'oll' | 'pll';
export type CaseDu = TruongHop & {
  loai: Loai;
  /** Thế của trường hợp, đúng hướng như công thức bắt đầu (không cần chỉnh U). */
  s: TrangThai;
  /** Công thức đặt trường hợp lên cục đã giải (kèm xoay cả khối về vàng trên – xanh lá trước). */
  setup: string;
};

export const AUF = ['', 'U', 'U2', "U'"] as const;
const DAO_AUF: Record<string, string> = { '': '', U: "U'", U2: 'U2', "U'": 'U' };

function tao(ds: TruongHop[], loai: Loai): CaseDu[] {
  return ds.map((c) => {
    const tho = apCongThuc(khoiMoi(), congThucNguoc(c.alg));
    const r = xoayChuan(tho);
    return { ...c, loai, s: apCongThuc(tho, r), setup: `${congThucNguoc(c.alg)} ${r}`.trim() };
  });
}

export const CASE: Record<Loai, CaseDu[]> = { f2l: tao(F2L, 'f2l'), oll: tao(OLL, 'oll'), pll: tao(PLL, 'pll') };

/** Kết quả nhận diện: trường hợp + bước chỉnh U trước khi làm + thế thật của cục. */
export type KetQua = { c: CaseDu; truoc: string; x: TrangThai };

const ollBit = (s: TrangThai) =>
  mauTangTren(s)
    .map((c) => (c === 'U' ? '1' : '0'))
    .join('');

const BANG_OLL: { bit: string; kq: KetQua }[] = CASE.oll.flatMap((c) =>
  AUF.map((a) => {
    const x = apCongThuc(c.s, a);
    return { bit: ollBit(x), kq: { c, truoc: DAO_AUF[a], x } };
  }),
);

/** OLL: `bit` 21 ký tự (9 ô mặt trên + 12 ô viền, xem `VI_TRI_TANG_TREN`), '1' = vàng. */
export function timOLL(bit: string): { dung: KetQua | null; gan: { kq: KetQua; lech: number }[] } {
  const dung = BANG_OLL.find((e) => e.bit === bit)?.kq ?? null;
  const tot = new Map<string, { kq: KetQua; lech: number }>();
  for (const e of BANG_OLL) {
    let lech = 0;
    for (let i = 0; i < 21; i++) if (e.bit[i] !== bit[i]) lech++;
    const cu = tot.get(e.kq.c.id);
    if (!cu || lech < cu.lech) tot.set(e.kq.c.id, { kq: e.kq, lech });
  }
  const gan = [...tot.values()].sort((a, b) => a.lech - b.lech).slice(0, 4);
  return { dung, gan };
}

const BANG_PLL: { mau: Mat[]; kq: KetQua }[] = CASE.pll.flatMap((c) =>
  AUF.flatMap((sau) =>
    AUF.map((a) => {
      // Cục thật = (U^sau)⁻¹ · công thức⁻¹ · (U^a)⁻¹ → làm U^a, công thức, rồi chỉnh U.
      const tho = apCongThuc(apCongThuc(khoiMoi(), DAO_AUF[sau]), congThucNguoc(c.alg));
      const x = apCongThuc(apCongThuc(tho, xoayChuan(tho)), DAO_AUF[a]);
      return { mau: mauTangTren(x).slice(9), kq: { c, truoc: a, x } };
    }),
  ),
);

const VONG: Mat[] = ['F', 'R', 'B', 'L'];

/**
 * PLL: 12 ô viền tầng trên (thứ tự `VI_TRI_TANG_TREN` từ ô 9), null = chưa tô (bỏ qua khi so).
 * Không phụ thuộc mặt trước đang là màu gì: thử cả 4 cách đổi tên màu xoay vòng.
 */
export function timPLL(o: (Mat | null)[]): KetQua[] {
  const ra = new Map<string, KetQua>();
  for (let doi = 0; doi < 4; doi++) {
    const mau = o.map((c) => (c && VONG.includes(c) ? VONG[(VONG.indexOf(c) + doi) % 4] : c));
    for (const e of BANG_PLL) {
      if (ra.has(e.kq.c.id)) continue;
      if (mau.every((c, i) => c == null || c === e.mau[i])) ra.set(e.kq.c.id, e.kq);
    }
  }
  return [...ra.values()];
}

const BANG_F2L = new Map<string, KetQua>();
for (const c of CASE.f2l)
  for (const a of AUF) {
    const x = apCongThuc(c.s, a);
    const d = dauF2L(x)!;
    if (!BANG_F2L.has(d)) BANG_F2L.set(d, { c, truoc: DAO_AUF[a], x });
  }

/** F2L: `goc` = "UFR:U" (vị trí góc trắng-xanh lá-cam : mặt ô trắng đang nhìn), `canh` = "UF:F" (vị trí cạnh xanh lá-cam : mặt ô xanh lá). */
export function timF2L(goc: string, canh: string): KetQua | null {
  return BANG_F2L.get(`${goc}/${canh}`) ?? null;
}

export function ngauNhien(loai: Loai, ds: CaseDu[] = CASE[loai]): KetQua {
  const c = ds[Math.floor(Math.random() * ds.length)];
  const a = AUF[Math.floor(Math.random() * 4)];
  return { c, truoc: DAO_AUF[a], x: apCongThuc(c.s, a) };
}

export const ketQuaGoc = (c: CaseDu): KetQua => ({ c, truoc: '', x: c.s });

/* ---------------- Khớp từ ảnh chụp (chỉ thấy một phần ô) ---------------- */

/** OLL khi chỉ biết một số ô trong 21 ô: `vang[i]` true = vàng, false = không vàng, null = chưa thấy. */
export function timOLLMotPhan(vang: (boolean | null)[]): { kq: KetQua; lech: number }[] {
  const tot = new Map<string, { kq: KetQua; lech: number }>();
  for (const e of BANG_OLL) {
    let lech = 0;
    for (let i = 0; i < 21; i++) if (vang[i] != null && (e.bit[i] === '1') !== vang[i]) lech++;
    const k = `${e.kq.c.id}|${e.kq.truoc}`;
    const cu = tot.get(k);
    if (!cu || lech < cu.lech) tot.set(k, { kq: e.kq, lech });
  }
  return [...tot.values()].sort((a, b) => a.lech - b.lech);
}

const laCapFR = (mau: string) => mau === 'DFR' || mau === 'FR';
const vungF2L = (p: V3) => p[1] === 1 || (p[0] === 1 && p[2] === 1 && p[1] <= 0);

/**
 * F2L từ các ô đã chụp (màu đã đổi về quy ước xanh lá trước – cam phải). Chỉ xét tầng trên + ô trước-phải.
 * Ô thuộc cặp cần lắp phải đúng màu; mảnh khác (luôn có vàng) không được có ô trắng, và nếu thấy đủ ô thì phải có vàng.
 */
export function timF2LTheoO(thay: { p: V3; n: V3; c: Mat }[]): { kq: KetQua; lech: number }[] {
  const trong = thay.filter((o) => vungF2L(o.p));
  const theoKhoi = new Map<string, typeof trong>();
  for (const o of trong) theoKhoi.set(o.p.join(','), [...(theoKhoi.get(o.p.join(',')) ?? []), o]);
  const ra = new Map<string, { kq: KetQua; lech: number }>();
  for (const kq of BANG_F2L.values()) {
    let lech = 0;
    for (const ds of theoKhoi.values()) {
      const p = ds[0].p;
      const manh = kq.x.filter((o) => o.p[0] === p[0] && o.p[1] === p[1] && o.p[2] === p[2]);
      if (laCapFR(manh.map((o) => o.c).sort().join(''))) {
        for (const o of ds) if (oTai(kq.x, o.p, o.n)!.c !== o.c) lech++;
      } else {
        for (const o of ds) if (o.c === 'D') lech++;
        if (ds.length === manh.length && !ds.some((o) => o.c === 'U')) lech++;
      }
    }
    const k = `${kq.c.id}|${kq.truoc}`;
    const cu = ra.get(k);
    if (!cu || lech < cu.lech) ra.set(k, { kq, lech });
  }
  return [...ra.values()].sort((a, b) => a.lech - b.lech);
}
