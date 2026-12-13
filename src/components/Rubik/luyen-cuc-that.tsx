'use client';

import React, { useEffect, useMemo, useRef, useState } from 'react';
import { Check, Eye, Lightbulb, RotateCcw, Shuffle, Timer } from 'lucide-react';
import { type Mat, type TrangThai, apCongThuc, congThucNguoc, dauF2L, khoiMoi, luoiMat, soLanCuaBuoc, tachBuoc } from './cube';
import { OLL, PLL } from './du-lieu';
import { HinhNho, oMoF2L } from './hinh';
import { CASE, type KetQua, timF2L } from './nhan-dien';
import { SETUP_F2L } from './setup-f2l';
import { TrinhPhat } from './trinh-phat';

const THE = 'rounded-3xl bg-slate-900/70 p-4 ring-1 ring-white/10 backdrop-blur';
const TIEU_DE = 'mb-3 text-xs font-bold uppercase tracking-[0.14em] text-slate-400';

/** Công thức tầng trên chỉ dùng bước mặt (không r, M, x…) — dùng xáo tầng trên cho trông ngẫu nhiên. */
const XAO_TANG_TREN = [...OLL, ...PLL].map((c) => c.alg).filter((a) => /^[RUFLBD'2 ]+$/.test(a));

const ngauNhien = <T,>(ds: readonly T[]) => ds[Math.floor(Math.random() * ds.length)];

/** Gộp các bước liền nhau cùng mặt: "U U2" → "U'", "R R'" → bỏ. */
export function gopBuoc(ds: string[]): string[] {
  const ra: { mat: string; k: number }[] = [];
  for (const b of ds) {
    const { mat, k } = soLanCuaBuoc(b);
    const cuoi = ra[ra.length - 1];
    if (cuoi && cuoi.mat === mat) {
      cuoi.k = (((cuoi.k + k) % 4) + 4) % 4;
      if (cuoi.k === 0) ra.pop();
    } else ra.push({ mat, k: ((k % 4) + 4) % 4 });
  }
  return ra.map(({ mat, k }) => mat + (k === 2 ? '2' : k === 3 ? "'" : ''));
}

/**
 * Chuỗi xáo từ cục đã xong F2L (vàng trên, xanh lá trước) ra trường hợp `id`: xáo tầng trên ngẫu nhiên
 * + U ngẫu nhiên + một chuỗi đặt trường hợp tìm sẵn. Không động tới F2L nên dùng được cả lúc vừa giải xong case trước.
 */
export function taoXao(id: string): string {
  const tangTren = tachBuoc(ngauNhien(XAO_TANG_TREN));
  const u = ngauNhien(['', 'U', 'U2', "U'"]);
  return gopBuoc([...tangTren, ...(u ? [u] : []), ...tachBuoc(ngauNhien(SETUP_F2L[id]))]).join(' ');
}

type De = { xao: string; kq: KetQua };

/** Chuỗi 54 ô theo quy ước Kociemba (U R F D L B, mỗi mặt đọc theo hàng). */
const chuoiMat = (s: TrangThai) => (['U', 'R', 'F', 'D', 'L', 'B'] as Mat[]).map((f) => luoiMat(s, f).flat().join('')).join('');

/**
 * Nhờ máy chủ (bộ giải Kociemba) viết lại chuỗi xáo thành ~20 bước trông như xáo thi đấu — cùng tác dụng
 * lên cục nên vẫn ra đúng trường hợp. Lỗi / quá lâu thì dùng nguyên chuỗi cũ.
 */
export async function lamDepXao(xao: string): Promise<string> {
  try {
    const ctl = new AbortController();
    const hen = setTimeout(() => ctl.abort(), 12_000);
    const res = await fetch('/api/rubik/xao', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ mat: chuoiMat(apCongThuc(khoiMoi(), xao)) }),
      signal: ctl.signal,
    });
    clearTimeout(hen);
    const j = (await res.json()) as { data?: { loiGiai?: string } };
    const giai = j.data?.loiGiai;
    if (!res.ok || !giai) return xao;
    const moi = congThucNguoc(giai);
    // Chắc ăn: chuỗi mới phải ra đúng như chuỗi cũ.
    return chuoiMat(apCongThuc(khoiMoi(), moi)) === chuoiMat(apCongThuc(khoiMoi(), xao)) ? moi : xao;
  } catch {
    return xao;
  }
}

