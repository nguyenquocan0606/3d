'use client';

import React, { forwardRef, useEffect, useImperativeHandle, useRef, useState } from 'react';
import { MAU, type O, type TrangThai, matCuaPhapTuyen, thongTinBuoc } from './cube';
import { XAM } from './hinh';

export type Khoi3DRef = {
  /** Quay một bước có hoạt hình; xong thì resolve (cha tự đổi `s` sang thế mới). */
  quay: (buoc: string, ms: number) => Promise<void>;
  datGocNhin: (x: number, y: number) => void;
};

const XOAY_MAT: Record<string, string> = {
  F: '',
  B: 'rotateY(180deg)',
  R: 'rotateY(90deg)',
  L: 'rotateY(-90deg)',
  U: 'rotateX(90deg)',
  D: 'rotateX(-90deg)',
};

function bienDoi(o: O, u: number) {
  const tx = (o.p[0] + o.n[0] * 0.5) * u;
  const ty = -(o.p[1] + o.n[1] * 0.5) * u;
  const tz = (o.p[2] + o.n[2] * 0.5) * u;
  return `translate3d(${tx}px,${ty}px,${tz}px) ${XOAY_MAT[matCuaPhapTuyen(o.n)]}`;
}

const GOC_MAC_DINH = { x: -26, y: -36 };

/**
 * Khối Rubik 3D bằng CSS. Kéo chuột / vuốt để xoay góc nhìn. `mo` = chỉ số ô vẽ xám,
 * `noiBat` = chỉ số ô viền sáng, `bamDuoc(o)` + `onBam` cho chọn ô.
 */
export const Khoi3D = forwardRef<
  Khoi3DRef,
  {
    s: TrangThai;
    kichThuoc?: number;
    mo?: Set<number>;
    noiBat?: Set<number>;
    bamDuoc?: (o: O) => boolean;
    onBam?: (o: O, i: number) => void;
    /** Ghi đè màu một số ô (vd ô người dùng vừa chọn). */
    mauRieng?: Map<number, string>;
  }
>(function Khoi3D({ s, kichThuoc = 280, mo, noiBat, bamDuoc, onBam, mauRieng }, ref) {
  const u = kichThuoc / 4.6;
  const [goc, setGoc] = useState(GOC_MAC_DINH);
  const [anim, setAnim] = useState<{ s: TrangThai; buoc: string } | null>(null);
  const lopRef = useRef<HTMLDivElement>(null);
  const choAnim = useRef<{ ms: number; xong: () => void } | null>(null);
  const keo = useRef<{ x: number; y: number; gx: number; gy: number; da: boolean } | null>(null);

  useImperativeHandle(ref, () => ({
    quay: (buoc, ms) =>
      new Promise<void>((xong) => {
        if (!thongTinBuoc(buoc) || ms <= 0) {
          xong();
          return;
        }
        choAnim.current = { ms, xong };
        setAnim({ s, buoc });
      }),
    datGocNhin: (x, y) => setGoc({ x, y }),
  }));

  useEffect(() => {
    if (!anim || !lopRef.current || !choAnim.current) return;
    const tt = thongTinBuoc(anim.buoc)!;
    const ham = ['rotateX', 'rotateY', 'rotateZ'][tt.truc];
    const dau = tt.truc === 1 ? 1 : -1;
    const { ms, xong } = choAnim.current;
    choAnim.current = null;
    const a = lopRef.current.animate([{ transform: `${ham}(0deg)` }, { transform: `${ham}(${dau * tt.goc}deg)` }], {
      duration: ms * (Math.abs(tt.goc) > 90 ? 1.4 : 1),
      easing: 'cubic-bezier(.45,.05,.35,1)',
      fill: 'forwards',
    });
    a.finished.then(xong, xong);
  }, [anim]);

  const dangAnim = anim && anim.s === s ? anim : null;
  const tt = dangAnim ? thongTinBuoc(dangAnim.buoc) : null;

  const veO = (o: O, i: number) => {
    const bam = !!onBam && (!bamDuoc || bamDuoc(o));
    const mau = mauRieng?.get(i) ?? (mo?.has(i) ? XAM : MAU[o.c]);
    return (
      <div
        key={i}
        onClick={
          bam
            ? (e) => {
                if (keo.current?.da) return;
                e.stopPropagation();
                onBam!(o, i);
              }
            : undefined
        }
        className="absolute"
        style={{
          left: -u / 2,
          top: -u / 2,
          width: u,
          height: u,
          transform: bienDoi(o, u),
          backfaceVisibility: 'hidden',
          background: '#0b0f19',
          padding: u * 0.06,
          cursor: bam ? 'pointer' : undefined,
        }}
      >
        <div
          className={`size-full ${bam ? 'transition-[filter] hover:brightness-125' : ''}`}
          style={{
            background: mau,
            borderRadius: u * 0.14,
            boxShadow: noiBat?.has(i) ? `inset 0 0 0 ${Math.max(2, u * 0.08)}px #e879f9` : bam ? 'inset 0 0 0 1.5px rgba(255,255,255,.35)' : undefined,
          }}
        />
      </div>
    );
  };

  const trongLop: React.ReactNode[] = [];
  const ngoaiLop: React.ReactNode[] = [];
  s.forEach((o, i) => {
    if (tt && tt.lop(o.p[tt.truc])) trongLop.push(veO(o, i));
    else ngoaiLop.push(veO(o, i));
  });

  return (
    <div
      className="relative touch-none select-none"
      style={{ width: kichThuoc, height: kichThuoc, perspective: kichThuoc * 3.2 }}
      onPointerDown={(e) => {
        keo.current = { x: e.clientX, y: e.clientY, gx: goc.x, gy: goc.y, da: false };
      }}
      onPointerMove={(e) => {
        const k = keo.current;
        if (!k) return;
        const dx = e.clientX - k.x;
        const dy = e.clientY - k.y;
        if (!k.da && Math.hypot(dx, dy) < 5) return;
        if (!k.da) (e.currentTarget as HTMLElement).setPointerCapture?.(e.pointerId);
        k.da = true;
        setGoc({ x: Math.max(-89, Math.min(89, k.gx - dy * 0.5)), y: k.gy + dx * 0.5 });
      }}
      onPointerUp={() => {
        // Giữ cờ "đã kéo" qua sự kiện click ngay sau đó.
        setTimeout(() => (keo.current = null), 0);
      }}
      onDoubleClick={() => setGoc(GOC_MAC_DINH)}
    >
      <div
        className="absolute left-1/2 top-1/2"
        style={{ transformStyle: 'preserve-3d', transform: `rotateX(${goc.x}deg) rotateY(${goc.y}deg)` }}
      >
        {ngoaiLop}
        {tt && (
          <div ref={lopRef} className="absolute left-0 top-0" style={{ transformStyle: 'preserve-3d', transformOrigin: '0 0 0' }}>
            {trongLop}
          </div>
        )}
      </div>
    </div>
  );
});
