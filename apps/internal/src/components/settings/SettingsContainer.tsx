'use client';

import { useState } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { SettingsTabs, type SettingsTabId } from '@/components/settings/SettingsTabs';
import { ApplicationSettings } from '@/components/settings/ApplicationSettings';
import { EstablishmentSettings } from '@/components/settings/EstablishmentSettings';
import { DataSettings } from '@/components/settings/DataSettings';
import type { UserDTO } from '@/models/User';

export interface SettingsContainerProps {
  initialSchoolName: string;
  initialMembers: UserDTO[];
  currentUser: UserDTO;
}

export function SettingsContainer({
  initialSchoolName,
  initialMembers,
  currentUser,
}: SettingsContainerProps) {
  // L'onglet Application est le premier affiché dans la liste par défaut
  const [activeTab, setActiveTab] = useState<SettingsTabId>('application');
  const [schoolName, setSchoolName] = useState(initialSchoolName);

  // Sécurité d'état : les onglets Établissement et Données sont strictement réservés aux administrateurs
  const handleTabChange = (newTab: SettingsTabId) => {
    if (!currentUser.isAdmin && newTab !== 'application') {
      return;
    }
    setActiveTab(newTab);
  };

  return (
    <div className="w-full flex flex-col gap-8">
      {/* En-tête des paramètres avec onglets alignés en haut à droite */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <h1 className="font-titre text-section text-encre font-bold">Paramètres</h1>
        <div className="flex justify-start sm:justify-end">
          <SettingsTabs
            activeTab={activeTab}
            onTabChange={handleTabChange}
            isAdmin={currentUser.isAdmin}
          />
        </div>
      </div>

      {/* Contenu de l'onglet actif avec transition Framer Motion fluide */}
      <AnimatePresence mode="wait">
        <motion.div
          key={activeTab}
          initial={{ opacity: 0, y: 10 }}
          animate={{ opacity: 1, y: 0 }}
          exit={{ opacity: 0, y: -10 }}
          transition={{ duration: 0.2, ease: 'easeOut' }}
          className="w-full"
        >
          {activeTab === 'application' && <ApplicationSettings />}

          {activeTab === 'etablissement' && currentUser.isAdmin && (
            <EstablishmentSettings
              initialSchoolName={schoolName}
              initialMembers={initialMembers}
              currentUser={currentUser}
              onSchoolNameUpdated={setSchoolName}
            />
          )}

          {activeTab === 'donnees' && currentUser.isAdmin && <DataSettings />}
        </motion.div>
      </AnimatePresence>
    </div>
  );
}
