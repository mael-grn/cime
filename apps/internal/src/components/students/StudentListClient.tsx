'use client';

import { useState, useMemo } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { Plus, Search, GraduationCap, Calendar, Users } from 'lucide-react';
import { Button } from '@/components/ui/Button';
import { Input } from '@/components/ui/Input';
import { forme } from '@/utils/formes';
import { type StudentDTO } from '@/models/Student';
import { AddStudentModal } from './AddStudentModal';
import { StudentDrawer } from './StudentDrawer';

export interface StudentListClientProps {
  initialStudents?: StudentDTO[];
}

export function StudentListClient({ initialStudents = [] }: StudentListClientProps) {
  const [students, setStudents] = useState<StudentDTO[]>(initialStudents);
  const [searchQuery, setSearchQuery] = useState('');
  const [isModalOpen, setIsModalOpen] = useState(false);
  const [selectedStudent, setSelectedStudent] = useState<StudentDTO | null>(null);

  const handleStudentAdded = (newStudent: StudentDTO) => {
    setStudents((prev) => [newStudent, ...prev]);
  };

  const handleStudentUpdated = (updatedStudent: StudentDTO) => {
    setStudents((prev) =>
      prev.map((s) => (s.id === updatedStudent.id ? updatedStudent : s))
    );
    setSelectedStudent(updatedStudent);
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
      {/* Barre supérieure : Titre, compteur et bouton d'action */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div className="flex items-center gap-3">
          <h1 className="font-titre text-titre max-md:text-section font-extrabold text-encre">
            Élèves
          </h1>
          <span className="font-texte text-etiquette font-bold px-3 py-1 rounded-full bg-surface-2 text-encre-2">
            {students.length} {students.length <= 1 ? 'élève' : 'élèves'}
          </span>
        </div>

        <Button
          type="button"
          onClick={() => setIsModalOpen(true)}
          className="self-start sm:self-auto"
        >
          <Plus className="size-5" />
          Ajouter un élève
        </Button>
      </div>

      {/* Barre de recherche si des élèves sont présents */}
      {(students.length > 0 || searchQuery.length > 0) && (
        <div className="relative w-full max-w-md">
          <Search className="absolute left-4 top-1/2 -translate-y-1/2 size-5 text-encre-2 pointer-events-none" />
          <Input
            placeholder="Rechercher par élève ou responsable..."
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            className="pl-12"
          />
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
              <motion.div
                key={student.id}
                layout
                role="button"
                tabIndex={0}
                aria-label={`Dossier élève de ${student.fullName}`}
                onClick={() => setSelectedStudent(student)}
                onKeyDown={(e) => {
                  if (e.key === 'Enter' || e.key === ' ') {
                    e.preventDefault();
                    setSelectedStudent(student);
                  }
                }}
                whileHover={{ y: -3 }}
                whileTap={{ scale: 0.99 }}
                initial={{ opacity: 0, scale: 0.96 }}
                animate={{ opacity: 1, scale: 1 }}
                exit={{ opacity: 0, scale: 0.96 }}
                transition={{ type: 'spring', stiffness: 350, damping: 25 }}
                className="p-5 rounded-xl bg-surface flex flex-col gap-4 relative overflow-hidden cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire ring-1 ring-inset ring-trait/60 hover:ring-trait"
              >
                <div className="flex items-center gap-3.5">
                  {/* Avatar élève avec forme organique plus ronde (cookie9) */}
                  <div className="relative size-12 shrink-0 flex items-center justify-center">
                    <svg viewBox="0 0 100 100" className="absolute inset-0 size-full fill-menthe">
                      <path d={forme('cookie9')} />
                    </svg>
                    <span className="relative font-titre text-carte font-extrabold text-sur-menthe select-none">
                      {student.initials}
                    </span>
                  </div>

                  <div className="flex flex-col min-w-0">
                    <h3 className="font-titre text-carte font-extrabold text-encre truncate">
                      {student.fullName}
                    </h3>
                    <div className="flex items-center gap-1.5 font-texte text-etiquette font-bold text-encre-2 mt-0.5">
                      <Calendar className="size-3.5 shrink-0" />
                      <span>{student.age} ans • {student.formattedBirthDate}</span>
                    </div>
                  </div>
                </div>

                {/* Responsables légaux */}
                <div className="flex flex-col gap-1.5 border-t border-trait pt-3 mt-1">
                  <div className="flex items-center gap-1 font-texte text-etiquette font-bold text-encre-2">
                    <Users className="size-3.5" />
                    <span>Responsables légaux :</span>
                  </div>

                  <div className="flex flex-wrap gap-1.5 mt-0.5">
                    {student.guardians.map((g) => (
                      <span
                        key={g.guardian.id}
                        className="font-texte text-etiquette font-bold px-2.5 py-1 rounded-full bg-surface-2 text-encre"
                      >
                        {g.relationshipLabel} : {g.guardian.fullName}
                      </span>
                    ))}
                  </div>
                </div>
              </motion.div>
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

      {/* Menu latéral de consultation et modification d'élève */}
      <StudentDrawer
        isOpen={Boolean(selectedStudent)}
        onClose={() => setSelectedStudent(null)}
        student={selectedStudent}
        onStudentUpdated={handleStudentUpdated}
      />
    </div>
  );
}
