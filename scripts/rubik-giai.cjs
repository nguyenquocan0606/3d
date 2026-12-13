/**
 * Tiến trình con giải Rubik (Kociemba, thư viện cubejs) cho trang /rubik — tách khỏi Next vì dựng bảng
 * tra mất ~2-3 giây và mỗi lần giải có thể tới nửa giây, chạy trong Next sẽ chặn mọi request khác.
 * Nhận qua IPC `{ id, mat, doSau? }` (chuỗi 54 ô thứ tự URFDLB, độ dài tối đa của lời giải — mặc định 22),
 * trả `{ id, loiGiai }` hoặc `{ id, loi }`. Độ sâu thấp (≤ 19) có thể chạy rất lâu — bên gọi tự giết tiến trình khi quá giờ.
 */
const Cube = require('cubejs');

Cube.initSolver();
process.send?.({ sanSang: true });

process.on('message', (m) => {
  const { id, mat, doSau } = m || {};
  try {
    if (typeof mat !== 'string' || !/^[URFDLB]{54}$/.test(mat)) throw new Error('Trạng thái không hợp lệ');
    const loiGiai = Cube.fromString(mat).solve(Number.isInteger(doSau) && doSau >= 12 && doSau <= 22 ? doSau : 22);
    process.send({ id, loiGiai });
  } catch (e) {
    process.send({ id, loi: e instanceof Error ? e.message : String(e) });
  }
});

// Next tắt thì tự thoát theo.
process.on('disconnect', () => process.exit(0));
