'use client';

import { useState } from 'react';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { motion } from 'framer-motion';
import { LayoutDashboard, GraduationCap, Users, Settings } from 'lucide-react';
import { Tooltip } from '@/components/ui/Tooltip';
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
  const [isAvatarHovered, setIsAvatarHovered] = useState(false);

  // Initiales de l'utilisateur
  const initials = `${currentUser.firstName.charAt(0)}${currentUser.lastName.charAt(0)}`.toUpperCase();

  // Configuration M3 Expressive : forme au repos + forme morphée au survol
  const roleConfig: Record<
    string,
    { tonFill: string; tonEncre: string; base: NomForme; hover: NomForme }
  > = {
    DIRECTOR: { tonFill: 'fill-accent', tonEncre: 'text-sur-accent', base: 'cookie9', hover: 'soleil' },
    TEACHER: { tonFill: 'fill-ciel', tonEncre: 'text-sur-ciel', base: 'fleur', hover: 'cookie7' },
    COOK: { tonFill: 'fill-peche', tonEncre: 'text-sur-peche', base: 'cookie4', hover: 'trefle' },
    SECRETARY: { tonFill: 'fill-citron', tonEncre: 'text-sur-citron', base: 'pentagone', hover: 'cookie7' },
    SUPERVISOR: { tonFill: 'fill-ciel', tonEncre: 'text-sur-ciel', base: 'soleil', hover: 'cookie9' },
    STAFF: { tonFill: 'fill-peche', tonEncre: 'text-sur-peche', base: 'pentagone', hover: 'fleur' },
    STUDENT: { tonFill: 'fill-menthe', tonEncre: 'text-sur-menthe', base: 'trefle', hover: 'soleil' },
    ADMIN: { tonFill: 'fill-accent', tonEncre: 'text-sur-accent', base: 'cookie9', hover: 'soleil' },
  };

  const config = roleConfig[currentUser.role] || roleConfig.STUDENT!;

  const isDashboardActive = pathname === '/secure';
  const isElevesActive = pathname.startsWith('/secure/eleves');
  const isParentsActive = pathname.startsWith('/secure/parents');
  const isSettingsActive = pathname.startsWith('/secure/settings');

  return (
    <>
      <aside
        aria-label="Menu latéral"
        className="fixed top-4 bottom-4 left-4 w-20 md:w-24 bg-surface rounded-xl flex flex-col items-center justify-between py-6 z-20"
      >
        {/* TOUT EN HAUT : Photo de profil / Avatar cliquable avec morphing SVG */}
        <div className="flex flex-col items-center gap-6 w-full">
          <Tooltip label="Profil" className="w-full">
            <motion.button
              type="button"
              onClick={() => setIsProfileOpen(true)}
              onMouseEnter={() => setIsAvatarHovered(true)}
              onMouseLeave={() => setIsAvatarHovered(false)}
              aria-label={`Profil de ${currentUser.firstName} ${currentUser.lastName}`}
              initial={{ scale: 1 }}
              whileHover={{ scale: 1.08, rotate: 6 }}
              whileTap={{ scale: 0.94, rotate: -4 }}
              transition={{ type: 'spring', stiffness: 450, damping: 25 }}
              className="group relative size-14 shrink-0 flex items-center justify-center cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire"
            >
              {/* Forme morphable M3 Expressive animée par Framer Motion (interpolation de d) */}
              <svg
                viewBox="0 0 100 100"
                aria-hidden="true"
                className={`absolute inset-0 size-full ${config.tonFill} pointer-events-none`}
              >
                <motion.path
                  d={forme(config.base)}
                  animate={{
                    d: isAvatarHovered ? forme(config.hover) : forme(config.base),
                  }}
                  transition={{ type: 'spring', stiffness: 350, damping: 22 }}
                />
              </svg>
              <span className={`relative font-titre text-carte font-extrabold select-none ${config.tonEncre}`}>
                {initials}
              </span>
            </motion.button>
          </Tooltip>

          {/* Navigation principale */}
          <nav aria-label="Navigation principale" className="flex flex-col items-center gap-3 w-full">
            <Tooltip label="Tableau de bord" className="w-full">
              <motion.div
                initial={{ borderRadius: isDashboardActive ? 16 : 24 }}
                animate={{ borderRadius: isDashboardActive ? 16 : 24 }}
                whileHover={{ scale: 1.08, borderRadius: 14 }}
                whileTap={{ scale: 0.92, borderRadius: 10 }}
                transition={{ type: 'spring', stiffness: 450, damping: 25 }}
                className={`overflow-hidden ${
                  isDashboardActive
                    ? 'bg-primaire text-sur-primaire'
                    : 'bg-surface-2 text-encre-2 hover:text-encre'
                }`}
              >
                <Link
                  href="/secure"
                  aria-label="Tableau de bord"
                  aria-current={isDashboardActive ? 'page' : undefined}
                  className="grid place-items-center size-12 cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire"
                >
                  <LayoutDashboard className="size-6" />
                </Link>
              </motion.div>
            </Tooltip>

            <Tooltip label="Élèves" className="w-full">
              <motion.div
                initial={{ borderRadius: isElevesActive ? 16 : 24 }}
                animate={{ borderRadius: isElevesActive ? 16 : 24 }}
                whileHover={{ scale: 1.08, borderRadius: 14 }}
                whileTap={{ scale: 0.92, borderRadius: 10 }}
                transition={{ type: 'spring', stiffness: 450, damping: 25 }}
                className={`overflow-hidden ${
                  isElevesActive
                    ? 'bg-primaire text-sur-primaire'
                    : 'bg-surface-2 text-encre-2 hover:text-encre'
                }`}
              >
                <Link
                  href="/secure/eleves"
                  aria-label="Élèves"
                  aria-current={isElevesActive ? 'page' : undefined}
                  className="grid place-items-center size-12 cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire"
                >
                  <GraduationCap className="size-6" />
                </Link>
              </motion.div>
            </Tooltip>

            <Tooltip label="Parents" className="w-full">
              <motion.div
                initial={{ borderRadius: isParentsActive ? 16 : 24 }}
                animate={{ borderRadius: isParentsActive ? 16 : 24 }}
                whileHover={{ scale: 1.08, borderRadius: 14 }}
                whileTap={{ scale: 0.92, borderRadius: 10 }}
                transition={{ type: 'spring', stiffness: 450, damping: 25 }}
                className={`overflow-hidden ${
                  isParentsActive
                    ? 'bg-primaire text-sur-primaire'
                    : 'bg-surface-2 text-encre-2 hover:text-encre'
                }`}
              >
                <Link
                  href="/secure/parents"
                  aria-label="Parents"
                  aria-current={isParentsActive ? 'page' : undefined}
                  className="grid place-items-center size-12 cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire"
                >
                  <Users className="size-6" />
                </Link>
              </motion.div>
            </Tooltip>
          </nav>
        </div>

        {/* TOUT EN BAS : Icône Paramètres */}
        <div className="flex flex-col items-center gap-4 w-full">
          <Tooltip label="Paramètres" className="w-full">
            <motion.div
              initial={{ borderRadius: isSettingsActive ? 16 : 24 }}
              animate={{ borderRadius: isSettingsActive ? 16 : 24 }}
              whileHover={{ scale: 1.08, borderRadius: 14 }}
              whileTap={{ scale: 0.92, borderRadius: 10 }}
              transition={{ type: 'spring', stiffness: 450, damping: 25 }}
              className={`overflow-hidden ${
                isSettingsActive
                  ? 'bg-primaire text-sur-primaire'
                  : 'bg-surface-2 text-encre-2 hover:text-encre'
              }`}
            >
              <Link
                href="/secure/settings"
                aria-label="Paramètres"
                aria-current={isSettingsActive ? 'page' : undefined}
                className="grid place-items-center size-12 cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire"
              >
                <Settings className="size-6" />
              </Link>
            </motion.div>
          </Tooltip>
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
