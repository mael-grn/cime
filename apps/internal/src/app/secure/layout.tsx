import type { ReactNode } from 'react';
import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import { SESSION_COOKIE_NAME, verifySessionToken } from '@/utils/auth';
import { query } from '@/utils/db';
import { User } from '@/models/User';
import { Sidebar } from '@/components/layout/Sidebar';

export const dynamic = 'force-dynamic';

interface UserDbRow {
  id: string;
  email: string;
  first_name: string;
  last_name: string;
  role: string;
  is_admin: boolean;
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

  const result = await query<UserDbRow>(
    'SELECT u.id, u.email, u.first_name, u.last_name, u.role, u.is_admin, u.is_active, u.last_login_at, u.created_at, u.failed_attempts, u.locked_until, r.label as role_label FROM users u LEFT JOIN roles r ON u.role = r.id WHERE u.id = $1 LIMIT 1',
    [session.sub]
  );

  const row = result.rows[0];
  if (!row || !row.is_active) {
    redirect('/login');
  }

  const user = User.fromRow(row);

  return (
    <div className="min-h-screen flex bg-fond text-encre">
      <Sidebar user={user.toDTO()} />
      <main className="flex-1 p-6 md:p-10 overflow-y-auto min-w-0">{children}</main>
    </div>
  );
}