const NHOM = [...new Set(CASE.f2l.map((c) => c.nhom))];

export function LuyenCucThat({ thuoc, datThuoc }: { thuoc: Set<string>; datThuoc: (id: string, co: boolean) => void }) {
  /** Thế (đoán) của cục trong tay — bắt đầu là cục đã giải. */
  const [cuc, setCuc] = useState<TrangThai>(() => khoiMoi());
  const [nhom, setNhom] = useState<Set<string>>(() => new Set(NHOM));
  const [chiChua, setChiChua] = useState(false);
  const [de, setDe] = useState<De | null>(null);
  const [buoc, setBuoc] = useState<'xao' | 'giai' | 'dapAn'>('xao');
  const [dem, setDem] = useState({ dung: 0, sai: 0, lan: 0 });
  const [batDau, setBatDau] = useState<number | null>(null);
  const [giay, setGiay] = useState(0);
  const [xemKiemTra, setXemKiemTra] = useState(false);
  const truoc = useRef<string | null>(null);

  const dsCase = useMemo(() => CASE.f2l.filter((c) => nhom.has(c.nhom) && (!chiChua || !thuoc.has(c.id))), [nhom, chiChua, thuoc]);

  useEffect(() => {
    if (batDau == null) return;
    const t = setInterval(() => setGiay((Date.now() - batDau) / 1000), 100);
    return () => clearInterval(t);
  }, [batDau]);

  const [dangTao, setDangTao] = useState(false);
  const raDe = async (tu: TrangThai) => {
    if (!dsCase.length) return;
    let c = ngauNhien(dsCase);
    for (let l = 0; l < 6 && dsCase.length > 1 && c.id === truoc.current; l++) c = ngauNhien(dsCase);
    truoc.current = c.id;
    setDangTao(true);
    const xao = await lamDepXao(taoXao(c.id));
    setDangTao(false);
    const x = apCongThuc(tu, xao);
    const [g, e] = (dauF2L(x) ?? '/').split('/');
    const kq = timF2L(g, e);
    if (!kq) return;
    setDe({ xao, kq });
    setBuoc('xao');
    setXemKiemTra(false);
    setBatDau(null);
    setGiay(0);
  };

  const xongCase = (nho: boolean) => {
    if (!de) return;
    setDem((d) => ({ dung: d.dung + (nho ? 1 : 0), sai: d.sai + (nho ? 0 : 1), lan: d.lan + 1 }));
    if (!nho) datThuoc(de.kq.c.id, false);
    // Cục sau khi giải: F2L xong lại → xáo tiếp từ đây, không cần giải cả cục.
    const sau = apCongThuc(de.kq.x, `${de.kq.truoc} ${de.kq.c.alg}`);
    setCuc(sau);
    void raDe(sau);
  };


  return (
    <div className="grid gap-4 lg:grid-cols-[minmax(0,0.8fr)_minmax(0,1.2fr)]">
      <div className={`${THE} space-y-4`}>
        <div>
          <div className={TIEU_DE}>Nhóm F2L luyện</div>
          <div className="flex flex-wrap gap-1.5">
            {NHOM.map((n) => (
              <button
                key={n}
                type="button"
                onClick={() =>
                  setNhom((cu) => {
                    const m = new Set(cu);
                    if (m.has(n)) m.delete(n);
                    else m.add(n);
                    return m;
                  })
                }
                className={`rounded-xl px-2.5 py-1.5 text-xs font-semibold ring-1 transition ${
                  nhom.has(n) ? 'bg-fuchsia-500/20 text-fuchsia-200 ring-fuchsia-400/50' : 'bg-white/5 text-slate-500 ring-white/10'
                }`}
              >
                {n}
              </button>
            ))}
          </div>
          <label className="mt-3 flex cursor-pointer items-center gap-2 text-sm text-slate-400">
            <input type="checkbox" checked={chiChua} onChange={(e) => setChiChua(e.target.checked)} className="accent-fuchsia-500" /> Chỉ ra trường hợp chưa thuộc
          </label>
          <div className="mt-1 text-xs text-slate-500">{dsCase.length} trường hợp trong bộ đề</div>
        </div>
        {!de ? (
          <button
            type="button"
            disabled={!dsCase.length || dangTao}
            onClick={() => void raDe(cuc)}
            className="flex w-full items-center justify-center gap-2 rounded-2xl bg-fuchsia-500 py-3 font-bold text-white shadow-lg shadow-fuchsia-500/25 hover:bg-fuchsia-400 disabled:opacity-40"
          >
            <Shuffle size={18} /> Bắt đầu
          </button>
        ) : (
          <button
            type="button"
            onClick={() => {
              const moi = khoiMoi();
              setCuc(moi);
              void raDe(moi);
            }}
            className="flex w-full items-center justify-center gap-2 rounded-2xl bg-white/5 py-2.5 text-sm font-semibold text-slate-300 ring-1 ring-white/10 hover:bg-white/10"
          >
            <RotateCcw size={15} /> Cục bị lệch? Giải hết cục rồi bắt đầu lại
          </button>
        )}
        <div className="flex justify-around rounded-2xl bg-black/30 py-3 text-center ring-1 ring-white/5">
          <div>
            <div className="text-2xl font-black tabular-nums text-emerald-300">{dem.dung}</div>
            <div className="text-xs text-slate-500">nhớ được</div>
          </div>
          <div>
            <div className="text-2xl font-black tabular-nums text-rose-300">{dem.sai}</div>
            <div className="text-xs text-slate-500">quên</div>
          </div>
        </div>
        <div className="space-y-1.5 text-xs text-slate-500">
          <p className="flex gap-2">
            <Lightbulb size={14} className="shrink-0 text-amber-300" />
            <span>
              Lần đầu: cục đã giải xong, cầm <b className="text-slate-300">vàng trên, xanh lá trước</b>. Làm theo chuỗi xáo là ra đúng trường hợp ở ô trước-phải.
            </span>
          </p>
          <p className="pl-[22px]">
            Giải xong cặp đó (F2L lại đủ 4 ô) thì bấm tiếp — chuỗi xáo mới đi tiếp từ cục vừa giải, không cần giải lại tầng trên. Giải bằng công thức khác cũng
            được, miễn F2L xong và cầm lại đúng hướng.
          </p>
        </div>
      </div>

      <div className={`${THE} flex min-h-[440px] flex-col items-center justify-center gap-4`}>
        {dangTao ? (
          <p className="flex items-center gap-2 text-slate-400">
            <Shuffle size={16} className="animate-pulse" /> Đang tạo chuỗi xáo…
          </p>
        ) : !de ? (
          <p className="text-center text-slate-500">Chọn nhóm rồi bấm “Bắt đầu”.</p>
        ) : (
          <>
            <div className="w-full">
              <div className="mb-2 flex items-center justify-between text-xs text-slate-400">
                <span>Lượt {dem.lan + 1} · chuỗi xáo — bấm ▶ hoặc › để xem từng bước trên khối 3D, làm theo trên cục thật</span>
                {buoc !== 'xao' && (
                  <span className="flex items-center gap-1 font-mono tabular-nums text-slate-300">
                    <Timer size={13} /> {giay.toFixed(1)}s
                  </span>
                )}
              </div>
              {buoc === 'xao' ? (
                <TrinhPhat key={de.xao} batDau={cuc} alg={de.xao} kichThuoc={250} chuThich />
              ) : (
                <div className="rounded-2xl bg-black/30 p-3 font-mono text-sm text-slate-500 ring-1 ring-white/5">{de.xao}</div>
              )}
            </div>

            {buoc === 'xao' && (
              <button
                type="button"
                onClick={() => {
                  setBuoc('giai');
                  setBatDau(Date.now());
                }}
                className="flex items-center gap-2 rounded-2xl bg-fuchsia-500 px-6 py-3 font-bold text-white shadow-lg shadow-fuchsia-500/25 hover:bg-fuchsia-400"
              >
                <Check size={18} /> Đã xáo xong — bắt đầu giải
              </button>
            )}

            {buoc === 'giai' && (
              <>
                <p className="text-center text-sm text-slate-400">Nhìn cục thật, tự nhận ra trường hợp và giải cặp ở ô trước-phải.</p>
                <div className="flex flex-wrap justify-center gap-2">
                  <button
                    type="button"
                    onClick={() => setXemKiemTra((v) => !v)}
                    className="rounded-2xl bg-white/5 px-4 py-2.5 text-sm font-semibold text-slate-300 ring-1 ring-white/10 hover:bg-white/10"
                  >
                    {xemKiemTra ? 'Ẩn hình' : 'Kiểm tra cục đã xáo đúng chưa'}
                  </button>
                  <button
                    type="button"
                    onClick={() => {
                      setBuoc('dapAn');
                      setBatDau(null);
                    }}
                    className="flex items-center gap-2 rounded-2xl bg-white px-5 py-2.5 font-bold text-slate-900 hover:bg-slate-200"
                  >
                    <Eye size={17} /> Hiện đáp án
                  </button>
                </div>
                {xemKiemTra && <HinhNho s={de.kq.x} mo={oMoF2L(de.kq.x)} kichThuoc={150} />}
              </>
            )}

            {buoc === 'dapAn' && (
              <>
                <div className="text-center">
                  <div className="text-xs font-semibold text-fuchsia-300">{de.kq.c.nhom}</div>
                  <div className="text-2xl font-black">{de.kq.c.ten}</div>
                  <div className="mt-1 font-mono text-lg font-semibold">{`${de.kq.truoc} ${de.kq.c.alg}`.trim()}</div>
                </div>
                <TrinhPhat key={de.xao} batDau={de.kq.x} alg={`${de.kq.truoc} ${de.kq.c.alg}`.trim()} mo={oMoF2L} kichThuoc={230} />
              </>
            )}

            {buoc === 'giai' && (
              <button
                type="button"
                onClick={() => {
                  datThuoc(de.kq.c.id, true);
                  xongCase(true);
                }}
                className="rounded-2xl bg-emerald-500/15 px-5 py-2.5 font-bold text-emerald-200 ring-1 ring-emerald-400/30 hover:bg-emerald-500/25"
              >
                Giải được, không cần xem · xáo tiếp
              </button>
            )}
            {buoc === 'dapAn' && (
              <div className="flex flex-col items-center gap-2">
                <p className="text-xs text-slate-500">Làm theo đáp án cho xong cặp (F2L đủ 4 ô) rồi bấm:</p>
                <div className="flex gap-2">
                  <button
                    type="button"
                    onClick={() => xongCase(false)}
                    className="rounded-2xl bg-rose-500/15 px-5 py-2.5 font-bold text-rose-200 ring-1 ring-rose-400/30 hover:bg-rose-500/25"
                  >
                    Quên · xáo tiếp
                  </button>
                  <button
                    type="button"
                    onClick={() => xongCase(true)}
                    className="rounded-2xl bg-emerald-500/15 px-5 py-2.5 font-bold text-emerald-200 ring-1 ring-emerald-400/30 hover:bg-emerald-500/25"
                  >
                    Nhớ được · xáo tiếp
                  </button>
                </div>
              </div>
            )}
          </>
        )}
      </div>
    </div>
  );
}
