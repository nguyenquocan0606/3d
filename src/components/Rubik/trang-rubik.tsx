'use client';

import React, { useEffect, useMemo, useState } from 'react';
import { BookOpen, Camera, Check, Dices, Eraser, Eye, Hand, Lightbulb, RotateCcw, Star } from 'lucide-react';
import { MAU, type Mat, type O, khoiMoi, mauTangTren, tenViTri, matCuaPhapTuyen } from './cube';
import { HinhNho, SoDoTangTren, mauOLL, mauPLL, muiTenPLL, oMoF2L, oMoOLL } from './hinh';
import { Khoi3D } from './khoi-3d';
import { CASE, type CaseDu, type KetQua, type Loai, ketQuaGoc, ngauNhien, timF2L, timOLL, timPLL } from './nhan-dien';
import { TrinhPhat } from './trinh-phat';
import { LuyenCucThat } from './luyen-cuc-that';
import { LuyenCaCuc } from './luyen-ca-cuc';
import { QuetHoc } from './quet-hoc';
import { GiaiCuc } from './giai-cuc';

type Tab = Loai | 'giai' | 'luyen' | 'ky-hieu';
const TAB: { id: Tab; ten: string; phu: string }[] = [
  { id: 'giai', ten: 'Giải cục', phu: 'quét → lời giải' },
  { id: 'f2l', ten: 'F2L', phu: '41 trường hợp' },
  { id: 'oll', ten: 'OLL', phu: '57 trường hợp' },
  { id: 'pll', ten: 'PLL', phu: '21 trường hợp' },
  { id: 'luyen', ten: 'Luyện tập', phu: 'ngẫu nhiên' },
  { id: 'ky-hieu', ten: 'Ký hiệu', phu: 'R U F M r…' },
];

const KHOA_THUOC = 'rubik.thuoc';
function docThuoc(): Set<string> {
  try {
    return new Set(JSON.parse(localStorage.getItem(KHOA_THUOC) ?? '[]') as string[]);
  } catch {
    return new Set();
  }
}
function ghiThuoc(s: Set<string>) {
  try {
    localStorage.setItem(KHOA_THUOC, JSON.stringify([...s]));
  } catch {
    /* trình duyệt chặn lưu — bỏ qua */
  }
}

export const moTheoLoai = (loai: Loai) => (loai === 'f2l' ? oMoF2L : loai === 'oll' ? oMoOLL : undefined);

const THE = 'rounded-3xl bg-slate-900/70 p-4 ring-1 ring-white/10 backdrop-blur';
const TIEU_DE = 'mb-3 text-xs font-bold uppercase tracking-[0.14em] text-slate-400';

function AnhCase({ c, kich = 84 }: { c: CaseDu; kich?: number }) {
  if (c.loai === 'f2l') return <HinhNho s={c.s} mo={oMoF2L(c.s)} kichThuoc={kich} />;
  if (c.loai === 'oll') return <SoDoTangTren mau={mauOLL(c.s)} kichThuoc={kich} />;
  return <SoDoTangTren mau={mauPLL(c.s)} muiTen={muiTenPLL(c.s)} kichThuoc={kich} />;
}

const loiChinhU = (u: string) =>
  u === 'U' ? 'Xoay U (mặt trên theo chiều kim đồng hồ) rồi làm' : u === "U'" ? "Xoay U' (ngược chiều kim đồng hồ) rồi làm" : u === 'U2' ? 'Xoay U2 (nửa vòng) rồi làm' : 'Cầm đúng như hình và làm ngay';

