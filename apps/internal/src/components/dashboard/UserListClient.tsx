'use client';

import { useEffect, useState } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { userService } from '@/services/UserService';
import { User } from '@/models/User';
import { Badge } from '@/components/ui/Badge';
import { UserForm } from '@/components/forms/UserForm';

export function UserListClient() {
  const [users, setUsers] = useState<User[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const fetchUsers = async () => {
    setLoading(true);
    try {
      const data = await userService.getUsers();
      setUsers(data);
    } catch (err: unknown) {
      if (err instanceof Error) {
        setError(err.message);
      } else {
        setError('Impossible de charger les utilisateurs.');
      }
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchUsers();
  }, []);

  const handleUserCreated = (newUser: User) => {
    setUsers((prev) => [newUser, ...prev]);
  };

  return (
    <div className="grid grid-cols-1 lg:grid-cols-3 gap-8">
      <div className="lg:col-span-2">
        <div className="bg-white rounded-xl border border-slate-200 overflow-hidden shadow-sm">
          <div className="px-6 py-4 border-b border-slate-200 flex items-center justify-between">
            <div>
              <h2 className="text-base font-semibold text-slate-900">Utilisateurs de l’Établissement</h2>
              <p className="text-xs text-slate-500 mt-0.5">
                {users.length} comptes enregistrés dans l’instance
              </p>
            </div>
            <button
              onClick={fetchUsers}
              className="text-xs text-indigo-600 font-medium hover:text-indigo-800"
            >
              Actualiser ↻
            </button>
          </div>

          {loading ? (
            <div className="p-8 text-center text-xs text-slate-500">
              Chargement des utilisateurs en cours...
            </div>
          ) : error ? (
            <div className="p-8 text-center text-xs text-rose-600">
              {error}
            </div>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-left text-xs">
                <thead className="bg-slate-50 text-slate-600 uppercase font-semibold text-[11px] border-b border-slate-200">
                  <tr>
                    <th className="px-6 py-3">Utilisateur</th>
                    <th className="px-6 py-3">Email</th>
                    <th className="px-6 py-3">Rôle (RBAC)</th>
                    <th className="px-6 py-3">Statut</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  <AnimatePresence>
                    {users.map((user) => (
                      <motion.tr
                        key={user.id}
                        initial={{ opacity: 0 }}
                        animate={{ opacity: 1 }}
                        exit={{ opacity: 0 }}
                      >
                        <td className="px-6 py-3.5 font-medium text-slate-900">
                          {user.getFullName()}
                        </td>
                        <td className="px-6 py-3.5 text-slate-600">{user.email}</td>
                        <td className="px-6 py-3.5">
                          <Badge role={user.role} />
                        </td>
                        <td className="px-6 py-3.5">
                          <Badge
                            label={user.isActive ? 'Actif' : 'Inactif'}
                            variant={user.isActive ? 'success' : 'danger'}
                          />
                        </td>
                      </motion.tr>
                    ))}
                  </AnimatePresence>
                </tbody>
              </table>
            </div>
          )}
        </div>
      </div>

      <div className="lg:col-span-1">
        <UserForm onUserCreated={handleUserCreated} />
      </div>
    </div>
  );
}
