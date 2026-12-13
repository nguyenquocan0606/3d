'use client';

import React, { useCallback, useMemo, useState } from 'react';
import { RotateCcw } from 'lucide-react';
import { type Mat, TEN_MAU, VI_TRI_TANG_TREN, khoa } from './cube';
import { CameraQuet, type KetQuaChup, LuoiSua } from './camera-quet';
import { SoDoTangTren, mauOLL, mauPLL, muiTenPLL } from './hinh';
import { type KetQua, type Loai, timF2LTheoO, timOLLMotPhan, timPLL } from './nhan-dien';
import { type BangMau, type Luoi, type OThay, bangMauMoi, doiVeXanhTruoc, hocMau, matKe, oTuLuoi } from './quet';

type Buoc = 'U' | 'F' | 'R' | 'B';

const BEN: Mat[] = ['F', 'R', 'B', 'L'];

/** Các mặt cần chụp theo thứ tự; mặt sau (B) chỉ chụp khi vẫn còn nhiều khả năng. */
const THU_TU: Record<Loai, { bat: Buoc[]; them: Buoc[] }> = {
  oll: { bat: ['U', 'F', 'R'], them: [] },
  pll: { bat: ['F', 'R'], them: ['B'] },
  f2l: { bat: ['U', 'F', 'R'], them: ['B'] },
};

function loiDan(loai: Loai, b: Buoc, truoc?: Mat): string {
  const giu = loai === 'f2l' ? 'trắng dưới, ô cần lắp ở trước-phải' : 'vàng trên';
  if (b === 'U') return `Nhìn từ trên xuống mặt VÀNG — mặt trước (mặt hướng vào bạn) ở cạnh dưới khung`;
  if (b === 'F') return `Cầm ${giu}, đưa mặt trước vào khung`;
  const ten = truoc ? ` (tâm ${TEN_MAU[truoc]})` : '';
  if (b === 'R') return `Xoay cả khối sang trái 1 mặt — mặt phải${ten} vào khung, vàng vẫn trên`;
  return `Xoay tiếp sang trái — mặt sau${ten} vào khung`;
}

type Ung = { kq: KetQua; lech: number };

/**
 * Nhận diện trường hợp OLL / PLL / F2L bằng camera: chụp lần lượt vài mặt (tự chụp khi giữ yên),
 * sau mỗi lần chụp lọc dần các trường hợp còn khớp. Ra đúng 1 trường hợp thì tự chọn.
 */