export default function TrangRubik() {
  const [tab, setTab] = useState<Tab>('f2l');
  const [nhapCam, setNhapCam] = useState(false);
  // App Rubik mở thẳng một tab bằng ?tab=giai; nhớ cách nhập (tô màu / camera) lần trước.
  useEffect(() => {
    const t = new URLSearchParams(window.location.search).get('tab') as Tab | null;
    // eslint-disable-next-line react-hooks/set-state-in-effect
    if (t && TAB.some((x) => x.id === t)) setTab(t);
    try {
      setNhapCam(localStorage.getItem('rubik.nhap') === 'cam');
    } catch {
      /* bỏ qua */
    }
  }, []);
  const doiNhap = (cam: boolean) => {
    setNhapCam(cam);
    try {
      localStorage.setItem('rubik.nhap', cam ? 'cam' : 'to');
    } catch {
      /* bỏ qua */
    }
  };
  const [chon, setChon] = useState<Record<Loai, KetQua>>(() => ({
    f2l: ketQuaGoc(CASE.f2l[0]),
    oll: ketQuaGoc(CASE.oll.find((c) => c.id === 'oll27')!),
    pll: ketQuaGoc(CASE.pll.find((c) => c.id === 'T')!),
  }));
  const [thuoc, setThuoc] = useState<Set<string>>(docThuoc);
  const datThuoc = (id: string, co: boolean) =>
    setThuoc((cu) => {
      const m = new Set(cu);
      if (co) m.add(id);
      else m.delete(id);
      ghiThuoc(m);
      return m;
    });
  const loai: Loai | null = tab === 'f2l' || tab === 'oll' || tab === 'pll' ? tab : null;
  const chonCase = (kq: KetQua) => setChon((c) => ({ ...c, [kq.c.loai]: kq }));

  return (
    <div className="fixed inset-0 overflow-y-auto bg-[#070a14] text-slate-100 [color-scheme:dark]">
      <div
        className="pointer-events-none fixed inset-0"
        style={{
          background:
            'radial-gradient(50rem 28rem at 85% -10%, rgba(217,70,239,.16), transparent 60%), radial-gradient(40rem 26rem at -10% 20%, rgba(34,197,94,.10), transparent 60%)',
        }}
      />
      <div className="relative mx-auto max-w-6xl px-4 pb-20">
        <header className="flex flex-wrap items-end justify-between gap-4 pb-5 pt-6">
          <div>
            <h1 className="text-2xl font-black tracking-tight sm:text-3xl">
              Học Rubik <span className="bg-gradient-to-r from-fuchsia-400 to-amber-300 bg-clip-text text-transparent">CFOP</span>
            </h1>
            <p className="mt-1 text-sm text-slate-400">Tô màu hoặc chụp cục trong tay → ra đúng trường hợp và công thức; quét cả cục → lời giải ngắn nhất, xem từng bước trên khối 3D.</p>
          </div>
          <TienDo thuoc={thuoc} />
        </header>

        <nav className="sticky top-0 z-30 -mx-4 mb-5 flex gap-1.5 overflow-x-auto bg-[#070a14]/80 px-4 py-2 backdrop-blur">
          {TAB.map((t) => (
            <button
              key={t.id}
              type="button"
              onClick={() => setTab(t.id)}
              className={`shrink-0 rounded-2xl px-4 py-2 text-left transition ${
                tab === t.id ? 'bg-white text-slate-900 shadow-lg' : 'bg-white/5 text-slate-300 ring-1 ring-white/10 hover:bg-white/10'
              }`}
            >
              <div className="text-sm font-bold leading-tight">{t.ten}</div>
              <div className={`text-[11px] ${tab === t.id ? 'text-slate-500' : 'text-slate-500'}`}>{t.phu}</div>
            </button>
          ))}
        </nav>

        {loai && (
          <>
            <div className="grid gap-4 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.1fr)]">
              <div className={THE}>
                <div className="mb-3 inline-flex rounded-xl bg-white/5 p-0.5 ring-1 ring-white/10">
                  {(
                    [
                      [false, 'Tô màu', Hand],
                      [true, 'Chụp camera', Camera],
                    ] as const
                  ).map(([cam, ten, Icon]) => (
                    <button
                      key={ten}
                      type="button"
                      onClick={() => doiNhap(cam)}
                      className={`flex items-center gap-1.5 rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                        nhapCam === cam ? 'bg-white text-slate-900' : 'text-slate-400 hover:text-slate-200'
                      }`}
                    >
                      <Icon size={14} /> {ten}
                    </button>
                  ))}
                </div>
                {nhapCam ? (
                  <>
                    <div className={TIEU_DE}>Nhận diện {loai.toUpperCase()} bằng camera</div>
                    <QuetHoc key={loai} loai={loai} onRa={chonCase} />
                  </>
                ) : (
                  <>
                    {loai === 'oll' && <NhapOLL onRa={chonCase} />}
                    {loai === 'pll' && <NhapPLL onRa={chonCase} />}
                    {loai === 'f2l' && <NhapF2L onRa={chonCase} />}
                  </>
                )}
              </div>
              <KetQuaCase kq={chon[loai]} thuoc={thuoc.has(chon[loai].c.id)} onThuoc={(co) => datThuoc(chon[loai].c.id, co)} />
            </div>
            <BoSuuTap loai={loai} dangChon={chon[loai].c.id} thuoc={thuoc} onChon={(c) => chonCase(ketQuaGoc(c))} />
          </>
        )}
        {tab === 'giai' && <GiaiCuc />}
        {tab === 'luyen' && <TabLuyen thuoc={thuoc} datThuoc={datThuoc} />}
        {tab === 'ky-hieu' && <KyHieu />}
      </div>
    </div>
  );
}

