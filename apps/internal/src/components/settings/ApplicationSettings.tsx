'use client';

import { Card } from '@/components/ui/Card';
import { Badge } from '@/components/ui/Badge';

export function ApplicationSettings() {
  return (
    <div className="w-full flex flex-col gap-6">
      <Card title="Interface & Thème">
        <div className="flex flex-col gap-4">
          <div className="flex items-center justify-between p-4 rounded-champ bg-surface-2 border border-trait">
            <div className="flex flex-col">
              <span className="font-bold text-corps-l text-encre">Charte graphique</span>
              <span className="text-etiquette text-encre-2">Pastel expressif (Material 3 Expressive)</span>
            </div>
            <Badge label="Actif" variant="success" />
          </div>

          <div className="flex items-center justify-between p-4 rounded-champ bg-surface-2 border border-trait">
            <div className="flex flex-col">
              <span className="font-bold text-corps-l text-encre">Langue de l'interface</span>
              <span className="text-etiquette text-encre-2">Français (France)</span>
            </div>
            <Badge label="FR" variant="info" />
          </div>
        </div>
      </Card>

      <Card title="Sécurité des sessions">
        <div className="flex flex-col gap-3 text-corps text-encre-2 font-texte">
          <div className="p-4 rounded-champ bg-surface-2 border border-trait flex flex-col gap-2">
            <div className="flex items-center justify-between">
              <span className="font-bold text-corps-l text-encre">Stockage du jeton</span>
              <Badge label="httpOnly" variant="success" />
            </div>
            <p className="text-etiquette text-encre-2">
              Jeton de session chiffré stocké exclusivement en cookie HTTP sécurisé, inaccessible depuis le JavaScript client (protection XSS).
            </p>
          </div>

          <div className="p-4 rounded-champ bg-surface-2 border border-trait flex flex-col gap-2">
            <div className="flex items-center justify-between">
              <span className="font-bold text-corps-l text-encre">Protection brute-force</span>
              <Badge label="Actif" variant="success" />
            </div>
            <p className="text-etiquette text-encre-2">
              Verrouillage automatique après 5 échecs consécutifs d'authentification pendant 15 minutes.
            </p>
          </div>
        </div>
      </Card>
    </div>
  );
}
