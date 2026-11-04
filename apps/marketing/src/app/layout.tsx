import type { Metadata } from 'next';
import type { ReactNode } from 'react';
import './global.css';
import { getSchoolName, getInternalAppUrl } from '@/utils/env';
import { Header } from '@/components/layout/Header';
import { Footer } from '@/components/layout/Footer';

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = getSchoolName();
  return {
    title: {
      default: schoolName,
      template: `%s | ${schoolName}`,
    },
    description: `Site officiel de ${schoolName}. Découvrez nos formations d’excellence, nos campus et nos modalités d’admission.`,
  };
}

export default function RootLayout({ children }: { children: ReactNode }) {
  const schoolName = getSchoolName();
  const internalUrl = getInternalAppUrl();

  return (
    <html lang="fr" className="scroll-smooth">
      <body className="min-h-screen bg-white text-slate-900 antialiased flex flex-col">
        <Header schoolName={schoolName} internalUrl={internalUrl} />
        <main className="flex-1">{children}</main>
        <Footer schoolName={schoolName} />
      </body>
    </html>
  );
}
