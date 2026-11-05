'use client';

import { motion } from 'framer-motion';
import { Badge } from '@/components/ui/Badge';
import { forme, type NomForme } from '@/utils/formes';
import type { UserDTO } from '@/models/User';
import { ChevronRight } from 'lucide-react';

export interface MemberListProps {
  members: UserDTO[];
  onSelectMember: (member: UserDTO) => void;
  selectedMemberId?: string | null;
  isLoading?: boolean;
}

const roleVisualConfig: Record<
  string,
  { tonFill: string; tonEncre: string; forme: NomForme }
> = {
  DIRECTOR: { tonFill: 'fill-accent', tonEncre: 'text-sur-accent', forme: 'cookie9' },
  TEACHER: { tonFill: 'fill-ciel', tonEncre: 'text-sur-ciel', forme: 'fleur' },
  COOK: { tonFill: 'fill-peche', tonEncre: 'text-sur-peche', forme: 'cookie4' },
  SECRETARY: { tonFill: 'fill-citron', tonEncre: 'text-sur-citron', forme: 'pentagone' },
  SUPERVISOR: { tonFill: 'fill-ciel', tonEncre: 'text-sur-ciel', forme: 'soleil' },
  STAFF: { tonFill: 'fill-peche', tonEncre: 'text-sur-peche', forme: 'pentagone' },
  STUDENT: { tonFill: 'fill-menthe', tonEncre: 'text-sur-menthe', forme: 'trefle' },
  ADMIN: { tonFill: 'fill-accent', tonEncre: 'text-sur-accent', forme: 'cookie9' },
};

export function MemberList({
  members,
  onSelectMember,
  selectedMemberId,
  isLoading = false,
}: MemberListProps) {
  if (isLoading) {
    return (
      <div className="flex flex-col gap-3 py-6" role="status" aria-label="Chargement des membres">
        {[1, 2, 3, 4].map((i) => (
          <motion.div
            key={i}
            animate={{ opacity: [0.4, 0.8, 0.4] }}
            transition={{ repeat: Infinity, duration: 1.5, ease: 'easeInOut' }}
            className="h-20 rounded-champ bg-surface-2"
          />
        ))}
      </div>
    );
  }

  if (members.length === 0) {
    return (
      <div className="p-8 text-center rounded-champ bg-surface-2 text-encre-2 font-texte">
        Aucun membre trouvé.
      </div>
    );
  }

  return (
    <div className="flex flex-col gap-3" role="list" aria-label="Liste des membres">
      {members.map((member) => {
        const visual = roleVisualConfig[member.role] || roleVisualConfig.STUDENT!;
        const initials = `${member.firstName.charAt(0)}${member.lastName.charAt(0)}`.toUpperCase();
        const isSelected = selectedMemberId === member.id;

        return (
          <motion.button
            key={member.id}
            type="button"
            aria-label={`Membre ${member.firstName} ${member.lastName}`}
            onClick={() => onSelectMember(member)}
            initial={{ borderRadius: 16 }}
            animate={{
              borderRadius: isSelected ? 12 : 16,
              scale: 1,
            }}
            whileHover={{
              scale: 1.01,
              x: 4,
              borderRadius: 12,
            }}
            whileTap={{
              scale: 0.98,
              borderRadius: 10,
            }}
            transition={{ type: 'spring', stiffness: 450, damping: 26 }}
            className={`w-full p-4 flex items-center justify-between text-left cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire ${
              isSelected
                ? 'bg-surface ring-2 ring-inset ring-primaire'
                : 'bg-surface-2 hover:bg-surface ring-1 ring-inset ring-trait'
            }`}
          >
            {/* Avatar & Identité */}
            <div className="flex items-center gap-4 min-w-0">
              <div className="relative size-12 shrink-0 flex items-center justify-center">
                <svg
                  viewBox="0 0 100 100"
                  aria-hidden="true"
                  className={`absolute inset-0 size-full ${visual.tonFill}`}
                >
                  <path d={forme(visual.forme)} />
                </svg>
                <span className={`relative font-titre text-corps-l font-bold select-none ${visual.tonEncre}`}>
                  {initials}
                </span>
              </div>

              <div className="flex flex-col min-w-0">
                <div className="flex items-center gap-2">
                  <span className="font-bold text-corps-l text-encre truncate">
                    {member.firstName} {member.lastName}
                  </span>
                </div>
                <span className="text-mini text-encre-2 truncate font-texte">
                  {member.email}
                </span>
              </div>
            </div>

            {/* Badges Rôle & Droits + Chevron */}
            <div className="flex items-center gap-3 shrink-0 ml-4">
              <div className="flex items-center gap-2">
                <Badge role={member.role} label={member.roleLabel} />
                {member.isAdmin && <Badge label="Administrateur" isAdmin />}
              </div>
              <ChevronRight className="size-5 text-encre-2" />
            </div>
          </motion.button>
        );
      })}
    </div>
  );
}
