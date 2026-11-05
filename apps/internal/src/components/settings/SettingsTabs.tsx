'use client';

import { motion } from 'framer-motion';

export type SettingsTabId = 'etablissement' | 'application' | 'donnees';

export interface SettingsTabsProps {
  activeTab: SettingsTabId;
  onTabChange: (tab: SettingsTabId) => void;
}

const TABS: Array<{ id: SettingsTabId; label: string }> = [
  { id: 'etablissement', label: 'Établissement' },
  { id: 'application', label: 'Application' },
  { id: 'donnees', label: 'Données' },
];

/**
 * Puces d'onglets positionnées en haut à droite selon DESIGN.md Section 8.4 et 8.5.
 * Interpolation de courbure de coin et indicateur actif animés par ressorts Framer Motion.
 */
export function SettingsTabs({ activeTab, onTabChange }: SettingsTabsProps) {
  return (
    <div
      role="tablist"
      aria-label="Sections des paramètres"
      className="inline-flex p-1 rounded-full bg-surface-2 gap-1 border border-trait"
    >
      {TABS.map((tab) => {
        const isActive = activeTab === tab.id;
        return (
          <motion.button
            key={tab.id}
            role="tab"
            aria-selected={isActive}
            onClick={() => onTabChange(tab.id)}
            initial={{ borderRadius: 20 }}
            animate={{ borderRadius: isActive ? 20 : 12 }}
            whileHover={{ scale: 1.04, borderRadius: 14 }}
            whileTap={{ scale: 0.94, borderRadius: 10 }}
            transition={{ type: 'spring', stiffness: 500, damping: 28 }}
            className={`relative px-5 h-9 text-etiquette font-bold cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire ${
              isActive
                ? 'bg-lilas text-sur-lilas'
                : 'bg-transparent text-encre-2 hover:text-encre'
            }`}
          >
            {tab.label}
          </motion.button>
        );
      })}
    </div>
  );
}
