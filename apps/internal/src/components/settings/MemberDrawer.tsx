'use client';

import { useState, useEffect, type FormEvent } from 'react';
import { RightDrawer } from '@/components/layout/RightDrawer';
import { Button } from '@/components/ui/Button';
import { Badge } from '@/components/ui/Badge';
import { forme, type NomForme } from '@/utils/formes';
import { userService, type RoleDTO } from '@/services/UserService';
import type { UserDTO } from '@/models/User';

export interface MemberDrawerProps {
  isOpen: boolean;
  onClose: () => void;
  member: UserDTO | null;
  onMemberUpdated: (updated: UserDTO) => void;
}

const DEFAULT_ROLES: RoleDTO[] = [
  { id: 'DIRECTOR', label: 'Direction', description: null },
  { id: 'TEACHER', label: 'Enseignant', description: null },
  { id: 'COOK', label: 'Cuisinier', description: null },
  { id: 'SECRETARY', label: 'Secrétaire', description: null },
  { id: 'SUPERVISOR', label: 'Vie scolaire', description: null },
  { id: 'STAFF', label: 'Personnel', description: null },
  { id: 'STUDENT', label: 'Élève', description: null },
];

export function MemberDrawer({
  isOpen,
  onClose,
  member,
  onMemberUpdated,
}: MemberDrawerProps) {
  const [firstName, setFirstName] = useState('');
  const [lastName, setLastName] = useState('');
  const [email, setEmail] = useState('');
  const [role, setRole] = useState('TEACHER');
  const [isAdmin, setIsAdmin] = useState(false);
  const [newPassword, setNewPassword] = useState('');

  const [roles, setRoles] = useState<RoleDTO[]>(DEFAULT_ROLES);
  const [isSaving, setIsSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState<string | null>(null);

  // Initialisation à l'ouverture pour le membre sélectionné
  useEffect(() => {
    if (member) {
      setFirstName(member.firstName);
      setLastName(member.lastName);
      setEmail(member.email);
      setRole(member.role);
      setIsAdmin(member.isAdmin);
      setNewPassword('');
      setError(null);
      setSuccess(null);
    }
  }, [member]);

  // Chargement des rôles disponibles
  useEffect(() => {
    if (isOpen) {
      userService
        .getRoles()
        .then((fetchedRoles) => setRoles(fetchedRoles))
        .catch(() => {
          // Fallback par défaut si l'API échoue
          setRoles([
            { id: 'DIRECTOR', label: 'Direction', description: null },
            { id: 'TEACHER', label: 'Enseignant', description: null },
            { id: 'COOK', label: 'Cuisinier', description: null },
            { id: 'SECRETARY', label: 'Secrétaire', description: null },
            { id: 'SUPERVISOR', label: 'Vie scolaire', description: null },
            { id: 'STAFF', label: 'Personnel', description: null },
            { id: 'STUDENT', label: 'Élève', description: null },
          ]);
        });
    }
  }, [isOpen]);

  if (!member) {
    return null;
  }

  const roleConfig: Record<string, { tonFill: string; tonEncre: string; forme: NomForme }> = {
    DIRECTOR: { tonFill: 'fill-lilas', tonEncre: 'text-sur-lilas', forme: 'cookie9' },
    TEACHER: { tonFill: 'fill-ciel', tonEncre: 'text-sur-ciel', forme: 'fleur' },
    COOK: { tonFill: 'fill-peche', tonEncre: 'text-sur-peche', forme: 'cookie4' },
    SECRETARY: { tonFill: 'fill-citron', tonEncre: 'text-sur-citron', forme: 'pentagone' },
    SUPERVISOR: { tonFill: 'fill-ciel', tonEncre: 'text-sur-ciel', forme: 'soleil' },
    STAFF: { tonFill: 'fill-peche', tonEncre: 'text-sur-peche', forme: 'pentagone' },
    STUDENT: { tonFill: 'fill-menthe', tonEncre: 'text-sur-menthe', forme: 'trefle' },
  };

  const currentConfig = roleConfig[role] || roleConfig.STUDENT!;
  const initials = `${firstName.charAt(0)}${lastName.charAt(0)}`.toUpperCase();

  const handleSubmit = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    setError(null);
    setSuccess(null);
    setIsSaving(true);

    try {
      const updatedUser = await userService.updateUser(member.id, {
        firstName,
        lastName,
        email,
        role,
        isAdmin,
        password: newPassword.trim().length > 0 ? newPassword.trim() : undefined,
      });

      setSuccess('Membre mis à jour avec succès.');
      onMemberUpdated(updatedUser.toDTO());
      setNewPassword('');
    } catch (err) {
      if (err instanceof Error) {
        setError(err.message);
      } else {
        setError('Impossible de mettre à jour ce membre.');
      }
    } finally {
      setIsSaving(false);
    }
  };

  return (
    <RightDrawer
      isOpen={isOpen}
      onClose={onClose}
      title="Fiche du membre"
      subtitle={`${member.firstName} ${member.lastName}`}
    >
      <form onSubmit={handleSubmit} className="flex flex-col gap-6">
        {/* Résumé de l'avatar avec forme M3 Expressive */}
        <div className="flex items-center gap-4 p-4 rounded-xl bg-surface-2 border border-trait">
          <div className="relative size-14 shrink-0 flex items-center justify-center">
            <svg
              viewBox="0 0 100 100"
              aria-hidden="true"
              className={`absolute inset-0 size-full ${currentConfig.tonFill}`}
            >
              <path d={forme(currentConfig.forme)} />
            </svg>
            <span className={`relative font-titre text-carte font-bold ${currentConfig.tonEncre}`}>
              {initials}
            </span>
          </div>

          <div className="flex flex-col gap-1 min-w-0">
            <span className="font-bold text-corps-l text-encre truncate">
              {firstName} {lastName}
            </span>
            <span className="text-mini text-encre-2 truncate">{email}</span>
            <div className="flex items-center gap-2 pt-1">
              <Badge role={role} />
              {isAdmin && <Badge label="Administrateur" isAdmin />}
            </div>
          </div>
        </div>

        {/* Champs de modification */}
        <div className="flex flex-col gap-1">
          <label htmlFor="member-role" className="text-etiquette text-encre-2">
            Rôle métier dans l'établissement *
          </label>
          <select
            id="member-role"
            value={role}
            onChange={(e) => setRole(e.target.value)}
            disabled={isSaving}
            className="h-12 px-4 rounded-champ bg-surface-2 text-encre outline-none focus:rounded-xl focus:bg-surface focus:ring-2 focus:ring-inset focus:ring-primaire font-texte"
          >
            {roles.map((r) => (
              <option key={r.id} value={r.id}>
                {r.label}
              </option>
            ))}
          </select>
        </div>

        {/* Toggle Titre Administrateur (indépendant du rôle) */}
        <label
          htmlFor="member-isAdmin"
          className="flex items-start gap-3 p-4 rounded-champ bg-surface-2 border border-trait cursor-pointer select-none"
        >
          <input
            id="member-isAdmin"
            aria-label="Titre d'administrateur"
            type="checkbox"
            checked={isAdmin}
            onChange={(e) => setIsAdmin(e.target.checked)}
            disabled={isSaving}
            className="size-5 mt-0.5 rounded-s accent-primaire cursor-pointer"
          />
          <div className="flex flex-col">
            <span className="text-bouton font-bold text-encre">Titre d'administrateur</span>
            <span className="text-mini text-encre-2">
              Confère les droits de modification et d'administration globale, indépendamment du rôle métier.
            </span>
          </div>
        </label>

        <div className="grid grid-cols-2 gap-3">
          <div className="flex flex-col gap-1">
            <label htmlFor="member-firstName" className="text-etiquette text-encre-2">
              Prénom *
            </label>
            <input
              id="member-firstName"
              type="text"
              value={firstName}
              onChange={(e) => setFirstName(e.target.value)}
              disabled={isSaving}
              required
              className="h-12 px-4 rounded-champ bg-surface-2 text-encre outline-none focus:rounded-xl focus:bg-surface focus:ring-2 focus:ring-inset focus:ring-primaire font-texte"
            />
          </div>

          <div className="flex flex-col gap-1">
            <label htmlFor="member-lastName" className="text-etiquette text-encre-2">
              Nom *
            </label>
            <input
              id="member-lastName"
              type="text"
              value={lastName}
              onChange={(e) => setLastName(e.target.value)}
              disabled={isSaving}
              required
              className="h-12 px-4 rounded-champ bg-surface-2 text-encre outline-none focus:rounded-xl focus:bg-surface focus:ring-2 focus:ring-inset focus:ring-primaire font-texte"
            />
          </div>
        </div>

        <div className="flex flex-col gap-1">
          <label htmlFor="member-email" className="text-etiquette text-encre-2">
            Email *
          </label>
          <input
            id="member-email"
            type="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            disabled={isSaving}
            required
            className="h-12 px-4 rounded-champ bg-surface-2 text-encre outline-none focus:rounded-xl focus:bg-surface focus:ring-2 focus:ring-inset focus:ring-primaire font-texte"
          />
        </div>

        <div className="flex flex-col gap-1 pt-2 border-t border-trait">
          <label htmlFor="member-password" className="text-etiquette text-encre-2">
            Réinitialiser le mot de passe
          </label>
          <input
            id="member-password"
            type="password"
            value={newPassword}
            onChange={(e) => setNewPassword(e.target.value)}
            disabled={isSaving}
            placeholder="Laisser vide pour ne pas modifier"
            minLength={6}
            className="h-12 px-4 rounded-champ bg-surface-2 text-encre outline-none focus:rounded-xl focus:bg-surface focus:ring-2 focus:ring-inset focus:ring-primaire font-texte placeholder:text-encre-2"
          />
          <span className="text-mini text-encre-2">
            Si renseigné, le compte sera déverrouillé et le mot de passe immédiatement actualisé (haché avec bcrypt).
          </span>
        </div>

        {error && (
          <div className="p-3 rounded-m bg-rose text-sur-rose text-mini font-bold" role="alert">
            {error}
          </div>
        )}

        {success && (
          <div className="p-3 rounded-m bg-menthe text-sur-menthe text-mini font-bold" role="status">
            {success}
          </div>
        )}

        <div className="flex items-center justify-end gap-3 pt-4 border-t border-trait">
          <Button type="button" variant="secondary" onClick={onClose} disabled={isSaving}>
            Fermer
          </Button>
          <Button type="submit" variant="primary" disabled={isSaving}>
            {isSaving ? 'Enregistrement...' : 'Enregistrer'}
          </Button>
        </div>
      </form>
    </RightDrawer>
  );
}
