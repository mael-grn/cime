'use client';

import { useState, useRef, useMemo, memo, type DragEvent, type ChangeEvent } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { UploadCloud, Check, ArrowRight, ArrowLeft, Search, Trash2 } from 'lucide-react';
import { Modal } from '@/components/ui/Modal';
import { Button } from '@/components/ui/Button';
import { StepIndicator } from '@/components/ui/StepIndicator';
import { StepTransition } from '@/components/animations/StepTransition';
import { MorphingForme } from '@/components/animations/MorphingForme';
import { ExpressiveLoader } from '@/components/ui/ExpressiveLoader';
import { formeClipPath, type NomForme } from '@/utils/formes';
import { StudentPhoto } from '@/models/StudentPhoto';
import { studentPhotoService } from '@/services/StudentPhotoService';
import { notify } from '@/components/ui/NotificationToast';
import { createThumbnailDataUrl, revokePreviewUrl } from '@/utils/thumbnail';
import type { StudentDTO } from '@/models/Student';
import type { StudentPhotoDTO } from '@/models/StudentPhoto';

export interface AddPhotosModalProps {
  isOpen: boolean;
  onClose: () => void;
  students: StudentDTO[];
  onPhotosUploaded: (photos: StudentPhotoDTO[]) => void;
}

const SHAPES_POOL: NomForme[] = [
  'cookie4',
  'cookie7',
  'cookie9',
  'soleil',
  'fleur',
  'trefle',
  'pentagone',
  'triangle',
  'cercle',
];

/**
 * Vignette photo ultra-performante :
 * Apparaît UNIQUEMENT lorsque toutes les photos ont été décodées et préparées.
 * Réorganisation fluide par Framer Motion `layout` lors de la suppression sans décalage parasite.
 */
const PhotoThumbItem = memo(function PhotoThumbItem({
  file,
  index,
  shape,
  previewUrl,
  onRemove,
}: {
  file: File;
  index: number;
  shape: NomForme;
  previewUrl: string;
  onRemove: (idx: number) => void;
}) {
  const polygonStyle = useMemo(() => formeClipPath(shape), [shape]);

  return (
    <motion.div
      layout
      initial={{ opacity: 0, scale: 0.2, rotate: -10 }}
      animate={{ opacity: 1, scale: 1, rotate: 0 }}
      exit={{ opacity: 0, scale: 0.1, transition: { duration: 0.15 } }}
      transition={{
        layout: {
          type: 'spring',
          stiffness: 450,
          damping: 30,
        },
        opacity: { duration: 0.2 },
        scale: {
          delay: Math.min(index * 0.035, 0.45),
          type: 'spring',
          stiffness: 480,
          damping: 26,
        },
      }}
      onClick={() => onRemove(index)}
      className="group relative size-24 shrink-0 cursor-pointer select-none"
      title={`Cliquer pour supprimer ${file.name}`}
      aria-label={`Supprimer ${file.name}`}
      role="button"
    >
      {/* Conteneur découpé selon le masque M3 Expressive via clip-path CSS natif accéléré GPU */}
      <div
        className="relative size-full overflow-hidden"
        style={{
          clipPath: polygonStyle,
          WebkitClipPath: polygonStyle,
        }}
      >
        <img
          src={previewUrl}
          alt={file.name}
          className="size-full object-cover transition-transform duration-200 group-hover:scale-110"
        />

        {/* Effet d'assombrissement au survol */}
        <div className="absolute inset-0 bg-encre opacity-0 group-hover:opacity-60 transition-opacity duration-200" />
      </div>

      {/* Icône poubelle centrée au survol */}
      <div className="absolute inset-0 flex items-center justify-center opacity-0 group-hover:opacity-100 transition-opacity duration-200 pointer-events-none">
        <Trash2 className="size-6 text-rose stroke-[2.5]" />
      </div>
    </motion.div>
  );
});

/**
 * Bouton de sélection élève mémoïsé pour des performances maximales.
 */
