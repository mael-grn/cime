import type { Metadata } from 'next';
import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import { SESSION_COOKIE_NAME, verifySessionToken } from '@/utils/auth';
import { query } from '@/utils/db';
import { getSchoolName } from '@/utils/env';
import { User, type UserDTO } from '@/models/User';
import { SettingsContainer } from '@/components/settings/SettingsContainer';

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
  last_login_at?: Date | string | null;
  created_at: Date | string;
  failed_attempts?: number;
  locked_until?: Date | string | null;
  role_label?: string;
}

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = getSchoolName();
  return {
    title: `Paramètres | ${schoolName}`,
  };
}

export default async function SettingsPage() {
  const cookieStore = await cookies();
  const token = cookieStore.get(SESSION_COOKIE_NAME)?.value;

  if (!token) {
    redirect('/login');
  }

  const session = await verifySessionToken(token);
  if (!session) {
    redirect('/login');
  }

  // Utilisateur connecté
  const currentUserResult = await query<UserDbRow>(
    'SELECT u.id, u.email, u.first_name, u.last_name, u.role, u.droits, u.is_active, u.last_login_at, u.created_at, r.label as role_label FROM users u LEFT JOIN roles r ON u.role = r.id WHERE u.id = $1 LIMIT 1',
    [session.sub]
  );

  const currentUserRow = currentUserResult.rows[0];
  if (!currentUserRow || !currentUserRow.is_active) {
    redirect('/login');
  }

  const currentUser = User.fromRow(currentUserRow).toDTO();

  // Nom de l'établissement
  const settingsResult = await query<{ value: string }>(
    "SELECT value FROM establishment_settings WHERE key = 'name' LIMIT 1"
  );
  const schoolName = settingsResult.rows[0]?.value || getSchoolName();

  // Liste des membres de l'établissement (réservée exclusivement aux administrateurs)
  let members: UserDTO[] = [];
  if (currentUser.isAdmin) {
    const membersResult = await query<UserDbRow>(
      'SELECT u.id, u.email, u.first_name, u.last_name, u.role, u.droits, u.is_active, u.last_login_at, u.created_at, r.label as role_label FROM users u LEFT JOIN roles r ON u.role = r.id WHERE u.is_active = true ORDER BY u.first_name ASC, u.last_name ASC'
    );
    members = membersResult.rows.map((row) => User.fromRow(row).toDTO());
  }

  return (
    <SettingsContainer
      initialSchoolName={schoolName}
      initialMembers={members}
      currentUser={currentUser}
    />
  );
}
