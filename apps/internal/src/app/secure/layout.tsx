import type { ReactNode } from 'react';
import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import { SESSION_COOKIE_NAME, verifySessionToken } from '@/utils/auth';
import { query } from '@/utils/db';
import { getSchoolName } from '@/utils/env';
import { User } from '@/models/User';
import { AppShell } from '@/components/layout/AppShell';

export const dynamic = 'force-dynamic';

interface UserDbRow {
  id: string;
  email: string;
  first_name: string;
  last_name: string;
  role: string;
  droits?: boolean;
  is_admin?: boolean;
  is_active: boolean;
  last_login_at: Date | string | null;
  created_at: Date | string;
  failed_attempts?: number;
  locked_until?: Date | string | null;
  role_label?: string;
}

export default async function SecureLayout({ children }: { children: ReactNode }) {
  const cookieStore = await cookies();
  const token = cookieStore.get(SESSION_COOKIE_NAME)?.value;

  if (!token) {
    redirect('/login');
  }

  const session = await verifySessionToken(token);
  if (!session) {
    redirect('/login');
  }

  // Requête utilisateur paramétrée
  const userResult = await query<UserDbRow>(
    'SELECT u.id, u.email, u.first_name, u.last_name, u.role, u.droits, u.is_active, u.last_login_at, u.created_at, u.failed_attempts, u.locked_until, r.label as role_label FROM users u LEFT JOIN roles r ON u.role = r.id WHERE u.id = $1 LIMIT 1',
    [session.sub]
  );

  const row = userResult.rows[0];
  if (!row || !row.is_active) {
    redirect('/login');
  }

  const user = User.fromRow(row);

  // Nom de l'établissement depuis la configuration de base de données (ou variable d'environnement)
  const settingsResult = await query<{ value: string }>(
    "SELECT value FROM establishment_settings WHERE key = 'name' LIMIT 1"
  );
  const schoolName = settingsResult.rows[0]?.value || getSchoolName();

  return (
    <AppShell user={user.toDTO()} schoolName={schoolName}>
      {children}
    </AppShell>
  );
}
