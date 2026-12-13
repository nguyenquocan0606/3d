import { type ChildProcess, fork } from 'node:child_process';
import path from 'node:path';

/**
 * Bộ giải Rubik (Kociemba) chạy ở tiến trình con `scripts/rubik-giai.cjs`, mở lần đầu khi có người gọi.
 * - Luồng `chinh`: giải nhanh (≤ 22 bước) — trang /rubik dùng để tạo chuỗi xáo trông như ngẫu nhiên và giải cục quét.
 * - Luồng `toiUu`: thử rút ngắn lời giải (19, 18… bước). Có thể chạy rất lâu nên tách riêng — quá giờ thì giết
 *   tiến trình này, luồng chính không bị ảnh hưởng.
 */
type Luong = 'chinh' | 'toiUu';
const con: Record<Luong, ChildProcess | null> = { chinh: null, toiUu: null };
let soId = 0;
const cho = new Map<number, { c: ChildProcess; xong: (s: string) => void; loi: (e: Error) => void; hen: NodeJS.Timeout }>();

function moCon(luong: Luong): ChildProcess {
  const cu = con[luong];
  if (cu && cu.connected) return cu;
  const c = fork(path.join(/* turbopackIgnore: true */ process.cwd(), 'scripts', 'rubik-giai.cjs'), [], { stdio: ['ignore', 'ignore', 'inherit', 'ipc'] });
  c.on('message', (m: { id?: number; loiGiai?: string; loi?: string }) => {
    if (m.id == null) return;
    const w = cho.get(m.id);
    if (!w) return;
    cho.delete(m.id);
    clearTimeout(w.hen);
    if (m.loiGiai != null) w.xong(m.loiGiai);
    else w.loi(new Error(m.loi ?? 'Lỗi giải'));
  });
  c.on('exit', () => {
    if (con[luong] === c) con[luong] = null;
    for (const [id, w] of cho) {
      if (w.c !== c) continue;
      clearTimeout(w.hen);
      cho.delete(id);
      w.loi(new Error('Bộ giải đã dừng'));
    }
  });
  con[luong] = c;
  return c;
}

function kiemMat(mat: string): string | null {
  if (!/^[URFDLB]{54}$/.test(mat)) return 'Trạng thái không hợp lệ';
  for (const k of 'URFDLB') if (mat.split(k).length - 1 !== 9) return 'Mỗi màu phải đủ 9 ô';
  return null;
}

function gui(luong: Luong, mat: string, doSau: number, hetGioMs: number): Promise<string> {
  const c = moCon(luong);
  const id = ++soId;
  return new Promise((xong, loi) => {
    const hen = setTimeout(() => {
      cho.delete(id);
      loi(new Error('Bộ giải quá lâu'));
      // Có thể kẹt (trạng thái lạ / độ sâu quá thấp) — bỏ tiến trình này, lần sau mở cái mới.
      if (con[luong] === c) con[luong] = null;
      c.kill();
    }, hetGioMs);
    cho.set(id, { c, xong, loi, hen });
    c.send({ id, mat, doSau });
  });
}

/** `mat` = 54 ô theo thứ tự U R F D L B (mỗi mặt đọc theo hàng); trả lời giải dạng "R U2 F' …". */
export function giaiRubik(mat: string, hetGioMs = 15_000): Promise<string> {
  const loi = kiemMat(mat);
  if (loi) return Promise.reject(new Error(loi));
  return gui('chinh', mat, 22, hetGioMs);
}

const soBuoc = (s: string) => s.trim().split(/\s+/).filter(Boolean).length;

/**
 * Lời giải ngắn nhất tìm được trong khoảng `nganSachMs`: giải nhanh trước, rồi lần lượt đòi ngắn hơn 1 bước
 * cho tới khi hết giờ. Kociemba thường ra 19–21 bước (tối ưu thật của mọi thế ≤ 20).
 */
export async function giaiNganNhat(mat: string, nganSachMs = 10_000): Promise<string> {
  const het = Date.now() + nganSachMs;
  // Mở sẵn tiến trình tối ưu (dựng bảng tra ~2 giây) song song với lần giải nhanh.
  if (!kiemMat(mat)) moCon('toiUu');
  let tot = await giaiRubik(mat);
  while (soBuoc(tot) > 12) {
    const conLai = het - Date.now();
    if (conLai < 300) break;
    try {
      tot = await gui('toiUu', mat, soBuoc(tot) - 1, conLai);
    } catch {
      break;
    }
  }
  return tot;
}
