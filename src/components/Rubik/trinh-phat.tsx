'use client';

import React, { useEffect, useMemo, useRef, useState } from 'react';
import { ChevronLeft, ChevronRight, Pause, Play, RotateCcw, SkipForward } from 'lucide-react';
import { type TrangThai, apBuoc, dao, tachBuoc } from './cube';
import { Khoi3D, type Khoi3DRef } from './khoi-3d';

/** Thời gian một bước quay ở tốc độ 1×. Thanh trượt chỉnh 0.25× (chậm nhất) … 3×. */
const MS_1X = 420;
export const TOC_MIN = 0.25;
export const TOC_MAX = 3;
const KHOA_TOC = 'rubik.toc';

function docToc(): number {
  try {
    const v = Number(localStorage.getItem(KHOA_TOC));
    if (v >= TOC_MIN && v <= TOC_MAX) return v;
  } catch {
    /* trình duyệt chặn lưu */
  }
  return 1;
}

/** Tốc độ dùng chung mọi trình phát, nhớ qua lần mở sau. */
export function useTocDo(): [number, (v: number) => void] {
  const [toc, setToc] = useState(1);
  useEffect(() => {
    // eslint-disable-next-line react-hooks/set-state-in-effect
    setToc(docToc());
  }, []);
  return [
    toc,
    (v: number) => {
      setToc(v);
      try {
        localStorage.setItem(KHOA_TOC, String(v));
      } catch {
        /* bỏ qua */
      }
    },
  ];
}

/** Thanh trượt tốc độ hoạt hình. */
export function ThanhTocDo({ toc, onDoi }: { toc: number; onDoi: (v: number) => void }) {
  return (
    <label className="flex w-full max-w-xs items-center gap-2 text-xs text-slate-400">
      <span className="shrink-0">Tốc độ</span>
      <input
        type="range"
        min={TOC_MIN}
        max={TOC_MAX}
        step={0.25}
        value={toc}
        onChange={(e) => onDoi(Number(e.target.value))}
        className="h-1.5 min-w-0 flex-1 cursor-pointer accent-fuchsia-500"
        aria-label="Tốc độ hoạt hình"
      />
      <span className="w-11 shrink-0 text-right font-mono font-semibold tabular-nums text-slate-100">{toc}×</span>
    </label>
  );
}

/** Hướng quay của từng mặt, tả theo góc nhìn cầm cục với mặt trước hướng vào mình. */
const HUONG: Record<string, [string, string]> = {
  R: ['Mặt PHẢI: cột phải đẩy LÊN', 'Mặt PHẢI: cột phải kéo XUỐNG'],
  L: ['Mặt TRÁI: cột trái kéo XUỐNG', 'Mặt TRÁI: cột trái đẩy LÊN'],
  U: ['Mặt TRÊN: hàng trên gạt sang TRÁI', 'Mặt TRÊN: hàng trên gạt sang PHẢI'],
  D: ['Mặt DƯỚI: hàng dưới gạt sang PHẢI', 'Mặt DƯỚI: hàng dưới gạt sang TRÁI'],
  F: ['Mặt TRƯỚC: xoay theo chiều kim đồng hồ (như vặn vô lăng sang phải)', 'Mặt TRƯỚC: xoay ngược chiều kim đồng hồ (vô lăng sang trái)'],
  B: [
    'Mặt SAU: nhìn từ trước là NGƯỢC chiều kim đồng hồ — hàng trên của mặt sau chạy sang TRÁI',
    'Mặt SAU: nhìn từ trước là THUẬN chiều kim đồng hồ — hàng trên của mặt sau chạy sang PHẢI',
  ],
};

export function moTaBuoc(b: string): string {
  const h = HUONG[b[0]];
  if (!h) return '';
  if (b.endsWith('2')) return `${h[0].split(':')[0]}: quay nửa vòng (180°, chiều nào cũng được)`;
  return b.endsWith("'") ? h[1] : h[0];
}

