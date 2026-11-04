'use client';

import { motion } from 'framer-motion';
import Link from 'next/link';

interface SidebarProps {
  schoolName: string;
}

const navItems = [
  { label: 'Tableau de bord', href: '/', icon: '📊', active: true },
  { label: 'Utilisateurs & Rôles', href: '#users', icon: '👥' },
  { label: 'Formations & Modules', href: '#courses', icon: '📚' },
  { label: 'Notes & Évaluations', href: '#grades', icon: '📝' },
  { label: 'Paramètres Établissement', href: '#settings', icon: '⚙️' },
];

export function Sidebar({ schoolName }: SidebarProps) {
  return (
    <aside className="w-64 bg-slate-900 text-slate-300 flex flex-col shrink-0 min-h-screen">
      <div className="h-16 px-6 flex items-center gap-3 border-b border-slate-800">
        <div className="w-8 h-8 rounded-lg bg-indigo-600 flex items-center justify-center text-white font-bold text-sm">
          {schoolName.charAt(0)}
        </div>
        <div className="overflow-hidden">
          <p className="font-bold text-sm text-white truncate tracking-tight">{schoolName}</p>
          <span className="text-[10px] text-indigo-400 font-medium">ERP & Intranet</span>
        </div>
      </div>

      <nav className="flex-1 px-3 py-6 space-y-1">
        {navItems.map((item) => (
          <motion.div
            key={item.label}
            whileHover={{ x: 3 }}
            transition={{ duration: 0.15 }}
          >
            <Link
              href={item.href}
              className={`flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm font-medium ${
                item.active
                  ? 'bg-indigo-600 text-white'
                  : 'text-slate-400 hover:text-white hover:bg-slate-800'
              }`}
            >
              <span>{item.icon}</span>
              <span>{item.label}</span>
            </Link>
          </motion.div>
        ))}
      </nav>

      <div className="p-4 border-t border-slate-800 text-[11px] text-slate-500 text-center">
        Instance Dédiée Single-Tenant
      </div>
    </aside>
  );
}
