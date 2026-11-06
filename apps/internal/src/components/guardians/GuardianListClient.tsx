'use client';

import { useState, useMemo } from 'react';
import { useRouter } from 'next/navigation';
import { motion, AnimatePresence } from 'framer-motion';
import { Plus, Search, Users, Mail, Phone } from 'lucide-react';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { forme } from '@/utils/formes';
import { type GuardianDTO } from '@/models/Guardian';
import { AddGuardianModal } from './AddGuardianModal';

export interface GuardianListClientProps {
  initialGuardians?: GuardianDTO[];
}

export function GuardianListClient({ initialGuardians = [] }: GuardianListClientProps) {
  const router = useRouter();
  const [guardians, setGuardians] = useState<GuardianDTO[]>(initialGuardians);
  const [searchQuery, setSearchQuery] = useState('');
  const [isModalOpen, setIsModalOpen] = useState(false);

  const handleGuardianAdded = (newGuardian: GuardianDTO) => {
    setGuardians((prev) => [newGuardian, ...prev]);
  };

  const handleGuardianClick = (guardianId: string) => {
    router.push(`/secure/parents/${guardianId}`);
  };

  const filteredGuardians = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return guardians;
    return guardians.filter(
      (g) =>
        g.firstName.toLowerCase().includes(q) ||
        g.lastName.toLowerCase().includes(q) ||
        g.email.toLowerCase().includes(q) ||
        (g.phone && g.phone.toLowerCase().includes(q))
    );
  }, [guardians, searchQuery]);

  return (
    <div className="w-full flex flex-col gap-6">
      {/* Barre supérieure : Titre et bouton d'action */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <h1 className="font-titre text-titre max-md:text-section font-extrabold text-encre">
          Parents
        </h1>

        <Button
          type="button"
          onClick={() => setIsModalOpen(true)}
          className="self-start sm:self-auto"
        >
          <Plus className="size-5" />
          <span>Ajouter un responsable</span>
        </Button>
      </div>

      {/* Barre de recherche et compteur de parents */}
      {(guardians.length > 0 || searchQuery.length > 0) && (
        <div className="flex items-center gap-3">
          <div className="relative w-full max-w-md">
            <Search className="size-5 absolute left-4 top-1/2 -translate-y-1/2 text-encre-2 pointer-events-none" />
            <Input
              type="text"
              placeholder="Rechercher par nom, prénom ou email..."
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              className="pl-12"
            />
          </div>

          <div className="h-12 px-4 rounded-champ bg-surface-2 text-encre-2 ring-1 ring-inset ring-trait/40 font-texte text-etiquette font-bold flex items-center justify-center shrink-0">
            {guardians.length} {guardians.length <= 1 ? 'parent' : 'parents'}
          </div>
        </div>
      )}

      {/* Affichage de la liste ou de l'état vide */}
      {filteredGuardians.length === 0 ? (
        <div className="w-full py-16 flex flex-col items-center justify-center text-center p-6 rounded-2xl bg-surface border border-trait/50 gap-4">
          <div className="size-16 rounded-full bg-accent/20 flex items-center justify-center text-accent">
            <Users className="size-8" />
          </div>
          <div className="flex flex-col gap-1 max-w-md">
            <h3 className="font-titre text-section font-extrabold text-encre">
              {searchQuery ? 'Aucun résultat trouvé' : 'Aucun responsable légal'}
            </h3>
            <p className="font-texte text-corps text-encre-2">
              {searchQuery
                ? `Aucun responsable ne correspond à votre recherche « ${searchQuery} ».`
                : 'Commencez par ajouter un premier responsable légal pour pouvoir le lier aux élèves.'}
            </p>
          </div>
          {!searchQuery && (
            <Button
              type="button"
              variant="primary"
              onClick={() => setIsModalOpen(true)}
              className="mt-2"
            >
              <Plus className="size-5" />
              <span>Ajouter un responsable</span>
            </Button>
          )}
        </div>
      ) : (
        /* Grille des responsables avec carte identique aux élèves */
        <motion.div layout className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          <AnimatePresence>
            {filteredGuardians.map((guardian) => (
              <motion.div
                key={guardian.id}
                layout
                role="button"
                tabIndex={0}
                aria-label={`Dossier de ${guardian.fullName}`}
                onClick={() => handleGuardianClick(guardian.id)}
                onKeyDown={(e) => {
                  if (e.key === 'Enter' || e.key === ' ') {
                    e.preventDefault();
                    handleGuardianClick(guardian.id);
                  }
                }}
                whileHover={{ y: -3 }}
                whileTap={{ scale: 0.99 }}
                initial={{ opacity: 0, scale: 0.96 }}
                animate={{ opacity: 1, scale: 1 }}
                exit={{ opacity: 0, scale: 0.96 }}
                transition={{ type: 'spring', stiffness: 350, damping: 25 }}
                className="p-5 rounded-xl bg-surface flex flex-col gap-4 relative overflow-hidden cursor-pointer outline-none ring-1 ring-inset ring-trait/60 hover:ring-trait"
              >
                <div className="flex items-center gap-3.5">
                  {/* Avatar avec forme M3 Expressive (cookie4) */}
                  <div className="relative size-12 shrink-0 flex items-center justify-center">
                    <svg viewBox="0 0 100 100" className="absolute inset-0 size-full fill-accent">
                      <path d={forme('cookie4')} />
                    </svg>
                    <span className="relative font-titre text-carte font-extrabold text-sur-accent select-none">
                      {guardian.initials}
                    </span>
                  </div>

                  <div className="flex flex-col min-w-0 flex-1">
                    <h3 className="font-titre text-carte font-extrabold text-encre truncate">
                      {guardian.fullName}
                    </h3>
                    <div className="flex items-center gap-1.5 font-texte text-etiquette font-bold text-encre-2 mt-0.5 truncate">
                      <Mail className="size-3.5 shrink-0" />
                      <span className="truncate">{guardian.email}</span>
                    </div>
                  </div>
                </div>

                {guardian.phone && (
                  <div className="pt-2 border-t border-trait/40 flex items-center gap-2 font-texte text-etiquette text-encre-2">
                    <Phone className="size-3.5" />
                    <span>{guardian.phone}</span>
                  </div>
                )}
              </motion.div>
            ))}
          </AnimatePresence>
        </motion.div>
      )}

      {/* Modale d'ajout d'un responsable */}
      <AddGuardianModal
        isOpen={isModalOpen}
        onClose={() => setIsModalOpen(false)}
        onGuardianAdded={handleGuardianAdded}
      />
    </div>
  );
}
