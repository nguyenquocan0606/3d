'use client';

import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { Eye, Loader2, Shuffle, Sparkles, Timer, Trash2 } from 'lucide-react';
import { type TrangThai, apCongThuc, daGiai, khoiMoi, tachBuoc } from './cube';
import { gopBuoc, lamDepXao } from './luyen-cuc-that';
import { chuoiMat } from './quet';
import { TrinhPhat } from './trinh-phat';

const THE = 'rounded-3xl bg-slate-900/70 p-4 ring-1 ring-white/10 backdrop-blur';
const TIEU_DE = 'mb-3 text-xs font-bold uppercase tracking-[0.14em] text-slate-400';

/* ---------------- Scramble ---------------- */

const MAT_XAO = ['R', 'L', 'U', 'D', 'F', 'B'];
const TRUC: Record<string, number> = { R: 0, L: 0, U: 1, D: 1, F: 2, B: 2 };

/** Chuỗi xáo ngẫu nhiên 25 bước: không quay cùng mặt liền nhau, không 3 bước liền cùng trục. */
function xaoNgauNhien(n = 25): string {
  const ds: string[] = [];
  while (ds.length < n) {
    const m = MAT_XAO[Math.floor(Math.random() * 6)];
    const a = ds[ds.length - 1]?.[0];
    const b = ds[ds.length - 2]?.[0];
    if (m === a) continue;
    if (a && b && TRUC[m] === TRUC[a] && TRUC[a] === TRUC[b]) continue;
    ds.push(m + ['', "'", '2'][Math.floor(Math.random() * 3)]);
  }
  return gopBuoc(ds).join(' ');
}

/**
 * Scramble kiểu thi đấu: xáo ngẫu nhiên đủ sâu cho ra một thế gần như ngẫu nhiên, rồi nhờ bộ giải viết lại thành
 * chuỗi ~20 bước cùng tác dụng. Máy chủ lỗi thì dùng luôn chuỗi 25 bước.
 */
async function taoScramble(): Promise<string> {
  return lamDepXao(xaoNgauNhien(30));
}

/* ---------------- Lưu lần giải + thống kê ---------------- */

type Phat = '' | '+2' | 'DNF';
type LanGiai = { id: string; ms: number; phat: Phat; xao: string; luc: number };

const KHOA = 'rubik.lanGiai';
function docLan(): LanGiai[] {
  try {
    const v = JSON.parse(localStorage.getItem(KHOA) ?? '[]') as LanGiai[];
    return Array.isArray(v) ? v : [];
  } catch {
    return [];
  }
}
function ghiLan(ds: LanGiai[]) {
  try {
    localStorage.setItem(KHOA, JSON.stringify(ds.slice(0, 500)));
  } catch {
    /* bỏ qua */
  }
}

/** Thời gian tính điểm (ms), Infinity = DNF. */
const diem = (l: LanGiai) => (l.phat === 'DNF' ? Infinity : l.ms + (l.phat === '+2' ? 2000 : 0));

export function dinhDang(ms: number): string {
  if (!Number.isFinite(ms)) return 'DNF';
  const cs = Math.floor(ms / 10);
  const giay = Math.floor(cs / 100);
  const phut = Math.floor(giay / 60);
  const le = String(cs % 100).padStart(2, '0');
  return phut ? `${phut}:${String(giay % 60).padStart(2, '0')}.${le}` : `${giay}.${le}`;
}

/** Trung bình kiểu WCA (aoN): bỏ lần nhanh nhất và chậm nhất; hơn 1 DNF thì cả trung bình là DNF. */
export function trungBinh(ds: number[], n: number): number | null {
  if (ds.length < n) return null;
  const lay = ds.slice(0, n).sort((a, b) => a - b);
  const bo = Math.max(1, Math.round(n * 0.05));
  const giua = lay.slice(bo, n - bo);
  if (giua.some((v) => !Number.isFinite(v))) return Infinity;
  return giua.reduce((t, v) => t + v, 0) / giua.length;
}

