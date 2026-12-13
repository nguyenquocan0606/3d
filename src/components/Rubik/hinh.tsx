'use client';

import React from 'react';
import { MAU, type Mat, PHAP_TUYEN, type TrangThai, type V3, matCuaPhapTuyen, mauTangTren } from './cube';

export const XAM = '#475569';

/** Ô (hàng, cột) trên lưới 5x5 của sơ đồ tầng trên → chỉ số trong `VI_TRI_TANG_TREN`, null = góc trống. */
export function chiSoO(h: number, c: number): number | null {
  if (h >= 1 && h <= 3 && c >= 1 && c <= 3) return (h - 1) * 3 + (c - 1);
  if (h === 0 && c >= 1 && c <= 3) return 9 + (c - 1);
  if (c === 4 && h >= 1 && h <= 3) return 12 + (h - 1);
  if (h === 4 && c >= 1 && c <= 3) return 15 + (3 - c);
  if (c === 0 && h >= 1 && h <= 3) return 18 + (3 - h);
  return null;
}

/** Mũi tên PLL: mảnh ở ô (x,z) tầng trên phải về ô nào. */
export function muiTenPLL(s: TrangThai): { tu: [number, number]; den: [number, number] }[] {
  const theoKhoi = new Map<string, { p: V3; mau: Mat[] }>();
  for (const o of s) {
    if (o.p[1] !== 1) continue;
    const k = o.p.join(',');
    const cu = theoKhoi.get(k) ?? { p: o.p, mau: [] };
    cu.mau.push(o.c);
    theoKhoi.set(k, cu);
  }
  const ra: { tu: [number, number]; den: [number, number] }[] = [];
  for (const { p, mau } of theoKhoi.values()) {
    if (mau.length < 2) continue;
    const nha = mau.reduce<V3>((t, m) => [t[0] + PHAP_TUYEN[m][0], t[1] + PHAP_TUYEN[m][1], t[2] + PHAP_TUYEN[m][2]], [0, 0, 0]);
    if (nha[0] !== p[0] || nha[2] !== p[2]) ra.push({ tu: [p[0], p[2]], den: [nha[0], nha[2]] });
  }
  return ra;
}

/**
 * Sơ đồ tầng trên nhìn từ trên xuống (mặt sau ở phía trên). `mau[i]` theo `VI_TRI_TANG_TREN`; null = ô xám.
 * `onBam` có thì các ô bấm được.
 */
export function SoDoTangTren({
  mau,
  kichThuoc = 96,
  muiTen,
  onBam,
  khoaGiua = true,
}: {
  mau: (Mat | null)[];
  kichThuoc?: number;
  muiTen?: { tu: [number, number]; den: [number, number] }[];
  onBam?: (i: number) => void;
  khoaGiua?: boolean;
}) {
  const vien = 0.38;
  const tong = 3 + 2 * vien;
  const don = kichThuoc / tong;
  const toaDo = (k: number) => (k === 0 ? 0 : vien * don + (k - 1) * don);
  const rong = (k: number) => (k === 0 || k === 4 ? vien * don : don);
  const ds: React.ReactNode[] = [];
  for (let h = 0; h < 5; h++)
    for (let c = 0; c < 5; c++) {
      const i = chiSoO(h, c);
      if (i == null) continue;
      const m = mau[i];
      const bamDuoc = onBam && !(khoaGiua && i === 4);
      ds.push(
        <rect
          key={`${h}-${c}`}
          x={toaDo(c) + 1.2}
          y={toaDo(h) + 1.2}
          width={rong(c) - 2.4}
          height={rong(h) - 2.4}
          rx={Math.min(rong(c), rong(h)) * 0.18}
          fill={m ? MAU[m] : XAM}
          className={bamDuoc ? 'cursor-pointer transition-opacity hover:opacity-80' : undefined}
          onClick={bamDuoc ? () => onBam(i) : undefined}
        />,
      );
    }
  const tam = (v: number) => vien * don + (v + 1.5) * don;
  return (
    <svg width={kichThuoc} height={kichThuoc} viewBox={`0 0 ${kichThuoc} ${kichThuoc}`} className="shrink-0 select-none">
      <rect x={vien * don - 1} y={vien * don - 1} width={3 * don + 2} height={3 * don + 2} rx={don * 0.15} fill="#0f172a" />
      {ds}
      {muiTen && muiTen.length > 0 && (
        <g pointerEvents="none">
          <defs>
            <marker id={`mt-${kichThuoc}`} viewBox="0 0 10 10" refX="7" refY="5" markerWidth="4" markerHeight="4" orient="auto-start-reverse">
              <path d="M0,0 L10,5 L0,10 z" fill="#0f172a" />
            </marker>
          </defs>
          {muiTen.map((m, i) => {
            const x1 = tam(m.tu[0]);
            const y1 = tam(m.tu[1]);
            const x2 = tam(m.den[0]);
            const y2 = tam(m.den[1]);
            const dx = x2 - x1;
            const dy = y2 - y1;
            const d = Math.hypot(dx, dy) || 1;
            const lui = don * 0.22;
            return (
              <line
                key={i}
                x1={x1 + (dx / d) * lui}
                y1={y1 + (dy / d) * lui}
                x2={x2 - (dx / d) * lui}
                y2={y2 - (dy / d) * lui}
                stroke="#0f172a"
                strokeWidth={Math.max(1.5, don * 0.09)}
                strokeLinecap="round"
                markerEnd={`url(#mt-${kichThuoc})`}
              />
            );
          })}
        </g>
      )}
    </svg>
  );
}

