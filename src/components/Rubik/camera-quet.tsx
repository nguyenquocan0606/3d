'use client';

import React, { useEffect, useRef, useState } from 'react';
import { Camera, CameraOff, Flashlight, FlashlightOff, Palette, RotateCcw, Zap, ZapOff } from 'lucide-react';
import { MAU, type Mat, TEN_MAU } from './cube';
import { type BangMau, type Luoi, type RGB, THU_TU_CAN, bangMacDinh, docBangMau, kiemTraCanMau, luuBangMau, phanLoai, xoaBangMau } from './quet';

export type KetQuaChup = { luoi: Luoi; rgb: RGB[][] };

/** Tỉ lệ cạnh khung ngắm so với cạnh ngắn của hình camera. */
const KHUNG = 0.68;
const MAU_MAU = 128;
/** Số lần đọc liên tiếp giống hệt nhau thì tự chụp (~0.7 giây). */
const ON_DINH = 6;
const CHU_KY_MS = 110;

/** `coCuc`: trong khung có vẻ là một mặt Rubik (có khe tối giữa các ô, hoặc màu ô khác hẳn nền xung quanh). */
type Doc = { luoi: Luoi; rgb: RGB[][]; deu: boolean; tinCay: number; coCuc: boolean };

/** Trung bình + độ lệch màu một vùng chữ nhật của ảnh `MAU_MAU`². */
function vung(anh: Uint8ClampedArray, x0: number, y0: number, w: number, h: number): { tb: RGB; lech: number } {
  let r = 0;
  let g = 0;
  let b = 0;
  let r2 = 0;
  let g2 = 0;
  let b2 = 0;
  const xa = Math.max(0, Math.round(x0));
  const ya = Math.max(0, Math.round(y0));
  const xb = Math.min(MAU_MAU, Math.round(x0 + w));
  const yb = Math.min(MAU_MAU, Math.round(y0 + h));
  let k = 0;
  for (let y = ya; y < yb; y++)
    for (let x = xa; x < xb; x++) {
      const i = (y * MAU_MAU + x) * 4;
      r += anh[i];
      g += anh[i + 1];
      b += anh[i + 2];
      r2 += anh[i] ** 2;
      g2 += anh[i + 1] ** 2;
      b2 += anh[i + 2] ** 2;
      k++;
    }
  k = k || 1;
  const tb: RGB = [r / k, g / k, b / k];
  const lech = Math.sqrt(Math.max(0, r2 / k - tb[0] ** 2) + Math.max(0, g2 / k - tb[1] ** 2) + Math.max(0, b2 / k - tb[2] ** 2));
  return { tb, lech };
}

const sang = (c: RGB) => 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2];
const cach = (a: RGB, b: RGB) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]);

