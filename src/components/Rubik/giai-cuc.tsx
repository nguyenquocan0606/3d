'use client';

import React, { useCallback, useMemo, useState } from 'react';
import { Camera, Dices, Hand, Loader2, RotateCcw, Sparkles, TriangleAlert } from 'lucide-react';
import { MAU, type Mat, TEN_MAU, type TrangThai, apCongThuc, daGiai, khoiMoi, luoiMat, tachBuoc, xoayChuan } from './cube';
import { CameraQuet, type KetQuaChup, LuoiSua } from './camera-quet';
import { type BangMau, type Luoi, type RGB, bangMauMoi, chuoiMat, ganMauTheoTam, hocMau, kiemTra, suaHuongUD, tuLuoi } from './quet';
import { TrinhPhat } from './trinh-phat';

const THE = 'rounded-3xl bg-slate-900/70 p-4 ring-1 ring-white/10 backdrop-blur';
const TIEU_DE = 'mb-3 text-xs font-bold uppercase tracking-[0.14em] text-slate-400';

/** Thứ tự quét: 4 mặt bên (xoay cả khối sang trái), rồi lật lên mặt vàng, lật xuống mặt trắng. */
const THU_TU: Mat[] = ['F', 'R', 'B', 'L', 'U', 'D'];
const LOI_DAN: Record<Mat, string> = {
  F: 'Cầm VÀNG trên, mặt XANH LÁ hướng vào camera',
  R: 'Xoay cả khối sang trái — mặt CAM vào khung, vàng vẫn trên',
  B: 'Xoay tiếp sang trái — mặt XANH DƯƠNG vào khung',
  L: 'Xoay tiếp sang trái — mặt ĐỎ vào khung',
  U: 'Về lại xanh lá trước, lật cho mặt VÀNG vào khung — xanh lá ở cạnh DƯỚI',
  D: 'Lật cho mặt TRẮNG vào khung — xanh lá ở cạnh TRÊN',
};
const TEN_MAT: Record<Mat, string> = { U: 'Trên', D: 'Dưới', F: 'Trước', B: 'Sau', R: 'Phải', L: 'Trái' };

type O9 = (Mat | null)[][];
const chiTam = (m: Mat): O9 => [0, 1, 2].map((h) => [0, 1, 2].map((c) => (h === 1 && c === 1 ? m : null)));
const luoiTrong = () => Object.fromEntries(THU_TU.map((m) => [m, chiTam(m)])) as Record<Mat, O9>;
const du = (l: Record<Mat, O9>) => THU_TU.every((m) => l[m].every((h) => h.every(Boolean)));

type LoiGiai = { s: TrangThai; alg: string };

/**
 * Chế độ giải cả cục: quét 6 mặt bằng camera (hoặc tô tay) → kiểm tra thế hợp lệ → máy chủ tìm lời giải ngắn nhất
 * (Kociemba, thường 18–21 bước) → xem từng bước trên khối 3D.
 */