function TienDo({ thuoc }: { thuoc: Set<string> }) {
  return (
    <div className="flex gap-2">
      {(['f2l', 'oll', 'pll'] as Loai[]).map((l) => {
        const tong = CASE[l].length;
        const co = CASE[l].filter((c) => thuoc.has(c.id)).length;
        return (
          <div key={l} className="w-24 rounded-2xl bg-white/5 px-3 py-2 ring-1 ring-white/10">
            <div className="flex items-baseline justify-between text-xs">
              <span className="font-bold uppercase text-slate-300">{l}</span>
              <span className="tabular-nums text-slate-400">
                {co}/{tong}
              </span>
            </div>
            <div className="mt-1.5 h-1.5 overflow-hidden rounded-full bg-white/10">
              <div className="h-full rounded-full bg-gradient-to-r from-fuchsia-500 to-amber-300" style={{ width: `${(co / tong) * 100}%` }} />
            </div>
          </div>
        );
      })}
    </div>
  );
}

function KetQuaCase({ kq, thuoc, onThuoc }: { kq: KetQua; thuoc: boolean; onThuoc: (co: boolean) => void }) {
  const { c, truoc, x } = kq;
  const alg = `${truoc} ${c.alg}`.trim();
  return (
    <div className={`${THE} flex flex-col items-center gap-3`}>
      <div className="flex w-full items-start justify-between gap-3">
        <div className="min-w-0">
          <div className="text-xs font-semibold text-fuchsia-300">{c.nhom}</div>
          <div className="text-2xl font-black tracking-tight">{c.ten}</div>
        </div>
        <button
          type="button"
          onClick={() => onThuoc(!thuoc)}
          className={`flex shrink-0 items-center gap-1.5 rounded-xl px-3 py-1.5 text-sm font-semibold transition ${
            thuoc ? 'bg-emerald-500/15 text-emerald-300 ring-1 ring-emerald-400/30' : 'bg-white/5 text-slate-300 ring-1 ring-white/10 hover:bg-white/10'
          }`}
        >
          {thuoc ? <Check size={15} /> : <Star size={15} />} {thuoc ? 'Đã thuộc' : 'Đánh dấu thuộc'}
        </button>
      </div>
      <div className="w-full rounded-2xl bg-black/30 px-4 py-3 ring-1 ring-white/5">
        <div className="text-xs text-slate-400">{loiChinhU(truoc)}</div>
        <div className="mt-1 font-mono text-lg font-semibold leading-snug text-white sm:text-xl">{c.alg}</div>
        {c.phu?.map((p) => (
          <div key={p} className="mt-1 font-mono text-sm text-slate-400">
            hoặc: {p}
          </div>
        ))}
      </div>
      <TrinhPhat key={`${c.id}|${truoc}|${mauTangTren(x).join('')}`} batDau={x} alg={alg} mo={moTheoLoai(c.loai)} />
      <details className="w-full text-xs text-slate-400">
        <summary className="cursor-pointer select-none hover:text-slate-200">Đặt trường hợp này lên cục thật (từ cục đã giải, vàng trên – xanh lá trước)</summary>
        <div className="mt-1.5 rounded-xl bg-black/30 px-3 py-2 font-mono text-sm text-slate-200">{c.setup}</div>
      </details>
    </div>
  );
}

/* ---------------- OLL ---------------- */

