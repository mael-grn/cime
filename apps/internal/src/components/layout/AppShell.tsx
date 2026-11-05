'use client';

import type { ReactNode } from 'react';
import { Sidebar } from '@/components/layout/Sidebar';
import type { UserDTO } from '@/models/User';

export interface AppShellProps {
  user: UserDTO;
  schoolName?: string;
  children: ReactNode;
}

/**
 * Shell applicatif global unifiant le menu latéral gauche (Sidebar)
 * et la zone de contenu principal.
 */
export function AppShell({ user, children }: AppShellProps) {
  return (
    <div className="min-h-screen w-full flex bg-fond text-encre">
      {/* Menu latéral gauche permanent */}
      <Sidebar user={user} />

      {/* Zone de contenu principal occupant toute la largeur restante */}
      <main className="flex-1 w-full p-6 md:p-10 overflow-y-auto min-w-0">{children}</main>
    </div>
  );
}
