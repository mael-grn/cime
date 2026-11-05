'use client';

import type { ReactNode } from 'react';
import { Sidebar } from '@/components/layout/Sidebar';
import { Navbar } from '@/components/layout/Navbar';
import type { UserDTO } from '@/models/User';

export interface AppShellProps {
  user: UserDTO;
  schoolName: string;
  children: ReactNode;
}

/**
 * Shell applicatif global unifiant le menu latéral gauche (Sidebar),
 * la barre de navigation supérieure (Navbar) et la zone de contenu principal.
 * Réutilisable sur toutes les routes sécurisées de l'application.
 */
export function AppShell({ user, schoolName, children }: AppShellProps) {
  return (
    <div className="min-h-screen flex bg-fond text-encre">
      {/* Menu latéral gauche permanent */}
      <Sidebar user={user} />

      {/* Colonne principale avec Navbar supérieure et contenu dynamique */}
      <div className="flex-1 flex flex-col min-w-0">
        <Navbar schoolName={schoolName} user={user} />
        <main className="flex-1 p-6 md:p-10 overflow-y-auto min-w-0">{children}</main>
      </div>
    </div>
  );
}
