'use client';

import { useState } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { userService } from '@/services/UserService';
import type { UserRole, User } from '@/models/User';
import { Button } from '@/components/ui/Button';

interface UserFormProps {
  onUserCreated?: (user: User) => void;
}

export function UserForm({ onUserCreated }: UserFormProps) {
  const [email, setEmail] = useState('');
  const [firstName, setFirstName] = useState('');
  const [lastName, setLastName] = useState('');
  const [role, setRole] = useState<UserRole>('STUDENT');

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
      });

      setSuccess(true);
      setEmail('');
      setFirstName('');
      setLastName('');
      setRole('STUDENT');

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
    <div className="bg-white rounded-xl border border-slate-200 p-6 shadow-sm">
      <h3 className="text-base font-semibold text-slate-900 mb-1">Ajouter un Utilisateur</h3>
      <p className="text-xs text-slate-500 mb-5">
        Création d’un compte avec attribution immédiate de rôle et droits d’accès.
      </p>

      <AnimatePresence>
        {success && (
          <motion.div
            initial={{ opacity: 0, y: -6 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -6 }}
            className="mb-4 p-3 rounded-lg bg-emerald-50 border border-emerald-200 text-emerald-800 text-xs"
          >
            ✓ Utilisateur créé avec succès.
          </motion.div>
        )}

        {error && (
          <motion.div
            initial={{ opacity: 0, y: -6 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: -6 }}
            className="mb-4 p-3 rounded-lg bg-rose-50 border border-rose-200 text-rose-800 text-xs"
          >
            ✕ {error}
          </motion.div>
        )}
      </AnimatePresence>

      <form onSubmit={handleSubmit} className="space-y-4">
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
          <div>
            <label htmlFor="userFirstName" className="block text-xs font-medium text-slate-700 mb-1">
              Prénom *
            </label>
            <input
              id="userFirstName"
              type="text"
              required
              value={firstName}
              onChange={(e) => setFirstName(e.target.value)}
              placeholder="Claire"
              className="w-full px-3 py-2 rounded-lg border border-slate-300 text-xs text-slate-900 focus:outline-none focus:border-indigo-600"
            />
          </div>

          <div>
            <label htmlFor="userLastName" className="block text-xs font-medium text-slate-700 mb-1">
              Nom *
            </label>
            <input
              id="userLastName"
              type="text"
              required
              value={lastName}
              onChange={(e) => setLastName(e.target.value)}
              placeholder="Leroy"
              className="w-full px-3 py-2 rounded-lg border border-slate-300 text-xs text-slate-900 focus:outline-none focus:border-indigo-600"
            />
          </div>
        </div>

        <div>
          <label htmlFor="userEmail" className="block text-xs font-medium text-slate-700 mb-1">
            Email professionnel / institutionnel *
          </label>
          <input
            id="userEmail"
            type="email"
            required
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            placeholder="claire.leroy@ecole.fr"
            className="w-full px-3 py-2 rounded-lg border border-slate-300 text-xs text-slate-900 focus:outline-none focus:border-indigo-600"
          />
        </div>

        <div>
          <label htmlFor="userRole" className="block text-xs font-medium text-slate-700 mb-1">
            Rôle applicatif (RBAC) *
          </label>
          <select
            id="userRole"
            value={role}
            onChange={(e) => setRole(e.target.value as UserRole)}
            className="w-full px-3 py-2 rounded-lg border border-slate-300 text-xs text-slate-900 focus:outline-none focus:border-indigo-600 bg-white"
          >
            <option value="STUDENT">Étudiant</option>
            <option value="TEACHER">Formateur / Enseignant</option>
            <option value="ADMIN">Administrateur</option>
            <option value="STAFF">Personnel administratif</option>
          </select>
        </div>

        <Button type="submit" disabled={loading} className="w-full">
          {loading ? 'Création en cours...' : 'Enregistrer le compte'}
        </Button>
      </form>
    </div>
  );
}
