'use client';

import { useState, useEffect, useMemo } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { Search, Check, UserPlus, X } from 'lucide-react';
import { Modal } from '@/components/ui/Modal';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { SelectableList, SelectableListItem } from '@/components/ui/SelectableList';
import { forme } from '@/utils/formes';
import { notify } from '@/components/ui/NotificationToast';
import { guardianService } from '@/services/GuardianService';
import { type GuardianDTO } from '@/models/Guardian';
import type { GuardianRelationship } from '@/models/Student';

export interface AttachGuardiansModalProps {
  isOpen: boolean;
  onClose: () => void;
  alreadyAttachedIds: string[];
  onConfirm: (
    newGuardians: Array<{
      guardianId: string;
      fullName: string;
      email: string;
      initials: string;
      relationship: GuardianRelationship;
      relationshipCustom: string;
    }>
  ) => void;
}

export function AttachGuardiansModal({
  isOpen,
  onClose,
  alreadyAttachedIds,
  onConfirm,
}: AttachGuardiansModalProps) {
  const [guardians, setGuardians] = useState<GuardianDTO[]>([]);
  const [isLoading, setIsLoading] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');
  const [selectedIds, setSelectedIds] = useState<Set<string>>(new Set());

  // Création rapide d'un responsable (identique à AddStudentModal)
  const [isAddingNewGuardian, setIsAddingNewGuardian] = useState(false);
  const [newGuardianFirst, setNewGuardianFirst] = useState('');
  const [newGuardianLast, setNewGuardianLast] = useState('');
  const [newGuardianEmail, setNewGuardianEmail] = useState('');
  const [isSubmittingGuardian, setIsSubmittingGuardian] = useState(false);

  useEffect(() => {
    if (isOpen) {
      setSearchQuery('');
      setSelectedIds(new Set());
      setIsAddingNewGuardian(false);
      setNewGuardianFirst('');
      setNewGuardianLast('');
      setNewGuardianEmail('');
      loadGuardians();
    }
  }, [isOpen]);

  const loadGuardians = async () => {
    setIsLoading(true);
    try {
      const list = await guardianService.getGuardians();
      setGuardians(list.map((g) => g.toDTO()));
    } catch {
      notify.error('Impossible de charger les responsables légaux enregistrés.');
    } finally {
      setIsLoading(false);
    }
  };

  const handleCreateGuardian = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!newGuardianFirst.trim() || !newGuardianLast.trim() || !newGuardianEmail.trim()) {
      notify.warning('Veuillez renseigner le nom, le prénom et l’email du responsable.');
      return;
    }

    setIsSubmittingGuardian(true);
    try {
      const created = await guardianService.createGuardian({
        firstName: newGuardianFirst.trim(),
        lastName: newGuardianLast.trim(),
        email: newGuardianEmail.trim(),
      });
      const dto = created.toDTO();
      setGuardians((prev) => [dto, ...prev]);
      setSelectedIds((prev) => new Set(prev).add(dto.id));
      setIsAddingNewGuardian(false);
      setNewGuardianFirst('');
      setNewGuardianLast('');
      setNewGuardianEmail('');
      notify.success('Responsable légal créé et sélectionné.');
    } catch {
      notify.error('Échec lors de la création du responsable légal.');
    } finally {
      setIsSubmittingGuardian(false);
    }
  };

  const availableGuardians = useMemo(() => {
    const attachedSet = new Set(alreadyAttachedIds);
    return guardians.filter((g) => !attachedSet.has(g.id));
  }, [guardians, alreadyAttachedIds]);

  const filteredGuardians = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return availableGuardians;
    return availableGuardians.filter(
      (g) =>
        g.firstName.toLowerCase().includes(q) ||
        g.lastName.toLowerCase().includes(q) ||
        g.email.toLowerCase().includes(q)
    );
  }, [availableGuardians, searchQuery]);

  const toggleSelect = (id: string) => {
    setSelectedIds((prev) => {
      const next = new Set(prev);
      if (next.has(id)) {
        next.delete(id);
      } else {
        next.add(id);
      }
      return next;
    });
  };

  const handleFinish = () => {
    const selectedList = availableGuardians.filter((g) => selectedIds.has(g.id));
    const payload = selectedList.map((g) => ({
      guardianId: g.id,
      fullName: g.fullName,
      email: g.email,
      initials: g.initials,
      relationship: 'MERE' as GuardianRelationship,
      relationshipCustom: '',
    }));

    onConfirm(payload);
    onClose();
  };

  return (
    <Modal
      isOpen={isOpen}
      onClose={onClose}
      title="Ajouter des responsables légaux"
      maxWidth="max-w-lg"
    >
      <div className="flex flex-col gap-4 py-1 size-full min-h-0">
        {/* Barre de recherche + bouton d'ajout rapide */}
        <div className="flex items-center gap-3 shrink-0">
          <div className="relative flex-1">
            <Search className="absolute left-4 top-1/2 -translate-y-1/2 size-5 text-encre-2 pointer-events-none" />
            <Input
              placeholder="Rechercher un responsable..."
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              className="pl-12"
            />
          </div>
          <Button
            type="button"
            variant={isAddingNewGuardian ? 'secondary' : 'primary'}
            onClick={() => setIsAddingNewGuardian((prev) => !prev)}
            className="shrink-0"
          >
            {isAddingNewGuardian ? (
              <>
                <X className="size-4" />
                Fermer
              </>
            ) : (
              <>
                <UserPlus className="size-4" />
                Nouveau
              </>
            )}
          </Button>
        </div>

        {/* Formulaire d'ajout rapide dépliant */}
        <AnimatePresence>
          {isAddingNewGuardian && (
            <motion.form
              initial={{ opacity: 0, height: 0 }}
              animate={{ opacity: 1, height: 'auto' }}
              exit={{ opacity: 0, height: 0 }}
              transition={{ type: 'spring', stiffness: 450, damping: 28 }}
              onSubmit={handleCreateGuardian}
              className="overflow-hidden p-4 rounded-xl bg-surface-2 flex flex-col gap-3 shrink-0"
            >
              <span className="font-texte text-etiquette font-bold text-encre">
                Créer un nouveau responsable
              </span>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                <Input
                  placeholder="Prénom"
                  value={newGuardianFirst}
                  onChange={(e) => setNewGuardianFirst(e.target.value)}
                  disabled={isSubmittingGuardian}
                />
                <Input
                  placeholder="Nom"
                  value={newGuardianLast}
                  onChange={(e) => setNewGuardianLast(e.target.value)}
                  disabled={isSubmittingGuardian}
                />
              </div>
              <Input
                type="email"
                placeholder="Adresse email (contact@exemple.fr)"
                value={newGuardianEmail}
                onChange={(e) => setNewGuardianEmail(e.target.value)}
                disabled={isSubmittingGuardian}
              />
              <div className="flex justify-end gap-2 mt-1">
                <Button
                  type="button"
                  variant="secondary"
                  onClick={() => setIsAddingNewGuardian(false)}
                  disabled={isSubmittingGuardian}
                >
                  Annuler
                </Button>
                <Button type="submit" disabled={isSubmittingGuardian}>
                  {isSubmittingGuardian ? 'Création...' : 'Ajouter'}
                </Button>
              </div>
            </motion.form>
          )}
        </AnimatePresence>

        {/* Liste réorganisée avec SelectableList et flip card 3D */}
        <div className="max-h-80 overflow-y-auto p-1">
          <SelectableList
            isLoading={isLoading}
            loadingMessage="Chargement des responsables..."
            isEmpty={filteredGuardians.length === 0}
            emptyMessage={
              availableGuardians.length === 0
                ? 'Tous les responsables enregistrés sont déjà rattachés à cet élève.'
                : 'Aucun responsable légal trouvé.'
            }
            emptyHint="Cliquez sur « Nouveau » ci-dessus pour en ajouter un."
          >
            {filteredGuardians.map((g) => {
              const isSelected = selectedIds.has(g.id);

              return (
                <SelectableListItem
                  key={g.id}
                  isSelected={isSelected}
                  onClick={() => toggleSelect(g.id)}
                  leading={
                    <div className="relative size-11 shrink-0 [perspective:600px]">
                      <motion.div
                        animate={{ rotateY: isSelected ? 180 : 0 }}
                        transition={{ type: 'spring', stiffness: 450, damping: 26 }}
                        className="relative size-full [transform-style:preserve-3d]"
                      >
                        {/* Recto : Forme pastel et initiales (quand pas sélectionné) */}
                        <div className="absolute inset-0 size-full flex items-center justify-center [backface-visibility:hidden]">
                          <svg
                            viewBox="0 0 100 100"
                            className="absolute inset-0 size-full fill-accent"
                          >
                            <path d={forme('cookie4')} />
                          </svg>
                          <span className="relative font-titre text-etiquette font-extrabold text-sur-accent select-none">
                            {g.initials}
                          </span>
                        </div>

                        {/* Verso : Rond simple une fois sélectionné avec coche */}
                        <div className="absolute inset-0 size-full flex items-center justify-center rounded-full bg-menthe [backface-visibility:hidden] [transform:rotateY(180deg)]">
                          <Check className="size-5 text-sur-menthe stroke-[3]" />
                        </div>
                      </motion.div>
                    </div>
                  }
                  title={g.fullName}
                  subtitle={g.email}
                />
              );
            })}
          </SelectableList>
        </div>

        {/* Indicateur et actions au bas de la modale */}
        <div className="flex items-center justify-between pt-3 border-t border-trait/50">
          <span className="text-etiquette font-bold text-encre-2">
            {selectedIds.size === 0
              ? 'Sélectionnez au moins 1 responsable'
              : `${selectedIds.size} sélectionné(s)`}
          </span>
          <div className="flex items-center gap-3">
            <Button type="button" variant="secondary" onClick={onClose}>
              Annuler
            </Button>
            <Button
              type="button"
              variant="primary"
              onClick={handleFinish}
              disabled={selectedIds.size === 0}
            >
              Terminer ({selectedIds.size})
            </Button>
          </div>
        </div>
      </div>
    </Modal>
  );
}
