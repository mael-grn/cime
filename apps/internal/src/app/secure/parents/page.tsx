import type { Metadata } from 'next';
import { getSchoolName } from '@/utils/env';
import { GuardianServerService } from '@/services/server/GuardianServerService';
import type { GuardianDTO } from '@/models/Guardian';
import { GuardianListClient } from '@/components/guardians/GuardianListClient';

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = getSchoolName();
  return {
    title: `Parents & Responsables | ${schoolName}`,
  };
}

export default async function ParentsPage() {
  let initialGuardians: GuardianDTO[] = [];
  try {
    const list = await GuardianServerService.getAll();
    initialGuardians = list.map((g) => g.toDTO());
  } catch (error) {
    console.error('Erreur chargement SSR responsables légaux:', error);
  }

  return <GuardianListClient initialGuardians={initialGuardians} />;
}