/** Màu sơ đồ OLL: chỉ vàng / xám. */
export const mauOLL = (s: TrangThai): (Mat | null)[] => mauTangTren(s).map((c) => (c === 'U' ? 'U' : null));
export const mauPLL = (s: TrangThai): (Mat | null)[] => mauTangTren(s);

/** Các ô cần làm xám khi học F2L: mọi mảnh có màu vàng (tầng trên). */
export function oMoF2L(s: TrangThai): Set<number> {
  const coVang = new Set<string>();
  for (const o of s) if (o.c === 'U') coVang.add(o.p.join(','));
  const ra = new Set<number>();
  s.forEach((o, i) => {
    if (coVang.has(o.p.join(','))) ra.add(i);
  });
  return ra;
}

/** OLL: ô tầng trên không phải vàng thì xám. */
export function oMoOLL(s: TrangThai): Set<number> {
  const ra = new Set<number>();
  s.forEach((o, i) => {
    if (o.p[1] === 1 && o.c !== 'U') ra.add(i);
  });
  return ra;
}

/** Hình nhỏ 3 mặt (trên, trước, phải) chiếu đẳng cự — ảnh trường hợp F2L. */
export function HinhNho({ s, mo, kichThuoc = 96 }: { s: TrangThai; mo?: Set<number>; kichThuoc?: number }) {
  const chieu = (v: V3): [number, number] => [(v[0] - v[2]) / Math.SQRT2, -(-v[0] + 2 * v[1] - v[2]) / Math.sqrt(6)];
  const tl = kichThuoc / 5.4;
  const da: React.ReactNode[] = [];
  s.forEach((o, i) => {
    const m = matCuaPhapTuyen(o.n);
    if (m !== 'U' && m !== 'F' && m !== 'R') return;
    const truc = o.n.findIndex((v) => v !== 0);
    const [a, b] = [0, 1, 2].filter((k) => k !== truc);
    const tam: V3 = [o.p[0] + o.n[0] * 0.5, o.p[1] + o.n[1] * 0.5, o.p[2] + o.n[2] * 0.5];
    const goc = [
      [-1, -1],
      [1, -1],
      [1, 1],
      [-1, 1],
    ].map(([u, v]) => {
      const q: V3 = [...tam];
      q[a] += u * 0.44;
      q[b] += v * 0.44;
      const [x, y] = chieu(q);
      return `${(x * tl + kichThuoc / 2).toFixed(1)},${(y * tl + kichThuoc / 2).toFixed(1)}`;
    });
    da.push(<polygon key={i} points={goc.join(' ')} fill={mo?.has(i) ? XAM : MAU[o.c]} stroke="#0f172a" strokeWidth={1} strokeLinejoin="round" />);
  });
  const nen = (pts: V3[]) =>
    pts
      .map((q) => {
        const [x, y] = chieu(q);
        return `${(x * tl + kichThuoc / 2).toFixed(1)},${(y * tl + kichThuoc / 2).toFixed(1)}`;
      })
      .join(' ');
  return (
    <svg width={kichThuoc} height={kichThuoc} viewBox={`0 0 ${kichThuoc} ${kichThuoc}`} className="shrink-0">
      <polygon
        points={nen([
          [-1.5, 1.5, -1.5],
          [1.5, 1.5, -1.5],
          [1.5, -1.5, -1.5],
          [1.5, -1.5, 1.5],
          [-1.5, -1.5, 1.5],
          [-1.5, 1.5, 1.5],
        ])}
        fill="#0f172a"
        stroke="#0f172a"
        strokeWidth={3}
        strokeLinejoin="round"
      />
      {da}
    </svg>
  );
}
