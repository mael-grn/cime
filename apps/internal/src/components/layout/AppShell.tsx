'use client';

import type { ReactNode } from 'react';
import { usePathname } from 'next/navigation';
import { motion, AnimatePresence } from 'framer-motion';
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
 * Masque automatiquement la barre de navigation sur la page détail d'un élève (/secure/eleves/[id] ou /eleves/[id])
 * avec une transition fluide Framer Motion.
 */
export function AppShell({ user, children }: AppShellProps) {
  const pathname = usePathname();
  const isStudentDetailPage =
    /^\/secure\/eleves\/[^/]+$/.test(pathname) || /^\/eleves\/[^/]+$/.test(pathname);

  return (
    <div className="min-h-screen w-full bg-fond text-encre">
      {/* Menu latéral gauche avec animation de sortie/entrée */}
      <AnimatePresence mode="wait">
        {!isStudentDetailPage && (
          <motion.div
            key="sidebar-wrapper"
            className="fixed top-4 bottom-4 left-4 w-20 md:w-24 z-20"
            initial={{ x: -120, opacity: 0 }}
            animate={{ x: 0, opacity: 1 }}
            exit={{ x: -120, opacity: 0 }}
            transition={{ type: 'spring', stiffness: 350, damping: 28 }}
          >
            <Sidebar user={user} className="h-full w-full bg-surface rounded-xl flex flex-col items-center justify-between py-6" />
          </motion.div>
        )}
      </AnimatePresence>

      {/* Zone de contenu principal avec marge animée selon l'affichage de la sidebar */}
      <motion.main
        animate={{
          marginLeft: isStudentDetailPage ? 0 : undefined,
          paddingLeft: isStudentDetailPage ? '1.5rem' : undefined,
        }}
        transition={{ type: 'spring', stiffness: 350, damping: 28 }}
        className={`p-6 md:p-10 min-w-0 ${
          isStudentDetailPage ? 'max-w-6xl mx-auto' : 'ml-28 md:ml-32'
        }`}
      >
        {children}
      </motion.main>
    </div>
  );
}