function NhapOLL({ onRa }: { onRa: (kq: KetQua) => void }) {
  const [bit, setBit] = useState<boolean[]>(() => Array.from({ length: 21 }, (_, i) => i === 4));
  const chuoi = bit.map((b) => (b ? '1' : '0')).join('');
  const kq = useMemo(() => timOLL(chuoi), [chuoi]);
  const soVang = bit.filter(Boolean).length;
  const bam = (i: number) => {
    const m = [...bit];
    m[i] = !m[i];
    setBit(m);
    const r = timOLL(m.map((b) => (b ? '1' : '0')).join(''));
    if (r.dung) onRa(r.dung);
  };
  return (
    <div>
      <div className={TIEU_DE}>Nhận diện OLL</div>
      <p className="mb-3 text-sm text-slate-400">
        Cầm cục với mặt vàng ở trên. Bấm vào các ô đang <b className="text-yellow-300">vàng</b> — cả trên mặt và ở viền 4 bên (hàng trên cùng của mặt bên).
        Hướng cầm nào cũng được, trang tự tính bước chỉnh U.
      </p>
      <div className="flex flex-col items-center gap-3 sm:flex-row sm:items-start">
        <div className="rounded-2xl bg-black/30 p-3 ring-1 ring-white/5">
          <SoDoTangTren mau={bit.map((b) => (b ? 'U' : null))} kichThuoc={230} onBam={bam} />
          <div className="mt-1 text-center text-[11px] text-slate-500">↑ phía sau · ↓ phía trước (mặt nhìn vào bạn)</div>
        </div>
        <div className="w-full min-w-0 flex-1 space-y-2">
          <div className="flex items-center justify-between text-sm">
            <span className={soVang === 9 ? 'font-semibold text-emerald-300' : 'text-slate-400'}>Đã tô {soVang}/9 ô vàng</span>
            <button
              type="button"
              className="flex items-center gap-1 rounded-lg px-2 py-1 text-xs text-slate-400 hover:bg-white/10 hover:text-white"
              onClick={() => setBit(Array.from({ length: 21 }, (_, i) => i === 4))}
            >
              <Eraser size={13} /> Xoá
            </button>
          </div>
          {kq.dung ? (
            <div className="rounded-2xl bg-emerald-500/10 p-3 text-sm ring-1 ring-emerald-400/30">
              <div className="font-bold text-emerald-300">Khớp: {kq.dung.c.ten}</div>
              <div className="text-slate-300">{loiChinhU(kq.dung.truoc)} công thức bên cạnh.</div>
            </div>
          ) : (
            soVang > 1 && (
              <div className="space-y-1.5">
                <div className="text-xs text-slate-500">{soVang === 9 ? 'Chưa khớp — kiểm tra lại ô tô sai. Gần giống nhất:' : 'Gần giống:'}</div>
                {kq.gan.map((g) => (
                  <button
                    key={g.kq.c.id}
                    type="button"
                    onClick={() => onRa(g.kq)}
                    className="flex w-full items-center gap-3 rounded-xl bg-white/5 p-1.5 pr-3 text-left ring-1 ring-white/5 hover:bg-white/10"
                  >
                    <SoDoTangTren mau={mauOLL(g.kq.x)} kichThuoc={44} />
                    <span className="flex-1 text-sm font-semibold">{g.kq.c.ten}</span>
                    <span className="text-xs text-slate-500">lệch {g.lech} ô</span>
                  </button>
                ))}
              </div>
            )
          )}
        </div>
      </div>
    </div>
  );
}

/* ---------------- PLL ---------------- */

const MAU_BEN: Mat[] = ['F', 'R', 'B', 'L'];

