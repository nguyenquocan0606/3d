import type { Metadata } from 'next';
import TrangRubik from '@/components/Rubik/trang-rubik';

export const metadata: Metadata = { title: 'Học Rubik CFOP', robots: { index: false, follow: false } };

/** Trang phụ học Rubik CFOP (F2L / OLL / PLL) — nhận diện trường hợp bằng cách tô màu, xem công thức trên khối 3D. */
export default function Page() {
  return <TrangRubik />;
}
