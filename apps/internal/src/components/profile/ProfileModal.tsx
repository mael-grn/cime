'use client';

import { useState, type FormEvent } from 'react';
import { Modal } from '@/components/ui/Modal';
import { Badge } from '@/components/ui/Badge';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { userService } from '@/services/UserService';
import { notify } from '@/components/ui/NotificationToast';
import type { UserDTO } from '@/models/User';

export interface ProfileModalProps {
  isOpen: boolean;
  onClose: () => void;
  user: UserDTO;
  onUserUpdated?: (updatedUser: UserDTO) => void;
  layoutId?: string;
}

export function ProfileModal({
  isOpen,
  onClose,
  user,
  onUserUpdated,
  layoutId,
}: ProfileModalProps) {
  const isAdmin = user.isAdmin;

  const [firstName, setFirstName] = useState(user.firstName);
  const [lastName, setLastName] = useState(user.lastName);
  const [email, setEmail] = useState(user.email);
  const [isSaving, setIsSaving] = useState(false);

  const handleSubmit = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    if (!isAdmin) {
      return;
    }

    setIsSaving(true);

    try {
      const updatedUser = await userService.updateProfile({
        firstName,
        lastName,
        email,
      });
      const dto = updatedUser.toDTO();
      notify.success('Profil mis à jour avec succès.');
      if (onUserUpdated) {
        onUserUpdated(dto);
      }
    } catch (err) {
      if (err instanceof Error) {
        notify.error(err.message);
      } else {
        notify.error('Impossible de mettre à jour le profil.');
      }
    } finally {
      setIsSaving(false);
    }
  };

  const formatDate = (isoString?: string) => {
    if (!isoString) return 'Jamais';
    try {
      return new Intl.DateTimeFormat('fr-FR', {
        dateStyle: 'medium',
        timeStyle: 'short',
      }).format(new Date(isoString));
    } catch {
      return isoString;
    }
  };

  return (
    <Modal isOpen={isOpen} onClose={onClose} title="Profil" layoutId={layoutId}>
      {isAdmin ? (
        <form onSubmit={handleSubmit} className="flex flex-col gap-5">
          <div className="flex flex-wrap items-center justify-between gap-3 pb-3 border-b border-trait">
            <div className="flex items-center gap-2">
              <span className="text-etiquette text-encre-2">Rôle :</span>
              <Badge role={user.role} label={user.roleLabel} />
            </div>
            <div className="flex items-center gap-2">
              <span className="text-etiquette text-encre-2">Droits :</span>
              <Badge label="Administrateur" isAdmin />
            </div>
          </div>

          <Input
            id="profile-firstName"
            label="Prénom"
            type="text"
            value={firstName}
            onChange={(e) => setFirstName(e.target.value)}
            disabled={isSaving}
            required
            sizeVariant="lg"
          />

          <Input
            id="profile-lastName"
            label="Nom"
            type="text"
            value={lastName}
            onChange={(e) => setLastName(e.target.value)}
            disabled={isSaving}
            required
            sizeVariant="lg"
          />

          <Input
            id="profile-email"
            label="Email"
            type="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            disabled={isSaving}
            required
            sizeVariant="lg"
          />

          <div className="grid grid-cols-2 gap-4 pt-2 text-mini text-encre-2">
            <div>
              <span className="block text-etiquette">Date de création :</span>
              <span className="font-bold text-encre">{formatDate(user.createdAt)}</span>
            </div>
            <div>
              <span className="block text-etiquette">Dernière connexion :</span>
              <span className="font-bold text-encre">{formatDate(user.lastLoginAt)}</span>
            </div>
          </div>

          <div className="flex items-center justify-end gap-3 pt-3">
            <Button type="button" variant="secondary" onClick={onClose} disabled={isSaving}>
              Fermer
            </Button>
            <Button type="submit" variant="primary" disabled={isSaving}>
              {isSaving ? 'Enregistrement...' : 'Enregistrer'}
            </Button>
          </div>
        </form>
      ) : (
        <div className="flex flex-col gap-5">
          <div className="flex flex-wrap items-center justify-between gap-3 pb-3 border-b border-trait">
            <div className="flex items-center gap-2">
              <span className="text-etiquette text-encre-2">Rôle :</span>
              <Badge role={user.role} label={user.roleLabel} />
            </div>
            <div className="flex items-center gap-2">
              <span className="text-etiquette text-encre-2">Droits :</span>
              <span className="text-mini font-bold text-encre-2">Utilisateur standard</span>
            </div>
          </div>

          <div className="flex flex-col gap-1">
            <span className="text-etiquette text-encre-2">Prénom</span>
            <span className="h-14 px-5 rounded-champ bg-surface-2 flex items-center text-corps-l font-bold text-encre">
              {user.firstName}
            </span>
          </div>

          <div className="flex flex-col gap-1">
            <span className="text-etiquette text-encre-2">Nom</span>
            <span className="h-14 px-5 rounded-champ bg-surface-2 flex items-center text-corps-l font-bold text-encre">
              {user.lastName}
            </span>
          </div>

          <div className="flex flex-col gap-1">
            <span className="text-etiquette text-encre-2">Email</span>
            <span className="h-14 px-5 rounded-champ bg-surface-2 flex items-center text-corps-l font-bold text-encre">
              {user.email}
            </span>
          </div>

          <div className="grid grid-cols-2 gap-4 pt-2 text-mini text-encre-2">
            <div>
              <span className="block text-etiquette">Date de création :</span>
              <span className="font-bold text-encre">{formatDate(user.createdAt)}</span>
            </div>
            <div>
              <span className="block text-etiquette">Dernière connexion :</span>
              <span className="font-bold text-encre">{formatDate(user.lastLoginAt)}</span>
            </div>
          </div>

          <div className="p-3 rounded-m bg-surface-2 text-encre-2 text-mini">
            Informations en lecture seule. Seules les personnes disposant des droits Administrateur peuvent modifier ces données.
          </div>

          <div className="flex justify-end pt-3">
            <Button type="button" variant="secondary" onClick={onClose}>
              Fermer
            </Button>
          </div>
        </div>
      )}
    </Modal>
  );
}