/** Đọc 9 ô trong khung ngắm ở giữa hình (khung = `KHUNG` phần cạnh ngắn, phần ngoài khung dùng để đo nền). */
function docKhung(video: HTMLVideoElement, ctx: CanvasRenderingContext2D, bang: BangMau): Doc | null {
  const vw = video.videoWidth;
  const vh = video.videoHeight;
  if (!vw || !vh) return null;
  const canh = Math.min(vw, vh);
  ctx.drawImage(video, (vw - canh) / 2, (vh - canh) / 2, canh, canh, 0, 0, MAU_MAU, MAU_MAU);
  const anh = ctx.getImageData(0, 0, MAU_MAU, MAU_MAU).data;
  const g0 = (MAU_MAU * (1 - KHUNG)) / 2;
  const o = (MAU_MAU * KHUNG) / 3;
  const luoi: Luoi = [[], [], []];
  const rgb: RGB[][] = [[], [], []];
  let deu = true;
  let tinCay = 1;
  for (let h = 0; h < 3; h++)
    for (let c = 0; c < 3; c++) {
      // Lấy vùng giữa ô (bỏ viền nhựa đen và khe giữa các ô).
      const { tb, lech } = vung(anh, g0 + c * o + o * 0.3, g0 + h * o + o * 0.3, o * 0.4, o * 0.4);
      if (lech > 38 || Math.max(...tb) < 40) deu = false;
      const p = phanLoai(tb, bang);
      tinCay = Math.min(tinCay, p.tinCay);
      luoi[h][c] = p.m;
      rgb[h][c] = tb.map(Math.round) as RGB;
    }
  // Khe giữa các ô: 2 đường dọc + 2 đường ngang bên trong khung.
  const day = Math.max(2, o * 0.08);
  let khe = 0;
  for (const k of [1, 2]) {
    for (const h of [0, 1, 2]) khe += sang(vung(anh, g0 + k * o - day / 2, g0 + h * o + o * 0.3, day, o * 0.4).tb);
    for (const c of [0, 1, 2]) khe += sang(vung(anh, g0 + c * o + o * 0.3, g0 + k * o - day / 2, o * 0.4, day).tb);
  }
  khe /= 12;
  const tbO = rgb.flat().reduce((t, c) => t + sang(c), 0) / 9;
  const coKhe = khe < tbO * 0.72;
  // Nền: dải viền ngoài khung.
  const v = g0 * 0.7;
  const ds = [vung(anh, 0, 0, MAU_MAU, v), vung(anh, 0, MAU_MAU - v, MAU_MAU, v), vung(anh, 0, v, v, MAU_MAU - 2 * v), vung(anh, MAU_MAU - v, v, v, MAU_MAU - 2 * v)];
  const nen = [0, 1, 2].map((i) => ds.reduce((t, d) => t + d.tb[i], 0) / 4) as RGB;
  const khacNen = rgb.flat().filter((c) => cach(c, nen) > 45).length >= 3;
  return { luoi, rgb, deu, tinCay, coCuc: coKhe || khacNen };
}

const chuKy = (l: Luoi) => l.flat().join('');

/**
 * Camera quét một mặt Rubik: hiện khung 3×3, đọc màu liên tục; khi khung hình đứng yên đủ lâu, các ô đều màu và
 * tâm hợp lệ (`tamHopLe`) thì tự chụp. Luôn có nút "Chụp" để bấm tay.
 */
