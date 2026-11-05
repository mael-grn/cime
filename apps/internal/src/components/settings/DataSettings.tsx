'use client';

import { Card } from '@/components/ui/Card';
import { Badge } from '@/components/ui/Badge';

export function DataSettings() {
  return (
    <div className="w-full flex flex-col gap-6">
      <Card title="Base de données dédiée">
        <div className="flex flex-col gap-4">
          <div className="p-4 rounded-champ bg-surface-2 border border-trait flex flex-col gap-2">
            <div className="flex items-center justify-between">
              <span className="font-bold text-corps-l text-encre">Architecture Single-Tenant</span>
              <Badge label="Isolée" variant="success" />
            </div>
            <p className="text-etiquette text-encre-2">
              Chaque établissement dispose de son propre conteneur PostgreSQL isolé. Les données de l'école ne sont jamais partagées ou mélangées avec un autre établissement.
            </p>
          </div>

          <div className="p-4 rounded-champ bg-surface-2 border border-trait flex flex-col gap-2">
            <div className="flex items-center justify-between">
              <span className="font-bold text-corps-l text-encre">Conformité schéma 3FN</span>
              <Badge label="3FN" variant="info" />
            </div>
            <p className="text-etiquette text-encre-2">
              Schéma relationnel normalisé à la 3ème Forme Normale, éliminant les redondances et garantissant l'intégrité référentielle stricte.
            </p>
          </div>
        </div>
      </Card>

      <Card title="Journalisation d'audit">
        <div className="p-4 rounded-champ bg-surface-2 border border-trait flex flex-col gap-2">
          <div className="flex items-center justify-between">
            <span className="font-bold text-corps-l text-encre">Traçabilité des modifications</span>
            <Badge label="Actif" variant="success" />
          </div>
          <p className="text-etiquette text-encre-2">
            Toutes les modifications de paramètres et de comptes membres sont enregistrées dans la table d'audit avec horodatage et adresse IP.
          </p>
        </div>
      </Card>
    </div>
  );
}
