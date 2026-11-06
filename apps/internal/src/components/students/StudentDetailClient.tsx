'use client';

import { useState, useMemo, type FormEvent } from 'react';
import Link from 'next/link';
import { motion, AnimatePresence } from 'framer-motion';
import { ArrowLeft, Calendar, Users, Pencil, X, Check, Plus, Trash2 } from 'lucide-react';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { forme } from '@/utils/formes';
import { HeroShapesDecor } from '@/components/animations/HeroShapesDecor';
import { AttachGuardiansModal } from './AttachGuardiansModal';
import { notify } from '@/components/ui/NotificationToast';
import { studentService } from '@/services/StudentService';
import {
  type StudentDTO,
  type GuardianRelationship,
  RELATIONSHIP_LABELS,
} from '@/models/Student';

export interface StudentDetailClientProps {
  initialStudent: StudentDTO;
  canEdit?: boolean;
}

const RELATIONSHIPS: GuardianRelationship[] = [
  'MERE',
  'PERE',
  'TUTEUR',
  'GRAND_MERE',
  'GRAND_PERE',
  'AUTRE',
];

export function StudentDetailClient({ initialStudent, canEdit = true }: StudentDetailClientProps) {
  const [student, setStudent] = useState<StudentDTO>(initialStudent);
  const [isEditing, setIsEditing] = useState(false);
  const [isAttachModalOpen, setIsAttachModalOpen] = useState(false);
  const [firstName, setFirstName] = useState(initialStudent.firstName);
  const [lastName, setLastName] = useState(initialStudent.lastName);
  const [birthDate, setBirthDate] = useState(initialStudent.birthDate);
  const [guardians, setGuardians] = useState<
    Array<{
      guardianId: string;
      fullName: string;
      email: string;
      initials: string;
      relationship: GuardianRelationship;
      relationshipCustom: string;
    }>
  >(
    initialStudent.guardians.map((g) => ({
      guardianId: g.guardian.id,
      fullName: g.guardian.fullName,
      email: g.guardian.email,
      initials: g.guardian.initials,
      relationship: g.relationship,
      relationshipCustom: g.relationshipCustom || '',
    }))
  );
  const [isSaving, setIsSaving] = useState(false);

  // Détection précise d'au moins une modification
  const isDirty = useMemo(() => {
    if (firstName.trim() !== student.firstName) return true;
    if (lastName.trim() !== student.lastName) return true;
    if (birthDate !== student.birthDate) return true;

    if (guardians.length !== student.guardians.length) return true;
    for (let i = 0; i < guardians.length; i++) {
      const g = guardians[i]!;
      const orig = student.guardians[i];
      if (!orig) return true;
      if (g.relationship !== orig.relationship) return true;
      if ((g.relationshipCustom || '') !== (orig.relationshipCustom || '')) return true;
    }

    return false;
  }, [firstName, lastName, birthDate, guardians, student]);

  const handleRemoveGuardian = (guardianId: string) => {
    if (guardians.length <= 1) {
      notify.warning('Un élève doit obligatoirement conserver au moins un responsable légal.');
      return;
    }
    setGuardians((prev) => prev.filter((g) => g.guardianId !== guardianId));
  };

  const handleAddGuardians = (
    newGuardians: Array<{
      guardianId: string;
      fullName: string;
      email: string;
      initials: string;
      relationship: GuardianRelationship;
      relationshipCustom: string;
    }>
  ) => {
    setGuardians((prev) => [...prev, ...newGuardians]);
  };

  const handleCancel = () => {
    setFirstName(student.firstName);
    setLastName(student.lastName);
    setBirthDate(student.birthDate);
    setGuardians(
      student.guardians.map((g) => ({
        guardianId: g.guardian.id,
        fullName: g.guardian.fullName,
        email: g.guardian.email,
        initials: g.guardian.initials,
        relationship: g.relationship,
        relationshipCustom: g.relationshipCustom || '',
      }))
    );
    setIsEditing(false);
  };

  const handleSubmit = async (e?: FormEvent) => {
    if (e) e.preventDefault();

    if (!canEdit) {
      notify.error('Seuls les administrateurs sont autorisés à modifier un élève.');
      return;
    }

    if (!isDirty) return;

    if (!firstName.trim() || !lastName.trim() || !birthDate) {
      notify.warning('Veuillez renseigner le nom, le prénom et la date de naissance.');
      return;
    }

    if (guardians.length === 0) {
      notify.warning('Au moins un responsable légal est requis.');
      return;
    }

    setIsSaving(true);
    try {
      const payloadGuardians = guardians.map((g) => ({
        guardianId: g.guardianId,
        relationship: g.relationship,
        relationshipCustom:
          g.relationship === 'AUTRE' ? g.relationshipCustom.trim() : undefined,
      }));

      const updated = await studentService.updateStudent(student.id, {
        firstName: firstName.trim(),
        lastName: lastName.trim(),
        birthDate,
        guardians: payloadGuardians,
      });

      const dto = updated.toDTO();
      setStudent(dto);
      setIsEditing(false);
      notify.success('Informations de l’élève mises à jour avec succès.');
    } catch (err: unknown) {
      const msg =
        err instanceof Error ? err.message : 'Erreur lors de la mise à jour de l’élève.';
      notify.error(msg);
    } finally {
      setIsSaving(false);
    }
  };

  return (
    <div className="w-full flex flex-col gap-8 pb-12">
      {/* Barre supérieure : Bouton retour à gauche & Bouton(s) d'action à droite */}
      <div className="flex items-center justify-between">
        <Link
          href="/secure/eleves"
          className="inline-flex items-center gap-2 font-texte text-corps font-bold text-encre-2 hover:text-encre cursor-pointer outline-none group"
        >
          <motion.div
            whileHover={{ x: -4 }}
            whileTap={{ scale: 0.94 }}
            className="size-10 rounded-full bg-surface flex items-center justify-center text-encre"
          >
            <ArrowLeft className="size-5" />
          </motion.div>
          <span>Retour aux élèves</span>
        </Link>

        {/* Boutons d'action conditionnés aux droits admin avec transition fluide */}
        {canEdit && (
          <div className="flex items-center gap-2">
            {!isEditing ? (
              <motion.div
                key="btn-edit"
                initial={{ opacity: 0, scale: 0.95 }}
                animate={{ opacity: 1, scale: 1 }}
                exit={{ opacity: 0, scale: 0.95 }}
                transition={{ type: 'spring', stiffness: 450, damping: 25 }}
              >
                <Button
                  type="button"
                  variant="secondary"
                  onClick={() => setIsEditing(true)}
                >
                  <Pencil className="size-4" />
                  <span>Modifier</span>
                </Button>
              </motion.div>
            ) : (
              <motion.div
                key="btn-actions"
                initial={{ opacity: 0, scale: 0.95 }}
                animate={{ opacity: 1, scale: 1 }}
                exit={{ opacity: 0, scale: 0.95 }}
                transition={{ type: 'spring', stiffness: 450, damping: 25 }}
                className="flex items-center gap-2"
              >
                <Button
                  type="button"
                  variant="secondary"
                  onClick={handleCancel}
                  disabled={isSaving}
                >
                  <X className="size-4" />
                  <span>Annuler</span>
                </Button>

                <Button
                  type="button"
                  variant="primary"
                  onClick={() => handleSubmit()}
                  disabled={!isDirty || isSaving}
                >
                  <Check className="size-4" />
                  <span>{isSaving ? 'Enregistrement...' : 'Valider'}</span>
                </Button>
              </motion.div>
            )}
          </div>
        )}
      </div>

      {/* Section bandeau colorée en haut (identité élève et avatar agrandi, padding réduit) */}
      <section className="relative overflow-hidden p-6 md:p-7 rounded-xxl max-md:rounded-xl bg-accent text-sur-accent flex flex-col sm:flex-row sm:items-center justify-between gap-6">
        <div className="relative z-10 flex items-center gap-5 sm:gap-6">
          {/* Conteneur avec la forme pour la pp : plus grand, texte des initiales plus petit et équilibré */}
          <div className="relative size-24 sm:size-32 md:size-36 shrink-0 flex items-center justify-center">
            <svg viewBox="0 0 100 100" className="absolute inset-0 size-full fill-surface">
              <path d={forme('cookie9')} />
            </svg>
            <span className="relative font-titre text-section sm:text-titre font-black text-primaire select-none tracking-tight">
              {student.initials}
            </span>
          </div>

          <div className="flex flex-col min-w-0 gap-1">
            <h1 className="font-titre text-section sm:text-titre md:text-affiche font-black text-sur-accent tracking-tight leading-tight truncate">
              {student.fullName}
            </h1>
            <div className="flex items-center gap-2 font-texte text-corps font-bold text-sur-accent opacity-90">
              <Calendar className="size-4 shrink-0" />
              <span>
                {student.age} ans • Né(e) le {student.formattedBirthDate}
              </span>
            </div>
          </div>
        </div>

        {/* Décor animé continu avec plusieurs formes M3 Expressive à droite (composant partagé) */}
        <HeroShapesDecor compact />
      </section>

      {/* Conteneur principal de la fiche : consultation texte ou formulaire d'édition */}
      <div className="bg-surface rounded-xl p-7 md:p-9 flex flex-col gap-8">
        <form onSubmit={handleSubmit} className="flex flex-col gap-8">
          {/* Section Identité */}
          <div className="flex flex-col gap-4">
            <h2 className="font-titre text-carte font-bold text-encre">
              Identité de l’élève
            </h2>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              {/* Prénom */}
              <div className="flex flex-col gap-1.5">
                <label
                  htmlFor="detail-student-first-name"
                  className="font-texte text-etiquette font-bold text-encre-2"
                >
                  Prénom
                </label>
                <div className="min-h-12 flex items-center">
                  {isEditing ? (
                    <motion.div
                      key="edit-first-name"
                      initial={{ opacity: 0, y: 3 }}
                      animate={{ opacity: 1, y: 0 }}
                      exit={{ opacity: 0, y: -3 }}
                      transition={{ duration: 0.15 }}
                      className="w-full"
                    >
                      <Input
                        id="detail-student-first-name"
                        value={firstName}
                        onChange={(e) => setFirstName(e.target.value)}
                        disabled={isSaving}
                      />
                    </motion.div>
                  ) : (
                    <motion.p
                      key="view-first-name"
                      initial={{ opacity: 0, y: -3 }}
                      animate={{ opacity: 1, y: 0 }}
                      exit={{ opacity: 0, y: 3 }}
                      transition={{ duration: 0.15 }}
                      className="font-texte text-corps-l font-bold text-encre py-2.5"
                    >
                      {student.firstName}
                    </motion.p>
                  )}
                </div>
              </div>

              {/* Nom */}
              <div className="flex flex-col gap-1.5">
                <label
                  htmlFor="detail-student-last-name"
                  className="font-texte text-etiquette font-bold text-encre-2"
                >
                  Nom
                </label>
                <div className="min-h-12 flex items-center">
                  {isEditing ? (
                    <motion.div
                      key="edit-last-name"
                      initial={{ opacity: 0, y: 3 }}
                      animate={{ opacity: 1, y: 0 }}
                      exit={{ opacity: 0, y: -3 }}
                      transition={{ duration: 0.15 }}
                      className="w-full"
                    >
                      <Input
                        id="detail-student-last-name"
                        value={lastName}
                        onChange={(e) => setLastName(e.target.value)}
                        disabled={isSaving}
                      />
                    </motion.div>
                  ) : (
                    <motion.p
                      key="view-last-name"
                      initial={{ opacity: 0, y: -3 }}
                      animate={{ opacity: 1, y: 0 }}
                      exit={{ opacity: 0, y: 3 }}
                      transition={{ duration: 0.15 }}
                      className="font-texte text-corps-l font-bold text-encre py-2.5"
                    >
                      {student.lastName}
                    </motion.p>
                  )}
                </div>
              </div>
            </div>

            {/* Date de naissance */}
            <div className="flex flex-col gap-1.5 max-w-sm">
              <label
                htmlFor="detail-student-birth-date"
                className="font-texte text-etiquette font-bold text-encre-2"
              >
                Date de naissance
              </label>
              <div className="min-h-12 flex items-center">
                {isEditing ? (
                  <motion.div
                    key="edit-birth-date"
                    initial={{ opacity: 0, y: 3 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, y: -3 }}
                    transition={{ duration: 0.15 }}
                    className="w-full"
                  >
                    <Input
                      id="detail-student-birth-date"
                      type="date"
                      value={birthDate}
                      onChange={(e) => setBirthDate(e.target.value)}
                      disabled={isSaving}
                    />
                  </motion.div>
                ) : (
                  <motion.p
                    key="view-birth-date"
                    initial={{ opacity: 0, y: -3 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, y: 3 }}
                    transition={{ duration: 0.15 }}
                    className="font-texte text-corps-l font-bold text-encre py-2.5"
                  >
                    {student.formattedBirthDate} ({student.age} ans)
                  </motion.p>
                )}
              </div>
            </div>
          </div>

          {/* Section Responsables légaux */}
          <div className="flex flex-col gap-4">
            <div className="flex items-center justify-between gap-3">
              <div className="flex items-center gap-2">
                <Users className="size-5 text-encre" />
                <h2 className="font-titre text-carte font-bold text-encre">
                  Responsables légaux rattachés ({guardians.length})
                </h2>
              </div>

              {/* Bouton Ajouter visible en mode édition */}
              {isEditing && (
                <Button
                  type="button"
                  variant="secondary"
                  size="sm"
                  onClick={() => setIsAttachModalOpen(true)}
                >
                  <Plus className="size-4" />
                  <span>Ajouter</span>
                </Button>
              )}
            </div>

            <div className="flex flex-col gap-3">
              {guardians.map((g, index) => {
                const currentLabel =
                  g.relationship === 'AUTRE' && g.relationshipCustom
                    ? g.relationshipCustom
                    : RELATIONSHIP_LABELS[g.relationship] || 'Responsable légal';

                return (
                  <div
                    key={g.guardianId}
                    className="p-5 rounded-xl bg-surface-2 flex flex-col gap-3"
                  >
                    <div className="flex items-center justify-between gap-3">
                      <div className="flex items-center gap-3.5">
                        <div className="relative size-11 shrink-0 flex items-center justify-center">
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
                        <div className="flex flex-col min-w-0">
                          <span className="font-texte text-corps font-bold text-encre truncate">
                            {g.fullName}
                          </span>
                          <span className="font-texte text-etiquette text-encre-2 truncate">
                            {g.email}
                          </span>
                        </div>
                      </div>

                      <div className="flex items-center gap-2">
                        {/* Affichage du lien sous forme de badge en mode consultation */}
                        {!isEditing && (
                          <span className="px-3 py-1 rounded-full bg-surface text-encre font-texte text-etiquette font-bold">
                            {currentLabel}
                          </span>
                        )}

                        {/* Bouton pour enlever ce responsable en mode édition */}
                        {isEditing && (
                          <motion.button
                            type="button"
                            whileHover={{ scale: 1.08 }}
                            whileTap={{ scale: 0.92 }}
                            onClick={() => handleRemoveGuardian(g.guardianId)}
                            aria-label={`Retirer ${g.fullName}`}
                            className="size-9 rounded-full bg-surface text-encre-2 hover:text-rose hover:bg-rose/20 flex items-center justify-center cursor-pointer outline-none"
                          >
                            <Trash2 className="size-4" />
                          </motion.button>
                        )}
                      </div>
                    </div>

                    {/* Choix et modification du lien de parenté en mode édition */}
                    <AnimatePresence>
                      {isEditing && (
                        <motion.div
                          initial={{ opacity: 0, height: 0 }}
                          animate={{ opacity: 1, height: 'auto' }}
                          exit={{ opacity: 0, height: 0 }}
                          transition={{ duration: 0.2 }}
                          className="flex flex-col gap-2 pt-2 border-t border-trait/50"
                        >
                          <span className="font-texte text-mini font-bold text-encre-2">
                            Lien de parenté :
                          </span>
                          <div className="flex flex-wrap gap-1.5">
                            {RELATIONSHIPS.map((rel) => {
                              const isSelected = g.relationship === rel;
                              return (
                                <motion.button
                                  key={rel}
                                  type="button"
                                  whileHover={{ scale: 1.02 }}
                                  whileTap={{ scale: 0.98 }}
                                  onClick={() => {
                                    setGuardians((prev) =>
                                      prev.map((item, idx) =>
                                        idx === index ? { ...item, relationship: rel } : item
                                      )
                                    );
                                  }}
                                  className={`px-3 py-1 rounded-full font-texte text-etiquette font-bold cursor-pointer outline-none ${
                                    isSelected
                                      ? 'bg-primaire text-sur-primaire'
                                      : 'bg-surface text-encre-2 hover:text-encre'
                                  }`}
                                >
                                  {RELATIONSHIP_LABELS[rel]}
                                </motion.button>
                              );
                            })}
                          </div>

                          {g.relationship === 'AUTRE' && (
                            <div className="pt-1">
                              <Input
                                placeholder="Préciser le lien..."
                                value={g.relationshipCustom}
                                onChange={(e) => {
                                  const val = e.target.value;
                                  setGuardians((prev) =>
                                    prev.map((item, idx) =>
                                      idx === index ? { ...item, relationshipCustom: val } : item
                                    )
                                  );
                                }}
                              />
                            </div>
                          )}
                        </motion.div>
                      )}
                    </AnimatePresence>
                  </div>
                );
              })}
            </div>
          </div>
        </form>
      </div>

      {/* Modal d'ajout de responsables légaux */}
      <AttachGuardiansModal
        isOpen={isAttachModalOpen}
        onClose={() => setIsAttachModalOpen(false)}
        alreadyAttachedIds={guardians.map((g) => g.guardianId)}
        onConfirm={handleAddGuardians}
      />
    </div>
  );
}
