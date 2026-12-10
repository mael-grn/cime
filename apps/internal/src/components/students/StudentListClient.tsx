'use client';

import { useState, useMemo } from 'react';
import { useRouter } from 'next/navigation';
import { motion, AnimatePresence } from 'framer-motion';
import { Plus, Search, GraduationCap, Calendar } from 'lucide-react';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { EntityCard } from '@/components/ui/EntityCard';
import { forme } from '@/utils/formes';
import { type StudentDTO } from '@/models/Student';
import { AddStudentModal } from './AddStudentModal';

export interface StudentListClientProps {
  initialStudents?: StudentDTO[];
}

export function StudentListClient({ initialStudents = [] }: StudentListClientProps) {
  const router = useRouter();
  const [students, setStudents] = useState<StudentDTO[]>(initialStudents);
  const [searchQuery, setSearchQuery] = useState('');
  const [isModalOpen, setIsModalOpen] = useState(false);

  const handleStudentAdded = (newStudent: StudentDTO) => {
    setStudents((prev) => [newStudent, ...prev]);
  };

  const handleStudentClick = (studentId: string) => {
    router.push(`/secure/eleves/${studentId}`);
  };

  const filteredStudents = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return students;
    return students.filter(
      (s) =>
        s.firstName.toLowerCase().includes(q) ||
        s.lastName.toLowerCase().includes(q) ||
        s.guardians.some((g) => g.guardian.fullName.toLowerCase().includes(q))
    );
  }, [students, searchQuery]);

  return (
    <div className="w-full flex flex-col gap-6">
      {/* Barre supérieure : Titre et bouton d'action */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <h1 className="font-titre text-titre max-md:text-section font-extrabold text-encre">
          Élèves
        </h1>

        <Button
          type="button"
          onClick={() => setIsModalOpen(true)}
          className="self-start sm:self-auto"
        >
          <Plus className="size-5" />
          Ajouter un élève
        </Button>
      </div>

      {/* Barre de recherche et compteur d'élèves */}
      {(students.length > 0 || searchQuery.length > 0) && (
        <div className="flex items-center gap-3">
          <div className="relative w-full max-w-md">
            <Search className="absolute left-4 top-1/2 -translate-y-1/2 size-5 text-encre-2 pointer-events-none" />
            <Input
              placeholder="Rechercher par élève ou responsable..."
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              className="pl-12"
            />
          </div>

          <div className="h-12 px-4 rounded-champ bg-surface-2 text-encre-2 ring-1 ring-inset ring-trait/40 font-texte text-etiquette font-bold flex items-center justify-center shrink-0">
            {students.length} {students.length <= 1 ? 'élève' : 'élèves'}
          </div>
        </div>
      )}

      {/* Zone de contenu : Liste ou état vide */}
      {students.length === 0 ? (
        /* État vide initial */
        <motion.div
          initial={{ opacity: 0, y: 10 }}
          animate={{ opacity: 1, y: 0 }}
          className="w-full p-12 rounded-xl bg-surface flex flex-col items-center justify-center text-center gap-4 mt-2"
        >
          <div className="relative size-20 flex items-center justify-center">
            <svg viewBox="0 0 100 100" className="absolute inset-0 size-full fill-accent">
              <path d={forme('cookie9')} />
            </svg>
            <GraduationCap className="relative z-10 size-10 text-sur-accent" />
          </div>
          <div className="flex flex-col gap-1 max-w-md">
            <h2 className="font-titre text-carte font-bold text-encre">
              Aucun élève inscrit
            </h2>
            <p className="font-texte text-corps font-bold text-encre-2">
              Le registre scolaire est actuellement vide. Commencez par enregistrer le premier élève de l’établissement.
            </p>
          </div>
          <Button type="button" onClick={() => setIsModalOpen(true)} className="mt-2">
            <Plus className="size-5" />
            Ajouter un élève
          </Button>
        </motion.div>
      ) : filteredStudents.length === 0 ? (
        /* Aucun résultat de recherche */
        <div className="w-full p-12 text-center font-texte text-corps font-bold text-encre-2">
          Aucun élève ne correspond à votre recherche « {searchQuery} ».
        </div>
      ) : (
        /* Grille des élèves avec animation Framer Motion */
        <motion.div layout className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          <AnimatePresence>
            {filteredStudents.map((student) => (
              <EntityCard
                key={student.id}
                title={student.fullName}
                initials={student.initials}
                avatarShape="cookie9"
                avatarTonFill="fill-accent"
                avatarTonEncre="text-sur-accent"
                ariaLabel={`Dossier élève de ${student.fullName}`}
                onClick={() => handleStudentClick(student.id)}
                subtitle={
                  <div className="flex items-center gap-1.5 font-texte text-etiquette font-bold text-encre-2">
                    <Calendar className="size-3.5 shrink-0" />
                    <span>{student.age} ans • {student.formattedBirthDate}</span>
                  </div>
                }
              />
            ))}
          </AnimatePresence>
        </motion.div>
      )}

      {/* Modal d'ajout d'élève en étapes */}
      <AddStudentModal
        isOpen={isModalOpen}
        onClose={() => setIsModalOpen(false)}
        onStudentAdded={handleStudentAdded}
      />
    </div>
  );
}
