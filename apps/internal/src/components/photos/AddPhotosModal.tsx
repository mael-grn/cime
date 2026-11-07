'use client';

import { useState, useRef, useMemo, memo, type DragEvent, type ChangeEvent } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { UploadCloud, Check, ArrowRight, ArrowLeft, Search, Trash2 } from 'lucide-react';
import { Modal } from '@/components/ui/Modal';
import { Button } from '@/components/ui/Button';
import { StepIndicator } from '@/components/ui/StepIndicator';
import { StepTransition } from '@/components/animations/StepTransition';
import { MorphingForme } from '@/components/animations/MorphingForme';
import { forme, type NomForme } from '@/utils/formes';
import { StudentPhoto } from '@/models/StudentPhoto';
import { studentPhotoService } from '@/services/StudentPhotoService';
import { notify } from '@/components/ui/NotificationToast';
import { createThumbnailDataUrl } from '@/utils/thumbnail';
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
 * Vignette photo avec animation d'apparition en cascade (stagger),
 * morphing dynamique de forme M3 Expressive, assombrissement au survol et suppression au clic.
 */
const PhotoThumbItem = memo(function PhotoThumbItem({
  file,
  index,
  shapeSequence,
  finalShape,
  previewUrl,
  onRemove,
}: {
  file: File;
  index: number;
  shapeSequence: NomForme[];
  finalShape: NomForme;
  previewUrl: string;
  onRemove: (idx: number) => void;
}) {
  const clipId = useMemo(
    () => `clip-${Math.random().toString(36).substring(2, 9)}`,
    []
  );

  // Tracés morphables pour la séquence d'apparition
  const dKeyframes = useMemo(
    () => [...shapeSequence.map((s) => forme(s)), forme(finalShape)],
    [shapeSequence, finalShape]
  );

  return (
    <motion.div
      initial={{ opacity: 0, scale: 0.2, rotate: -15 }}
      animate={{ opacity: 1, scale: 1, rotate: 0 }}
      exit={{ opacity: 0, scale: 0.3, rotate: 15 }}
      transition={{
        delay: index * 0.045, // Apparition les unes après les autres très rapidement
        type: 'spring',
        stiffness: 450,
        damping: 24,
      }}
      onClick={() => onRemove(index)}
      className="group relative size-16 shrink-0 cursor-pointer select-none"
      title={`Cliquer pour supprimer ${file.name}`}
      aria-label={`Supprimer ${file.name}`}
      role="button"
    >
      <svg className="size-full overflow-hidden" viewBox="0 0 100 100">
        <defs>
          <clipPath id={clipId}>
            <motion.path
              initial={{ d: dKeyframes[0] }}
              animate={{ d: dKeyframes }}
              transition={{
                delay: index * 0.045,
                duration: 0.65,
                ease: 'easeInOut',
                times: [0, 0.33, 0.66, 1],
              }}
            />
          </clipPath>
        </defs>

        <g clipPath={`url(#${clipId})`}>
          {previewUrl ? (
            <image
              href={previewUrl}
              width="100"
              height="100"
              preserveAspectRatio="xMidYMid slice"
              className="size-full"
            />
          ) : (
            <rect width="100" height="100" className="fill-surface-2" />
          )}

          {/* Effet d'assombrissement au survol */}
          <rect
            width="100"
            height="100"
            className="fill-encre opacity-0 group-hover:opacity-60 transition-opacity duration-200"
          />
        </g>
      </svg>

      {/* Icône poubelle centrée au survol */}
      <div className="absolute inset-0 flex items-center justify-center opacity-0 group-hover:opacity-100 transition-opacity duration-200 pointer-events-none">
        <Trash2 className="size-5 text-rose stroke-[2.5]" />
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
  // Formes aléatoires finales et séquences de morphing pour l'animation d'apparition
  const [fileFinalShapes, setFileFinalShapes] = useState<NomForme[]>([]);
  const [fileShapeSequences, setFileShapeSequences] = useState<NomForme[][]>([]);

  const [photoAssignments, setPhotoAssignments] = useState<Record<number, string[]>>({});
  const [activePhotoIndex, setActivePhotoIndex] = useState<number>(0);
  const [studentSearchQuery, setStudentSearchQuery] = useState<string>('');

  const [isDragging, setIsDragging] = useState(false);
  const [isUploading, setIsUploading] = useState(false);
  const fileInputRef = useRef<HTMLInputElement>(null);

  // Nettoyage de l'état
  const resetState = () => {
    setCurrentStep(1);
    setStepDirection(1);
    setSelectedFiles([]);
    setThumbnails({});
    setFileFinalShapes([]);
    setFileShapeSequences([]);
    setPhotoAssignments({});
    setActivePhotoIndex(0);
    setStudentSearchQuery('');
    setIsDragging(false);
    setIsUploading(false);
  };

  const handleClose = () => {
    if (isUploading) return;
    resetState();
    onClose();
  };

  // Traitement et génération asynchrone des miniatures légères
  const filterAndAddFiles = async (filesList: FileList | File[]) => {
    const validFiles: File[] = [];
    const newFinalShapes: NomForme[] = [];
    const newSequences: NomForme[][] = [];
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

        // Sélection d'une séquence de 3 formes M3 pour le morphing d'apparition + 1 forme finale
        const s1 = SHAPES_POOL[Math.floor(Math.random() * SHAPES_POOL.length)] || 'cookie4';
        const s2 = SHAPES_POOL[Math.floor(Math.random() * SHAPES_POOL.length)] || 'soleil';
        const s3 = SHAPES_POOL[Math.floor(Math.random() * SHAPES_POOL.length)] || 'fleur';
        const final = SHAPES_POOL[Math.floor(Math.random() * SHAPES_POOL.length)] || 'cookie7';

        newSequences.push([s1, s2, s3]);
        newFinalShapes.push(final);
      }
    }

    if (invalidTypeCount > 0) {
      notify.error(`${invalidTypeCount} fichier(s) ont un format non supporté.`);
    }
    if (oversizedCount > 0) {
      notify.error(`${oversizedCount} fichier(s) dépassent la limite de 15 Mo.`);
    }

    if (validFiles.length > 0) {
      setSelectedFiles((prev) => [...prev, ...validFiles]);
      setFileShapeSequences((prev) => [...prev, ...newSequences]);
      setFileFinalShapes((prev) => [...prev, ...newFinalShapes]);

      // Génération non-bloquante des miniatures WebP légères
      for (const file of validFiles) {
        const fileKey = `${file.name}-${file.size}`;
        createThumbnailDataUrl(file, 160, 0.65).then((thumbUrl) => {
          setThumbnails((prev) => ({
            ...prev,
            [fileKey]: thumbUrl,
          }));
        });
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
      const fileKey = `${file.name}-${file.size}`;
      setThumbnails((prev) => {
        const next = { ...prev };
        delete next[fileKey];
        return next;
      });
    }

    setSelectedFiles((prev) => prev.filter((_, idx) => idx !== indexToRemove));
    setFileFinalShapes((prev) => prev.filter((_, idx) => idx !== indexToRemove));
    setFileShapeSequences((prev) => prev.filter((_, idx) => idx !== indexToRemove));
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
                  {/* Zone de drop Material 3 Expressive */}
                  <div
                    onDragOver={handleDragOver}
                    onDragLeave={handleDragLeave}
                    onDrop={handleDrop}
                    onClick={() => fileInputRef.current?.click()}
                    className="relative group cursor-pointer shrink-0"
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
                      className={`relative p-6 rounded-xl border-2 border-dashed flex flex-col items-center justify-center text-center gap-3 transition-colors ${
                        isDragging
                          ? 'border-primaire bg-surface-2'
                          : 'border-trait hover:border-primaire bg-surface-2'
                      }`}
                    >
                      <div className="relative size-14 flex items-center justify-center">
                        <MorphingForme
                          nom={isDragging ? 'soleil' : 'fleur'}
                          interactiveHover="cookie9"
                          tourne={isDragging}
                          dureeTourne={15}
                          className={`size-14 ${isDragging ? 'fill-primaire' : 'fill-ciel'}`}
                        />
                        <UploadCloud
                          className={`absolute size-6 pointer-events-none ${
                            isDragging ? 'text-sur-primaire' : 'text-sur-ciel'
                          }`}
                        />
                      </div>

                      <div className="flex flex-col gap-0.5">
                        <span className="font-titre text-carte text-encre">
                          Glissez-déposez vos photos ici
                        </span>
                        <span className="text-etiquette text-encre-2">
                          ou cliquez pour parcourir les fichiers (JPG, PNG, WEBP, HEIC - max 15 Mo)
                        </span>
                      </div>
                    </motion.div>
                  </div>

                  {/* Galerie en flex wrap DIRECTEMENT DANS LA POPUP (sans encadré/conteneur) */}
                  {selectedFiles.length > 0 && (
                    <div className="flex flex-col gap-2 flex-1 min-h-0 overflow-y-auto pr-1">
                      <span className="text-etiquette font-bold text-encre shrink-0">
                        Photos sélectionnées ({selectedFiles.length})
                      </span>

                      {/* Flex wrap épuré avec animation d'apparition en cascade (stagger) et morphing */}
                      <div className="flex flex-wrap gap-3 items-center">
                        <AnimatePresence>
                          {selectedFiles.map((file, idx) => {
                            const fileKey = `${file.name}-${file.size}`;
                            const thumbUrl = thumbnails[fileKey] || '';
                            return (
                              <PhotoThumbItem
                                key={`${file.name}-${idx}`}
                                file={file}
                                index={idx}
                                shapeSequence={fileShapeSequences[idx] || ['cookie4', 'soleil', 'fleur']}
                                finalShape={fileFinalShapes[idx] || 'cookie7'}
                                previewUrl={thumbUrl}
                                onRemove={removeFile}
                              />
                            );
                          })}
                        </AnimatePresence>
                      </div>
                    </div>
                  )}
                </div>

                {/* Boutons d'action Étape 1 */}
                <div className="flex items-center justify-between pt-3 border-t border-trait shrink-0">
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
              <div className="flex flex-col h-full justify-between gap-4">
                <div className="flex flex-col gap-4 flex-1 min-h-0 overflow-hidden">
                  {/* Sélecteur carrousel / vignettes de la photo active */}
                  <div className="flex flex-col gap-1.5 shrink-0">
                    <span className="text-etiquette font-bold text-encre">
                      Sélectionnez une photo pour choisir ses élèves :
                    </span>
                    <div className="flex items-center gap-2 overflow-x-auto pb-1 pt-1">
                      {selectedFiles.map((file, idx) => {
                        const isCurrent = activePhotoIndex === idx;
                        const assignedCount = (photoAssignments[idx] || []).length;
                        const thumb = thumbnails[`${file.name}-${file.size}`] || '';
                        return (
                          <button
                            key={`${file.name}-${idx}`}
                            type="button"
                            onClick={() => setActivePhotoIndex(idx)}
                            className={`relative size-14 rounded-m overflow-hidden shrink-0 border-2 transition-transform outline-none cursor-pointer ${
                              isCurrent
                                ? 'border-primaire scale-105 ring-2 ring-primaire'
                                : 'border-trait opacity-70 hover:opacity-100'
                            }`}
                          >
                            {thumb ? (
                              <img
                                src={thumb}
                                alt={file.name}
                                loading="lazy"
                                className="size-full object-cover"
                              />
                            ) : (
                              <div className="size-full bg-surface-2" />
                            )}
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

                  {/* Détails de la photo active avec aperçu optimisé */}
                  {activePhoto && (
                    <div className="flex flex-col sm:flex-row gap-3 p-3 rounded-xl bg-surface-2 border border-trait items-center shrink-0">
                      {activeThumbnail ? (
                        <img
                          src={activeThumbnail}
                          alt={activePhoto.name}
                          className="size-16 rounded-m object-cover border border-trait shrink-0"
                        />
                      ) : (
                        <div className="size-16 rounded-m bg-surface-2 border border-trait shrink-0" />
                      )}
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
