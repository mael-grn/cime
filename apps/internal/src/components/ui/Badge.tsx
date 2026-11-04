'use client';

import { motion } from 'framer-motion';
import type { UserRole } from '@/models/User';

interface BadgeProps {
  role?: UserRole;
  label?: string;
  variant?: 'success' | 'warning' | 'danger' | 'info';
}

export function Badge({ role, label, variant }: BadgeProps) {
  let displayLabel = label || role || '';
  let colorClasses = 'bg-slate-100 text-slate-700 border-slate-200';

  if (role) {
    switch (role) {
      case 'ADMIN':
        displayLabel = 'Administrateur';
        colorClasses = 'bg-purple-50 text-purple-700 border-purple-200';
        break;
      case 'TEACHER':
        displayLabel = 'Formateur';
        colorClasses = 'bg-blue-50 text-blue-700 border-blue-200';
        break;
      case 'STUDENT':
        displayLabel = 'Étudiant';
        colorClasses = 'bg-emerald-50 text-emerald-700 border-emerald-200';
        break;
      case 'STAFF':
        displayLabel = 'Personnel';
        colorClasses = 'bg-amber-50 text-amber-700 border-amber-200';
        break;
    }
  } else if (variant) {
    switch (variant) {
      case 'success':
        colorClasses = 'bg-emerald-50 text-emerald-700 border-emerald-200';
        break;
      case 'danger':
        colorClasses = 'bg-rose-50 text-rose-700 border-rose-200';
        break;
      case 'warning':
        colorClasses = 'bg-amber-50 text-amber-700 border-amber-200';
        break;
      case 'info':
        colorClasses = 'bg-sky-50 text-sky-700 border-sky-200';
        break;
    }
  }

  return (
    <motion.span
      initial={{ scale: 0.9, opacity: 0 }}
      animate={{ scale: 1, opacity: 1 }}
      className={`inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium border ${colorClasses}`}
    >
      {displayLabel}
    </motion.span>
  );
}