export function GiaiCuc() {
  const [cheDo, setCheDo] = useState<'camera' | 'tay'>('camera');
  const [luoi, setLuoi] = useState<Record<Mat, O9>>(luoiTrong);
  const [raw, setRaw] = useState<Partial<Record<Mat, RGB[][]>>>({});
  const [bang, setBang] = useState<BangMau>(bangMauMoi);
  const [chupLai, setChupLai] = useState<Mat | null>(null);
  const [but, setBut] = useState<Mat>('U');
  const [ghiChu, setGhiChu] = useState('');
  const [dangGiai, setDangGiai] = useState(false);
  const [loiMay, setLoiMay] = useState('');
  const [giai, setGiai] = useState<LoiGiai | null>(null);

  const daChupHet = THU_TU.every((m) => raw[m]);
  const mat = chupLai ?? THU_TU.find((m) => !raw[m]) ?? null;
  const duO = du(luoi);
  const loi = useMemo(() => (duO ? kiemTra(tuLuoi(luoi as Record<Mat, Luoi>)) : null), [duO, luoi]);

  const datLai = () => {
    setLuoi(luoiTrong());
    setRaw({});
    setChupLai(null);
    setGhiChu('');
    setGiai(null);
    setLoiMay('');
  };

  const daChup = useCallback(
    (k: KetQuaChup) => {
      if (!mat) return;
      const g: O9 = k.luoi.map((h) => [...h]);
      g[1][1] = mat;
      const rawMoi = { ...raw, [mat]: k.rgb };
      let luoiMoi = { ...luoi, [mat]: g };
      setBang((b) => hocMau(b, mat, k.rgb[1][1]));
      setGiai(null);
      setChupLai(null);
      let note = '';
      if (THU_TU.every((m) => rawMoi[m])) {
        // Đủ 6 mặt: gán lại màu cả cục theo màu tâm thật (mỗi màu đúng 9 ô), rồi thử sửa hướng mặt trên/dưới.
        const gan = ganMauTheoTam(rawMoi as Record<Mat, RGB[][]>);
        const sua = suaHuongUD(gan);
        luoiMoi = sua.luoi;
        if (sua.daSua) note = 'Đã tự xoay lại mặt trên/dưới cho khớp (chụp hơi lệch hướng).';
      }
      setRaw(rawMoi);
      setLuoi(luoiMoi);
      setGhiChu(note);
    },
    [mat, raw, luoi],
  );

  const tamOk = useCallback((t: Mat) => t === mat, [mat]);

  const suaO = (m: Mat, h: number, c: number, mau: Mat) => {
    setLuoi((l) => ({ ...l, [m]: l[m].map((r, i) => (i === h ? r.map((v, j) => (j === c ? mau : v)) : r)) }));
    setGiai(null);
    setGhiChu('');
  };

  const xaoThu = () => {
    const ds = ['R', 'U', 'F', 'L', 'D', 'B'];
    const xao = Array.from({ length: 22 }, () => ds[Math.floor(Math.random() * 6)] + ["", "'", '2'][Math.floor(Math.random() * 3)]).join(' ');
    const s = apCongThuc(khoiMoi(), xao);
    setLuoi(Object.fromEntries(THU_TU.map((m) => [m, luoiMat(s, m)])) as Record<Mat, O9>);
    setGiai(null);
    setGhiChu(`Cục xáo thử: ${xao}`);
  };

  const giaiNgay = async () => {
    const s0 = tuLuoi(luoi as Record<Mat, Luoi>);
    const s = apCongThuc(s0, xoayChuan(s0));
    if (daGiai(s)) {
      setLoiMay('Cục đã giải xong rồi 🎉');
      return;
    }
    setDangGiai(true);
    setLoiMay('');
    try {
      const res = await fetch('/api/rubik/giai', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ mat: chuoiMat(s) }),
      });
      const j = (await res.json()) as { data?: { loiGiai?: string }; message?: string };
      const alg = j.data?.loiGiai?.trim();
      if (!res.ok || alg == null) throw new Error(j.message ?? 'Không giải được');
      if (!daGiai(apCongThuc(s, alg))) throw new Error('Lời giải không khớp — kiểm tra lại màu các ô.');
      setGiai({ s, alg });
    } catch (e) {
      setLoiMay(e instanceof Error ? e.message : 'Lỗi giải');
    } finally {
      setDangGiai(false);
    }
  };

  return (
    <div className="grid gap-4 lg:grid-cols-[minmax(0,0.95fr)_minmax(0,1.05fr)]">
      <div className={`${THE} space-y-4`}>
        <div className="flex items-center justify-between gap-2">
          <div className={TIEU_DE + ' mb-0'}>1 · Nhập cục của bạn</div>
          <div className="inline-flex rounded-xl bg-white/5 p-0.5 ring-1 ring-white/10">
            {(
              [
                ['camera', 'Camera', Camera],
                ['tay', 'Tô tay', Hand],
              ] as const
            ).map(([id, ten, Icon]) => (
              <button
                key={id}
                type="button"
                onClick={() => setCheDo(id)}
                className={`flex items-center gap-1 rounded-lg px-2.5 py-1 text-xs font-semibold transition ${cheDo === id ? 'bg-white text-slate-900' : 'text-slate-400 hover:text-slate-200'}`}
              >
                <Icon size={13} /> {ten}
              </button>
            ))}
          </div>
        </div>

        {cheDo === 'camera' ? (
          mat ? (
            <CameraQuet
              bang={bang}
              onDoiBang={setBang}
              onChup={daChup}
              tamHopLe={tamOk}
              khoaBuoc={mat}
              goiY={
                <>
                  <b className="text-fuchsia-300">
                    Mặt {THU_TU.indexOf(mat) + 1}/6{chupLai ? ' (chụp lại)' : ''}:
                  </b>{' '}
                  {LOI_DAN[mat]}
                </>
              }
            />
          ) : (
            <div className="rounded-2xl bg-black/30 px-4 py-3 text-sm text-slate-300 ring-1 ring-white/5">
              Đã quét đủ 6 mặt. Bấm vào tên mặt để chụp lại, hoặc bấm ô để sửa màu (chọn màu bên dưới).
            </div>
          )
        ) : (
          <p className="text-sm text-slate-400">
            Chọn màu rồi bấm vào ô. Cầm <b className="text-slate-200">vàng trên, xanh lá trước</b>: mặt trên nhìn với xanh lá ở cạnh dưới, mặt dưới nhìn với xanh lá ở cạnh trên.
          </p>
        )}

        <LuoiMo luoi={luoi} dangQuet={cheDo === 'camera' ? mat : null} but={cheDo === 'tay' || daChupHet ? but : null} onSua={suaO} onChupLai={cheDo === 'camera' ? setChupLai : undefined} />

        <div className="flex flex-wrap items-center gap-1.5">
          {(['U', 'D', 'F', 'B', 'R', 'L'] as Mat[]).map((m) => (
            <button
              key={m}
              type="button"
              onClick={() => setBut(m)}
              className={`size-8 rounded-lg ring-2 transition ${but === m ? 'scale-110 ring-white' : 'ring-transparent'}`}
              style={{ background: MAU[m] }}
              aria-label={TEN_MAU[m]}
              title={`Bút ${TEN_MAU[m]}`}
            />
          ))}
          <div className="ml-auto flex gap-1">
            {cheDo === 'tay' && (
              <button type="button" onClick={xaoThu} className="flex items-center gap-1 rounded-lg px-2 py-1 text-xs text-slate-400 hover:bg-white/10 hover:text-white">
                <Dices size={13} /> Xáo thử
              </button>
            )}
            <button type="button" onClick={datLai} className="flex items-center gap-1 rounded-lg px-2 py-1 text-xs text-slate-400 hover:bg-white/10 hover:text-white">
              <RotateCcw size={13} /> Làm lại
            </button>
          </div>
        </div>

        {ghiChu && <div className="text-xs text-slate-400">{ghiChu}</div>}
        {duO && loi && (
          <div className="flex gap-2 rounded-xl bg-amber-500/10 px-3 py-2 text-sm text-amber-200 ring-1 ring-amber-400/30">
            <TriangleAlert size={16} className="mt-0.5 shrink-0" /> {loi}
          </div>
        )}
        <button
          type="button"
          disabled={!duO || !!loi || dangGiai}
          onClick={() => void giaiNgay()}
          className="flex w-full items-center justify-center gap-2 rounded-2xl bg-fuchsia-500 py-3 font-bold text-white shadow-lg shadow-fuchsia-500/25 hover:bg-fuchsia-400 disabled:opacity-40"
        >
          {dangGiai ? <Loader2 size={18} className="animate-spin" /> : <Sparkles size={18} />} {dangGiai ? 'Đang tìm lời giải ngắn nhất…' : 'Giải'}
        </button>
        {loiMay && <div className="text-sm text-amber-300">{loiMay}</div>}
      </div>

      <div className={`${THE} flex min-h-[420px] flex-col items-center gap-3`}>
        <div className={`${TIEU_DE} self-start`}>2 · Làm theo trên khối 3D</div>
        {giai ? (
          <>
            <div className="w-full rounded-2xl bg-black/30 px-4 py-3 ring-1 ring-white/5">
              <div className="text-xs text-slate-400">
                Lời giải <b className="text-emerald-300">{tachBuoc(giai.alg).length} bước</b> — cầm cục vàng trên, xanh lá trước (như lúc quét mặt đầu)
              </div>
            </div>
            <TrinhPhat key={giai.alg} batDau={giai.s} alg={giai.alg} kichThuoc={290} chuThich />
          </>
        ) : (
          <div className="flex flex-1 flex-col items-center justify-center gap-2 text-center text-sm text-slate-500">
            <Sparkles size={28} className="text-slate-600" />
            Quét đủ 6 mặt rồi bấm “Giải” — lời giải hiện ở đây, có khối 3D chạy từng bước.
          </div>
        )}
      </div>
    </div>
  );
}

