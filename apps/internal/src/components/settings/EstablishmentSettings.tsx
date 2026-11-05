'use client';

import { useState, useMemo, type FormEvent } from 'react';
import { Search, X } from 'lucide-react';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { MemberList } from '@/components/settings/MemberList';
import { MemberDrawer } from '@/components/settings/MemberDrawer';
import { establishmentService } from '@/services/EstablishmentService';
import { notify, NotificationContainer } from '@/components/ui/NotificationToast';
import type { UserDTO } from '@/models/User';

export interface EstablishmentSettingsProps {
  initialSchoolName: string;
  initialMembers: UserDTO[];
  currentUser: UserDTO;
  onSchoolNameUpdated?: (newName: string) => void;
}

export function EstablishmentSettings({
  initialSchoolName,
  initialMembers,
  currentUser,
  onSchoolNameUpdated,
}: EstablishmentSettingsProps) {
  const [schoolName, setSchoolName] = useState(initialSchoolName);
  const [savedSchoolName, setSavedSchoolName] = useState(initialSchoolName);
  const [isSavingName, setIsSavingName] = useState(false);

  const isNameChanged = schoolName.trim() !== savedSchoolName.trim();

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

  const handleUpdateSchoolName = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    if (!currentUser.isAdmin) return;

    setIsSavingName(true);

    try {
      const res = await establishmentService.updateSettings({ name: schoolName.trim() });
      setSchoolName(res.name);
      setSavedSchoolName(res.name);
      notify.success('Nom de l’établissement enregistré.');
      if (onSchoolNameUpdated) {
        onSchoolNameUpdated(res.name);
      }
    } catch (err) {
      if (err instanceof Error) {
        notify.error(err.message);
      } else {
        notify.error('Erreur lors de la mise à jour du nom.');
      }
    } finally {
      setIsSavingName(false);
    }
  };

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
      {/* Paramètres généraux : Nom de l'établissement */}
      <Card title="Nom de l'établissement">
        <form onSubmit={handleUpdateSchoolName} className="flex flex-col gap-4">
          <div className="flex flex-col gap-1">
            <label htmlFor="school-name-input" className="text-etiquette text-encre-2">
              Dénomination officielle
            </label>
            <div className="flex flex-col sm:flex-row gap-3">
              <Input
                id="school-name-input"
                type="text"
                value={schoolName}
                onChange={(e) => setSchoolName(e.target.value)}
                disabled={!currentUser.isAdmin || isSavingName}
                required
                minLength={2}
                className="flex-1"
              />
              {currentUser.isAdmin && (
                <Button
                  type="submit"
                  variant="primary"
                  disabled={isSavingName || !isNameChanged || schoolName.trim().length < 2}
                >
                  {isSavingName ? 'Enregistrement...' : 'Enregistrer'}
                </Button>
              )}
            </div>
          </div>
        </form>
      </Card>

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
        onClose={() => {
          setIsDrawerOpen(false);
          setSelectedMember(null);
        }}
        member={selectedMember}
        onMemberUpdated={handleMemberUpdated}
      />

      {/* Conteneur de notifications pour l'affichage en bas à droite */}
      <NotificationContainer />
    </div>
  );
}
