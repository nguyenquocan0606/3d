import { describe, expect, it } from 'vitest';
import { type Mat, MAT, apCongThuc, khoiMoi, luoiMat, oTai } from '@/components/Rubik/cube';
import { type RGB, ganMauTheoTam, kiemTra, suaHuongUD, tuLuoi, xoayLuoi } from '@/components/Rubik/quet';

const BUOC = ['R', "R'", 'R2', 'U', "U'", 'U2', 'F', "F'", 'L', 'D', "D'", 'B', "B'", 'B2'];
const xao = (n: number) => Array.from({ length: n }, () => BUOC[Math.floor(Math.random() * BUOC.length)]).join(' ');
const luoiCua = (s: ReturnType<typeof khoiMoi>) => Object.fromEntries(MAT.map((m) => [m, luoiMat(s, m)])) as Record<Mat, Mat[][]>;

describe('quét rubik', () => {
  it('lưới ↔ thế khối khứ hồi', () => {
    const s = apCongThuc(khoiMoi(), xao(25));
    const s2 = tuLuoi(luoiCua(s));
    for (const o of s) expect(oTai(s2, o.p, o.n)!.c).toBe(o.c);
  });

  it('thế xáo hợp lệ, kể cả có xoay cả khối', () => {
    for (let i = 0; i < 200; i++) expect(kiemTra(apCongThuc(khoiMoi(), `${xao(30)} ${i % 2 ? 'x y' : ''}`))).toBeNull();
  });

  it('bắt góc xoắn, cạnh lật, đổi chỗ', () => {
    const s = apCongThuc(khoiMoi(), xao(20));
    // xoắn góc UFR
    const goc = s.filter((o) => o.p[0] === 1 && o.p[1] === 1 && o.p[2] === 1);
    const mau = goc.map((o) => o.c);
    const xoan = s.map((o) => (goc.includes(o) ? { ...o, c: mau[(goc.indexOf(o) + 1) % 3] } : o));
    expect(kiemTra(xoan)).toMatch(/xoắn/);
    // lật cạnh UF
    const canh = s.filter((o) => o.p[0] === 0 && o.p[1] === 1 && o.p[2] === 1);
    const lat = s.map((o) => (canh.includes(o) ? { ...o, c: canh[1 - canh.indexOf(o)].c } : o));
    expect(kiemTra(lat)).toMatch(/lật/);
    // đổi 2 cạnh UF, UB (giữ hướng)
    const ub = s.filter((o) => o.p[0] === 0 && o.p[1] === 1 && o.p[2] === -1);
    const doi = s.map((o) => {
      if (canh.includes(o)) return { ...o, c: ub.find((q) => q.n[1] === o.n[1])!.c };
      if (ub.includes(o)) return { ...o, c: canh.find((q) => q.n[1] === o.n[1])!.c };
      return o;
    });
    expect(kiemTra(doi)).toMatch(/đổi chỗ/);
  });

  it('tự sửa mặt U/D chụp lệch hướng', () => {
    const s = apCongThuc(khoiMoi(), xao(25));
    const l = luoiCua(s);
    const lech = { ...l, U: xoayLuoi(l.U, 1), D: xoayLuoi(l.D, 3) };
    const kq = suaHuongUD(lech);
    expect(kq.loi).toBeNull();
    expect(kq.daSua).toBe(true);
    expect(kiemTra(tuLuoi(kq.luoi))).toBeNull();
  });

  it('gán màu theo tâm tách được cam/đỏ lệch', () => {
    const that: Record<Mat, RGB> = { U: [200, 190, 60], D: [200, 205, 210], F: [50, 150, 90], B: [40, 80, 170], R: [230, 95, 45], L: [190, 45, 50] };
    const s = apCongThuc(khoiMoi(), xao(25));
    const l = luoiCua(s);
    const raw = Object.fromEntries(
      MAT.map((m) => [m, l[m].map((h) => h.map((c) => that[c].map((v) => v + Math.round(Math.random() * 16 - 8)) as RGB))]),
    ) as Record<Mat, RGB[][]>;
    expect(ganMauTheoTam(raw)).toEqual(l);
  });
});