/** Khối 3D + điều khiển chạy công thức `alg` từ thế `batDau`. `mo(s)` = ô vẽ xám ở thế s. */
export function TrinhPhat({
  batDau,
  alg,
  mo,
  kichThuoc = 300,
  chuThich = false,
}: {
  batDau: TrangThai;
  alg: string;
  mo?: (s: TrangThai) => Set<number>;
  kichThuoc?: number;
  /** Chữ to + dòng tả hướng quay của bước kế tiếp (dùng cho chuỗi xáo). */
  chuThich?: boolean;
}) {
  const buoc = useMemo(() => tachBuoc(alg), [alg]);
  const cacThe = useMemo(() => {
    const ds = [batDau];
    for (const b of buoc) ds.push(apBuoc(ds[ds.length - 1], b));
    return ds;
  }, [batDau, buoc]);
  const [i, setI] = useState(0);
  const [chay, setChay] = useState(false);
  const [toc, setToc] = useTocDo();
  // Ref để kéo thanh tốc độ khi đang chạy có tác dụng ngay ở bước kế tiếp.
  const msRef = useRef(MS_1X);
  useEffect(() => {
    msRef.current = MS_1X / toc;
  }, [toc]);
  const khoi = useRef<Khoi3DRef>(null);
  const ban = useRef(false);
  const iRef = useRef(0);
  const datI = (v: number) => {
    iRef.current = v;
    setI(v);
  };

  // Đổi công thức / thế đầu → về bước 0.
  useEffect(() => {
    iRef.current = 0;
    // eslint-disable-next-line react-hooks/set-state-in-effect
    setI(0);
    setChay(false);
  }, [cacThe]);

  const toi = async () => {
    const hien = iRef.current;
    if (ban.current || hien >= buoc.length) return false;
    ban.current = true;
    await khoi.current?.quay(buoc[hien], msRef.current);
    datI(hien + 1);
    ban.current = false;
    return true;
  };
  const lui = async () => {
    const hien = iRef.current;
    if (ban.current || hien <= 0) return;
    ban.current = true;
    await khoi.current?.quay(dao(buoc[hien - 1]), msRef.current);
    datI(hien - 1);
    ban.current = false;
  };

  useEffect(() => {
    if (!chay) return;
    let huy = false;
    (async () => {
      if (iRef.current >= buoc.length) {
        datI(0);
        await new Promise((r) => setTimeout(r, 350));
      }
      while (!huy && iRef.current < buoc.length) {
        const ok = await toi();
        if (!ok) await new Promise((r) => setTimeout(r, 30));
        // Đợi React vẽ thế mới trước khi quay bước tiếp.
        await new Promise((r) => requestAnimationFrame(() => r(null)));
        await new Promise((r) => setTimeout(r, msRef.current * 0.15));
      }
      if (!huy) setChay(false);
    })();
    return () => {
      huy = true;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [chay]);

  const s = cacThe[Math.min(i, cacThe.length - 1)];
  const nut = 'flex size-9 items-center justify-center rounded-xl bg-white/5 text-slate-200 ring-1 ring-white/10 transition hover:bg-white/10 disabled:opacity-40';

  return (
    <div className="flex flex-col items-center gap-3">
      <Khoi3D ref={khoi} s={s} kichThuoc={kichThuoc} mo={mo?.(s)} />
      <div className={`flex flex-wrap justify-center gap-1 font-mono ${chuThich ? 'text-lg font-semibold' : 'text-sm'}`}>
        {buoc.map((b, k) => (
          <button
            key={k}
            type="button"
            onClick={() => {
              if (ban.current) return;
              setChay(false);
              datI(k + 1);
            }}
            className={`rounded-md px-1.5 py-0.5 transition ${
              k === i - 1 ? 'bg-fuchsia-500 text-white' : k < i ? 'text-slate-500' : 'text-slate-100 hover:bg-white/10'
            }`}
          >
            {b}
          </button>
        ))}
      </div>
      {chuThich && (
        <div className="min-h-[3.25rem] w-full rounded-2xl bg-black/30 px-4 py-2 text-center ring-1 ring-white/5">
          {i < buoc.length ? (
            <>
              <div className="text-xs text-slate-500">
                Bước {i + 1}/{buoc.length} — làm tiếp: <b className="font-mono text-base text-fuchsia-300">{buoc[i]}</b>
              </div>
              <div className="text-sm font-semibold text-slate-100">{moTaBuoc(buoc[i])}</div>
            </>
          ) : (
            <div className="py-2 text-sm font-semibold text-emerald-300">Xong chuỗi — cục của bạn phải giống khối trên.</div>
          )}
        </div>
      )}
      <div className="flex items-center gap-1.5">
        <button
          type="button"
          className={nut}
          title="Về đầu"
          onClick={() => {
            if (ban.current) return;
            setChay(false);
            datI(0);
          }}
        >
          <RotateCcw size={16} />
        </button>
        <button type="button" className={nut} title="Lùi một bước" onClick={() => void lui()} disabled={chay || i === 0}>
          <ChevronLeft size={18} />
        </button>
        <button
          type="button"
          className="flex h-9 items-center gap-1.5 rounded-xl bg-fuchsia-500 px-4 text-sm font-semibold text-white shadow-lg shadow-fuchsia-500/25 transition hover:bg-fuchsia-400"
          onClick={() => setChay((c) => !c)}
        >
          {chay ? <Pause size={16} /> : <Play size={16} />} {chay ? 'Dừng' : i >= buoc.length ? 'Chạy lại' : 'Chạy'}
        </button>
        <button type="button" className={nut} title="Tới một bước" onClick={() => void toi()} disabled={chay || i >= buoc.length}>
          <ChevronRight size={18} />
        </button>
        <button
          type="button"
          className={nut}
          title="Tới cuối"
          onClick={() => {
            if (ban.current) return;
            setChay(false);
            datI(buoc.length);
          }}
        >
          <SkipForward size={16} />
        </button>
      </div>
      <ThanhTocDo toc={toc} onDoi={setToc} />
      <div className="text-xs text-slate-500">Kéo khối để xoay, nháy đúp để về góc cũ</div>
    </div>
  );
}
