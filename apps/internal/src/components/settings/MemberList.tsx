'use client';

import { motion } from 'framer-motion';
import { Badge } from '@/components/ui/Badge';
import { ListItem, ListItemAvatar } from '@/components/ui/ListItem';
import type { NomForme } from '@/utils/formes';
import type { UserDTO } from '@/models/User';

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
          <ListItem
            key={member.id}
            ariaLabel={`Membre ${member.firstName} ${member.lastName}`}
            onClick={() => onSelectMember(member)}
            isSelected={isSelected}
            leading={
              <ListItemAvatar
                shape={visual.forme}
                tonFill={visual.tonFill}
                tonEncre={visual.tonEncre}
                initials={initials}
              />
            }
            title={`${member.firstName} ${member.lastName}`}
            subtitle={member.email}
            trailing={
              <div className="flex items-center gap-2">
                <Badge role={member.role} label={member.roleLabel} />
                {member.isAdmin && <Badge label="Administrateur" isAdmin />}
              </div>
            }
          />
        );
      })}
    </div>
  );
}
