'use client';

import { useState, useRef, type DragEvent, type ChangeEvent } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { UploadCloud, X, Check } from 'lucide-react';
import { Modal } from '@/components/ui/Modal';
import { Button } from '@/components/ui/Button';
import { MorphingForme } from '@/components/animations/MorphingForme';
import { StudentPhoto } from '@/models/StudentPhoto';
import { studentPhotoService } from '@/services/StudentPhotoService';
import { notify } from '@/components/ui/NotificationToast';
import type { StudentDTO } from '@/models/Student';
import type { StudentPhotoDTO } from '@/models/StudentPhoto';

export interface AddPhotosModalProps {
  isOpen: boolean;
  onClose: () => void;
  students: StudentDTO[];
  onPhotosUploaded: (photos: StudentPhotoDTO[]) => void;
}

export function AddPhotosModal({
  isOpen,
  onClose,
  students,
  onPhotosUploaded,
}: AddPhotosModalProps) {
  const [selectedFiles, setSelectedFiles] = useState<File[]>([]);
  const [selectedStudentIds, setSelectedStudentIds] = useState<string[]>([]);
  const [isDragging, setIsDragging] = useState(false);
  const [isUploading, setIsUploading] = useState(false);
  const fileInputRef = useRef<HTMLInputElement>(null);

  const resetState = () => {
    setSelectedFiles([]);
    setSelectedStudentIds([]);
    setIsDragging(false);
    setIsUploading(false);
  };

  const handleClose = () => {
    if (isUploading) return;
    resetState();
    onClose();
  };

  const filterAndAddFiles = (filesList: FileList | File[]) => {
    const validFiles: File[] = [];
    const filesArray = Array.from(filesList);

    for (const file of filesArray) {
      if (!StudentPhoto.ALLOWED_MIME_TYPES.includes(file.type.toLowerCase())) {
        notify.error(`Format non supporté pour ${file.name}`);
        continue;
      }
      if (file.size > StudentPhoto.MAX_FILE_SIZE_BYTES) {
        notify.error(`${file.name} dépasse 15 Mo`);
        continue;
      }
      // Éviter les doublons par nom et taille
      const exists = selectedFiles.some(
        (f) => f.name === file.name && f.size === file.size
      );
      if (!exists) {
        validFiles.push(file);
      }
    }

    if (validFiles.length > 0) {
      setSelectedFiles((prev) => [...prev, ...validFiles]);
    }
  };

  const handleDragOver = (e: DragEvent<HTMLDivElement>) => {
    e.preventDefault();
    e.stopPropagation();
    setIsDragging(true);
  };

  const handleDragLeave = (e: DragEvent<HTMLDivElement>) => {
    e.preventDefault();
    e.stopPropagation();
    setIsDragging(false);
  };

  const handleDrop = (e: DragEvent<HTMLDivElement>) => {
    e.preventDefault();
    e.stopPropagation();
    setIsDragging(false);

    if (e.dataTransfer.files && e.dataTransfer.files.length > 0) {
      filterAndAddFiles(e.dataTransfer.files);
    }
  };

  const handleFileChange = (e: ChangeEvent<HTMLInputElement>) => {
    if (e.target.files && e.target.files.length > 0) {
      filterAndAddFiles(e.target.files);
    }
  };

  const removeFile = (indexToRemove: number) => {
    setSelectedFiles((prev) => prev.filter((_, idx) => idx !== indexToRemove));
  };

  const toggleStudent = (studentId: string) => {
    setSelectedStudentIds((prev) =>
      prev.includes(studentId)
        ? prev.filter((id) => id !== studentId)
        : [...prev, studentId]
    );
  };

  const handleUpload = async () => {
    if (selectedFiles.length === 0) {
      notify.error('Veuillez sélectionner au moins une photo.');
      return;
    }
    if (selectedStudentIds.length === 0) {
      notify.error('Veuillez associer au moins un élève aux photos.');
      return;
    }

    try {
      setIsUploading(true);
      const uploaded = await studentPhotoService.uploadBatch(
        selectedFiles,
        selectedStudentIds
      );
      notify.success(
        selectedFiles.length === 1
          ? 'Photo téléversée avec succès.'
          : `${selectedFiles.length} photos téléversées avec succès.`
      );
      onPhotosUploaded(uploaded);
      handleClose();
    } catch (err: any) {
      console.error(err);
      notify.error(err.message || 'Erreur lors du téléversement.');
    } finally {
      setIsUploading(false);
    }
  };

  return (
    <Modal
      isOpen={isOpen}
      onClose={handleClose}
      title="Ajouter des photos"
      maxWidth="max-w-2xl"
    >
      <div className="flex flex-col gap-6">
        {/* Zone de drop Material 3 Expressive */}
        <div
          onDragOver={handleDragOver}
          onDragLeave={handleDragLeave}
          onDrop={handleDrop}
          onClick={() => fileInputRef.current?.click()}
          className="relative group cursor-pointer"
        >
          <input
            ref={fileInputRef}
            type="file"
            multiple
            accept="image/jpeg,image/png,image/webp,image/heic,image/heif"
            onChange={handleFileChange}
            className="hidden"
          />

          <motion.div
            animate={{
              scale: isDragging ? 1.02 : 1,
              backgroundColor: isDragging ? 'var(--color-primaire-transparent, #EDE7F6)' : undefined,
            }}
            transition={{ type: 'spring', stiffness: 400, damping: 25 }}
            className={`relative p-8 rounded-xl border-2 border-dashed flex flex-col items-center justify-center text-center gap-4 transition-colors ${
              isDragging
                ? 'border-primaire bg-surface-2'
                : 'border-trait hover:border-primaire bg-surface-2'
            }`}
          >
            {/* Forme morphable M3 au centre */}
            <div className="relative size-16 flex items-center justify-center">
              <MorphingForme
                nom={isDragging ? 'soleil' : 'fleur'}
                interactiveHover="cookie9"
                tourne={isDragging}
                dureeTourne={15}
                className={`size-16 ${isDragging ? 'fill-primaire' : 'fill-ciel'}`}
              />
              <UploadCloud
                className={`absolute size-7 pointer-events-none ${
                  isDragging ? 'text-sur-primaire' : 'text-sur-ciel'
                }`}
              />
            </div>

            <div className="flex flex-col gap-1">
              <span className="font-titre text-carte text-encre">
                Glissez-déposez vos photos ici
              </span>
              <span className="text-etiquette text-encre-2">
                ou cliquez pour parcourir les fichiers (JPG, PNG, WEBP, HEIC - max 15 Mo)
              </span>
            </div>
          </motion.div>
        </div>

        {/* Fichiers en attente */}
        <AnimatePresence>
          {selectedFiles.length > 0 && (
            <motion.div
              initial={{ opacity: 0, height: 0 }}
              animate={{ opacity: 1, height: 'auto' }}
              exit={{ opacity: 0, height: 0 }}
              transition={{ type: 'spring', stiffness: 350, damping: 25 }}
              className="flex flex-col gap-2"
            >
              <div className="flex items-center justify-between">
                <span className="text-etiquette font-bold text-encre">
                  Photos sélectionnées ({selectedFiles.length})
                </span>
                <button
                  type="button"
                  onClick={() => setSelectedFiles([])}
                  className="text-mini text-rose hover:underline outline-none"
                >
                  Tout effacer
                </button>
              </div>

              <div className="max-h-36 overflow-y-auto flex flex-col gap-1.5 pr-1">
                {selectedFiles.map((file, idx) => (
                  <motion.div
                    key={`${file.name}-${idx}`}
                    initial={{ opacity: 0, x: -10 }}
                    animate={{ opacity: 1, x: 0 }}
                    exit={{ opacity: 0, x: 10 }}
                    className="flex items-center justify-between p-2 rounded-m bg-surface border border-trait"
                  >
                    <div className="flex items-center gap-2 min-w-0">
                      <span className="text-corps text-encre truncate max-w-xs">
                        {file.name}
                      </span>
                      <span className="text-mini text-encre-2 shrink-0">
                        ({(file.size / (1024 * 1024)).toFixed(1)} Mo)
                      </span>
                    </div>
                    <button
                      type="button"
                      onClick={(e) => {
                        e.stopPropagation();
                        removeFile(idx);
                      }}
                      className="p-1 rounded-full text-encre-2 hover:text-rose hover:bg-surface-2 transition-colors outline-none"
                    >
                      <X className="size-4" />
                    </button>
                  </motion.div>
                ))}
              </div>
            </motion.div>
          )}
        </AnimatePresence>

        {/* Sélection des élèves associés */}
        <div className="flex flex-col gap-2">
          <div className="flex items-center justify-between">
            <span className="text-etiquette font-bold text-encre">
              Associer à des élèves *
            </span>
            <span className="text-mini text-encre-2">
              {selectedStudentIds.length} sélectionné(s)
            </span>
          </div>

          <div className="max-h-44 overflow-y-auto grid grid-cols-1 sm:grid-cols-2 gap-2 p-1">
            {students.map((student) => {
              const isSelected = selectedStudentIds.includes(student.id);
              return (
                <motion.button
                  key={student.id}
                  type="button"
                  whileHover={{ scale: 1.02 }}
                  whileTap={{ scale: 0.98 }}
                  transition={{ type: 'spring', stiffness: 400, damping: 25 }}
                  onClick={() => toggleStudent(student.id)}
                  className={`flex items-center gap-3 p-2.5 rounded-m border text-left cursor-pointer transition-colors outline-none ${
                    isSelected
                      ? 'bg-primaire text-sur-primaire border-primaire'
                      : 'bg-surface-2 text-encre border-trait hover:border-primaire'
                  }`}
                >
                  <div
                    className={`size-5 rounded-s flex items-center justify-center shrink-0 border ${
                      isSelected
                        ? 'bg-sur-primaire border-sur-primaire text-primaire'
                        : 'border-trait bg-surface'
                    }`}
                  >
                    {isSelected && <Check className="size-3.5 stroke-[3]" />}
                  </div>
                  <span className="text-corps truncate">
                    {student.firstName} {student.lastName}
                  </span>
                </motion.button>
              );
            })}
          </div>
        </div>

        {/* Actions du footer */}
        <div className="flex items-center justify-end gap-3 pt-4 border-t border-trait">
          <Button
            type="button"
            variant="secondary"
            onClick={handleClose}
            disabled={isUploading}
          >
            Annuler
          </Button>
          <Button
            type="button"
            variant="primary"
            onClick={handleUpload}
            isLoading={isUploading}
            disabled={selectedFiles.length === 0 || selectedStudentIds.length === 0}
          >
            Téléverser ({selectedFiles.length})
          </Button>
        </div>
      </div>
    </Modal>
  );
}
