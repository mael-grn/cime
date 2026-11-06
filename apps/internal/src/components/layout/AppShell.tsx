'use client';

import type { ReactNode } from 'react';
import { usePathname } from 'next/navigation';
import { Sidebar } from '@/components/layout/Sidebar';
import { PageTransition } from '@/components/animations/PageTransition';
import type { UserDTO } from '@/models/User';

export interface AppShellProps {
  user: UserDTO;
  schoolName?: string;
  children: ReactNode;
}

/**
 * Shell applicatif global unifiant le menu latéral gauche (Sidebar)
 * et la zone de contenu principal.
 * Masque automatiquement la barre de navigation sur les pages de détails plein écran
 * (élèves /secure/eleves/[id] ou parents /secure/parents/[id])
 * et anime l'apparition de chaque page / sous-page avec un fondu depuis la droite.
 */
export function AppShell({ user, children }: AppShellProps) {
  const pathname = usePathname();
  const isDetailPage =
    /^\/secure\/eleves\/[^/]+$/.test(pathname) ||
    /^\/eleves\/[^/]+$/.test(pathname) ||
    /^\/secure\/parents\/[^/]+$/.test(pathname) ||
    /^\/parents\/[^/]+$/.test(pathname);

  return (
    <div className="min-h-screen w-full flex bg-fond text-encre relative overflow-x-hidden">
      {/* Menu latéral gauche affiché sur toutes les pages sauf les fiches détails plein écran */}
      {!isDetailPage && (
        <aside className="shrink-0 relative z-40">
          <div className="w-28 md:w-32 h-screen p-4 sticky top-0 flex flex-col">
            <Sidebar
              user={user}
              className="h-full w-full bg-surface rounded-xl flex flex-col items-center justify-between py-6"
            />
          </div>
        </aside>
      )}

      {/* Zone de contenu principal animée à l'apparition de chaque route */}
      <main className="flex-1 min-w-0 w-full p-6 md:p-10">
        <PageTransition>{children}</PageTransition>
      </main>
    </div>
  );
}
