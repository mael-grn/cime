'use client';

import { motion } from 'framer-motion';
import { Check } from 'lucide-react';

export interface StepItem {
  title: string;
  description?: string;
}

export interface StepIndicatorProps {
  totalSteps: number;
  currentStep: number;
  steps?: (string | StepItem)[];
  showBadge?: boolean;
  showLabels?: boolean;
  showBar?: boolean;
  className?: string;
}

export function StepIndicator({
  totalSteps,
  currentStep,
  steps,
  showBadge = true,
  showLabels = true,
  showBar = true,
  className = '',
}: StepIndicatorProps) {
  const currentItem = steps?.[currentStep - 1];
  const currentTitle =
    typeof currentItem === 'string' ? currentItem : currentItem?.title;

  return (
    <div className={`flex flex-col gap-2.5 w-full ${className}`}>
      {/* Ligne d'en-tête : titre de l'étape courante et badge de progression */}
      {showBadge && (
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2">
            {currentTitle && (
              <motion.span
                key={`title-${currentStep}`}
                initial={{ opacity: 0, y: -4 }}
                animate={{ opacity: 1, y: 0 }}
                transition={{ type: 'spring', stiffness: 380, damping: 28 }}
                className="font-texte text-etiquette font-bold text-encre"
              >
                {currentTitle}
              </motion.span>
            )}
          </div>

          <motion.span
            key={`badge-${currentStep}`}
            initial={{ opacity: 0, scale: 0.94 }}
            animate={{ opacity: 1, scale: 1 }}
            transition={{ type: 'spring', stiffness: 400, damping: 28 }}
            className="font-texte text-etiquette font-bold px-3 py-1 rounded-full bg-surface-2 text-encre-2"
          >
            Étape {currentStep} sur {totalSteps}
          </motion.span>
        </div>
      )}

      {/* Barre de progression segmentée avec transitions Framer Motion */}
      {showBar && (
        <div
          className="flex items-center gap-2 w-full"
          role="progressbar"
          aria-valuenow={currentStep}
          aria-valuemin={1}
          aria-valuemax={totalSteps}
          aria-label={`Progression : étape ${currentStep} sur ${totalSteps}`}
        >
          {Array.from({ length: totalSteps }, (_, idx) => {
            const stepNumber = idx + 1;
            const isCompleted = stepNumber < currentStep;
            const isFilled = stepNumber <= currentStep;

            return (
              <div
                key={`segment-${stepNumber}`}
                className="relative h-2 flex-1 rounded-full bg-surface-2 overflow-hidden ring-1 ring-inset ring-trait"
              >
                <motion.div
                  initial={false}
                  animate={{
                    width: isFilled ? '100%' : '0%',
                  }}
                  transition={{ type: 'spring', stiffness: 320, damping: 28 }}
                  className={`h-full rounded-full ${
                    isCompleted ? 'bg-menthe' : 'bg-primaire'
                  }`}
                />
              </div>
            );
          })}
        </div>
      )}

      {/* Puces et libellés sous la barre si demandés */}
      {showLabels && steps && steps.length > 0 && (
        <div className="flex items-center justify-between px-0.5">
          {Array.from({ length: totalSteps }, (_, idx) => {
            const stepNumber = idx + 1;
            const isCompleted = stepNumber < currentStep;
            const isCurrent = stepNumber === currentStep;
            const item = steps[idx];
            const title = typeof item === 'string' ? item : item?.title;

            return (
              <div
                key={`node-${stepNumber}`}
                className="flex items-center gap-1.5"
              >
                <motion.div
                  animate={{
                    scale: isCurrent ? 1.08 : 1,
                  }}
                  transition={{ type: 'spring', stiffness: 420, damping: 26 }}
                  className={`size-5 rounded-full flex items-center justify-center font-texte text-mini font-extrabold ${
                    isCompleted
                      ? 'bg-menthe text-sur-menthe'
                      : isCurrent
                      ? 'bg-primaire text-sur-primaire'
                      : 'bg-surface-2 text-encre-2'
                  }`}
                >
                  {isCompleted ? (
                    <Check className="size-3 stroke-[3]" />
                  ) : (
                    stepNumber
                  )}
                </motion.div>

                {title && (
                  <span
                    className={`font-texte text-mini font-bold ${
                      isCurrent
                        ? 'text-encre'
                        : isCompleted
                        ? 'text-encre-2'
                        : 'text-encre-2'
                    }`}
                  >
                    {title}
                  </span>
                )}
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
}
