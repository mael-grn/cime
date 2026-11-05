'use client';

import { useState } from 'react';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { motion } from 'framer-motion';
import { LayoutDashboard, Settings } from 'lucide-react';
import { ProfileModal } from '@/components/profile/ProfileModal';
import { forme, type NomForme } from '@/utils/formes';
import type { UserDTO } from '@/models/User';

export interface SidebarProps {
  user: UserDTO;
}

export function Sidebar({ user }: SidebarProps) {
  const pathname = usePathname();
  const [currentUser, setCurrentUser] = useState<UserDTO>(user);
  const [isProfileOpen, setIsProfileOpen] = useState(false);

  // Initiales de l'utilisateur
  const initials = `${currentUser.firstName.charAt(0)}${currentUser.lastName.charAt(0)}`.toUpperCase();

  // Ton et forme M3 Expressive selon le rôle métier de l'utilisateur
  const roleConfig: Record<string, { tonFond: string; tonEncre: string; tonFill: string; forme: NomForme }> = {
    DIRECTOR: { tonFond: 'bg-lilas', tonEncre: 'text-sur-lilas', tonFill: 'fill-lilas', forme: 'cookie9' },
    TEACHER: { tonFond: 'bg-ciel', tonEncre: 'text-sur-ciel', tonFill: 'fill-ciel', forme: 'fleur' },
    COOK: { tonFond: 'bg-peche', tonEncre: 'text-sur-peche', tonFill: 'fill-peche', forme: 'cookie4' },
    SECRETARY: { tonFond: 'bg-citron', tonEncre: 'text-sur-citron', tonFill: 'fill-citron', forme: 'pentagone' },
    SUPERVISOR: { tonFond: 'bg-ciel', tonEncre: 'text-sur-ciel', tonFill: 'fill-ciel', forme: 'soleil' },
    STAFF: { tonFond: 'bg-peche', tonEncre: 'text-sur-peche', tonFill: 'fill-peche', forme: 'pentagone' },
    STUDENT: { tonFond: 'bg-menthe', tonEncre: 'text-sur-menthe', tonFill: 'fill-menthe', forme: 'trefle' },
    ADMIN: { tonFond: 'bg-lilas', tonEncre: 'text-sur-lilas', tonFill: 'fill-lilas', forme: 'cookie9' },
  };

  const config = roleConfig[currentUser.role] || roleConfig.STUDENT!;

  const isDashboardActive = pathname === '/secure';
  const isSettingsActive = pathname.startsWith('/secure/settings');

  return (
    <>
      <aside
        aria-label="Menu latéral"
        className="w-20 md:w-24 shrink-0 min-h-screen bg-surface border-r border-trait flex flex-col items-center justify-between py-6 z-20"
      >
        {/* TOUT EN HAUT : Photo de profil / Avatar cliquable */}
        <div className="flex flex-col items-center gap-6">
          <motion.button
            type="button"
            onClick={() => setIsProfileOpen(true)}
            aria-label={`Profil de ${currentUser.firstName} ${currentUser.lastName}`}
            whileHover={{ scale: 1.08 }}
            whileTap={{ scale: 0.95 }}
            transition={{ type: 'spring', stiffness: 400, damping: 25 }}
            className="group relative size-14 shrink-0 rounded-full flex items-center justify-center cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire"
          >
            {/* Forme M3 Expressive selon DESIGN.md Section 8.11 */}
            <svg
              viewBox="0 0 100 100"
              aria-hidden="true"
              className={`absolute inset-0 size-full ${config.tonFill}`}
            >
              <path d={forme(config.forme)} />
            </svg>
            <span className={`relative font-titre text-carte font-extrabold ${config.tonEncre}`}>
              {initials}
            </span>

            {/* Pastille indiquant le titre d'administrateur */}
            {currentUser.isAdmin && (
              <span
                title="Administrateur"
                className="absolute -top-1 -right-1 size-4 rounded-full bg-lilas ring-2 ring-surface flex items-center justify-center text-[10px] font-bold text-sur-lilas"
              >
                ★
              </span>
            )}
          </motion.button>

          {/* Navigation : Tableau de bord */}
          <nav aria-label="Navigation principale" className="flex flex-col items-center gap-3">
            <motion.div
              whileHover={{ scale: 1.05 }}
              whileTap={{ scale: 0.92 }}
              transition={{ type: 'spring', stiffness: 400, damping: 25 }}
            >
              <Link
                href="/secure"
                aria-label="Tableau de bord"
                aria-current={isDashboardActive ? 'page' : undefined}
                className={`grid place-items-center size-12 rounded-full cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire ${
                  isDashboardActive
                    ? 'bg-primaire text-sur-primaire'
                    : 'bg-surface-2 text-encre-2 hover:text-encre'
                }`}
              >
                <LayoutDashboard className="size-6" />
              </Link>
            </motion.div>
          </nav>
        </div>

        {/* TOUT EN BAS : Icône Paramètres */}
        <div className="flex flex-col items-center gap-4">
          <motion.div
            whileHover={{ scale: 1.05 }}
            whileTap={{ scale: 0.92 }}
            transition={{ type: 'spring', stiffness: 400, damping: 25 }}
          >
            <Link
              href="/secure/settings"
              aria-label="Paramètres"
              aria-current={isSettingsActive ? 'page' : undefined}
              className={`grid place-items-center size-12 rounded-full cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire ${
                isSettingsActive
                  ? 'bg-primaire text-sur-primaire'
                  : 'bg-surface-2 text-encre-2 hover:text-encre'
              }`}
            >
              <Settings className="size-6" />
            </Link>
          </motion.div>
        </div>
      </aside>

      {/* Popup de détails du profil */}
      <ProfileModal
        isOpen={isProfileOpen}
        onClose={() => setIsProfileOpen(false)}
        user={currentUser}
        onUserUpdated={(updated) => setCurrentUser(updated)}
      />
    </>
  );
}
