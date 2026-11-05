'use client';

import type { ReactNode } from 'react';
import { NotificationContainer } from '@/components/ui/NotificationToast';

export interface NotificationProviderProps {
  children: ReactNode;
}

/**
 * Fournisseur racine du système de notifications toast.
 * À insérer dans le RootLayout pour rendre le conteneur disponible sur toutes les pages.
 */
export function NotificationProvider({ children }: NotificationProviderProps) {
  return (
    <>
      {children}
      <NotificationContainer />
    </>
  );
}
