'use client';

import { useState, useEffect, useMemo } from 'react';
import { Search, Check } from 'lucide-react';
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

  useEffect(() => {
    if (isOpen) {
      setSearchQuery('');
      setSelectedIds(new Set());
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
      <div className="flex flex-col gap-5 pt-2">
        {/* Recherche */}
        <div className="relative">
          <Input
            placeholder="Rechercher par nom, prénom ou email..."
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            className="pl-11"
          />
          <Search className="size-5 absolute left-3.5 top-1/2 -translate-y-1/2 text-encre-2 pointer-events-none" />
        </div>

        {/* Liste des responsables */}
        <div className="max-h-80 overflow-y-auto flex flex-col gap-2">
          {isLoading ? (
            <div className="py-12 text-center font-texte text-corps font-bold text-encre-2">
              Chargement des responsables...
            </div>
          ) : availableGuardians.length === 0 ? (
            <div className="py-12 text-center font-texte text-corps font-bold text-encre-2">
              Tous les responsables enregistrés sont déjà rattachés à cet élève.
            </div>
          ) : filteredGuardians.length === 0 ? (
            <div className="py-12 text-center font-texte text-corps font-bold text-encre-2">
              Aucun responsable ne correspond à « {searchQuery} ».
            </div>
          ) : (
            <SelectableList>
              {filteredGuardians.map((g) => {
                const isSelected = selectedIds.has(g.id);
                return (
                  <SelectableListItem
                    key={g.id}
                    isSelected={isSelected}
                    onClick={() => toggleSelect(g.id)}
                    leading={
                      <div className="relative size-10 shrink-0 flex items-center justify-center">
                        <svg
                          viewBox="0 0 100 100"
                          className="absolute inset-0 size-full fill-accent"
                        >
                          <path d={forme('trefle')} />
                        </svg>
                        <span className="relative font-titre text-etiquette font-extrabold text-sur-accent select-none">
                          {g.initials}
                        </span>
                      </div>
                    }
                    title={g.fullName}
                    subtitle={g.email}
                    trailing={
                      isSelected ? (
                        <div className="size-6 rounded-full bg-primaire text-sur-primaire flex items-center justify-center">
                          <Check className="size-3.5" />
                        </div>
                      ) : (
                        <div className="size-6 rounded-full border-2 border-trait" />
                      )
                    }
                  />
                );
              })}
            </SelectableList>
          )}
        </div>

        {/* Pied de popup avec boutons dans conteneur pleine largeur arrondi */}
        <div className="w-full rounded-full bg-accent text-sur-accent p-2 flex items-center justify-between gap-3 mt-2">
          <Button
            type="button"
            variant="secondary"
            onClick={onClose}
          >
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
    </Modal>
  );
}
