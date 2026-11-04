'use client';

import { motion } from 'framer-motion';
import { Card } from '@/components/ui/Card';

const stats = [
  { label: 'Étudiants Inscrits', value: '428', change: '+12% ce semestre', icon: '🎓' },
  { label: 'Corps Enseignant', value: '34', change: '8 intervenants experts', icon: '👨‍🏫' },
  { label: 'Modules Actifs', value: '26', change: '3 sessions d’examen', icon: '📖' },
  { label: 'Taux de Réussite', value: '96.4%', change: 'Promotion sortante', icon: '🎯' },
];

export function StatsGrid() {
  return (
    <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4 mb-8">
      {stats.map((stat, idx) => (
        <motion.div
          key={stat.label}
          initial={{ opacity: 0, y: 15 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.35, delay: idx * 0.08 }}
        >
          <Card className="flex items-center gap-4">
            <div className="w-12 h-12 rounded-lg bg-indigo-50 flex items-center justify-center text-xl shrink-0">
              {stat.icon}
            </div>
            <div>
              <p className="text-xs text-slate-500 font-medium">{stat.label}</p>
              <p className="text-xl font-bold text-slate-900 mt-0.5">{stat.value}</p>
              <p className="text-[10px] text-emerald-600 font-medium mt-0.5">{stat.change}</p>
            </div>
          </Card>
        </motion.div>
      ))}
    </div>
  );
}
