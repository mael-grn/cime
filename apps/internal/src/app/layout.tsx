import type { Metadata } from 'next';
import type { ReactNode } from 'react';
import './global.css';
import { getSchoolName, getMarketingUrl } from '@/utils/env';
import { Sidebar } from '@/components/layout/Sidebar';
import { Header } from '@/components/layout/Header';

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = getSchoolName();
  return {
    title: {
      default: `Gestion Interne | ${schoolName}`,
      template: `%s | ${schoolName}`,
    },
    description: `Portail intranet et ERP pour l’administration, les enseignants et les étudiants de ${schoolName}.`,
  };
}

export default function RootLayout({ children }: { children: ReactNode }) {
  const schoolName = getSchoolName();
  const marketingUrl = getMarketingUrl();

  return (
    <html lang="fr" className="h-full bg-slate-50">
      <body className="h-full min-h-screen flex antialiased text-slate-900">
        <Sidebar schoolName={schoolName} />
        <div className="flex-1 flex flex-col min-w-0">
          <Header schoolName={schoolName} marketingUrl={marketingUrl} />
          <main className="flex-1 p-8 overflow-y-auto">{children}</main>
        </div>
      </body>
    </html>
  );
}
