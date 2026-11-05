'use client';

import { useState, useEffect, type FormEvent } from 'react';
import { motion } from 'framer-motion';
import { Calendar, Users } from 'lucide-react';
import { RightDrawer } from '@/components/layout/RightDrawer';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { forme } from '@/utils/formes';
import { notify } from '@/components/ui/NotificationToast';
import { studentService } from '@/services/StudentService';
import {
  type StudentDTO,
  type GuardianRelationship,
  RELATIONSHIP_LABELS,
} from '@/models/Student';

export interface StudentDrawerProps {
  isOpen: boolean;
  onClose: () => void;
  student: StudentDTO | null;
  onStudentUpdated: (updatedStudent: StudentDTO) => void;
}

const RELATIONSHIPS: GuardianRelationship[] = [
  'MERE',
  'PERE',
  'TUTEUR',
  'GRAND_MERE',
  'GRAND_PERE',
  'AUTRE',
];

export function StudentDrawer({
  isOpen,
  onClose,
  student,
  onStudentUpdated,
}: StudentDrawerProps) {
  const [firstName, setFirstName] = useState('');
  const [lastName, setLastName] = useState('');
  const [birthDate, setBirthDate] = useState('');
  const [guardians, setGuardians] = useState<
    Array<{
      guardianId: string;
      fullName: string;
      email: string;
      initials: string;
      relationship: GuardianRelationship;
      relationshipCustom: string;
    }>
  >([]);
  const [isSaving, setIsSaving] = useState(false);
  const [displayedStudent, setDisplayedStudent] = useState<StudentDTO | null>(student);

  // Initialisation à l'ouverture pour l'élève sélectionné
  useEffect(() => {
    if (student) {
      setDisplayedStudent(student);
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
    }
  }, [student]);

  const activeStudent = student || displayedStudent;

  if (!activeStudent) {
    return null;
  }

  const handleSubmit = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();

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

      const updated = await studentService.updateStudent(activeStudent.id, {
        firstName: firstName.trim(),
        lastName: lastName.trim(),
        birthDate,
        guardians: payloadGuardians,
      });

      const dto = updated.toDTO();
      onStudentUpdated(dto);
      notify.success('Informations de l’élève mises à jour avec succès.');
      onClose();
    } catch (err: unknown) {
      const msg =
        err instanceof Error ? err.message : 'Erreur lors de la mise à jour de l’élève.';
      notify.error(msg);
    } finally {
      setIsSaving(false);
    }
  };

  return (
    <RightDrawer
      isOpen={isOpen}
      onClose={onClose}
      title="Dossier élève"
      subtitle={`${activeStudent.fullName} • Registre scolaire`}
      width="max-w-xl"
    >
      <form onSubmit={handleSubmit} className="flex flex-col gap-6">
        {/* En-tête résumé élève avec avatar cookie9 */}
        <div className="flex items-center gap-4 p-4 rounded-xl bg-surface-2 ring-1 ring-inset ring-trait">
          <div className="relative size-14 shrink-0 flex items-center justify-center">
            <svg viewBox="0 0 100 100" className="absolute inset-0 size-full fill-menthe">
              <path d={forme('cookie9')} />
            </svg>
            <span className="relative font-titre text-section font-extrabold text-sur-menthe select-none">
              {activeStudent.initials}
            </span>
          </div>

          <div className="flex flex-col min-w-0">
            <h3 className="font-titre text-carte font-extrabold text-encre truncate">
              {activeStudent.fullName}
            </h3>
            <div className="flex items-center gap-1.5 font-texte text-etiquette font-bold text-encre-2 mt-0.5">
              <Calendar className="size-3.5 shrink-0" />
              <span>
                {activeStudent.age} ans • {activeStudent.formattedBirthDate}
              </span>
            </div>
          </div>
        </div>

        {/* Section Identité */}
        <div className="flex flex-col gap-4">
          <h4 className="font-titre text-corps-l font-bold text-encre border-b border-trait pb-2">
            Identité de l’élève
          </h4>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div className="flex flex-col gap-1.5">
              <label htmlFor="drawer-student-first-name" className="font-texte text-etiquette font-bold text-encre">
                Prénom
              </label>
              <Input
                id="drawer-student-first-name"
                value={firstName}
                onChange={(e) => setFirstName(e.target.value)}
                disabled={isSaving}
              />
            </div>

            <div className="flex flex-col gap-1.5">
              <label htmlFor="drawer-student-last-name" className="font-texte text-etiquette font-bold text-encre">
                Nom
              </label>
              <Input
                id="drawer-student-last-name"
                value={lastName}
                onChange={(e) => setLastName(e.target.value)}
                disabled={isSaving}
              />
            </div>
          </div>

          <div className="flex flex-col gap-1.5">
            <label htmlFor="drawer-student-birth-date" className="font-texte text-etiquette font-bold text-encre">
              Date de naissance
            </label>
            <Input
              id="drawer-student-birth-date"
              type="date"
              value={birthDate}
              onChange={(e) => setBirthDate(e.target.value)}
              disabled={isSaving}
            />
          </div>
        </div>

        {/* Section Responsables légaux */}
        <div className="flex flex-col gap-4">
          <div className="flex items-center gap-2 border-b border-trait pb-2">
            <Users className="size-4 text-encre-2" />
            <h4 className="font-titre text-corps-l font-bold text-encre">
              Responsables légaux rattachés ({guardians.length})
            </h4>
          </div>

          <div className="flex flex-col gap-3">
            {guardians.map((g, index) => (
              <div
                key={g.guardianId}
                className="p-4 rounded-xl bg-surface-2 ring-1 ring-inset ring-trait/60 flex flex-col gap-3"
              >
                <div className="flex items-center gap-3">
                  <div className="relative size-10 shrink-0 flex items-center justify-center">
                    <svg viewBox="0 0 100 100" className="absolute inset-0 size-full fill-accent">
                      <path d={forme('cookie4')} />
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

                {/* Sélecteur de lien de parenté */}
                <div className="flex flex-col gap-2">
                  <span className="font-texte text-etiquette font-bold text-encre-2">
                    Lien de parenté :
                  </span>
                  <div className="flex flex-wrap gap-2">
                    {RELATIONSHIPS.map((rel) => {
                      const isRelSelected = g.relationship === rel;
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

                  {/* Précision si AUTRE */}
                  {g.relationship === 'AUTRE' && (
                    <div className="mt-1">
                      <Input
                        placeholder="Préciser le lien (ex: Tante, Oncle...)"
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
                </div>
              </div>
            ))}
          </div>
        </div>

        {/* Boutons d'action */}
        <div className="flex items-center justify-end gap-3 pt-4 border-t border-trait mt-2">
          <Button type="button" variant="secondary" onClick={onClose} disabled={isSaving}>
            Annuler
          </Button>
          <Button type="submit" disabled={isSaving}>
            {isSaving ? 'Enregistrement...' : 'Enregistrer les modifications'}
          </Button>
        </div>
      </form>
    </RightDrawer>
  );
}
