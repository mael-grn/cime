'use client';

import { useState, useEffect, useMemo } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { Search, Check, ChevronRight, ChevronLeft, UserPlus, X } from 'lucide-react';
import { Modal } from '@/components/ui/Modal';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { StepIndicator } from '@/components/ui/StepIndicator';
import { StepTransition } from '@/components/animations/StepTransition';
import { forme } from '@/utils/formes';
import { notify } from '@/components/ui/NotificationToast';
import { guardianService } from '@/services/GuardianService';
import { studentService } from '@/services/StudentService';
import { type GuardianDTO } from '@/models/Guardian';
import {
  type StudentDTO,
  type GuardianRelationship,
  RELATIONSHIP_LABELS,
} from '@/models/Student';
import { FullscreenSuccessAnimation } from './FullscreenSuccessAnimation';

export interface AddStudentModalProps {
  isOpen: boolean;
  onClose: () => void;
  onStudentAdded: (student: StudentDTO) => void;
}

interface GuardianSelection {
  guardian: GuardianDTO;
  relationship: GuardianRelationship;
  relationshipCustom: string;
}

const RELATIONSHIPS: GuardianRelationship[] = [
  'MERE',
  'PERE',
  'TUTEUR',
  'GRAND_MERE',
  'GRAND_PERE',
  'AUTRE',
];

const MODAL_STEPS = [
  { title: 'Identité' },
  { title: 'Responsables' },
  { title: 'Parenté' },
];

