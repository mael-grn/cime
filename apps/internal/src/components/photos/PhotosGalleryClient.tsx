'use client';

import { useState } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { Plus, Image as ImageIcon, Users, Calendar } from 'lucide-react';
import { Button } from '@/components/ui/Button';
import { MorphingForme } from '@/components/animations/MorphingForme';
import { AddPhotosModal } from '@/components/photos/AddPhotosModal';
import type { StudentDTO } from '@/models/Student';
import type { StudentPhotoDTO } from '@/models/StudentPhoto';

export interface PhotoWithUrlDTO extends StudentPhotoDTO {
  downloadUrl?: string;
}

export interface PhotosGalleryClientProps {
  initialPhotos: PhotoWithUrlDTO[];
  students: StudentDTO[];
}

export function PhotosGalleryClient({
  initialPhotos,
  students,
}: PhotosGalleryClientProps) {
  const [photos, setPhotos] = useState<PhotoWithUrlDTO[]>(initialPhotos);
  const [isAddModalOpen, setIsAddModalOpen] = useState(false);

  // Carte des noms d'élèves pour affichage rapide
  const studentMap = new Map<string, string>();
  for (const s of students) {
    studentMap.set(s.id, `${s.firstName} ${s.lastName}`);
  }

  const handlePhotosUploaded = (newPhotos: StudentPhotoDTO[]) => {
    // Les nouvelles photos ont leur URL pré-signée servie par l'endpoint direct
    const enriched: PhotoWithUrlDTO[] = newPhotos.map((p) => ({
      ...p,
      downloadUrl: `/api/students/photos/${p.id}`,
    }));
    setPhotos((prev) => [...enriched, ...prev]);
  };

  return (
    <div className="flex flex-col gap-6">
      {/* En-tête : Titre et Bouton d'ajout en haut à droite */}
      <div className="flex items-center justify-between">
        <h1 className="font-titre text-titre text-encre">Galerie photos</h1>
        <Button
          variant="primary"
          onClick={() => setIsAddModalOpen(true)}
          className="flex items-center gap-2"
        >
          <Plus className="size-5" />
          <span>Ajouter des photos</span>
        </Button>
      </div>

      {/* Rendu de la galerie */}
      {photos.length === 0 ? (
        <div className="flex flex-col items-center justify-center p-12 bg-surface rounded-xl border border-trait text-center gap-4">
          <div className="relative size-20 flex items-center justify-center">
            <MorphingForme
              nom="cookie9"
              interactiveHover="soleil"
              tourne
              dureeTourne={25}
              className="size-20 fill-surface-2"
            />
            <ImageIcon className="absolute size-9 text-encre-2" />
          </div>
          <span className="font-titre text-carte text-encre">
            Aucune photo dans la galerie
          </span>
          <Button variant="secondary" onClick={() => setIsAddModalOpen(true)}>
            Ajouter la première photo
          </Button>
        </div>
      ) : (
        <motion.div
          layout
          className="grid grid-cols-1 sm:grid-cols-2 md:grid-cols-3 lg:grid-cols-4 gap-6"
        >
          <AnimatePresence>
            {photos.map((photo) => {
              const studentNames = photo.studentIds
                .map((id) => studentMap.get(id))
                .filter(Boolean);

              return (
                <motion.div
                  key={photo.id}
                  layout
                  initial={{ opacity: 0, scale: 0.95 }}
                  animate={{ opacity: 1, scale: 1 }}
                  exit={{ opacity: 0, scale: 0.95 }}
                  whileHover={{ y: -4 }}
                  transition={{ type: 'spring', stiffness: 350, damping: 25 }}
                  className="group relative flex flex-col bg-surface rounded-xl overflow-hidden border border-trait hover:border-primaire transition-colors shadow-none"
                >
                  {/* Cadre de l'image */}
                  <div className="relative aspect-4/3 w-full bg-surface-2 overflow-hidden flex items-center justify-center">
                    {photo.downloadUrl ? (
                      <img
                        src={photo.downloadUrl}
                        alt={photo.originalName}
                        className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-300"
                        loading="lazy"
                      />
                    ) : (
                      <ImageIcon className="size-10 text-encre-2" />
                    )}
                  </div>

                  {/* Métadonnées & Élèves associés */}
                  <div className="p-4 flex flex-col gap-2">
                    <span className="text-corps font-bold text-encre truncate" title={photo.originalName}>
                      {photo.originalName}
                    </span>

                    {/* Élèves associés */}
                    <div className="flex items-center gap-1.5 text-mini text-encre-2">
                      <Users className="size-3.5 shrink-0 text-primaire" />
                      <span className="truncate">
                        {studentNames.length > 0
                          ? studentNames.join(', ')
                          : `${photo.studentIds.length} élève(s)`}
                      </span>
                    </div>

                    {/* Date d'upload */}
                    <div className="flex items-center gap-1.5 text-mini text-encre-2">
                      <Calendar className="size-3.5 shrink-0" />
                      <span>{new Date(photo.createdAt).toLocaleDateString('fr-FR')}</span>
                    </div>
                  </div>
                </motion.div>
              );
            })}
          </AnimatePresence>
        </motion.div>
      )}

      {/* Modal d'ajout de photos (glisser-déposer) */}
      <AddPhotosModal
        isOpen={isAddModalOpen}
        onClose={() => setIsAddModalOpen(false)}
        students={students}
        onPhotosUploaded={handlePhotosUploaded}
      />
    </div>
  );
}