describe('nhận diện từ ảnh chụp', () => {
  it('OLL/PLL/F2L từ 3 mặt U F R', async () => {
    const { CASE, ngauNhien, timOLLMotPhan, timPLL, timF2LTheoO } = await import('@/components/Rubik/nhan-dien');
    const { VI_TRI_TANG_TREN, khoa } = await import('@/components/Rubik/cube');
    const { oTuLuoi, doiVeXanhTruoc } = await import('@/components/Rubik/quet');
    const thay = (x: ReturnType<typeof khoiMoi>, mat: Mat[]) => mat.flatMap((m) => oTuLuoi(m, luoiMat(x, m)));
    for (let i = 0; i < 40; i++) {
      const o = ngauNhien('oll');
      const ds = thay(o.x, ['U', 'F', 'R']);
      const m = new Map(ds.map((q) => [khoa(q), q.c]));
      const vang = VI_TRI_TANG_TREN.map((v) => (m.has(khoa(v)) ? m.get(khoa(v)) === 'U' : null));
      const kq = timOLLMotPhan(vang);
      expect(kq[0].lech).toBe(0);
      expect(kq.filter((k) => k.lech === 0).map((k) => k.kq.c.alg)).toContain(o.c.alg);

      const p = ngauNhien('pll');
      const mp = new Map(thay(p.x, ['F', 'R']).map((q) => [khoa(q), q.c]));
      const vien = VI_TRI_TANG_TREN.slice(9).map((v) => mp.get(khoa(v)) ?? null);
      expect(timPLL(vien).map((k) => k.c.id)).toContain(p.c.id);

      const f = ngauNhien('f2l');
      // Cầm lệch: mặt cam ra trước → đổi màu lại.
      const kq2 = timF2LTheoO(doiVeXanhTruoc(thay(f.x, ['U', 'F', 'R', 'B', 'L']), 'F'));
      expect(kq2[0].lech).toBe(0);
      expect(kq2.filter((k) => k.lech === 0).map((k) => k.kq.c.id)).toContain(f.c.id);
    }
    expect(CASE.oll.length).toBe(57);
  });
});

describe('màu camera thật (cục không dán sticker, màu neon — ảnh iPhone 13/12)', () => {
  it('phân loại đúng với bảng màu mặc định', async () => {
    const { bangMauMoi, phanLoai, hocMau } = await import('@/components/Rubik/quet');
    const mau: [RGB, Mat][] = [
      [[233, 87, 14], 'R'], [[226, 78, 11], 'R'], [[221, 79, 10], 'R'],
      [[203, 222, 7], 'U'], [[159, 171, 14], 'U'], [[221, 226, 7], 'U'],
      [[88, 203, 48], 'F'], [[83, 175, 37], 'F'], [[97, 195, 52], 'F'],
      [[75, 110, 148], 'B'],
      [[195, 38, 26], 'L'], [[194, 51, 35], 'L'], [[182, 29, 28], 'L'],
      [[215, 212, 200], 'D'], [[170, 172, 168], 'D'],
    ];
    // Cục sticker màu chuẩn (bộ màu của bài test camera giả).
    mau.push([[225, 200, 40], 'U'], [[220, 222, 215], 'D'], [[30, 150, 70], 'F'], [[20, 80, 180], 'B'], [[240, 110, 30], 'R'], [[185, 25, 35], 'L']);
    const bang = bangMauMoi();
    for (const [rgb, m] of mau) expect(phanLoai(rgb, bang).m, rgb.join(',')).toBe(m);
    // Chụp nhầm tâm xanh dương lúc đang chờ vàng: không được học xanh dương làm "vàng".
    const sau = hocMau(bang, 'U', [75, 110, 148]);
    expect(sau).toEqual(bang);
    for (const [rgb, m] of mau) expect(phanLoai(rgb, sau).m).toBe(m);
  });
});

describe('cân màu', () => {
  it('bảng cân từ cục neon hợp lệ, đọc đúng; bảng lỗi bị bắt', async () => {
    const { kiemTraCanMau, phanLoai, nguongTrang } = await import('@/components/Rubik/quet');
    const can = { D: [200, 196, 180], U: [215, 224, 8], F: [90, 200, 48], B: [75, 110, 148], R: [230, 85, 12], L: [190, 38, 28] } as Record<Mat, RGB>;
    expect(kiemTraCanMau(can)).toBeNull();
    expect(nguongTrang(can)).toBeGreaterThan(0.1);
    expect(phanLoai([205, 200, 185], can).m).toBe('D');
    expect(phanLoai([80, 112, 150], can).m).toBe('B');
    expect(phanLoai([222, 82, 10], can).m).toBe('R');
    expect(phanLoai([186, 36, 30], can).m).toBe('L');
    // Lưu nhầm: ô "cam" thực ra là ô đỏ.
    expect(kiemTraCanMau({ ...can, R: [188, 37, 29] })).toMatch(/gần như nhau/);
    // Ô "xanh dương" chụp quá tối/nhạt như trắng.
    expect(kiemTraCanMau({ ...can, B: [190, 192, 196] })).toMatch(/nhạt/);
  });
});

describe('luyện tập cả cục', () => {
  it('định dạng giờ và trung bình kiểu WCA', async () => {
    const { dinhDang, trungBinh } = await import('@/components/Rubik/luyen-ca-cuc');
    expect(dinhDang(12345)).toBe('12.34');
    expect(dinhDang(83456)).toBe('1:23.45');
    expect(dinhDang(Infinity)).toBe('DNF');
    expect(trungBinh([10000, 12000, 11000, 9000, 20000], 5)).toBe(11000);
    expect(trungBinh([10000, Infinity, 11000, 9000, 12000], 5)).toBe(11000);
    expect(trungBinh([10000, Infinity, Infinity, 9000, 12000], 5)).toBe(Infinity);
    expect(trungBinh([1, 2, 3], 5)).toBeNull();
  });
});
