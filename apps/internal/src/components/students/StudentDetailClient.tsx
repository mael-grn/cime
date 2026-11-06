'use client';

import { useState, type FormEvent } from 'react';
import Link from 'next/link';
import { motion } from 'framer-motion';
import { ArrowLeft, Calendar, Users } from 'lucide-react';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { forme } from '@/utils/formes';
import { MorphingForme } from '@/components/animations/MorphingForme';
import { notify } from '@/components/ui/NotificationToast';
import { studentService } from '@/services/StudentService';
import {
  type StudentDTO,
  type GuardianRelationship,
  RELATIONSHIP_LABELS,
} from '@/models/Student';

export interface StudentDetailClientProps {
  initialStudent: StudentDTO;
}

const RELATIONSHIPS: GuardianRelationship[] = [
  'MERE',
  'PERE',
  'TUTEUR',
  'GRAND_MERE',
  'GRAND_PERE',
  'AUTRE',
];

export function StudentDetailClient({ initialStudent }: StudentDetailClientProps) {
  const [student, setStudent] = useState<StudentDTO>(initialStudent);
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

      const updated = await studentService.updateStudent(student.id, {
        firstName: firstName.trim(),
        lastName: lastName.trim(),
        birthDate,
        guardians: payloadGuardians,
      });

      const dto = updated.toDTO();
      setStudent(dto);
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
      {/* Bouton retour en haut à gauche */}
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

        {/* Décor animé continu avec plusieurs formes M3 Expressive à droite */}
        <div
          aria-hidden="true"
          className="relative sm:h-36 sm:w-80 max-sm:h-24 max-sm:w-full pointer-events-none overflow-hidden flex items-center justify-end"
        >
          {/* Forme 1 : Morphing continu fluide en boucle */}
          <div className="absolute -right-4 -top-6 size-44 max-sm:size-28">
            <MorphingForme
              suite={['cookie9', 'trefle', 'soleil', 'fleur', 'cookie7', 'pentagone']}
              dureeMorph={12}
              tourne={true}
              dureeTourne={28}
              className="size-full fill-peche opacity-80"
            />
          </div>

          {/* Forme 2 : Soleil ciel tournant */}
          <div className="absolute right-28 bottom-1 size-16 max-sm:size-10">
            <MorphingForme
              nom="soleil"
              tourne={true}
              dureeTourne={18}
              className="size-full fill-ciel opacity-85"
            />
          </div>

          {/* Forme 3 : Trèfle menthe avec flottement doux */}
          <motion.div
            animate={{ y: [-4, 5, -4], rotate: [0, 8, 0] }}
            transition={{ duration: 5, repeat: Infinity, ease: 'easeInOut' }}
            className="absolute right-44 top-2 size-12 max-sm:size-8"
          >
            <MorphingForme
              nom="trefle"
              className="size-full fill-menthe opacity-80"
            />
          </motion.div>

          {/* Forme 4 : Pastille flottante citron */}
          <motion.div
            animate={{ y: [4, -5, 4], scale: [0.95, 1.05, 0.95] }}
            transition={{ duration: 4, repeat: Infinity, ease: 'easeInOut' }}
            className="absolute right-64 bottom-4 size-8 max-sm:hidden rounded-full bg-citron opacity-85"
          />
        </div>
      </section>

      {/* Conteneur principal du formulaire */}
      <div className="bg-surface rounded-xl p-7 md:p-9 flex flex-col gap-8">
        {/* Formulaire de consultation et modification */}
        <form onSubmit={handleSubmit} className="flex flex-col gap-8">
          {/* Section Identité */}
          <div className="flex flex-col gap-4">
            <h2 className="font-titre text-carte font-bold text-encre">
              Identité de l’élève
            </h2>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <div className="flex flex-col gap-1.5">
                <label
                  htmlFor="detail-student-first-name"
                  className="font-texte text-etiquette font-bold text-encre"
                >
                  Prénom
                </label>
                <Input
                  id="detail-student-first-name"
                  value={firstName}
                  onChange={(e) => setFirstName(e.target.value)}
                  disabled={isSaving}
                />
              </div>

              <div className="flex flex-col gap-1.5">
                <label
                  htmlFor="detail-student-last-name"
                  className="font-texte text-etiquette font-bold text-encre"
                >
                  Nom
                </label>
                <Input
                  id="detail-student-last-name"
                  value={lastName}
                  onChange={(e) => setLastName(e.target.value)}
                  disabled={isSaving}
                />
              </div>
            </div>

            <div className="flex flex-col gap-1.5 max-w-sm">
              <label
                htmlFor="detail-student-birth-date"
                className="font-texte text-etiquette font-bold text-encre"
              >
                Date de naissance
              </label>
              <Input
                id="detail-student-birth-date"
                type="date"
                value={birthDate}
                onChange={(e) => setBirthDate(e.target.value)}
                disabled={isSaving}
              />
            </div>
          </div>

          {/* Section Responsables légaux */}
          <div className="flex flex-col gap-4">
            <div className="flex items-center gap-2">
              <Users className="size-5 text-encre" />
              <h2 className="font-titre text-carte font-bold text-encre">
                Responsables légaux rattachés ({guardians.length})
              </h2>
            </div>

            <div className="flex flex-col gap-3">
              {guardians.map((g, index) => (
                <div
                  key={g.guardianId}
                  className="p-4 rounded-xl bg-surface-2 flex flex-col gap-3"
                >
                  <div className="flex items-center justify-between gap-3">
                    <div className="flex items-center gap-3">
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
                      <div className="flex flex-col min-w-0">
                        <span className="font-texte text-corps font-bold text-encre truncate">
                          {g.fullName}
                        </span>
                        <span className="font-texte text-etiquette text-encre-2 truncate">
                          {g.email}
                        </span>
                      </div>
                    </div>
                  </div>

                  {/* Choix du lien de parenté */}
                  <div className="flex flex-wrap gap-1.5 pt-1">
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
                </div>
              ))}
            </div>
          </div>

          {/* Bouton d'enregistrement */}
          <div className="flex items-center justify-end gap-3 pt-4 border-t border-trait">
            <Button type="submit" disabled={isSaving}>
              {isSaving ? 'Enregistrement...' : 'Enregistrer les modifications'}
            </Button>
          </div>
        </form>
      </div>
    </div>
  );
}