export function CameraQuet({
  bang,
  onChup,
  tamHopLe,
  goiY,
  khoaBuoc,
  onDoiBang,
}: {
  bang: BangMau;
  /** Có thì hiện nút "Cân màu": cân xong / đặt lại thì gọi với bảng mới (đã lưu vào máy). */
  onDoiBang?: (b: BangMau) => void;
  onChup: (k: KetQuaChup) => void;
  /** Tâm nào được tự chụp (mặc định: mọi màu). Bấm tay thì không kiểm. */
  tamHopLe?: (m: Mat) => boolean;
  goiY?: React.ReactNode;
  /** Đổi giá trị này (vd sang mặt kế tiếp) để reset bộ đếm tự chụp. */
  khoaBuoc?: string;
}) {
  const videoRef = useRef<HTMLVideoElement>(null);
  const [loi, setLoi] = useState('');
  const [doc, setDoc] = useState<Doc | null>(null);
  const [tuDong, setTuDong] = useState(true);
  const [nhay, setNhay] = useState(false);
  const [tienDo, setTienDo] = useState(0);
  const docRef = useRef<Doc | null>(null);
  // Dữ liệu cho vòng lặp đọc (đổi liên tục, không cần vẽ lại).
  const thamSo = useRef({ bang, onChup, tamHopLe, tuDong });
  useEffect(() => {
    thamSo.current = { bang, onChup, tamHopLe, tuDong };
  }, [bang, onChup, tamHopLe, tuDong]);
  const tuDongRef = useRef({ truoc: '', dem: 0, chan: '', chanDen: 0 });
  // Đèn flash (torch) của camera sau — chỉ có khi trình duyệt / máy hỗ trợ.
  const trackRef = useRef<MediaStreamTrack | null>(null);
  const [coDen, setCoDen] = useState(false);
  const [den, setDen] = useState(false);
  const [baoDen, setBaoDen] = useState('');
  // Cân màu: bước đang cân (chỉ số trong THU_TU_CAN), màu đã lấy, vài lần đọc ô giữa gần nhất để lấy trung bình.
  const [can, setCan] = useState<number | null>(null);
  const [canDuoc, setCanDuoc] = useState<Partial<BangMau>>({});
  const [baoCan, setBaoCan] = useState('');
  const [daCan, setDaCan] = useState(false);
  const canRef = useRef(false);
  const tamGanDay = useRef<RGB[]>([]);
  useEffect(() => {
    canRef.current = can != null;
  }, [can]);
  useEffect(() => {
    // eslint-disable-next-line react-hooks/set-state-in-effect
    setDaCan(!!docBangMau());
  }, []);

  const batDen = async (bat: boolean) => {
    const t = trackRef.current;
    if (!t) return;
    try {
      await t.applyConstraints({ advanced: [{ torch: bat } as MediaTrackConstraintSet] });
      setDen(bat);
      setBaoDen('');
    } catch {
      setBaoDen('Máy / trình duyệt này không cho trang bật đèn camera.');
    }
  };

  const batDauCan = () => {
    setCan(0);
    setCanDuoc({});
    setBaoCan('');
    tamGanDay.current = [];
  };

  const luuMauCan = () => {
    if (can == null) return;
    const ds = tamGanDay.current;
    if (!ds.length) return;
    const tb = [0, 1, 2].map((i) => Math.round(ds.reduce((t, c) => t + c[i], 0) / ds.length)) as RGB;
    const m = THU_TU_CAN[can];
    const moi = { ...canDuoc, [m]: tb };
    setCanDuoc(moi);
    tamGanDay.current = [];
    try {
      navigator.vibrate?.(30);
    } catch {
      /* bỏ qua */
    }
    if (can + 1 < THU_TU_CAN.length) {
      setCan(can + 1);
      return;
    }
    const bangMoi = moi as BangMau;
    const loiCan = kiemTraCanMau(bangMoi);
    if (loiCan) {
      setBaoCan(loiCan);
      setCan(0);
      setCanDuoc({});
      return;
    }
    luuBangMau(bangMoi);
    setDaCan(true);
    setCan(null);
    setBaoCan('Đã cân màu và lưu vào máy — các lần quét sau dùng màu này.');
    onDoiBang?.(bangMoi);
  };

  useEffect(() => {
    tuDongRef.current = { truoc: '', dem: 0, chan: '', chanDen: 0 };
  }, [khoaBuoc]);

  const chup = (d: Doc | null) => {
    if (!d) return;
    tuDongRef.current = { truoc: '', dem: 0, chan: chuKy(d.luoi), chanDen: Date.now() + 2500 };
    setNhay(true);
    setTimeout(() => setNhay(false), 180);
    try {
      navigator.vibrate?.(40);
    } catch {
      /* không hỗ trợ */
    }
    thamSo.current.onChup({ luoi: d.luoi.map((h) => [...h]), rgb: d.rgb });
  };

  useEffect(() => {
    let dung = false;
    let luong: MediaStream | null = null;
    const canvas = document.createElement('canvas');
    canvas.width = MAU_MAU;
    canvas.height = MAU_MAU;
    const ctx = canvas.getContext('2d', { willReadFrequently: true });
    let hen: ReturnType<typeof setInterval> | null = null;

    (async () => {
      if (!navigator.mediaDevices?.getUserMedia) {
        setLoi(
          window.isSecureContext
            ? 'Trình duyệt này không cho dùng camera.'
            : 'Camera chỉ chạy khi mở trang qua https (manage.mochilab3d.com) hoặc trong app Rubik.',
        );
        return;
      }
      try {
        luong = await navigator.mediaDevices.getUserMedia({
          video: { facingMode: { ideal: 'environment' }, width: { ideal: 1280 }, height: { ideal: 720 } },
          audio: false,
        });
      } catch (e) {
        const ten = e instanceof DOMException ? e.name : '';
        setLoi(ten === 'NotAllowedError' ? 'Chưa cho phép dùng camera — bật quyền camera rồi tải lại trang.' : 'Không mở được camera.');
        return;
      }
      if (dung) {
        luong.getTracks().forEach((t) => t.stop());
        return;
      }
      const v = videoRef.current;
      if (!v) return;
      v.srcObject = luong;
      await v.play().catch(() => undefined);
      const track = luong.getVideoTracks()[0] ?? null;
      trackRef.current = track;
      try {
        const kn = track?.getCapabilities?.() as (MediaTrackCapabilities & { torch?: boolean }) | undefined;
        setCoDen(!!kn?.torch);
      } catch {
        setCoDen(false);
      }
      hen = setInterval(() => {
        if (!ctx || !videoRef.current) return;
        const d = docKhung(videoRef.current, ctx, thamSo.current.bang);
        if (!d) return;
        docRef.current = d;
        setDoc(d);
        if (canRef.current) {
          tamGanDay.current = [...tamGanDay.current.slice(-5), d.rgb[1][1]];
          setTienDo(0);
          return;
        }
        const td = tuDongRef.current;
        const ky = chuKy(d.luoi);
        const { tuDong: bat, tamHopLe: hop } = thamSo.current;
        const duoc = bat && d.coCuc && d.deu && d.tinCay > 0.08 && (!hop || hop(d.luoi[1][1])) && !(ky === td.chan && Date.now() < td.chanDen);
        if (duoc && ky === td.truoc) td.dem++;
        else td.dem = duoc ? 1 : 0;
        td.truoc = ky;
        if (ky !== td.chan) td.chanDen = 0;
        setTienDo(Math.min(1, td.dem / ON_DINH));
        if (td.dem >= ON_DINH) chup(d);
      }, CHU_KY_MS);
    })();

    return () => {
      dung = true;
      if (hen) clearInterval(hen);
      luong?.getTracks().forEach((t) => t.stop());
    };
     
  }, []);

  const tam = doc?.luoi[1][1];
  return (
    <div className="flex w-full flex-col items-center gap-2">
      <div className="relative aspect-square w-full max-w-[340px] overflow-hidden rounded-3xl bg-black ring-1 ring-white/10">
        <video ref={videoRef} className="absolute inset-0 size-full object-cover" playsInline muted autoPlay />
        {loi ? (
          <div className="absolute inset-0 flex flex-col items-center justify-center gap-2 p-6 text-center text-sm text-slate-300">
            <CameraOff size={28} className="text-slate-500" />
            {loi}
          </div>
        ) : (
          <>
            <div
              className="absolute grid grid-cols-3 grid-rows-3 gap-[3%] rounded-2xl p-[1.5%] transition-shadow"
              style={{
                width: `${KHUNG * 100}%`,
                height: `${KHUNG * 100}%`,
                left: `${(1 - KHUNG) * 50}%`,
                top: `${(1 - KHUNG) * 50}%`,
                boxShadow: `0 0 0 999px rgba(0,0,0,.35), inset 0 0 0 2px ${tienDo > 0 ? '#e879f9' : 'rgba(255,255,255,.7)'}`,
              }}
            >
              {[0, 1, 2].flatMap((h) =>
                [0, 1, 2].map((c) => (
                  <div
                    key={`${h}${c}`}
                    className={`flex items-center justify-center rounded-lg ${can != null && h === 1 && c === 1 ? 'ring-4 ring-amber-300' : 'ring-1 ring-white/40'}`}
                  >
                    {doc && (
                      <span
                        className="size-[34%] rounded-full shadow ring-2 ring-black/50"
                        style={{ background: MAU[doc.luoi[h][c]], opacity: doc.deu && doc.coCuc ? 1 : 0.5 }}
                      />
                    )}
                  </div>
                )),
              )}
            </div>
            {can != null ? (
              <div className="absolute inset-x-2 top-2 rounded-xl bg-black/75 px-3 py-1.5 text-center text-xs font-medium text-white">
                <b className="text-amber-300">Cân màu {can + 1}/6:</b> đưa ô <b>{TEN_MAU[THU_TU_CAN[can]].toUpperCase()}</b> vào{' '}
                <b>ô giữa</b> khung (dùng ô tâm của mặt đó) rồi bấm “Lưu màu”
              </div>
            ) : (
              goiY && <div className="absolute inset-x-2 top-2 rounded-xl bg-black/65 px-3 py-1.5 text-center text-xs font-medium text-white">{goiY}</div>
            )}
            {coDen && (
              <button
                type="button"
                onClick={() => void batDen(!den)}
                className={`absolute bottom-2 right-2 flex size-10 items-center justify-center rounded-full ring-1 transition ${
                  den ? 'bg-amber-300 text-slate-900 ring-amber-200' : 'bg-black/60 text-white ring-white/30'
                }`}
                title={den ? 'Tắt đèn' : 'Bật đèn'}
                aria-label={den ? 'Tắt đèn' : 'Bật đèn'}
              >
                {den ? <Flashlight size={18} /> : <FlashlightOff size={18} />}
              </button>
            )}
            {tienDo > 0 && (
              <div className="absolute inset-x-[16%] bottom-[9%] h-1.5 overflow-hidden rounded-full bg-white/20">
                <div className="h-full bg-fuchsia-400 transition-[width] duration-100" style={{ width: `${tienDo * 100}%` }} />
              </div>
            )}
            {nhay && <div className="absolute inset-0 bg-white/70" />}
          </>
        )}
      </div>
      {!loi && can != null && (
        <div className="flex w-full max-w-[340px] items-center gap-2">
          <button
            type="button"
            onClick={() => {
              setCan(null);
              setBaoCan('');
            }}
            className="rounded-xl bg-white/5 px-3 py-2 text-xs font-semibold text-slate-300 ring-1 ring-white/10 hover:bg-white/10"
          >
            Huỷ
          </button>
          <div className="flex min-w-0 flex-1 justify-center gap-1">
            {THU_TU_CAN.map((m, i) => (
              <span
                key={m}
                className={`size-5 rounded-md ring-2 ${i === can ? 'ring-amber-300' : 'ring-transparent'}`}
                style={{ background: canDuoc[m] ? `rgb(${canDuoc[m]!.join(',')})` : MAU[m], opacity: canDuoc[m] || i === can ? 1 : 0.3 }}
                title={TEN_MAU[m]}
              />
            ))}
          </div>
          <button
            type="button"
            onClick={luuMauCan}
            disabled={!doc}
            className="flex items-center gap-1.5 rounded-xl bg-amber-400 px-4 py-2 text-sm font-bold text-slate-900 hover:bg-amber-300 disabled:opacity-40"
          >
            <Palette size={16} /> Lưu màu
          </button>
        </div>
      )}
      {!loi && can == null && (
        <div className="flex w-full max-w-[340px] items-center gap-2">
          <button
            type="button"
            onClick={() => setTuDong((v) => !v)}
            className={`flex items-center gap-1.5 rounded-xl px-3 py-2 text-xs font-semibold ring-1 transition ${
              tuDong ? 'bg-emerald-500/15 text-emerald-200 ring-emerald-400/30' : 'bg-white/5 text-slate-400 ring-white/10'
            }`}
            title="Tự chụp khi giữ yên cục trong khung"
          >
            {tuDong ? <Zap size={14} /> : <ZapOff size={14} />} Tự chụp {tuDong ? 'bật' : 'tắt'}
          </button>
          <span className="min-w-0 flex-1 truncate text-center text-xs text-slate-400">{tam ? `Tâm: ${TEN_MAU[tam]}` : 'Đang mở camera…'}</span>
          <button
            type="button"
            onClick={() => chup(docRef.current)}
            disabled={!doc}
            className="flex items-center gap-1.5 rounded-xl bg-fuchsia-500 px-4 py-2 text-sm font-bold text-white shadow-lg shadow-fuchsia-500/25 hover:bg-fuchsia-400 disabled:opacity-40"
          >
            <Camera size={16} /> Chụp
          </button>
        </div>
      )}
      {!loi && can == null && onDoiBang && (
        <div className="flex w-full max-w-[340px] flex-wrap items-center gap-2 text-xs">
          <button
            type="button"
            onClick={batDauCan}
            className="flex items-center gap-1.5 rounded-xl bg-amber-400/15 px-3 py-1.5 font-semibold text-amber-200 ring-1 ring-amber-300/30 hover:bg-amber-400/25"
            title="Cho máy học màu thật của cục bạn (nên làm khi đọc sai màu)"
          >
            <Palette size={14} /> {daCan ? 'Cân màu lại' : 'Cân màu'}
          </button>
          {daCan && (
            <button
              type="button"
              onClick={() => {
                xoaBangMau();
                setDaCan(false);
                setBaoCan('Đã về màu mặc định.');
                onDoiBang(bangMacDinh());
              }}
              className="flex items-center gap-1 rounded-xl px-2 py-1.5 text-slate-400 hover:bg-white/10 hover:text-white"
            >
              <RotateCcw size={13} /> Màu mặc định
            </button>
          )}
          {!coDen && doc && <span className="text-slate-500">Máy này không bật được đèn trong trang.</span>}
        </div>
      )}
      {(baoCan || baoDen) && <div className="w-full max-w-[340px] text-xs text-amber-200">{baoCan || baoDen}</div>}
    </div>
  );
}

