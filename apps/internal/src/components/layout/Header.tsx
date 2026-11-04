'use client';

import { motion } from 'framer-motion';

interface HeaderProps {
  schoolName: string;
  marketingUrl: string;
}

export function Header({ schoolName, marketingUrl }: HeaderProps) {
  return (
    <header className="h-16 bg-white border-b border-slate-200 px-6 flex items-center justify-between">
      <div className="flex items-center gap-3">
        <h1 className="text-sm font-semibold text-slate-800">
          Système de Gestion Intégré • <span className="text-indigo-600">{schoolName}</span>
        </h1>
      </div>

      <div className="flex items-center gap-4">
        <motion.a
          href={marketingUrl}
          target="_blank"
          rel="noopener noreferrer"
          whileHover={{ scale: 1.02 }}
          whileTap={{ scale: 0.98 }}
          className="text-xs font-medium text-slate-600 hover:text-indigo-600"
        >
          Voir le site public ↗
        </motion.a>

        <div className="h-6 w-px bg-slate-200" />

        <div className="flex items-center gap-2">
          <div className="w-8 h-8 rounded-full bg-indigo-100 text-indigo-700 flex items-center justify-center font-bold text-xs">
            AD
          </div>
          <div className="hidden sm:block text-left">
            <p className="text-xs font-semibold text-slate-800 leading-none">Administration</p>
            <p className="text-[10px] text-slate-500 mt-0.5">admin@cime.internal</p>
          </div>
        </div>
      </div>
    </header>
  );
}
