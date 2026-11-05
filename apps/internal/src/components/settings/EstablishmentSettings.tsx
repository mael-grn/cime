'use client';

import { useState, type FormEvent } from 'react';
import { Card } from '@/components/ui/Card';
import { Button } from '@/components/ui/Button';
import { MemberList } from '@/components/settings/MemberList';
import { MemberDrawer } from '@/components/settings/MemberDrawer';
import { establishmentService } from '@/services/EstablishmentService';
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
  const [isSavingName, setIsSavingName] = useState(false);
  const [nameError, setNameError] = useState<string | null>(null);
  const [nameSuccess, setNameSuccess] = useState<string | null>(null);

  const [members, setMembers] = useState<UserDTO[]>(initialMembers);
  const [selectedMember, setSelectedMember] = useState<UserDTO | null>(null);
  const [isDrawerOpen, setIsDrawerOpen] = useState(false);

  const handleUpdateSchoolName = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    if (!currentUser.isAdmin) return;

    setNameError(null);
    setNameSuccess(null);
    setIsSavingName(true);

    try {
      const res = await establishmentService.updateSettings({ name: schoolName.trim() });
      setSchoolName(res.name);
      setNameSuccess('Nom de l’établissement enregistré.');
      if (onSchoolNameUpdated) {
        onSchoolNameUpdated(res.name);
      }
    } catch (err) {
      if (err instanceof Error) {
        setNameError(err.message);
      } else {
        setNameError('Erreur lors de la mise à jour du nom.');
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
              <input
                id="school-name-input"
                type="text"
                value={schoolName}
                onChange={(e) => setSchoolName(e.target.value)}
                disabled={!currentUser.isAdmin || isSavingName}
                required
                minLength={2}
                className="flex-1 h-12 px-4 rounded-champ bg-surface-2 text-encre outline-none focus:rounded-xl focus:bg-surface focus:ring-2 focus:ring-inset focus:ring-primaire font-texte disabled:bg-surface-2 disabled:text-encre-2 disabled:cursor-not-allowed"
              />
              {currentUser.isAdmin && (
                <Button type="submit" variant="primary" disabled={isSavingName}>
                  {isSavingName ? 'Enregistrement...' : 'Enregistrer'}
                </Button>
              )}
            </div>
          </div>

          {nameError && (
            <div className="p-3 rounded-m bg-rose text-sur-rose text-mini font-bold" role="alert">
              {nameError}
            </div>
          )}

          {nameSuccess && (
            <div className="p-3 rounded-m bg-menthe text-sur-menthe text-mini font-bold" role="status">
              {nameSuccess}
            </div>
          )}
        </form>
      </Card>

      {/* Liste des membres cliquables */}
      <Card title="Membres de l'établissement">
        <MemberList
          members={members}
          onSelectMember={handleSelectMember}
          selectedMemberId={selectedMember?.id}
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
