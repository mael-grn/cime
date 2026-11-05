'use client';

import { useState } from 'react';
import { userService } from '@/services/UserService';
import type { User } from '@/models/User';
import { Button } from '@/components/ui/Button';
import { Dropdown } from '@/components/ui/Dropdown';
import { Input } from '@/components/ui/Input';
import { notify, NotificationContainer } from '@/components/ui/NotificationToast';

interface UserFormProps {
  onUserCreated?: (user: User) => void;
}

export function UserForm({ onUserCreated }: UserFormProps) {
  const [email, setEmail] = useState('');
  const [firstName, setFirstName] = useState('');
  const [lastName, setLastName] = useState('');
  const [role, setRole] = useState('TEACHER');
  const [isAdmin, setIsAdmin] = useState(false);
  const [loading, setLoading] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setLoading(true);

    try {
      const newUser = await userService.createUser({
        email,
        firstName,
        lastName,
        role,
        droits: isAdmin,
        isAdmin,
      });

      notify.success('Utilisateur créé avec succès.');
      setEmail('');
      setFirstName('');
      setLastName('');
      setRole('TEACHER');
      setIsAdmin(false);

      if (onUserCreated) {
        onUserCreated(newUser);
      }
    } catch (err: unknown) {
      if (err instanceof Error) {
        notify.error(err.message);
      } else {
        notify.error('Une erreur est survenue.');
      }
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="bg-surface rounded-xl ring-2 ring-inset ring-trait p-6 flex flex-col gap-4">
      <div>
        <h3 className="font-titre text-section text-encre">Ajouter un Utilisateur</h3>
        <p className="text-mini text-encre-2">
          Création d’un compte avec attribution d’un rôle métier et statut administrateur optionnel.
        </p>
      </div>

      <form onSubmit={handleSubmit} className="flex flex-col gap-4">
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
          <Input
            id="userFirstName"
            label="Prénom *"
            type="text"
            required
            value={firstName}
            onChange={(e) => setFirstName(e.target.value)}
            placeholder="Claire"
            disabled={loading}
          />

          <Input
            id="userLastName"
            label="Nom *"
            type="text"
            required
            value={lastName}
            onChange={(e) => setLastName(e.target.value)}
            placeholder="Leroy"
            disabled={loading}
          />
        </div>

        <Input
          id="userEmail"
          label="Email professionnel *"
          type="email"
          required
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          placeholder="claire.leroy@ecole.fr"
          disabled={loading}
        />

        <Dropdown
          id="userRole"
          name="role"
          label="Rôle métier dans l'établissement *"
          value={role}
          onChange={(newRole) => setRole(newRole)}
          options={[
            { value: 'DIRECTOR', label: 'Direction (Directeur / Directrice)' },
            { value: 'TEACHER', label: 'Enseignant / Formateur' },
            { value: 'COOK', label: 'Cuisinier / Restauration' },
            { value: 'SECRETARY', label: 'Secrétaire / Accueil' },
            { value: 'SUPERVISOR', label: 'Vie scolaire / Surveillant' },
            { value: 'STAFF', label: 'Personnel administratif / technique' },
            { value: 'STUDENT', label: 'Élève / Étudiant' },
          ]}
          disabled={loading}
        />

        {/* Toggle Droits d'administrateur (indépendant du rôle) */}
        <label className="flex items-center gap-3 p-3 rounded-champ bg-surface-2 cursor-pointer select-none">
          <input
            type="checkbox"
            checked={isAdmin}
            onChange={(e) => setIsAdmin(e.target.checked)}
            className="size-5 rounded-s accent-primaire cursor-pointer"
          />
          <div className="flex flex-col">
            <span className="text-bouton font-bold text-encre">Droits d'administrateur</span>
            <span className="text-mini text-encre-2">
              Confère les droits de gestion et de configuration globale, indépendamment du rôle métier.
            </span>
          </div>
        </label>

        <Button type="submit" disabled={loading} variant="primary">
          {loading ? 'Création en cours...' : 'Enregistrer le compte'}
        </Button>
      </form>

      <NotificationContainer />
    </div>
  );
}