function NhapPLL({ onRa }: { onRa: (kq: KetQua) => void }) {
  const [vien, setVien] = useState<(Mat | null)[]>(() => Array(12).fill(null));
  const [but, setBut] = useState<Mat>('F');
  const soTo = vien.filter(Boolean).length;
  const ds = useMemo(() => (soTo ? timPLL(vien) : []), [vien, soTo]);
  const bam = (i: number) => {
    if (i < 9) return;
    const m = [...vien];
    m[i - 9] = m[i - 9] === but ? null : but;
    setVien(m);
    const r = timPLL(m);
    if (r.length === 1 && m.some(Boolean)) onRa(r[0]);
  };
  return (
    <div>
      <div className={TIEU_DE}>Nhận diện PLL</div>
      <p className="mb-3 text-sm text-slate-400">
        Mặt vàng đã xong. Chọn màu rồi bấm vào viền hàng trên của các mặt bên. Thường chỉ cần tô <b className="text-slate-200">2 mặt kề nhau (6 ô)</b> là ra —
        không cần đúng màu tâm, chỉ cần đúng màu bạn nhìn thấy.
      </p>
      <div className="flex flex-col items-center gap-3 sm:flex-row sm:items-start">
        <div className="rounded-2xl bg-black/30 p-3 ring-1 ring-white/5">
          <SoDoTangTren mau={[...Array(9).fill('U'), ...vien]} kichThuoc={230} onBam={bam} />
          <div className="mt-2 flex justify-center gap-1.5">
            {MAU_BEN.map((m) => (
              <button
                key={m}
                type="button"
                onClick={() => setBut(m)}
                className={`size-8 rounded-lg ring-2 transition ${but === m ? 'scale-110 ring-white' : 'ring-transparent'}`}
                style={{ background: MAU[m] }}
                aria-label={m}
              />
            ))}
            <button
              type="button"
              title="Xoá hết"
              onClick={() => setVien(Array(12).fill(null))}
              className="flex size-8 items-center justify-center rounded-lg bg-white/5 text-slate-300 ring-1 ring-white/10 hover:bg-white/10"
            >
              <Eraser size={14} />
            </button>
          </div>
        </div>
        <div className="w-full min-w-0 flex-1 space-y-1.5">
          <div className="text-sm text-slate-400">
            {!soTo ? 'Chưa tô ô nào.' : ds.length === 0 ? 'Không trường hợp nào khớp — kiểm tra lại màu.' : ds.length === 1 ? 'Khớp đúng 1 trường hợp:' : `Còn ${ds.length} khả năng — tô thêm để lọc:`}
          </div>
          <div className="grid max-h-72 grid-cols-2 gap-1.5 overflow-y-auto pr-1">
            {ds.map((k) => (
              <button
                key={k.c.id}
                type="button"
                onClick={() => onRa(k)}
                className={`flex items-center gap-2 rounded-xl p-1.5 text-left ring-1 transition ${
                  ds.length === 1 ? 'bg-emerald-500/10 ring-emerald-400/30' : 'bg-white/5 ring-white/5 hover:bg-white/10'
                }`}
              >
                <SoDoTangTren mau={mauPLL(k.x)} muiTen={muiTenPLL(k.x)} kichThuoc={44} />
                <span className="text-sm font-bold">{k.c.ten}</span>
              </button>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}

/* ---------------- F2L ---------------- */

const laGoc = (o: O) => o.p.every((v) => v !== 0);
const laCanh = (o: O) => o.p.filter((v) => v !== 0).length === 2;
const trongTam = (o: O) => o.p[1] === 1 || (o.p[0] === 1 && o.p[2] === 1);

function NhapF2L({ onRa }: { onRa: (kq: KetQua) => void }) {
  const goc0 = useMemo(() => khoiMoi(), []);
  const [buoc, setBuoc] = useState<'goc' | 'canh'>('goc');
  const [goc, setGoc] = useState<{ i: number; dau: string } | null>(null);
  const [canh, setCanh] = useState<{ i: number; dau: string } | null>(null);
  const [loi, setLoi] = useState('');

  const mo = useMemo(() => {
    const ra = new Set<number>();
    goc0.forEach((o, i) => {
      if (trongTam(o) && (laGoc(o) || laCanh(o) || o.p[1] === 1)) ra.add(i);
    });
    return ra;
  }, [goc0]);
  const mauRieng = new Map<number, string>();
  if (goc) mauRieng.set(goc.i, MAU.D);
  if (canh) mauRieng.set(canh.i, MAU.F);

  const xet = (g: typeof goc, c: typeof canh) => {
    setLoi('');
    if (!g || !c) return;
    if (g.dau === 'DFR:D' && c.dau === 'FR:F') {
      setLoi('Cặp này đã nằm đúng ô rồi 🎉');
      return;
    }
    const kq = timF2L(g.dau, c.dau);
    if (kq) onRa(kq);
    else setLoi('Không tìm thấy — kiểm tra lại vị trí.');
  };

  const bam = (o: O, i: number) => {
    const dau = `${tenViTri(o.p)}:${matCuaPhapTuyen(o.n)}`;
    if (buoc === 'goc') {
      const g = { i, dau };
      setGoc(g);
      setBuoc('canh');
      xet(g, canh);
    } else {
      const c = { i, dau };
      setCanh(c);
      xet(goc, c);
    }
  };

  const nutBuoc = (b: 'goc' | 'canh', so: number, ten: string, xong: boolean, mau: string) => (
    <button
      type="button"
      onClick={() => setBuoc(b)}
      className={`flex flex-1 items-center gap-2 rounded-xl px-3 py-2 text-left text-sm ring-1 transition ${
        buoc === b ? 'bg-white/10 ring-fuchsia-400/60' : 'bg-white/5 ring-white/10 hover:bg-white/10'
      }`}
    >
      <span className="flex size-6 shrink-0 items-center justify-center rounded-md text-xs font-black text-slate-900" style={{ background: mau }}>
        {xong ? <Check size={14} /> : so}
      </span>
      <span className="leading-tight">{ten}</span>
    </button>
  );

  return (
    <div>
      <div className={TIEU_DE}>Nhận diện F2L (ô trước-phải)</div>
      <p className="mb-3 text-sm text-slate-400">
        Cầm cục: trắng dưới, ô cần lắp ở <b className="text-slate-200">trước-phải</b>. Cặp cần lắp là góc trắng–xanh lá–cam và cạnh xanh lá–cam (đổi màu theo
        cục của bạn). Bấm trên khối 3D — kéo để xoay xem mặt sau.
      </p>
      <div className="mb-3 flex gap-2">
        {nutBuoc('goc', 1, 'Bấm ô TRẮNG của góc', !!goc, MAU.D)}
        {nutBuoc('canh', 2, 'Bấm ô XANH LÁ của cạnh', !!canh, MAU.F)}
      </div>
      <div className="flex justify-center rounded-2xl bg-black/30 py-3 ring-1 ring-white/5">
        <Khoi3D
          s={goc0}
          kichThuoc={250}
          mo={mo}
          mauRieng={mauRieng}
          bamDuoc={(o) => trongTam(o) && (buoc === 'goc' ? laGoc(o) : laCanh(o))}
          onBam={bam}
        />
      </div>
      <div className="mt-2 flex items-center justify-between gap-2 text-sm">
        <span className={loi ? 'text-amber-300' : 'text-slate-500'}>{loi || (goc && canh ? 'Đã nhận diện → xem bên cạnh.' : 'Ô viền sáng là ô bấm được.')}</span>
        <button
          type="button"
          className="flex shrink-0 items-center gap-1 rounded-lg px-2 py-1 text-xs text-slate-400 hover:bg-white/10 hover:text-white"
          onClick={() => {
            setGoc(null);
            setCanh(null);
            setBuoc('goc');
            setLoi('');
          }}
        >
          <RotateCcw size={13} /> Chọn lại
        </button>
      </div>
    </div>
  );
}

/* ---------------- Bộ sưu tập ---------------- */

function BoSuuTap({ loai, dangChon, thuoc, onChon }: { loai: Loai; dangChon: string; thuoc: Set<string>; onChon: (c: CaseDu) => void }) {
  const [chiChua, setChiChua] = useState(false);
  const nhom = useMemo(() => {
    const m = new Map<string, CaseDu[]>();
    for (const c of CASE[loai]) {
      if (chiChua && thuoc.has(c.id)) continue;
      m.set(c.nhom, [...(m.get(c.nhom) ?? []), c]);
    }
    return [...m.entries()];
  }, [loai, chiChua, thuoc]);
  return (
    <section className="mt-6">
      <div className="mb-3 flex items-center justify-between">
        <h2 className="text-lg font-bold">Tất cả trường hợp {loai.toUpperCase()}</h2>
        <label className="flex cursor-pointer items-center gap-2 text-sm text-slate-400">
          <input type="checkbox" checked={chiChua} onChange={(e) => setChiChua(e.target.checked)} className="accent-fuchsia-500" /> Chỉ hiện chưa thuộc
        </label>
      </div>
      <div className="space-y-5">
        {nhom.map(([ten, ds]) => (
          <div key={ten}>
            <div className={TIEU_DE}>{ten}</div>
            <div className="grid grid-cols-[repeat(auto-fill,minmax(104px,1fr))] gap-2">
              {ds.map((c) => (
                <button
                  key={c.id}
                  type="button"
                  onClick={() => {
                    onChon(c);
                    window.scrollTo({ top: 0, behavior: 'smooth' });
                    document.querySelector('.fixed.inset-0.overflow-y-auto')?.scrollTo({ top: 0, behavior: 'smooth' });
                  }}
                  className={`relative flex flex-col items-center gap-1 rounded-2xl p-2 ring-1 transition ${
                    c.id === dangChon ? 'bg-fuchsia-500/15 ring-fuchsia-400/60' : 'bg-white/[.04] ring-white/10 hover:bg-white/10'
                  }`}
                >
                  {thuoc.has(c.id) && (
                    <span className="absolute right-1.5 top-1.5 flex size-4 items-center justify-center rounded-full bg-emerald-500 text-white">
                      <Check size={11} />
                    </span>
                  )}
                  <AnhCase c={c} />
                  <span className="text-xs font-semibold text-slate-200">{c.ten}</span>
                </button>
              ))}
            </div>
          </div>
        ))}
      </div>
    </section>
  );
}

/* ---------------- Luyện tập ---------------- */

function TabLuyen(props: { thuoc: Set<string>; datThuoc: (id: string, co: boolean) => void }) {
  const [cheDo, setCheDo] = useState<'ca' | 'that' | 'man'>('ca');
  return (
    <div className="space-y-4">
      <div className="inline-flex max-w-full overflow-x-auto rounded-2xl bg-white/5 p-1 ring-1 ring-white/10">
        {(
          [
            ['ca', 'Cả cục (scramble + bấm giờ)'],
            ['that', 'F2L trên cục thật (có chuỗi xáo)'],
            ['man', 'Nhận diện trên màn hình'],
          ] as const
        ).map(([id, ten]) => (
          <button
            key={id}
            type="button"
            onClick={() => setCheDo(id)}
            className={`shrink-0 rounded-xl px-4 py-2 text-sm font-semibold transition ${cheDo === id ? 'bg-white text-slate-900' : 'text-slate-400 hover:text-slate-200'}`}
          >
            {ten}
          </button>
        ))}
      </div>
      {cheDo === 'ca' ? <LuyenCaCuc /> : cheDo === 'that' ? <LuyenCucThat {...props} /> : <LuyenTap {...props} />}
    </div>
  );
}

function LuyenTap({ thuoc, datThuoc }: { thuoc: Set<string>; datThuoc: (id: string, co: boolean) => void }) {
  const [bo, setBo] = useState<Record<Loai, boolean>>({ f2l: false, oll: true, pll: true });
  const [chiChua, setChiChua] = useState(false);
  const [de, setDe] = useState<KetQua | null>(null);
  const [hien, setHien] = useState(false);
  const [dem, setDem] = useState({ dung: 0, sai: 0 });

  const moi = () => {
    const ds = (['f2l', 'oll', 'pll'] as Loai[]).filter((l) => bo[l]).flatMap((l) => CASE[l].filter((c) => !chiChua || !thuoc.has(c.id)));
    if (!ds.length) {
      setDe(null);
      return;
    }
    let k = ngauNhien(ds[0].loai, ds);
    for (let lan = 0; lan < 5 && de && k.c.id === de.c.id && ds.length > 1; lan++) k = ngauNhien(ds[0].loai, ds);
    setDe(k);
    setHien(false);
  };

  return (
    <div className="grid gap-4 lg:grid-cols-[minmax(0,0.8fr)_minmax(0,1.2fr)]">
      <div className={`${THE} space-y-4`}>
        <div>
          <div className={TIEU_DE}>Bộ đề</div>
          <div className="flex gap-2">
            {(['f2l', 'oll', 'pll'] as Loai[]).map((l) => (
              <button
                key={l}
                type="button"
                onClick={() => setBo((b) => ({ ...b, [l]: !b[l] }))}
                className={`flex-1 rounded-xl px-3 py-2 text-sm font-bold uppercase ring-1 transition ${
                  bo[l] ? 'bg-fuchsia-500/20 text-fuchsia-200 ring-fuchsia-400/50' : 'bg-white/5 text-slate-500 ring-white/10'
                }`}
              >
                {l}
              </button>
            ))}
          </div>
          <label className="mt-3 flex cursor-pointer items-center gap-2 text-sm text-slate-400">
            <input type="checkbox" checked={chiChua} onChange={(e) => setChiChua(e.target.checked)} className="accent-fuchsia-500" /> Chỉ ra trường hợp chưa thuộc
          </label>
        </div>
        <button
          type="button"
          onClick={moi}
          className="flex w-full items-center justify-center gap-2 rounded-2xl bg-fuchsia-500 py-3 font-bold text-white shadow-lg shadow-fuchsia-500/25 hover:bg-fuchsia-400"
        >
          <Dices size={18} /> {de ? 'Đề khác' : 'Ra đề'}
        </button>
        <div className="flex justify-around rounded-2xl bg-black/30 py-3 text-center ring-1 ring-white/5">
          <div>
            <div className="text-2xl font-black text-emerald-300 tabular-nums">{dem.dung}</div>
            <div className="text-xs text-slate-500">nhớ được</div>
          </div>
          <div>
            <div className="text-2xl font-black text-rose-300 tabular-nums">{dem.sai}</div>
            <div className="text-xs text-slate-500">quên</div>
          </div>
        </div>
        <p className="flex gap-2 text-xs text-slate-500">
          <Lightbulb size={14} className="shrink-0 text-amber-300" />
          Nhìn khối, tự nhận ra trường hợp và đọc thầm công thức rồi mới bấm “Hiện đáp án”. Bấm “Nhớ được” 2 lần liền cho một trường hợp thì đánh dấu thuộc.
        </p>
      </div>
      <div className={`${THE} flex min-h-[420px] flex-col items-center justify-center gap-4`}>
        {!de ? (
          <p className="text-slate-500">Chọn bộ đề rồi bấm “Ra đề”.</p>
        ) : !hien ? (
          <>
            <div className="flex items-center gap-4">
              <Khoi3D s={de.x} kichThuoc={260} mo={moTheoLoai(de.c.loai)?.(de.x)} />
              {de.c.loai !== 'f2l' && <SoDoTangTren mau={de.c.loai === 'oll' ? mauOLL(de.x) : mauPLL(de.x)} kichThuoc={120} />}
            </div>
            <button
              type="button"
              onClick={() => setHien(true)}
              className="flex items-center gap-2 rounded-2xl bg-white px-5 py-2.5 font-bold text-slate-900 hover:bg-slate-200"
            >
              <Eye size={17} /> Hiện đáp án
            </button>
          </>
        ) : (
          <>
            <div className="text-center">
              <div className="text-xs font-semibold text-fuchsia-300">{de.c.nhom}</div>
              <div className="text-2xl font-black">{de.c.ten}</div>
              <div className="mt-1 text-xs text-slate-400">{loiChinhU(de.truoc)}</div>
              <div className="mt-1 font-mono text-lg font-semibold">{de.c.alg}</div>
            </div>
            <TrinhPhat key={`${de.c.id}|${de.truoc}|${mauTangTren(de.x).join('')}`} batDau={de.x} alg={`${de.truoc} ${de.c.alg}`.trim()} mo={moTheoLoai(de.c.loai)} kichThuoc={240} />
            <div className="flex gap-2">
              <button
                type="button"
                onClick={() => {
                  setDem((d) => ({ ...d, sai: d.sai + 1 }));
                  datThuoc(de.c.id, false);
                  moi();
                }}
                className="rounded-2xl bg-rose-500/15 px-5 py-2.5 font-bold text-rose-200 ring-1 ring-rose-400/30 hover:bg-rose-500/25"
              >
                Quên
              </button>
              <button
                type="button"
                onClick={() => {
                  setDem((d) => ({ ...d, dung: d.dung + 1 }));
                  const khoa = `rubik.nho.${de.c.id}`;
                  let lan = 0;
                  try {
                    lan = Number(sessionStorage.getItem(khoa) ?? 0) + 1;
                    sessionStorage.setItem(khoa, String(lan));
                  } catch {
                    lan = 2;
                  }
                  if (lan >= 2) datThuoc(de.c.id, true);
                  moi();
                }}
                className="rounded-2xl bg-emerald-500/15 px-5 py-2.5 font-bold text-emerald-200 ring-1 ring-emerald-400/30 hover:bg-emerald-500/25"
              >
                Nhớ được
              </button>
            </div>
          </>
        )}
      </div>
    </div>
  );
}

/* ---------------- Ký hiệu ---------------- */

const KHOI_GIAI = khoiMoi();

function KyHieu() {
  const muc: { ky: string; y: string }[] = [
    { ky: 'R L U D F B', y: 'Quay mặt Phải, Trái, Trên, Dưới, Trước, Sau 90° theo chiều kim đồng hồ (nhìn thẳng vào mặt đó).' },
    { ky: "R'", y: 'Dấu phẩy = quay ngược chiều kim đồng hồ.' },
    { ky: 'R2', y: 'Quay 180° (chiều nào cũng được).' },
    { ky: 'r  (Rw)', y: 'Quay 2 lớp bên phải cùng lúc (mặt R + lớp giữa). Tương tự l, u, d, f, b.' },
    { ky: 'M', y: 'Lớp giữa dọc (giữa L và R), quay cùng chiều với L.' },
    { ky: 'E / S', y: 'E: lớp giữa ngang, cùng chiều D. S: lớp giữa đứng, cùng chiều F.' },
    { ky: 'x  y  z', y: 'Xoay cả khối theo R, U, F (không xoay lớp nào riêng).' },
  ];
  const buoc = [
    { ten: 'Cross', y: 'Chữ thập trắng ở mặt dưới, cạnh khớp màu tâm. Tập làm trong ≤ 8 bước, nhìn trước toàn bộ khi inspect.' },
    { ten: 'F2L', y: 'Ghép góc trắng với cạnh tương ứng thành cặp rồi lắp vào 1 trong 4 ô. 41 trường hợp — nên hiểu bằng trực giác trước khi học thuộc.' },
    { ten: 'OLL', y: 'Làm cả mặt trên thành vàng (không cần đúng vị trí). 57 trường hợp; người mới học 2-look OLL (10 công thức) trước.' },
    { ten: 'PLL', y: 'Đưa các mảnh tầng trên về đúng chỗ. 21 trường hợp; 2-look PLL chỉ cần 6 công thức.' },
  ];
  return (
    <div className="grid gap-4 lg:grid-cols-2">
      <div className={THE}>
        <div className={TIEU_DE}>
          <BookOpen size={13} className="mr-1 inline" /> Ký hiệu bước quay
        </div>
        <div className="space-y-2">
          {muc.map((m) => (
            <div key={m.ky} className="flex gap-3 rounded-xl bg-black/20 px-3 py-2">
              <span className="w-20 shrink-0 font-mono font-bold text-fuchsia-300">{m.ky}</span>
              <span className="text-sm text-slate-300">{m.y}</span>
            </div>
          ))}
        </div>
        <div className="mt-4">
          <TrinhPhat batDau={KHOI_GIAI} alg="R U R' U' r U r' M' x y" kichThuoc={220} />
        </div>
      </div>
      <div className={THE}>
        <div className={TIEU_DE}>4 bước CFOP</div>
        <ol className="space-y-2">
          {buoc.map((b, i) => (
            <li key={b.ten} className="flex gap-3 rounded-xl bg-black/20 px-3 py-2.5">
              <span className="flex size-7 shrink-0 items-center justify-center rounded-lg bg-gradient-to-br from-fuchsia-500 to-amber-400 text-sm font-black text-slate-900">
                {i + 1}
              </span>
              <div>
                <div className="font-bold">{b.ten}</div>
                <div className="text-sm text-slate-400">{b.y}</div>
              </div>
            </li>
          ))}
        </ol>
        <div className="mt-4 rounded-xl bg-black/20 p-3 text-sm text-slate-400">
          <b className="text-slate-200">Màu trên trang:</b> vàng trên, trắng dưới, xanh lá trước, cam phải, đỏ trái, xanh dương sau. Cục của bạn khác màu
          thì cứ đổi tương ứng — công thức không phụ thuộc màu.
        </div>
      </div>
    </div>
  );
}