/** Lưới mở 6 mặt hình chữ thập: Trên ở trên Trước, hàng giữa Trái–Trước–Phải–Sau, Dưới ở dưới Trước. */
function LuoiMo({
  luoi,
  dangQuet,
  but,
  onSua,
  onChupLai,
}: {
  luoi: Record<Mat, O9>;
  dangQuet: Mat | null;
  but: Mat | null;
  onSua: (m: Mat, h: number, c: number, mau: Mat) => void;
  onChupLai?: (m: Mat) => void;
}) {
  const o = (m: Mat) => (
    <div className="flex flex-col items-center gap-0.5">
      <LuoiSua luoi={luoi[m]} kich={64} sang={dangQuet === m} chonMau={but} onDoi={but ? (h, c, mau) => onSua(m, h, c, mau) : undefined} />
      <button
        type="button"
        disabled={!onChupLai}
        onClick={() => onChupLai?.(m)}
        className={`text-[10px] ${onChupLai ? 'text-slate-400 hover:text-white' : 'text-slate-500'}`}
        title={onChupLai ? 'Chụp lại mặt này' : undefined}
      >
        {TEN_MAT[m]}
      </button>
    </div>
  );
  const trong = <div className="w-16" />;
  return (
    <div className="flex justify-center overflow-x-auto">
      <div className="grid grid-cols-4 gap-1.5">
        {trong}
        {o('U')}
        {trong}
        {trong}
        {o('L')}
        {o('F')}
        {o('R')}
        {o('B')}
        {trong}
        {o('D')}
        {trong}
        {trong}
      </div>
    </div>
  );
}
