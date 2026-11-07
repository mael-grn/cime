'use client';

import { useState, useRef, useEffect, type DragEvent, type ChangeEvent } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { UploadCloud, X, Check, ArrowRight, ArrowLeft } from 'lucide-react';
import { Modal } from '@/components/ui/Modal';
import { Button } from '@/components/ui/Button';
import { StepIndicator } from '@/components/ui/StepIndicator';
import { StepTransition } from '@/components/animations/StepTransition';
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
  // Gestion des étapes : 1 = Import des fichiers, 2 = Association aux élèves
  const [currentStep, setCurrentStep] = useState<number>(1);
  const [stepDirection, setStepDirection] = useState<number>(1);

  const [selectedFiles, setSelectedFiles] = useState<File[]>([]);
  const [filePreviews, setFilePreviews] = useState<string[]>([]);
  // Association par photo : index du fichier -> tableau de student IDs (0..n)
  const [photoAssignments, setPhotoAssignments] = useState<Record<number, string[]>>({});
  const [activePhotoIndex, setActivePhotoIndex] = useState<number>(0);

  const [isDragging, setIsDragging] = useState(false);
  const [isUploading, setIsUploading] = useState(false);
  const fileInputRef = useRef<HTMLInputElement>(null);

  // Synchronisation des aperçus ObjectURL
  useEffect(() => {
    const urls = selectedFiles.map((file) => URL.createObjectURL(file));
    setFilePreviews(urls);
    return () => {
      urls.forEach((url) => URL.revokeObjectURL(url));
    };
  }, [selectedFiles]);

  const resetState = () => {
    setCurrentStep(1);
    setStepDirection(1);
    setSelectedFiles([]);
    setPhotoAssignments({});
    setActivePhotoIndex(0);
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
    setPhotoAssignments((prev) => {
      const updated: Record<number, string[]> = {};
      let newIdx = 0;
      for (let i = 0; i < selectedFiles.length; i++) {
        if (i !== indexToRemove) {
          if (prev[i]) {
            updated[newIdx] = prev[i]!;
          }
          newIdx++;
        }
      }
      return updated;
    });
    if (activePhotoIndex >= selectedFiles.length - 1) {
      setActivePhotoIndex(Math.max(0, selectedFiles.length - 2));
    }
  };

  const goToStep2 = () => {
    if (selectedFiles.length === 0) {
      notify.error('Veuillez sélectionner au moins une photo.');
      return;
    }
    setStepDirection(1);
    setCurrentStep(2);
  };

  const goToStep1 = () => {
    setStepDirection(-1);
    setCurrentStep(1);
  };

  const toggleStudentForActivePhoto = (studentId: string) => {
    setPhotoAssignments((prev) => {
      const currentList = prev[activePhotoIndex] || [];
      const updated = currentList.includes(studentId)
        ? currentList.filter((id) => id !== studentId)
        : [...currentList, studentId];
      return {
        ...prev,
        [activePhotoIndex]: updated,
      };
    });
  };

  const handleUpload = async () => {
    if (selectedFiles.length === 0) {
      notify.error('Veuillez sélectionner au moins une photo.');
      return;
    }

    try {
      setIsUploading(true);

      const photoMetadata: Record<string, { studentIds: string[] }> = {};
      selectedFiles.forEach((file, idx) => {
        photoMetadata[file.name] = {
          studentIds: photoAssignments[idx] || [],
        };
      });

      const uploaded = await studentPhotoService.uploadBatch(
        selectedFiles,
        undefined,
        photoMetadata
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

  const stepsList = [
    { title: 'Sélection des photos' },
    { title: 'Association aux élèves (optionnel)' },
  ];

  return (
    <Modal
      isOpen={isOpen}
      onClose={handleClose}
      title="Ajouter des photos"
      maxWidth="max-w-3xl"
    >
      <div className="flex flex-col gap-6">
        {/* Indicateur d'étapes */}
        <StepIndicator
          totalSteps={2}
          currentStep={currentStep}
          steps={stepsList}
          showBadge
          showLabels
          showBar
        />

        {/* Transition animée entre l'étape 1 et l'étape 2 */}
        <StepTransition stepKey={currentStep} direction={stepDirection}>
          {currentStep === 1 ? (
            /* ========================================================== */
            /* ÉTAPE 1 : IMPORT SIMPLE DES FICHIERS (GLISSER-DÉPOSER)     */
            /* ========================================================== */
            <div className="flex flex-col gap-6">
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
                  }}
                  transition={{ type: 'spring', stiffness: 400, damping: 25 }}
                  className={`relative p-8 rounded-xl border-2 border-dashed flex flex-col items-center justify-center text-center gap-4 transition-colors ${
                    isDragging
                      ? 'border-primaire bg-surface-2'
                      : 'border-trait hover:border-primaire bg-surface-2'
                  }`}
                >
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

              {/* Fichiers sélectionnés */}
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

                    <div className="max-h-48 overflow-y-auto flex flex-col gap-1.5 pr-1">
                      {selectedFiles.map((file, idx) => (
                        <motion.div
                          key={`${file.name}-${idx}`}
                          initial={{ opacity: 0, x: -10 }}
                          animate={{ opacity: 1, x: 0 }}
                          exit={{ opacity: 0, x: 10 }}
                          className="flex items-center justify-between p-2 rounded-m bg-surface border border-trait"
                        >
                          <div className="flex items-center gap-3 min-w-0">
                            {filePreviews[idx] && (
                              <img
                                src={filePreviews[idx]}
                                alt={file.name}
                                className="size-10 rounded-s object-cover border border-trait shrink-0"
                              />
                            )}
                            <div className="flex flex-col min-w-0">
                              <span className="text-corps text-encre truncate max-w-sm">
                                {file.name}
                              </span>
                              <span className="text-mini text-encre-2">
                                {(file.size / (1024 * 1024)).toFixed(1)} Mo
                              </span>
                            </div>
                          </div>
                          <button
                            type="button"
                            onClick={(e) => {
                              e.stopPropagation();
                              removeFile(idx);
                            }}
                            className="p-1.5 rounded-full text-encre-2 hover:text-rose hover:bg-surface-2 transition-colors outline-none"
                          >
                            <X className="size-4" />
                          </button>
                        </motion.div>
                      ))}
                    </div>
                  </motion.div>
                )}
              </AnimatePresence>

              {/* Boutons d'action Étape 1 */}
              <div className="flex items-center justify-between pt-4 border-t border-trait">
                <Button
                  type="button"
                  variant="secondary"
                  onClick={handleClose}
                >
                  Annuler
                </Button>
                <Button
                  type="button"
                  variant="primary"
                  onClick={goToStep2}
                  disabled={selectedFiles.length === 0}
                  className="flex items-center gap-2"
                >
                  <span>Continuer vers l'association</span>
                  <ArrowRight className="size-4" />
                </Button>
              </div>
            </div>
          ) : (
            /* ========================================================== */
            /* ÉTAPE 2 : ASSOCIATION DES ÉLÈVES PAR PHOTO (0..N)          */
            /* ========================================================== */
            <div className="flex flex-col gap-6">
              {/* Sélecteur carrousel / vignettes de la photo active */}
              <div className="flex flex-col gap-2">
                <span className="text-etiquette font-bold text-encre">
                  Sélectionnez une photo pour choisir ses élèves :
                </span>
                <div className="flex items-center gap-2 overflow-x-auto pb-2 pt-1">
                  {selectedFiles.map((file, idx) => {
                    const isCurrent = activePhotoIndex === idx;
                    const assignedCount = (photoAssignments[idx] || []).length;
                    return (
                      <motion.button
                        key={`${file.name}-${idx}`}
                        type="button"
                        whileHover={{ scale: 1.05 }}
                        whileTap={{ scale: 0.95 }}
                        onClick={() => setActivePhotoIndex(idx)}
                        className={`relative size-16 rounded-m overflow-hidden shrink-0 border-2 transition-colors outline-none cursor-pointer ${
                          isCurrent
                            ? 'border-primaire ring-2 ring-primaire'
                            : 'border-trait opacity-70 hover:opacity-100'
                        }`}
                      >
                        {filePreviews[idx] && (
                          <img
                            src={filePreviews[idx]}
                            alt={file.name}
                            className="size-full object-cover"
                          />
                        )}
                        {assignedCount > 0 && (
                          <span className="absolute bottom-0.5 right-0.5 px-1 py-0.5 rounded-full bg-primaire text-sur-primaire text-mini font-bold leading-none">
                            {assignedCount}
                          </span>
                        )}
                      </motion.button>
                    );
                  })}
                </div>
              </div>

              {/* Détails de la photo active */}
              {selectedFiles[activePhotoIndex] && (
                <div className="flex flex-col sm:flex-row gap-4 p-4 rounded-xl bg-surface-2 border border-trait items-center">
                  {filePreviews[activePhotoIndex] && (
                    <img
                      src={filePreviews[activePhotoIndex]}
                      alt={selectedFiles[activePhotoIndex]!.name}
                      className="size-20 rounded-m object-cover border border-trait shrink-0"
                    />
                  )}
                  <div className="flex flex-col gap-1 min-w-0 flex-1">
                    <span className="text-corps font-bold text-encre truncate">
                      {selectedFiles[activePhotoIndex]!.name}
                    </span>
                    <span className="text-mini text-encre-2">
                      {(photoAssignments[activePhotoIndex] || []).length === 0
                        ? 'Aucun élève associé (la photo sera stockée sans lien direct)'
                        : `${(photoAssignments[activePhotoIndex] || []).length} élève(s) associé(s)`}
                    </span>
                  </div>
                </div>
              )}

              {/* Liste de sélection des élèves (0..N) */}
              <div className="flex flex-col gap-2">
                <div className="flex items-center justify-between">
                  <span className="text-etiquette font-bold text-encre">
                    Élèves associés à cette photo :
                  </span>
                  {(photoAssignments[activePhotoIndex] || []).length > 0 && (
                    <button
                      type="button"
                      onClick={() =>
                        setPhotoAssignments((prev) => ({
                          ...prev,
                          [activePhotoIndex]: [],
                        }))
                      }
                      className="text-mini text-rose hover:underline outline-none"
                    >
                      Désélectionner tout
                    </button>
                  )}
                </div>

                <div className="max-h-52 overflow-y-auto grid grid-cols-1 sm:grid-cols-2 gap-2 p-1">
                  {students.map((student) => {
                    const isSelected = (
                      photoAssignments[activePhotoIndex] || []
                    ).includes(student.id);

                    return (
                      <motion.button
                        key={student.id}
                        type="button"
                        whileHover={{ scale: 1.02 }}
                        whileTap={{ scale: 0.98 }}
                        transition={{ type: 'spring', stiffness: 400, damping: 25 }}
                        onClick={() => toggleStudentForActivePhoto(student.id)}
                        className={`flex items-center gap-3 p-2.5 rounded-m border text-left cursor-pointer transition-colors outline-none ${
                          isSelected
                            ? 'bg-primaire text-sur-primaire border-primaire'
                            : 'bg-surface text-encre border-trait hover:border-primaire'
                        }`}
                      >
                        <div
                          className={`size-5 rounded-s flex items-center justify-center shrink-0 border ${
                            isSelected
                              ? 'bg-sur-primaire border-sur-primaire text-primaire'
                              : 'border-trait bg-surface-2'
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

              {/* Actions du footer Étape 2 */}
              <div className="flex items-center justify-between pt-4 border-t border-trait">
                <Button
                  type="button"
                  variant="secondary"
                  onClick={goToStep1}
                  disabled={isUploading}
                  className="flex items-center gap-2"
                >
                  <ArrowLeft className="size-4" />
                  <span>Retour</span>
                </Button>
                <Button
                  type="button"
                  variant="primary"
                  onClick={handleUpload}
                  isLoading={isUploading}
                  disabled={selectedFiles.length === 0}
                >
                  Enregistrer les photos ({selectedFiles.length})
                </Button>
              </div>
            </div>
          )}
        </StepTransition>
      </div>
    </Modal>
  );
}
