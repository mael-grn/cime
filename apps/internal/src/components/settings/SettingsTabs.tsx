'use client';

import { motion } from 'framer-motion';

export type SettingsTabId = 'application' | 'etablissement' | 'donnees';

export interface SettingsTabsProps {
  activeTab: SettingsTabId;
  onTabChange: (tab: SettingsTabId) => void;
  isAdmin?: boolean;
}

const ALL_TABS: Array<{ id: SettingsTabId; label: string; adminOnly?: boolean }> = [
  { id: 'application', label: 'Application' },
  { id: 'etablissement', label: 'Établissement', adminOnly: true },
  { id: 'donnees', label: 'Données', adminOnly: true },
];

/**
 * Puces d'onglets positionnées en haut à droite selon DESIGN.md Section 8.4 et 8.5.
 * L'onglet Application est positionné en premier.
 * Les onglets Établissement et Données sont exclusivement réservés aux administrateurs.
 * L'arrière-plan actif glisse avec un ressort Framer Motion (layoutId) vers l'onglet sélectionné.
 */
export function SettingsTabs({ activeTab, onTabChange, isAdmin = false }: SettingsTabsProps) {
  const visibleTabs = ALL_TABS.filter((tab) => !tab.adminOnly || isAdmin);

  return (
    <div
      role="tablist"
      aria-label="Sections des paramètres"
      className="relative inline-flex p-1 rounded-full bg-surface-2 gap-1 border border-trait"
    >
      {visibleTabs.map((tab) => {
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
                ? 'text-sur-accent'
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
                className="absolute inset-0 bg-accent"
              />
            )}
            <span className="relative z-10">{tab.label}</span>
          </motion.button>
        );
      })}
    </div>
  );
}
