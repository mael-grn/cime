import { getSchoolName } from '@/utils/env';
import { StatsGrid } from '@/components/dashboard/StatsGrid';
import { UserListClient } from '@/components/dashboard/UserListClient';

export default function DashboardPage() {
  const schoolName = getSchoolName();

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold text-slate-900 tracking-tight">
          Tableau de bord • {schoolName}
        </h1>
        <p className="text-sm text-slate-500 mt-1">
          Supervision des effectifs, gestion des rôles et suivi académique de l’établissement.
        </p>
      </div>

      <StatsGrid />
      <UserListClient />
    </div>
  );
}
