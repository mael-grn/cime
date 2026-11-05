import type { Metadata } from 'next';
import { getSchoolName } from '@/utils/env';
import { Card } from '@/components/ui/Card';

export const dynamic = 'force-dynamic';

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = getSchoolName();
  return {
    title: `Paramètres | ${schoolName}`,
  };
}

export default function SettingsPage() {
  const schoolName = getSchoolName();

  return (
    <div className="max-w-4xl flex flex-col gap-8">
      <h1 className="font-titre text-section text-encre">Paramètres</h1>

      <div className="grid gap-6">
        <Card title="Établissement">
          <div className="flex flex-col gap-2">
            <span className="text-etiquette text-encre-2">Nom de l'établissement</span>
            <div className="h-14 px-5 rounded-champ bg-surface-2 flex items-center font-bold text-corps-l text-encre">
              {schoolName}
            </div>
          </div>
        </Card>

        <Card title="Sécurité & Session">
          <div className="flex flex-col gap-3 text-corps text-encre-2">
            <p>
              Authentification sécurisée par jeton chiffré stocké exclusivement en cookie HTTP{' '}
              <span className="font-mono text-mini text-primaire">httpOnly</span>.
            </p>
            <p>
              Protection contre les attaques par force brute active (verrouillage temporaire après 5 échecs).
            </p>
          </div>
        </Card>
      </div>
    </div>
  );
}