export function AddStudentModal({
  isOpen,
  onClose,
  onStudentAdded,
}: AddStudentModalProps) {
  // Étape courante (1, 2 ou 3) et direction de transition (1 ou -1)
  const [step, setStep] = useState<1 | 2 | 3>(1);
  const [direction, setDirection] = useState<1 | -1>(1);

  const goToStep = (nextStep: 1 | 2 | 3) => {
    setDirection(nextStep > step ? 1 : -1);
    setStep(nextStep);
  };

  // Étape 1 : Identité
  const [firstName, setFirstName] = useState('');
  const [lastName, setLastName] = useState('');
  const [birthDate, setBirthDate] = useState('');

  // Étape 2 : Responsables légaux
  const [guardians, setGuardians] = useState<GuardianDTO[]>([]);
  const [isLoadingGuardians, setIsLoadingGuardians] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');
  const [selectedMap, setSelectedMap] = useState<Record<string, GuardianSelection>>({});

  // Formulaire d'ajout rapide de responsable (Étape 2)
  const [isAddingNewGuardian, setIsAddingNewGuardian] = useState(false);
  const [newGuardianFirst, setNewGuardianFirst] = useState('');
  const [newGuardianLast, setNewGuardianLast] = useState('');
  const [newGuardianEmail, setNewGuardianEmail] = useState('');
  const [isSubmittingGuardian, setIsSubmittingGuardian] = useState(false);

  // Soumission finale et animation plein écran
  const [isSubmittingStudent, setIsSubmittingStudent] = useState(false);
  const [createdStudent, setCreatedStudent] = useState<StudentDTO | null>(null);
  const [showCelebration, setShowCelebration] = useState(false);

  // Réinitialisation lors de l'ouverture
  useEffect(() => {
    if (isOpen) {
      setStep(1);
      setDirection(1);
      setFirstName('');
      setLastName('');
      setBirthDate('');
      setSearchQuery('');
      setSelectedMap({});
      setIsAddingNewGuardian(false);
      setNewGuardianFirst('');
      setNewGuardianLast('');
      setNewGuardianEmail('');
      setCreatedStudent(null);
      setShowCelebration(false);

      // Chargement initial des responsables
      loadGuardians();
    }
  }, [isOpen]);

  const loadGuardians = async () => {
    setIsLoadingGuardians(true);
    try {
      const list = await guardianService.getGuardians();
      setGuardians(list.map((g) => g.toDTO()));
    } catch {
      notify.error('Impossible de charger les responsables légaux enregistrés.');
    } finally {
      setIsLoadingGuardians(false);
    }
  };

  // Filtrage réactif de la liste des responsables
  const filteredGuardians = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return guardians;
    return guardians.filter(
      (g) =>
        g.firstName.toLowerCase().includes(q) ||
        g.lastName.toLowerCase().includes(q) ||
        g.email.toLowerCase().includes(q)
    );
  }, [guardians, searchQuery]);

  // Bascule de sélection d'un responsable
  const toggleGuardian = (guardian: GuardianDTO) => {
    setSelectedMap((prev) => {
      const next = { ...prev };
      if (next[guardian.id]) {
        delete next[guardian.id];
      } else {
        next[guardian.id] = {
          guardian,
          relationship: 'MERE',
          relationshipCustom: '',
        };
      }
      return next;
    });
  };

  // Création rapide d'un nouveau responsable
  const handleCreateGuardian = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!newGuardianFirst.trim() || !newGuardianLast.trim() || !newGuardianEmail.trim()) {
      notify.warning('Veuillez renseigner le nom, prénom et email du responsable.');
      return;
    }

    setIsSubmittingGuardian(true);
    try {
      const created = await guardianService.createGuardian({
        firstName: newGuardianFirst,
        lastName: newGuardianLast,
        email: newGuardianEmail,
      });

      const dto = created.toDTO();
      setGuardians((prev) => [dto, ...prev]);

      // Sélectionner automatiquement le nouveau responsable
      setSelectedMap((prev) => ({
        ...prev,
        [dto.id]: {
          guardian: dto,
          relationship: 'MERE',
          relationshipCustom: '',
        },
      }));

      // Réinitialiser le formulaire
      setNewGuardianFirst('');
      setNewGuardianLast('');
      setNewGuardianEmail('');
      setIsAddingNewGuardian(false);

      notify.success(`${dto.fullName} a été enregistré et sélectionné.`);
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : 'Erreur lors de l’enregistrement.';
      notify.error(msg);
    } finally {
      setIsSubmittingGuardian(false);
    }
  };

  // Validation des étapes
  const isStep1Valid =
    firstName.trim().length > 0 &&
    lastName.trim().length > 0 &&
    birthDate.trim().length > 0;

  const selectedCount = Object.keys(selectedMap).length;
  const isStep2Valid = selectedCount >= 1;

  // Soumission finale de l'élève
  const handleSubmitStudent = async () => {
    if (!isStep1Valid || !isStep2Valid) return;

    setIsSubmittingStudent(true);
    try {
      const payloadGuardians = Object.values(selectedMap).map((item) => ({
        guardianId: item.guardian.id,
        relationship: item.relationship,
        relationshipCustom:
          item.relationship === 'AUTRE' ? item.relationshipCustom.trim() : undefined,
      }));

      const newStudent = await studentService.createStudent({
        firstName,
        lastName,
        birthDate,
        guardians: payloadGuardians,
      });

      const dto = newStudent.toDTO();
      setCreatedStudent(dto);
      setShowCelebration(true);
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : 'Impossible de créer l’élève.';
      notify.error(msg);
    } finally {
      setIsSubmittingStudent(false);
    }
  };

  const handleCelebrationFinished = () => {
    setShowCelebration(false);
    if (createdStudent) {
      onStudentAdded(createdStudent);
      notify.success(`${createdStudent.fullName} a été ajouté avec succès.`);
    }
    onClose();
  };

  return (
    <>
      <Modal isOpen={isOpen && !showCelebration} onClose={onClose} maxWidth="max-w-2xl">
        <div className="flex flex-col gap-6">
          {/* En-tête avec indicateur d'étapes animé et réutilisable */}
          <div className="flex flex-col gap-3">
            <div className="flex items-center justify-between">
              <h2 className="font-titre text-section text-encre">Ajouter un élève</h2>
            </div>
            <StepIndicator
              totalSteps={3}
              currentStep={step}
              steps={MODAL_STEPS}
            />
          </div>

          {/* ============================================================== */}
          {/* CONTENU MULTI-ÉTAPES AVEC TRANSITIONS FLUIDES & HAUTEUR STABLE */}
          {/* ============================================================== */}
          <StepTransition
            stepKey={step}
            direction={direction}
            height={step === 2 && isAddingNewGuardian ? 580 : 420}
          >
            {/* ÉTAPE 1 : Identité de l'élève */}
            {step === 1 && (
              <div className="flex flex-col gap-5 size-full py-2 justify-center">
                <div className="flex flex-col gap-1.5">
                  <label htmlFor="student-first-name" className="font-texte text-etiquette font-bold text-encre">
                    Prénom
                  </label>
                  <Input
                    id="student-first-name"
                    placeholder="Ex : Lucas"
                    value={firstName}
                    onChange={(e) => setFirstName(e.target.value)}
                    autoFocus
                  />
                </div>

                <div className="flex flex-col gap-1.5">
                  <label htmlFor="student-last-name" className="font-texte text-etiquette font-bold text-encre">
                    Nom
                  </label>
                  <Input
                    id="student-last-name"
                    placeholder="Ex : Martin"
                    value={lastName}
                    onChange={(e) => setLastName(e.target.value)}
                  />
                </div>

                <div className="flex flex-col gap-1.5">
                  <label htmlFor="student-birth-date" className="font-texte text-etiquette font-bold text-encre">
                    Date de naissance
                  </label>
                  <Input
                    id="student-birth-date"
                    type="date"
                    value={birthDate}
                    onChange={(e) => setBirthDate(e.target.value)}
                  />
                </div>
              </div>
            )}

            {/* ÉTAPE 2 : Responsables légaux */}
            {step === 2 && (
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

                {/* Liste réorganisée avec transition Framer Motion */}
                <div className="flex-1 min-h-0 overflow-y-auto pr-1 flex flex-col gap-2">
                  {isLoadingGuardians ? (
                    <div className="py-8 text-center font-texte text-corps font-bold text-encre-2">
                      Chargement des responsables...
                    </div>
                  ) : filteredGuardians.length === 0 ? (
                    <div className="py-8 text-center flex flex-col items-center gap-2">
                      <p className="font-texte text-corps font-bold text-encre-2">
                        Aucun responsable légal trouvé.
                      </p>
                      <p className="font-texte text-etiquette text-encre-2">
                        Cliquez sur « Nouveau » ci-dessus pour en ajouter un.
                      </p>
                    </div>
                  ) : (
                    <motion.div layout className="flex flex-col gap-2">
                      {filteredGuardians.map((g) => {
                        const isSelected = Boolean(selectedMap[g.id]);

                        return (
                          <motion.button
                            key={g.id}
                            layout
                            type="button"
                            onClick={() => toggleGuardian(g)}
                            whileHover={{ scale: 1.01 }}
                            whileTap={{ scale: 0.99 }}
                            className={`flex items-center justify-between p-3 rounded-xl cursor-pointer text-left outline-none focus-visible:ring-2 focus-visible:ring-primaire ${
                              isSelected
                                ? 'bg-accent/40 ring-2 ring-inset ring-primaire'
                                : 'bg-surface-2 hover:bg-surface-2/80'
                            }`}
                          >
                            <div className="flex items-center gap-3 min-w-0">
                              {/* Avatar 3D Flip Card */}
                              <div className="relative size-11 shrink-0 [perspective:600px]">
                                <motion.div
                                  animate={{ rotateY: isSelected ? 180 : 0 }}
                                  transition={{ type: 'spring', stiffness: 450, damping: 26 }}
                                  className="relative size-full [transform-style:preserve-3d]"
                                >
                                  {/* Recto : Forme pastel et initiales */}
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

                                  {/* Verso : Icône Check Material Expressive */}
                                  <div className="absolute inset-0 size-full flex items-center justify-center [backface-visibility:hidden] [transform:rotateY(180deg)]">
                                    <svg
                                      viewBox="0 0 100 100"
                                      className="absolute inset-0 size-full fill-menthe"
                                    >
                                      <path d={forme('trefle')} />
                                    </svg>
                                    <Check className="relative z-10 size-5 text-sur-menthe stroke-[3]" />
                                  </div>
                                </motion.div>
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

                            <div className="ml-3 shrink-0">
                              <span
                                className={`font-texte text-etiquette font-bold px-2.5 py-1 rounded-full ${
                                  isSelected
                                    ? 'bg-menthe text-sur-menthe'
                                    : 'bg-surface text-encre-2'
                                }`}
                              >
                                {isSelected ? 'Sélectionné' : 'Choisir'}
                              </span>
                            </div>
                          </motion.button>
                        );
                      })}
                    </motion.div>
                  )}
                </div>

                {/* Indicateur de sélection minimale */}
                <div className="flex items-center justify-between text-etiquette font-bold text-encre-2 px-1 shrink-0">
                  <span>
                    {selectedCount === 0
                      ? 'Sélectionnez au moins 1 responsable légal'
                      : `${selectedCount} responsable(s) sélectionné(s)`}
                  </span>
                </div>
              </div>
            )}

            {/* ÉTAPE 3 : Statuts & Liens de parenté */}
            {step === 3 && (
              <div className="flex flex-col gap-4 py-1 size-full min-h-0">
                <p className="font-texte text-etiquette font-bold text-encre-2 shrink-0">
                  Définissez le lien de parenté pour chaque responsable avec {firstName || 'l’élève'} :
                </p>

                <div className="flex-1 min-h-0 overflow-y-auto pr-1 flex flex-col gap-3">
                  {Object.values(selectedMap).map(({ guardian, relationship, relationshipCustom }) => (
                    <div
                      key={guardian.id}
                      className="p-4 rounded-xl bg-surface-2 flex flex-col gap-3"
                    >
                      <div className="flex items-center gap-3">
                        <div className="relative size-9 shrink-0 flex items-center justify-center">
                          <svg viewBox="0 0 100 100" className="absolute inset-0 size-full fill-accent">
                            <path d={forme('trefle')} />
                          </svg>
                          <span className="relative font-titre text-etiquette font-extrabold text-sur-accent select-none">
                            {guardian.initials}
                          </span>
                        </div>
                        <div className="flex flex-col min-w-0">
                          <span className="font-texte text-corps font-bold text-encre truncate">
                            {guardian.fullName}
                          </span>
                          <span className="font-texte text-etiquette text-encre-2 truncate">
                            {guardian.email}
                          </span>
                        </div>
                      </div>

                      {/* Choix des relations sous forme de puces interactives sans Tailwind transition-* */}
                      <div className="flex flex-wrap gap-2">
                        {RELATIONSHIPS.map((rel) => {
                          const isRelSelected = relationship === rel;
                          return (
                            <motion.button
                              key={rel}
                              type="button"
                              whileHover={{ scale: 1.02 }}
                              whileTap={{ scale: 0.98 }}
                              onClick={() => {
                                setSelectedMap((prev) => ({
                                  ...prev,
                                  [guardian.id]: {
                                    ...prev[guardian.id]!,
                                    relationship: rel,
                                  },
                                }));
                              }}
                              className={`px-3 py-1.5 rounded-full font-texte text-etiquette font-bold cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire ${
                                isRelSelected
                                  ? 'bg-primaire text-sur-primaire'
                                  : 'bg-surface text-encre-2 hover:text-encre'
                              }`}
                            >
                              {RELATIONSHIP_LABELS[rel]}
                            </motion.button>
                          );
                        })}
                      </div>

                      {/* Champ de précision si "Autre" est choisi */}
                      {relationship === 'AUTRE' && (
                        <motion.div
                          initial={{ opacity: 0, height: 0 }}
                          animate={{ opacity: 1, height: 'auto' }}
                          className="mt-1"
                        >
                          <Input
                            placeholder="Préciser le lien (ex: Oncle, Tante, Famille d’accueil...)"
                            value={relationshipCustom}
                            onChange={(e) => {
                              const val = e.target.value;
                              setSelectedMap((prev) => ({
                                ...prev,
                                [guardian.id]: {
                                  ...prev[guardian.id]!,
                                  relationshipCustom: val,
                                },
                              }));
                            }}
                            autoFocus
                          />
                        </motion.div>
                      )}
                    </div>
                  ))}
                </div>
              </div>
            )}
          </StepTransition>

          {/* ============================================================== */}
          {/* BARRE D'ACTIONS INFÉRIEURE */}
          {/* ============================================================== */}
          <div className="flex items-center justify-between border-t border-trait pt-5 mt-2">
            {step === 1 ? (
              <Button type="button" variant="secondary" onClick={onClose}>
                Fermer
              </Button>
            ) : (
              <Button
                type="button"
                variant="secondary"
                onClick={() => goToStep((step - 1) as 1 | 2)}
              >
                <ChevronLeft className="size-4" />
                Précédent
              </Button>
            )}

            {step === 1 && (
              <Button
                type="button"
                disabled={!isStep1Valid}
                onClick={() => goToStep(2)}
              >
                Suivant
                <ChevronRight className="size-4" />
              </Button>
            )}

            {step === 2 && (
              <Button
                type="button"
                disabled={!isStep2Valid}
                onClick={() => goToStep(3)}
              >
                Suivant
                <ChevronRight className="size-4" />
              </Button>
            )}

            {step === 3 && (
              <Button
                type="button"
                disabled={isSubmittingStudent}
                onClick={handleSubmitStudent}
              >
                {isSubmittingStudent ? 'Enregistrement...' : 'Enregistrer l’élève'}
              </Button>
            )}
          </div>
        </div>
      </Modal>

      {/* Animation de validation festive plein écran */}
      <FullscreenSuccessAnimation
        isOpen={showCelebration}
        studentName={createdStudent?.fullName || `${firstName} ${lastName}`}
        onComplete={handleCelebrationFinished}
      />
    </>
  );
}