const StudentSelectionItem = memo(function StudentSelectionItem({
  student,
  isSelected,
  onToggle,
}: {
  student: StudentDTO;
  isSelected: boolean;
  onToggle: (id: string) => void;
}) {
  return (
    <button
      type="button"
      onClick={() => onToggle(student.id)}
      className={`flex items-center gap-3 p-2.5 rounded-m border text-left cursor-pointer outline-none ${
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
    </button>
  );
});

export function AddPhotosModal({
  isOpen,
  onClose,
  students,
  onPhotosUploaded,
}: AddPhotosModalProps) {
  const [currentStep, setCurrentStep] = useState<number>(1);
  const [stepDirection, setStepDirection] = useState<number>(1);

  const [selectedFiles, setSelectedFiles] = useState<File[]>([]);
  // Miniatures optimisées générées par canvas (WebP ultra-léger)
  const [thumbnails, setThumbnails] = useState<Record<string, string>>({});
  // Formes M3 aléatoires attribuées à chaque photo
  const [fileShapes, setFileShapes] = useState<NomForme[]>([]);

  // Indicateur : true pendant le décodage et la préparation des photos avant déclenchement de l'animation
  const [isPreparingPhotos, setIsPreparingPhotos] = useState<boolean>(false);

  const [photoAssignments, setPhotoAssignments] = useState<Record<number, string[]>>({});
  const [activePhotoIndex, setActivePhotoIndex] = useState<number>(0);
  const [studentSearchQuery, setStudentSearchQuery] = useState<string>('');

  const [isDragging, setIsDragging] = useState(false);
  const [isUploading, setIsUploading] = useState(false);
  const fileInputRef = useRef<HTMLInputElement>(null);

  // Nettoyage de l'état
  const resetState = () => {
    selectedFiles.forEach((file) => revokePreviewUrl(file));
    setCurrentStep(1);
    setStepDirection(1);
    setSelectedFiles([]);
    setThumbnails({});
    setFileShapes([]);
    setIsPreparingPhotos(false);
    setPhotoAssignments({});
    setActivePhotoIndex(0);
    setStudentSearchQuery('');
    setIsDragging(false);
    setIsUploading(false);
  };

  const handleClose = () => {
    if (isUploading || isPreparingPhotos) return;
    resetState();
    onClose();
  };

  // Traitement et attente que TOUTES les photos soient complètement chargées avant l'apparition
  const filterAndAddFiles = async (filesList: FileList | File[]) => {
    const validFiles: File[] = [];
    const newShapes: NomForme[] = [];
    const filesArray = Array.from(filesList);

    const existingFileKeys = new Set(selectedFiles.map((f) => `${f.name}-${f.size}`));

    let invalidTypeCount = 0;
    let oversizedCount = 0;

    for (const file of filesArray) {
      if (!StudentPhoto.ALLOWED_MIME_TYPES.includes(file.type.toLowerCase())) {
        invalidTypeCount++;
        continue;
      }
      if (file.size > StudentPhoto.MAX_FILE_SIZE_BYTES) {
        oversizedCount++;
        continue;
      }
      const key = `${file.name}-${file.size}`;
      if (!existingFileKeys.has(key)) {
        existingFileKeys.add(key);
        validFiles.push(file);

        // Forme Material 3 Expressive aléatoire
        const chosenShape = SHAPES_POOL[Math.floor(Math.random() * SHAPES_POOL.length)] || 'cookie7';
        newShapes.push(chosenShape);
      }
    }

    if (invalidTypeCount > 0) {
      notify.error(`${invalidTypeCount} fichier(s) ont un format non supporté.`);
    }
    if (oversizedCount > 0) {
      notify.error(`${oversizedCount} fichier(s) dépassent la limite de 15 Mo.`);
    }

    if (validFiles.length > 0) {
      try {
        setIsPreparingPhotos(true);

        const newThumbnailsMap: Record<string, string> = {};

        // Attente asynchrone non bloquante que toutes les photos soient décodées
        await Promise.all(
          validFiles.map(async (file) => {
            const fileKey = `${file.name}-${file.size}`;
            const thumbUrl = await createThumbnailDataUrl(file, 160, 0.65);
            newThumbnailsMap[fileKey] = thumbUrl;
          })
        );

        // Toutes les photos sont prêtes : mise à jour atomique
        setSelectedFiles((prev) => [...prev, ...validFiles]);
        setFileShapes((prev) => [...prev, ...newShapes]);
        setThumbnails((prev) => ({ ...prev, ...newThumbnailsMap }));
      } catch (err) {
        console.error('Erreur préparation photos:', err);
        notify.error('Erreur lors du traitement des images.');
      } finally {
        setIsPreparingPhotos(false);
      }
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
    const file = selectedFiles[indexToRemove];
    if (file) {
      revokePreviewUrl(file);
      const fileKey = `${file.name}-${file.size}`;
      setThumbnails((prev) => {
        const next = { ...prev };
        delete next[fileKey];
        return next;
      });
    }

    setSelectedFiles((prev) => prev.filter((_, idx) => idx !== indexToRemove));
    setFileShapes((prev) => prev.filter((_, idx) => idx !== indexToRemove));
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

  const filteredStudents = useMemo(() => {
    const q = studentSearchQuery.trim().toLowerCase();
    if (!q) return students;
    return students.filter(
      (s) =>
        s.firstName.toLowerCase().includes(q) ||
        s.lastName.toLowerCase().includes(q)
    );
  }, [students, studentSearchQuery]);

  const activeSelectedStudentSet = useMemo(() => {
    return new Set(photoAssignments[activePhotoIndex] || []);
  }, [photoAssignments, activePhotoIndex]);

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

  const activePhoto = selectedFiles[activePhotoIndex];
  const activeThumbnail = activePhoto
    ? thumbnails[`${activePhoto.name}-${activePhoto.size}`] || ''
    : '';

  const hasPhotos = selectedFiles.length > 0;

  return (
    <Modal
      isOpen={isOpen}
      onClose={handleClose}
      title="Ajouter des photos"
      maxWidth="max-w-3xl"
      className="h-[680px] max-h-[90vh] flex flex-col overflow-hidden"
    >
      <div className="flex flex-col h-full overflow-hidden">
        {/* Indicateur d'étapes fixe */}
        <div className="shrink-0 mb-4">
          <StepIndicator
            totalSteps={2}
            currentStep={currentStep}
            steps={stepsList}
            showBadge={false}
            showLabels={false}
            showBar
          />
        </div>

        {/* Contenu avec hauteur constante et transition animée */}
        <div className="flex-1 min-h-0 overflow-hidden">
          <StepTransition stepKey={currentStep} direction={stepDirection} className="h-full">
            {currentStep === 1 ? (
              /* ========================================================== */
              /* ÉTAPE 1 : IMPORT SIMPLE DES FICHIERS (GLISSER-DÉPOSER)     */
              /* ========================================================== */
              <div className="flex flex-col h-full justify-between gap-4">
                <div className="flex flex-col gap-4 flex-1 min-h-0 overflow-hidden">
                  {/* Zone de drop Material 3 Expressive avec redimensionnement automatique fluide via layout */}
                  <motion.div
                    layout
                    transition={{ type: 'spring', stiffness: 350, damping: 28 }}
                    onDragOver={handleDragOver}
                    onDragLeave={handleDragLeave}
                    onDrop={handleDrop}
                    onClick={() => {
                      if (!isPreparingPhotos) {
                        fileInputRef.current?.click();
                      }
                    }}
                    className={`relative group ${
                      hasPhotos ? 'shrink-0' : 'flex-1'
                    } ${isPreparingPhotos ? 'cursor-wait' : 'cursor-pointer'}`}
                  >
                    <input
                      ref={fileInputRef}
                      type="file"
                      multiple
                      accept="image/jpeg,image/png,image/webp,image/heic,image/heif"
                      onChange={handleFileChange}
                      disabled={isPreparingPhotos}
                      className="hidden"
                    />

                    <div
                      className={`relative size-full rounded-xl border-2 border-dashed flex flex-col items-center justify-center text-center transition-colors ${
                        hasPhotos ? 'py-4 px-5 gap-2' : 'p-8 gap-4'
                      } ${
                        isDragging
                          ? 'border-primaire bg-surface-2'
                          : 'border-trait hover:border-primaire bg-surface-2'
                      }`}
                    >
                      <AnimatePresence mode="wait">
                        {isPreparingPhotos ? (
                          /* Loader M3 pur à l'intérieur de la zone de drop pendant le chargement */
                          <ExpressiveLoader key="loader" size="lg" />
                        ) : (
                          /* Icône normale quand non en chargement */
                          <motion.div
                            key="icon"
                            initial={{ opacity: 0, scale: 0.8 }}
                            animate={{ opacity: 1, scale: 1 }}
                            exit={{ opacity: 0, scale: 0.8 }}
                            className="flex flex-col items-center gap-3"
                          >
                            <div
                              className={`relative flex items-center justify-center ${
                                hasPhotos ? 'size-10' : 'size-16'
                              }`}
                            >
                              <MorphingForme
                                nom={isDragging ? 'soleil' : 'fleur'}
                                interactiveHover="cookie9"
                                tourne={isDragging}
                                dureeTourne={15}
                                className={`size-full ${
                                  isDragging ? 'fill-primaire' : 'fill-ciel'
                                }`}
                              />
                              <UploadCloud
                                className={`absolute pointer-events-none ${
                                  hasPhotos ? 'size-4' : 'size-7'
                                } ${isDragging ? 'text-sur-primaire' : 'text-sur-ciel'}`}
                              />
                            </div>

                            <div className="flex flex-col gap-0.5">
                              <span
                                className={`font-titre text-encre ${
                                  hasPhotos ? 'text-corps font-bold' : 'text-carte'
                                }`}
                              >
                                {hasPhotos
                                  ? 'Ajouter d’autres photos'
                                  : 'Glissez-déposez vos photos ici'}
                              </span>
                              {!hasPhotos && (
                                <span className="text-etiquette text-encre-2">
                                  ou cliquez pour parcourir les fichiers (JPG, PNG, WEBP, HEIC - max 15 Mo)
                                </span>
                              )}
                            </div>
                          </motion.div>
                        )}
                      </AnimatePresence>
                    </div>
                  </motion.div>

                  {/* Galerie en flex wrap DIRECTEMENT DANS LA POPUP avec photos agrandies (size-24) */}
                  {hasPhotos && !isPreparingPhotos && (
                    <motion.div
                      layout
                      initial={{ opacity: 0, y: 12 }}
                      animate={{ opacity: 1, y: 0 }}
                      transition={{ type: 'spring', stiffness: 350, damping: 28 }}
                      className="flex flex-col gap-2 flex-1 min-h-0 overflow-y-auto pr-1"
                    >
                      <span className="text-etiquette font-bold text-encre shrink-0">
                        Photos sélectionnées ({selectedFiles.length})
                      </span>

                      {/* Flex wrap épuré avec photos size-24 et réorganisation fluide via layout */}
                      <motion.div layout className="flex flex-wrap gap-3.5 items-center">
                        <AnimatePresence>
                          {selectedFiles.map((file, idx) => {
                            const fileKey = `${file.name}-${file.size}`;
                            const thumbUrl = thumbnails[fileKey];
                            if (!thumbUrl) return null;

                            return (
                              <PhotoThumbItem
                                key={fileKey}
                                file={file}
                                index={idx}
                                shape={fileShapes[idx] || 'cookie7'}
                                previewUrl={thumbUrl}
                                onRemove={removeFile}
                              />
                            );
                          })}
                        </AnimatePresence>
                      </motion.div>
                    </motion.div>
                  )}
                </div>

                {/* Boutons d'action Étape 1 */}
                <div className="flex items-center justify-between pt-3 border-t border-trait shrink-0">
                  <Button
                    type="button"
                    variant="secondary"
                    onClick={handleClose}
                    disabled={isPreparingPhotos}
                  >
                    Annuler
                  </Button>
                  <Button
                    type="button"
                    variant="primary"
                    onClick={goToStep2}
                    disabled={selectedFiles.length === 0 || isPreparingPhotos}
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
              <div className="flex flex-col h-full justify-between gap-4">
                <div className="flex flex-col gap-4 flex-1 min-h-0 overflow-hidden">
                  {/* Sélecteur carrousel / vignettes de la photo active */}
                  <div className="flex flex-col gap-1.5 shrink-0">
                    <span className="text-etiquette font-bold text-encre">
                      Sélectionnez une photo pour choisir ses élèves :
                    </span>
                    <div className="flex items-center gap-2.5 overflow-x-auto pb-1 pt-1">
                      {selectedFiles.map((file, idx) => {
                        const isCurrent = activePhotoIndex === idx;
                        const assignedCount = (photoAssignments[idx] || []).length;
                        const thumb = thumbnails[`${file.name}-${file.size}`] || '';
                        return (
                          <button
                            key={`${file.name}-${idx}`}
                            type="button"
                            onClick={() => setActivePhotoIndex(idx)}
                            className={`relative size-16 rounded-m overflow-hidden shrink-0 border-2 transition-transform outline-none cursor-pointer ${
                              isCurrent
                                ? 'border-primaire scale-105 ring-2 ring-primaire'
                                : 'border-trait opacity-70 hover:opacity-100'
                            }`}
                          >
                            <img
                              src={thumb}
                              alt={file.name}
                              loading="lazy"
                              className="size-full object-cover"
                            />
                            {assignedCount > 0 && (
                              <span className="absolute bottom-0.5 right-0.5 px-1 py-0.5 rounded-full bg-primaire text-sur-primaire text-mini font-bold leading-none">
                                {assignedCount}
                              </span>
                            )}
                          </button>
                        );
                      })}
                    </div>
                  </div>

                  {/* Détails de la photo active avec aperçu agrandi */}
                  {activePhoto && (
                    <div className="flex flex-col sm:flex-row gap-3.5 p-3.5 rounded-xl bg-surface-2 border border-trait items-center shrink-0">
                      <img
                        src={activeThumbnail}
                        alt={activePhoto.name}
                        className="size-20 rounded-m object-cover border border-trait shrink-0"
                      />
                      <div className="flex flex-col gap-0.5 min-w-0 flex-1">
                        <span className="text-corps font-bold text-encre truncate">
                          {activePhoto.name}
                        </span>
                        <span className="text-mini text-encre-2">
                          {(photoAssignments[activePhotoIndex] || []).length === 0
                            ? 'Aucun élève associé (la photo sera stockée sans lien direct)'
                            : `${(photoAssignments[activePhotoIndex] || []).length} élève(s) associé(s)`}
                        </span>
                      </div>
                    </div>
                  )}

                  {/* Recherche et Liste de sélection des élèves (0..N) */}
                  <div className="flex flex-col gap-2 flex-1 min-h-0 overflow-hidden">
                    <div className="flex items-center justify-between shrink-0">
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

                    {students.length > 6 && (
                      <div className="relative w-full shrink-0">
                        <Search className="absolute left-3 top-1/2 -translate-y-1/2 size-4 text-encre-2" />
                        <input
                          type="text"
                          placeholder="Rechercher un élève..."
                          value={studentSearchQuery}
                          onChange={(e) => setStudentSearchQuery(e.target.value)}
                          className="w-full pl-9 pr-3 py-1.5 rounded-champ bg-surface border border-trait text-corps text-encre placeholder:text-encre-2 focus:border-primaire outline-none"
                        />
                      </div>
                    )}

                    <div className="flex-1 min-h-0 overflow-y-auto grid grid-cols-1 sm:grid-cols-2 gap-2 p-1">
                      {filteredStudents.length === 0 ? (
                        <div className="col-span-full py-4 text-center text-mini text-encre-2">
                          Aucun élève ne correspond à votre recherche.
                        </div>
                      ) : (
                        filteredStudents.map((student) => (
                          <StudentSelectionItem
                            key={student.id}
                            student={student}
                            isSelected={activeSelectedStudentSet.has(student.id)}
                            onToggle={toggleStudentForActivePhoto}
                          />
                        ))
                      )}
                    </div>
                  </div>
                </div>

                {/* Actions du footer Étape 2 */}
                <div className="flex items-center justify-between pt-3 border-t border-trait shrink-0">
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
      </div>
    </Modal>
  );
}
