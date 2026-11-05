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
 * L'arrière-plan actif glisse avec un ressort Framer Motion (layoutId) vers l'onglet sélectionné.
 */
export function SettingsTabs({ activeTab, onTabChange }: SettingsTabsProps) {
  return (
    <div
      role="tablist"
      aria-label="Sections des paramètres"
      className="relative inline-flex p-1 rounded-full bg-surface-2 gap-1 border border-trait"
    >
      {TABS.map((tab) => {
        const isActive = activeTab === tab.id;
        return (
          <motion.button
            key={tab.id}
            role="tab"
            aria-selected={isActive}
            onClick={() => onTabChange(tab.id)}
            whileHover={{ scale: 1.04 }}
            whileTap={{ scale: 0.94 }}
            transition={{ type: 'spring', stiffness: 500, damping: 28 }}
            className={`relative px-5 h-9 text-etiquette font-bold cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-primaire select-none ${
              isActive
                ? 'text-sur-lilas'
                : 'text-encre-2 hover:text-encre'
            }`}
          >
            {/* Arrière-plan animé glissant vers l'onglet actif via layoutId */}
            {isActive && (
              <motion.div
                layoutId="settingsTabActiveIndicator"
                initial={{ borderRadius: 20 }}
                animate={{ borderRadius: 20 }}
                whileHover={{ borderRadius: 14 }}
                whileTap={{ borderRadius: 10 }}
                transition={{
                  type: 'spring',
                  stiffness: 450,
                  damping: 32,
                }}
                className="absolute inset-0 bg-lilas"
              />
            )}
            <span className="relative z-10">{tab.label}</span>
          </motion.button>
        );
      })}
    </div>
  );
}