/** Lưới 3×3 nhỏ để xem / sửa màu sau khi chụp: bấm ô để đổi sang màu đang chọn (hoặc xoay vòng màu). */
export function LuoiSua({
  luoi,
  kich = 72,
  onDoi,
  chonMau,
  sang,
}: {
  luoi: (Mat | null)[][];
  kich?: number;
  onDoi?: (h: number, c: number, m: Mat) => void;
  /** Màu bút đang chọn; không có thì bấm để xoay vòng màu. */
  chonMau?: Mat | null;
  sang?: boolean;
}) {
  const VONG: Mat[] = ['U', 'D', 'F', 'B', 'R', 'L'];
  return (
    <div
      className={`grid shrink-0 grid-cols-3 gap-[3px] rounded-lg bg-slate-950 p-[3px] ${sang ? 'ring-2 ring-fuchsia-400' : 'ring-1 ring-white/10'}`}
      style={{ width: kich, height: kich }}
    >
      {luoi.flatMap((hang, h) =>
        hang.map((m, c) => {
          const bam = onDoi && !(h === 1 && c === 1);
          return (
            <button
              key={`${h}${c}`}
              type="button"
              disabled={!bam}
              onClick={() => {
                if (!bam) return;
                const moi = chonMau ?? VONG[(VONG.indexOf(m ?? 'L') + 1) % VONG.length];
                onDoi!(h, c, moi);
              }}
              className={`rounded-[3px] ${bam ? 'cursor-pointer hover:brightness-125' : 'cursor-default'}`}
              style={{ background: m ? MAU[m] : '#334155' }}
              aria-label={m ? TEN_MAU[m] : 'chưa có'}
            />
          );
        }),
      )}
    </div>
  );
}
