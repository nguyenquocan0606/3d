import { fail, ok } from '@/utils/api-response';
import { giaiNganNhat } from '@/services/rubik-giai.service';

/** Body `{ mat }` (54 ô URFDLB, cục đã quét) → `{ loiGiai }`: lời giải ngắn nhất tìm được trong vài giây. */
export async function POST(request: Request) {
  let mat: unknown;
  try {
    mat = ((await request.json()) as { mat?: unknown }).mat;
  } catch {
    return fail('Dữ liệu không hợp lệ', 400);
  }
  if (typeof mat !== 'string') return fail('Thiếu trạng thái khối', 400);
  try {
    return ok({ loiGiai: await giaiNganNhat(mat) });
  } catch (e) {
    return fail(e instanceof Error ? e.message : 'Lỗi giải', 400);
  }
}