export function QuetHoc({ loai, onRa }: { loai: Loai; onRa: (kq: KetQua) => void }) {
  const [chup, setChup] = useState<Partial<Record<Buoc, Luoi>>>({});
  const [bang, setBang] = useState<BangMau>(bangMauMoi);
  const [dangSua, setDangSua] = useState<Buoc | null>(null);
  const thuTu = THU_TU[loai];

  const tamF = chup.F?.[1][1];
  const tamMongDoi = (b: Buoc): Mat | null => {
    if (b === 'U') return 'U';
    if (b === 'R') return tamF && BEN.includes(tamF) ? matKe(tamF) : null;
    if (b === 'B') return chup.R && BEN.includes(chup.R[1][1]) ? matKe(chup.R[1][1]) : null;
    return null;
  };

  const ketQua = useMemo(() => tinh(loai, chup), [loai, chup]);
  const daKhop = !!ketQua.thongBao || (ketQua.ungVien.length > 0 && ketQua.ungVien[0].lech === 0 && ketQua.ungVien.filter((u) => u.lech === 0).length === 1);
  // Đã ra đúng 1 trường hợp thì tắt camera, khỏi bắt chụp thêm.
  const conCan = daKhop ? [] : [...thuTu.bat, ...(ketQua.canThem ? thuTu.them : [])].filter((b) => !chup[b]);
  const buoc: Buoc | null = dangSua ?? conCan[0] ?? null;

  const daChup = useCallback(
    (k: KetQuaChup) => {
      if (!buoc) return;
      const moi = { ...chup, [buoc]: k.luoi };
      setChup(moi);
      setDangSua(null);
      // Học màu thật của tâm vừa chụp để các lần đọc sau chuẩn hơn.
      setBang((b) => hocMau(b, buoc === 'U' ? 'U' : k.luoi[1][1], k.rgb[1][1]));
      const r = tinh(loai, moi);
      if (r.ungVien.length && r.ungVien.filter((u) => u.lech === 0).length === 1 && r.ungVien[0].lech === 0) onRa(r.ungVien[0].kq);
    },
    [buoc, chup, loai, onRa],
  );

  const tamOk = useMemo(() => {
    if (!buoc) return undefined;
    const m = tamMongDoi(buoc);
    if (m) return (t: Mat) => t === m;
    return (t: Mat) => BEN.includes(t);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [buoc, tamF, chup.R]);

  const sua = (b: Buoc, h: number, c: number, m: Mat) => {
    const g = chup[b]!.map((r) => [...r]);
    g[h][c] = m;
    const moi = { ...chup, [b]: g };
    setChup(moi);
    const r = tinh(loai, moi);
    if (r.ungVien.filter((u) => u.lech === 0).length === 1 && r.ungVien[0].lech === 0) onRa(r.ungVien[0].kq);
  };

  const chuaKhop = ketQua.ungVien.length > 0 && ketQua.ungVien[0].lech > 0;
  return (
    <div className="space-y-3">
      {buoc ? (
        <CameraQuet
          bang={bang}
          onDoiBang={setBang}
          onChup={daChup}
          tamHopLe={tamOk}
          khoaBuoc={buoc}
          goiY={
            <>
              <b className="text-fuchsia-300">
                Mặt {thuTu.bat.concat(thuTu.them).indexOf(buoc) + 1}
                {dangSua ? ' (chụp lại)' : ''}:
              </b>{' '}
              {loiDan(loai, buoc, tamMongDoi(buoc) ?? undefined)}
            </>
          }
        />
      ) : (
        <div className="rounded-2xl bg-black/30 px-4 py-3 text-sm text-slate-300 ring-1 ring-white/5">
          {daKhop ? 'Đã nhận diện xong.' : 'Đã chụp đủ.'} Bấm “chụp lại” dưới mặt để chụp lại, hoặc bấm ô để sửa màu. Ca mới thì bấm “Chụp lại từ đầu”.
        </div>
      )}

      <div className="flex flex-wrap items-end gap-3">
        {[...thuTu.bat, ...thuTu.them].map((b) =>
          chup[b] ? (
            <div key={b} className="flex flex-col items-center gap-1">
              <LuoiSua luoi={chup[b]!} kich={64} sang={dangSua === b} onDoi={(h, c, m) => sua(b, h, c, m)} />
              <button type="button" onClick={() => setDangSua(b)} className="text-[11px] text-slate-400 hover:text-white">
                {b === 'U' ? 'Trên' : b === 'F' ? 'Trước' : b === 'R' ? 'Phải' : 'Sau'} · chụp lại
              </button>
            </div>
          ) : null,
        )}
        {Object.keys(chup).length > 0 && (
          <button
            type="button"
            onClick={() => {
              setChup({});
              setDangSua(null);
            }}
            className="ml-auto flex items-center gap-1 rounded-lg px-2 py-1 text-xs text-slate-400 hover:bg-white/10 hover:text-white"
          >
            <RotateCcw size={13} /> Chụp lại từ đầu
          </button>
        )}
      </div>

      {ketQua.thongBao && <div className="rounded-xl bg-emerald-500/10 px-3 py-2 text-sm text-emerald-200 ring-1 ring-emerald-400/30">{ketQua.thongBao}</div>}
      {ketQua.ungVien.length > 0 && !ketQua.thongBao && (
        <div className="space-y-1.5">
          <div className="text-xs text-slate-500">
            {chuaKhop
              ? 'Chưa khớp hẳn trường hợp nào — có thể đọc sai màu (bấm ô để sửa). Gần nhất:'
              : ketQua.ungVien.filter((u) => u.lech === 0).length === 1
                ? 'Khớp đúng 1 trường hợp (đã hiện bên cạnh):'
                : buoc
                  ? 'Còn vài khả năng — chụp tiếp mặt kế để lọc, hoặc bấm chọn:'
                  : 'Còn vài khả năng — bấm chọn:'}
          </div>
          <div className="grid grid-cols-2 gap-1.5">
            {ketQua.ungVien.slice(0, chuaKhop ? 4 : 8).map((u) => (
              <button
                key={`${u.kq.c.id}|${u.kq.truoc}`}
                type="button"
                onClick={() => onRa(u.kq)}
                className="flex items-center gap-2 rounded-xl bg-white/5 p-1.5 text-left ring-1 ring-white/5 hover:bg-white/10"
              >
                {loai !== 'f2l' && (
                  <SoDoTangTren mau={loai === 'oll' ? mauOLL(u.kq.x) : mauPLL(u.kq.x)} muiTen={loai === 'pll' ? muiTenPLL(u.kq.x) : undefined} kichThuoc={40} />
                )}
                <span className="min-w-0 flex-1 text-sm font-semibold">{u.kq.c.ten}</span>
                {u.lech > 0 && <span className="text-[11px] text-slate-500">lệch {u.lech}</span>}
              </button>
            ))}
          </div>
        </div>
      )}
    </div>
  );
}

/** Tính các trường hợp còn khớp với những mặt đã chụp. */
function tinh(loai: Loai, chup: Partial<Record<Buoc, Luoi>>): { ungVien: Ung[]; canThem: boolean; thongBao?: string } {
  const ds: OThay[] = (Object.keys(chup) as Buoc[]).flatMap((b) => oTuLuoi(b, chup[b]!));
  if (!ds.length) return { ungVien: [], canThem: false };
  const theoKhoa = new Map(ds.map((o) => [khoa(o), o.c]));

  if (loai === 'oll') {
    if (!chup.U) return { ungVien: [], canThem: false };
    const vang = VI_TRI_TANG_TREN.map((v) => (theoKhoa.has(khoa(v)) ? theoKhoa.get(khoa(v)) === 'U' : null));
    if (vang.slice(0, 9).every(Boolean)) return { ungVien: [], canThem: false, thongBao: 'Mặt vàng đã xong — sang PLL.' };
    const ung = timOLLMotPhan(vang);
    return { ungVien: locDau(ung), canThem: false };
  }

  if (loai === 'pll') {
    const vien = VI_TRI_TANG_TREN.slice(9).map((v) => theoKhoa.get(khoa(v)) ?? null);
    const ung = timPLL(vien).map((kq) => ({ kq, lech: 0 }));
    if (!ung.length) {
      const cacMat = (['F', 'R', 'B'] as Buoc[]).filter((b) => chup[b]);
      if (cacMat.every((b) => new Set(chup[b]![0]).size === 1)) return { ungVien: [], canThem: false, thongBao: 'Tầng trên đã xong — chỉ cần xoay U cho khớp màu.' };
    }
    return { ungVien: ung, canThem: ung.length > 1 && !!chup.F && !!chup.R };
  }

  // F2L: đổi màu về quy ước xanh lá trước.
  const tamF = chup.F?.[1][1];
  if (!chup.U || !chup.F || !tamF || !BEN.includes(tamF)) return { ungVien: [], canThem: false };
  const doi = doiVeXanhTruoc(ds, tamF);
  const ung = locDau(timF2LTheoO(doi));
  const capXong =
    doi.some((o) => o.p[0] === 1 && o.p[1] === 0 && o.p[2] === 1 && o.n[2] === 1 && o.c === 'F') &&
    doi.some((o) => o.p[0] === 1 && o.p[1] === -1 && o.p[2] === 1 && o.n[2] === 1 && o.c === 'F') &&
    doi.some((o) => o.p[0] === 1 && o.p[1] === 0 && o.p[2] === 1 && o.n[0] === 1 && o.c === 'R');
  if (capXong && (!ung.length || ung[0].lech > 0)) return { ungVien: [], canThem: false, thongBao: 'Ô trước-phải đã lắp đúng rồi 🎉' };
  const khop = ung.filter((u) => u.lech === 0).length;
  return { ungVien: ung, canThem: !!chup.R && khop !== 1 };
}

/** Giữ các ứng viên tốt nhất: hết ứng viên lệch 0 thì lấy vài cái gần nhất. */
function locDau(ung: Ung[]): Ung[] {
  const khop = ung.filter((u) => u.lech === 0);
  return khop.length ? khop : ung.slice(0, 4);
}
