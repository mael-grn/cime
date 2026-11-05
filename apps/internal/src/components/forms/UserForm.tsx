'use client';

import { useState } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { userService } from '@/services/UserService';
import type { User } from '@/models/User';
import { Button } from '@/components/ui/Button';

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
  const [success, setSuccess] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setLoading(true);
    setError(null);
    setSuccess(false);

    try {
      const newUser = await userService.createUser({
        email,
        firstName,
        lastName,
        role,
        isAdmin,
      });

      setSuccess(true);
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
        setError(err.message);
      } else {
        setError('Une erreur est survenue.');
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

      <AnimatePresence>
        {success && (
          <motion.div
            initial={{ opacity: 0, y: -6 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -6 }}
            className="p-3 rounded-m bg-menthe text-sur-menthe text-mini font-bold"
          >
            Utilisateur créé avec succès.
          </motion.div>
        )}

        {error && (
          <motion.div
            initial={{ opacity: 0, y: -6 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -6 }}
            className="p-3 rounded-m bg-rose text-sur-rose text-mini font-bold"
            role="alert"
          >
            {error}
          </motion.div>
        )}
      </AnimatePresence>

      <form onSubmit={handleSubmit} className="flex flex-col gap-4">
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
          <div className="flex flex-col gap-1">
            <label htmlFor="userFirstName" className="text-etiquette text-encre-2">
              Prénom *
            </label>
            <input
              id="userFirstName"
              type="text"
              required
              value={firstName}
              onChange={(e) => setFirstName(e.target.value)}
              placeholder="Claire"
              className="h-12 px-4 rounded-champ bg-surface-2 text-encre outline-none focus:rounded-xl focus:bg-surface focus:ring-2 focus:ring-inset focus:ring-primaire font-texte"
            />
          </div>

          <div className="flex flex-col gap-1">
            <label htmlFor="userLastName" className="text-etiquette text-encre-2">
              Nom *
            </label>
            <input
              id="userLastName"
              type="text"
              required
              value={lastName}
              onChange={(e) => setLastName(e.target.value)}
              placeholder="Leroy"
              className="h-12 px-4 rounded-champ bg-surface-2 text-encre outline-none focus:rounded-xl focus:bg-surface focus:ring-2 focus:ring-inset focus:ring-primaire font-texte"
            />
          </div>
        </div>

        <div className="flex flex-col gap-1">
          <label htmlFor="userEmail" className="text-etiquette text-encre-2">
            Email professionnel *
          </label>
          <input
            id="userEmail"
            type="email"
            required
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            placeholder="claire.leroy@ecole.fr"
            className="h-12 px-4 rounded-champ bg-surface-2 text-encre outline-none focus:rounded-xl focus:bg-surface focus:ring-2 focus:ring-inset focus:ring-primaire font-texte"
          />
        </div>

        <div className="flex flex-col gap-1">
          <label htmlFor="userRole" className="text-etiquette text-encre-2">
            Rôle métier dans l'établissement *
          </label>
          <select
            id="userRole"
            value={role}
            onChange={(e) => setRole(e.target.value)}
            className="h-12 px-4 rounded-champ bg-surface-2 text-encre outline-none focus:rounded-xl focus:bg-surface focus:ring-2 focus:ring-inset focus:ring-primaire font-texte"
          >
            <option value="DIRECTOR">Direction (Directeur / Directrice)</option>
            <option value="TEACHER">Enseignant / Formateur</option>
            <option value="COOK">Cuisinier / Restauration</option>
            <option value="SECRETARY">Secrétaire / Accueil</option>
            <option value="SUPERVISOR">Vie scolaire / Surveillant</option>
            <option value="STAFF">Personnel administratif / technique</option>
            <option value="STUDENT">Élève / Étudiant</option>
          </select>
        </div>

        {/* Toggle Titre Administrateur (indépendant du rôle) */}
        <label className="flex items-center gap-3 p-3 rounded-champ bg-surface-2 cursor-pointer select-none">
          <input
            type="checkbox"
            checked={isAdmin}
            onChange={(e) => setIsAdmin(e.target.checked)}
            className="size-5 rounded-s accent-primaire cursor-pointer"
          />
          <div className="flex flex-col">
            <span className="text-bouton font-bold text-encre">Titre d'administrateur</span>
            <span className="text-mini text-encre-2">
              Confère les droits de gestion et de configuration globale, indépendamment du rôle métier.
            </span>
          </div>
        </label>

        <Button type="submit" disabled={loading} variant="primary">
          {loading ? 'Création en cours...' : 'Enregistrer le compte'}
        </Button>
      </form>
    </div>
  );
}
