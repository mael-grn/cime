'use client';

import { type ReactNode } from 'react';
import { motion, AnimatePresence } from 'framer-motion';

export interface StepTransitionProps {
  stepKey: string | number;
  direction: number;
  children: ReactNode;
  height?: number | string;
  className?: string;
}

const variants = {
  enter: (dir: number) => ({
    x: dir >= 0 ? 28 : -28,
    opacity: 0,
    scale: 0.99,
  }),
  center: {
    x: 0,
    opacity: 1,
    scale: 1,
    transition: {
      type: 'spring' as const,
      stiffness: 350,
      damping: 30,
    },
  },
  exit: (dir: number) => ({
    x: dir >= 0 ? -28 : 28,
    opacity: 0,
    scale: 0.99,
    transition: {
      duration: 0.14,
      ease: [0.32, 0, 0.67, 0] as [number, number, number, number],
    },
  }),
};

export function StepTransition({
  stepKey,
  direction,
  children,
  height,
  className = '',
}: StepTransitionProps) {
  const isHeightControlled = height !== undefined;

  return (
    <motion.div
      animate={isHeightControlled ? { height } : undefined}
      transition={{ type: 'spring', stiffness: 350, damping: 30 }}
      className={`relative w-full overflow-hidden ${className}`}
    >
      <AnimatePresence mode="popLayout" custom={direction} initial={false}>
        <motion.div
          key={stepKey}
          custom={direction}
          variants={variants}
          initial="enter"
          animate="center"
          exit="exit"
          className="size-full flex flex-col"
        >
          {children}
        </motion.div>
      </AnimatePresence>
    </motion.div>
  );
}
