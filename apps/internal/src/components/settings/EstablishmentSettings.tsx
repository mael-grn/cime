'use client';

import { useState, useMemo } from 'react';
import { Search, X } from 'lucide-react';
import { Card } from '@/components/ui/Card';
import { Input } from '@/components/ui/Input';
import { MemberList } from '@/components/settings/MemberList';
import { MemberDrawer } from '@/components/settings/MemberDrawer';
import type { UserDTO } from '@/models/User';

export interface EstablishmentSettingsProps {
  initialMembers: UserDTO[];
}

export function EstablishmentSettings({
  initialMembers,
}: EstablishmentSettingsProps) {
  const [members, setMembers] = useState<UserDTO[]>(initialMembers);
  const [selectedMember, setSelectedMember] = useState<UserDTO | null>(null);
  const [isDrawerOpen, setIsDrawerOpen] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');

  const filteredMembers = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return members;
    return members.filter((m) => {
      const fullName = `${m.firstName} ${m.lastName}`.toLowerCase();
      const email = m.email.toLowerCase();
      const roleLabel = (m.roleLabel || '').toLowerCase();
      return (
        fullName.includes(q) ||
        email.includes(q) ||
        roleLabel.includes(q)
      );
    });
  }, [members, searchQuery]);

  const handleSelectMember = (member: UserDTO) => {
    setSelectedMember(member);
    setIsDrawerOpen(true);
  };

  const handleMemberUpdated = (updatedMember: UserDTO) => {
    setMembers((prev) =>
      prev.map((m) => (m.id === updatedMember.id ? updatedMember : m))
    );
    setSelectedMember(updatedMember);
  };

  return (
    <div className="w-full flex flex-col gap-6">
      {/* Liste des membres cliquables avec recherche en direct */}
      <Card
        title="Membres de l'établissement"
        headerAction={
          <div className="relative w-full sm:w-64">
            <Search className="absolute left-3.5 top-1/2 -translate-y-1/2 size-4 text-encre-2 pointer-events-none" />
            <Input
              sizeVariant="sm"
              placeholder="Rechercher un membre..."
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              className="pl-10 pr-9"
              aria-label="Rechercher un membre"
            />
            {searchQuery && (
              <button
                type="button"
                onClick={() => setSearchQuery('')}
                className="absolute right-3 top-1/2 -translate-y-1/2 text-encre-2 hover:text-encre p-0.5 rounded-full"
                aria-label="Effacer la recherche"
              >
                <X className="size-3.5" />
              </button>
            )}
          </div>
        }
      >
        <MemberList
          members={filteredMembers}
          onSelectMember={handleSelectMember}
          selectedMemberId={selectedMember?.id}
          emptyMessage={
            searchQuery
              ? `Aucun membre ne correspond à « ${searchQuery} ».`
              : 'Aucun membre trouvé.'
          }
        />
      </Card>

      {/* Menu latéral à droite pour l'édition du membre */}
      <MemberDrawer
        isOpen={isDrawerOpen}
        onClose={() => setIsDrawerOpen(false)}
        member={selectedMember}
        onMemberUpdated={handleMemberUpdated}
      />
    </div>
  );
}