/* ---------------- Đồng hồ ---------------- */

type TrangThaiDH = 'cho' | 'quanSat' | 'chay' | 'xong';
const QUAN_SAT_MS = 15_000;

export function LuyenCaCuc() {
  const [xao, setXao] = useState<string | null>(null);
  const [dangTao, setDangTao] = useState(false);
  const [xemXao3D, setXemXao3D] = useState(false);
  const [coQuanSat, setCoQuanSat] = useState(true);
  const [dh, setDh] = useState<TrangThaiDH>('cho');
  const [bayGio, setBayGio] = useState(0);
  const batDau = useRef(0);
  const phatQuanSat = useRef<Phat>('');
  const [lan, setLan] = useState<LanGiai[]>([]);
  const [giai, setGiai] = useState<{ alg: string; s: TrangThai } | null>(null);
  const [dangGiai, setDangGiai] = useState(false);
  const [loiGiai, setLoiGiai] = useState('');

  useEffect(() => {
    // eslint-disable-next-line react-hooks/set-state-in-effect
    setLan(docLan());
    try {
      setCoQuanSat(localStorage.getItem('rubik.quanSat') !== '0');
    } catch {
      /* bỏ qua */
    }
  }, []);

  const scrambleMoi = useCallback(async () => {
    setDangTao(true);
    setGiai(null);
    setLoiGiai('');
    setDh('cho');
    setBayGio(0);
    const x = await taoScramble();
    setXao(x);
    setDangTao(false);
  }, []);

  useEffect(() => {
    // Mở tab là có scramble đầu tiên.
    // eslint-disable-next-line react-hooks/set-state-in-effect
    void scrambleMoi();
  }, [scrambleMoi]);

  // Đồng hồ chạy (quan sát đếm ngược / giải đếm xuôi).
  useEffect(() => {
    if (dh !== 'chay' && dh !== 'quanSat') return;
    let raf = 0;
    const lap = () => {
      setBayGio(performance.now() - batDau.current);
      raf = requestAnimationFrame(lap);
    };
    raf = requestAnimationFrame(lap);
    return () => cancelAnimationFrame(raf);
  }, [dh]);

  const luu = useCallback(
    (ms: number, phat: Phat) => {
      if (!xao) return;
      const l: LanGiai = { id: `${Date.now()}`, ms: Math.round(ms), phat, xao, luc: Date.now() };
      setLan((cu) => {
        const moi = [l, ...cu];
        ghiLan(moi);
        return moi;
      });
    },
    [xao],
  );

  /** Một lần chạm / phím cách: chuyển sang trạng thái kế tiếp. */
  const bam = useCallback(() => {
    const t = performance.now();
    if (dh === 'cho' || dh === 'xong') {
      if (!xao || dangTao) return;
      if (dh === 'xong') {
        // Đang xem kết quả → bấm là sang scramble mới.
        void scrambleMoi();
        return;
      }
      batDau.current = t;
      phatQuanSat.current = '';
      setBayGio(0);
      setDh(coQuanSat ? 'quanSat' : 'chay');
      return;
    }
    if (dh === 'quanSat') {
      const da = t - batDau.current;
      phatQuanSat.current = da > QUAN_SAT_MS + 2000 ? 'DNF' : da > QUAN_SAT_MS ? '+2' : '';
      batDau.current = t;
      setBayGio(0);
      setDh('chay');
      return;
    }
    // Đang chạy → dừng.
    const ms = t - batDau.current;
    setBayGio(ms);
    setDh('xong');
    luu(ms, phatQuanSat.current);
  }, [dh, xao, dangTao, coQuanSat, luu, scrambleMoi]);

  useEffect(() => {
    const phim = (e: KeyboardEvent) => {
      if (e.code !== 'Space' || e.repeat) return;
      const o = e.target as HTMLElement | null;
      if (o && ['INPUT', 'TEXTAREA', 'BUTTON'].includes(o.tagName)) return;
      e.preventDefault();
      bam();
    };
    window.addEventListener('keydown', phim);
    return () => window.removeEventListener('keydown', phim);
  }, [bam]);

  const datPhat = (id: string, phat: Phat) =>
    setLan((cu) => {
      const moi = cu.map((l) => (l.id === id ? { ...l, phat: l.phat === phat ? '' : phat } : l));
      ghiLan(moi);
      return moi;
    });
  const xoa = (id: string) =>
    setLan((cu) => {
      const moi = cu.filter((l) => l.id !== id);
      ghiLan(moi);
      return moi;
    });

  const xemLoiGiai = async () => {
    if (!xao) return;
    const s = apCongThuc(khoiMoi(), xao);
    setDangGiai(true);
    setLoiGiai('');
    try {
      const res = await fetch('/api/rubik/giai', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ mat: chuoiMat(s) }),
      });
      const j = (await res.json()) as { data?: { loiGiai?: string }; message?: string };
      const alg = j.data?.loiGiai?.trim();
      if (!res.ok || alg == null || !daGiai(apCongThuc(s, alg))) throw new Error(j.message ?? 'Không giải được');
      setGiai({ alg, s });
    } catch (e) {
      setLoiGiai(e instanceof Error ? e.message : 'Lỗi giải');
    } finally {
      setDangGiai(false);
    }
  };

  const tk = useMemo(() => {
    const d = lan.map(diem);
    const hl = d.filter(Number.isFinite);
    return {
      so: lan.length,
      tot: hl.length ? Math.min(...hl) : null,
      ao5: trungBinh(d, 5),
      ao12: trungBinh(d, 12),
      tb: hl.length ? hl.reduce((t, v) => t + v, 0) / hl.length : null,
    };
  }, [lan]);

  const conQuanSat = QUAN_SAT_MS - bayGio;
  const cuoi = lan[0];
  const soHien =
    dh === 'quanSat'
      ? conQuanSat > 0
        ? String(Math.ceil(conQuanSat / 1000))
        : conQuanSat > -2000
          ? '+2'
          : 'DNF'
      : dh === 'xong' && cuoi
        ? dinhDang(diem(cuoi)) + (cuoi.phat === '+2' ? '+' : '')
        : dinhDang(bayGio);

  return (
    <div className="grid gap-4 lg:grid-cols-[minmax(0,1.1fr)_minmax(0,0.9fr)]">
      <div className="space-y-4">
        <div className={THE}>
          <div className="flex items-center justify-between gap-2">
            <div className={`${TIEU_DE} mb-0`}>Scramble · cầm vàng trên, xanh lá trước</div>
            <button
              type="button"
              onClick={() => void scrambleMoi()}
              disabled={dangTao || dh === 'chay' || dh === 'quanSat'}
              className="flex items-center gap-1 rounded-lg px-2 py-1 text-xs text-slate-400 hover:bg-white/10 hover:text-white disabled:opacity-40"
            >
              <Shuffle size={13} /> Scramble mới
            </button>
          </div>
          <div className="mt-2 min-h-[3.5rem] rounded-2xl bg-black/30 px-4 py-3 font-mono text-lg font-semibold leading-relaxed text-white ring-1 ring-white/5 sm:text-xl">
            {dangTao || !xao ? (
              <span className="flex items-center gap-2 text-sm font-normal text-slate-400">
                <Loader2 size={16} className="animate-spin" /> Đang tạo scramble…
              </span>
            ) : (
              xao
            )}
          </div>
          {xao && !dangTao && (
            <div className="mt-2 flex items-center justify-between text-xs text-slate-500">
              <span>{tachBuoc(xao).length} bước</span>
              <button type="button" onClick={() => setXemXao3D((v) => !v)} className="flex items-center gap-1 rounded-lg px-2 py-1 hover:bg-white/10 hover:text-white">
                <Eye size={13} /> {xemXao3D ? 'Ẩn' : 'Xem từng bước xáo trên 3D'}
              </button>
            </div>
          )}
          {xemXao3D && xao && !dangTao && (
            <div className="mt-3">
              <TrinhPhat key={xao} batDau={khoiMoi()} alg={xao} kichThuoc={240} chuThich />
            </div>
          )}
        </div>

        <div
          role="button"
          tabIndex={0}
          onPointerDown={(e) => {
            if ((e.target as HTMLElement).closest('button')) return;
            bam();
          }}
          className={`${THE} flex min-h-[240px] cursor-pointer select-none flex-col items-center justify-center gap-2 transition ${
            dh === 'chay' ? 'bg-emerald-950/60 ring-emerald-400/40' : dh === 'quanSat' ? 'bg-amber-950/50 ring-amber-400/40' : ''
          }`}
          style={{ touchAction: 'manipulation' }}
        >
          <div
            className={`font-mono text-6xl font-black tabular-nums tracking-tight sm:text-7xl ${
              dh === 'quanSat' ? (conQuanSat <= 3000 ? 'text-rose-300' : conQuanSat <= 7000 ? 'text-amber-300' : 'text-amber-100') : dh === 'chay' ? 'text-emerald-200' : 'text-white'
            }`}
          >
            {soHien}
          </div>
          <div className="text-center text-sm text-slate-400">
            {dh === 'cho' && (coQuanSat ? 'Xáo xong thì chạm để bắt đầu 15 giây quan sát' : 'Xáo xong thì chạm để bắt đầu tính giờ')}
            {dh === 'quanSat' && 'Quan sát… chạm khi bắt đầu giải'}
            {dh === 'chay' && 'Chạm để dừng'}
            {dh === 'xong' && 'Chạm để sang scramble mới'}
            <span className="hidden sm:inline"> · hoặc phím cách</span>
          </div>
          {dh === 'xong' && cuoi && (
            <div className="mt-1 flex gap-2">
              {(['+2', 'DNF'] as Phat[]).map((p) => (
                <button
                  key={p}
                  type="button"
                  onClick={() => datPhat(cuoi.id, p)}
                  className={`rounded-xl px-3 py-1.5 text-xs font-bold ring-1 ${cuoi.phat === p ? 'bg-rose-500/25 text-rose-200 ring-rose-400/40' : 'bg-white/5 text-slate-300 ring-white/10'}`}
                >
                  {p}
                </button>
              ))}
              <button
                type="button"
                onClick={() => {
                  xoa(cuoi.id);
                  setDh('cho');
                  setBayGio(0);
                }}
                className="flex items-center gap-1 rounded-xl bg-white/5 px-3 py-1.5 text-xs text-slate-300 ring-1 ring-white/10"
              >
                <Trash2 size={12} /> Xoá lần này
              </button>
            </div>
          )}
          {dh === 'cho' && (
            <label className="mt-1 flex items-center gap-2 text-xs text-slate-500" onPointerDown={(e) => e.stopPropagation()}>
              <input
                type="checkbox"
                checked={coQuanSat}
                onChange={(e) => {
                  setCoQuanSat(e.target.checked);
                  try {
                    localStorage.setItem('rubik.quanSat', e.target.checked ? '1' : '0');
                  } catch {
                    /* bỏ qua */
                  }
                }}
                className="accent-fuchsia-500"
              />
              15 giây quan sát (quá 15s +2, quá 17s DNF — như luật WCA)
            </label>
          )}
        </div>

        {dh === 'xong' && xao && !dangTao && (
          <div className={THE}>
            <div className={TIEU_DE}>Lời giải ngắn nhất cho scramble này</div>
            {giai ? (
              <>
                <div className="mb-2 text-xs text-slate-400">
                  <b className="text-emerald-300">{tachBuoc(giai.alg).length} bước</b> — máy giải (Kociemba), để so sánh; giải tay theo CFOP thường 50–60 bước.
                </div>
                <TrinhPhat key={giai.alg} batDau={giai.s} alg={giai.alg} kichThuoc={260} chuThich />
              </>
            ) : (
              <button
                type="button"
                onClick={() => void xemLoiGiai()}
                disabled={dangGiai}
                className="flex w-full items-center justify-center gap-2 rounded-2xl bg-white/5 py-2.5 text-sm font-semibold text-slate-200 ring-1 ring-white/10 hover:bg-white/10 disabled:opacity-50"
              >
                {dangGiai ? <Loader2 size={16} className="animate-spin" /> : <Sparkles size={16} />} {dangGiai ? 'Đang tìm…' : 'Xem lời giải trên khối 3D'}
              </button>
            )}
            {loiGiai && <div className="mt-2 text-sm text-amber-300">{loiGiai}</div>}
          </div>
        )}
      </div>

      <div className={`${THE} h-fit space-y-3`}>
        <div className={`${TIEU_DE} mb-0 flex items-center gap-1.5`}>
          <Timer size={13} /> Thống kê ({tk.so} lần)
        </div>
        <div className="grid grid-cols-2 gap-2">
          {(
            [
              ['Tốt nhất', tk.tot],
              ['Trung bình', tk.tb],
              ['ao5', tk.ao5],
              ['ao12', tk.ao12],
            ] as const
          ).map(([ten, v]) => (
            <div key={ten} className="rounded-2xl bg-black/30 px-3 py-2 ring-1 ring-white/5">
              <div className="text-[11px] text-slate-500">{ten}</div>
              <div className="font-mono text-xl font-bold tabular-nums">{v == null ? '–' : dinhDang(v)}</div>
            </div>
          ))}
        </div>
        <div className="max-h-[420px] space-y-1 overflow-y-auto pr-1">
          {lan.length === 0 && <div className="py-6 text-center text-sm text-slate-500">Chưa có lần giải nào.</div>}
          {lan.slice(0, 100).map((l, i) => (
            <details key={l.id} className="group rounded-xl bg-white/[.03] px-3 py-1.5 ring-1 ring-white/5">
              <summary className="flex cursor-pointer list-none items-center gap-2 text-sm">
                <span className="w-8 text-xs text-slate-500">#{lan.length - i}</span>
                <span className={`flex-1 font-mono font-semibold tabular-nums ${l.phat === 'DNF' ? 'text-rose-300' : ''}`}>
                  {l.phat === 'DNF' ? `DNF (${dinhDang(l.ms)})` : dinhDang(diem(l)) + (l.phat === '+2' ? '+' : '')}
                </span>
                <span className="text-[11px] text-slate-500">{new Date(l.luc).toLocaleString('vi-VN', { hour: '2-digit', minute: '2-digit', day: '2-digit', month: '2-digit' })}</span>
              </summary>
              <div className="mt-1.5 space-y-1.5 pb-1">
                <div className="font-mono text-xs text-slate-300">{l.xao}</div>
                <div className="flex gap-1.5">
                  {(['+2', 'DNF'] as Phat[]).map((p) => (
                    <button
                      key={p}
                      type="button"
                      onClick={() => datPhat(l.id, p)}
                      className={`rounded-lg px-2 py-0.5 text-[11px] font-bold ring-1 ${l.phat === p ? 'bg-rose-500/25 text-rose-200 ring-rose-400/40' : 'text-slate-400 ring-white/10'}`}
                    >
                      {p}
                    </button>
                  ))}
                  <button type="button" onClick={() => xoa(l.id)} className="ml-auto flex items-center gap-1 rounded-lg px-2 py-0.5 text-[11px] text-slate-400 hover:text-rose-300">
                    <Trash2 size={11} /> Xoá
                  </button>
                </div>
              </div>
            </details>
          ))}
        </div>
      </div>
    </div>
  );
}
