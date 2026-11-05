'use client';

import { motion } from 'framer-motion';
import { Badge } from '@/components/ui/Badge';
import type { UserDTO } from '@/models/User';
import { School } from 'lucide-react';

export interface NavbarProps {
  schoolName: string;
  user: UserDTO;
}

/**
 * Barre de navigation supérieure globale selon DESIGN.md.
 * Réutilisable sur l'ensemble des pages de l'application sécurisée.
 */
export function Navbar({ schoolName, user }: NavbarProps) {
  return (
    <header className="h-16 shrink-0 bg-surface border-b border-trait px-6 md:px-10 flex items-center justify-between z-10">
      {/* Côté gauche : Identité de l'établissement & Indicateur */}
      <div className="flex items-center gap-3">
        <div className="grid place-items-center size-9 rounded-full bg-lilas text-sur-lilas">
          <School className="size-5" />
        </div>
        <div className="flex flex-col">
          <span className="font-titre font-bold text-corps-l text-encre leading-tight">
            {schoolName}
          </span>
          <span className="text-etiquette text-encre-2">Portail de gestion interne</span>
        </div>
      </div>

      {/* Côté droit : Statut utilisateur & Privilèges */}
      <div className="flex items-center gap-3">
        <div className="hidden sm:flex items-center gap-2">
          <Badge role={user.role} label={user.roleLabel} />
          {user.isAdmin && (
            <motion.div
              initial={{ scale: 0.9 }}
              animate={{ scale: 1 }}
              transition={{ type: 'spring', stiffness: 450, damping: 25 }}
            >
              <Badge label="Administrateur" isAdmin />
            </motion.div>
          )}
        </div>

        <div className="flex items-center gap-2 text-mini font-texte text-encre-2 pl-2 border-l border-trait">
          <motion.span
            animate={{ opacity: [0.35, 1, 0.35] }}
            transition={{ repeat: Infinity, duration: 2, ease: 'easeInOut' }}
            className="size-2 rounded-full bg-vif-menthe"
          />
          <span className="hidden md:inline font-bold text-encre">Session active</span>
        </div>
      </div>
    </header>
  );
}
