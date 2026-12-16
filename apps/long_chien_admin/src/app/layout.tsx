import type { Metadata } from 'next';
import { Be_Vietnam_Pro } from 'next/font/google';
import type { ReactNode } from 'react';

import './globals.css';

const body = Be_Vietnam_Pro({ subsets: ['latin', 'vietnamese'], weight: ['400', '500', '600', '700', '800'], variable: '--font-body', display: 'swap' });

export const metadata: Metadata = {
  title: 'Long Chiến · Quản trị',
  description: 'Quản trị nội dung Long Chiến: tướng, quân địch, trang bị, màn chơi.',
  robots: { index: false, follow: false },
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="vi" className={body.variable}>
      <body>{children}</body>
    </html>
  );
}
