import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen } from '@testing-library/react';
import GuardianDetailPage, { generateMetadata } from '@/app/secure/parents/[id]/page';
import { NotificationProvider } from '@/components/ui/NotificationProvider';
import { GuardianServerService } from '@/services/server/GuardianServerService';
import { Guardian } from '@/models/Guardian';

vi.mock('next/headers', () => ({
  cookies: vi.fn(() =>
    Promise.resolve({
      get: vi.fn(() => ({ value: 'test-token' })),
    })
  ),
}));

vi.mock('@/utils/auth', () => ({
  SESSION_COOKIE_NAME: 'session',
  verifySessionToken: vi.fn(() => Promise.resolve({ sub: 'user-admin', isAdmin: true })),
}));

vi.mock('@/services/server/GuardianServerService', () => ({
  GuardianServerService: {
    getById: vi.fn(),
    getStudentsForGuardian: vi.fn(),
  },
}));

describe('GuardianDetailPage', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    process.env.NEXT_PUBLIC_SCHOOL_NAME = 'École Test';
  });

  const mockGuardian = new Guardian(
    'g-1',
    'Sophie',
    'Dubois',
    'sophie.d@example.fr',
    '0611223344'
  );

  it('generates metadata with guardian full name', async () => {
    vi.mocked(GuardianServerService.getById).mockResolvedValue(mockGuardian);

    const meta = await generateMetadata({ params: Promise.resolve({ id: 'g-1' }) });
    expect(meta.title).toBe('Sophie Dubois | École Test');
  });

  it('renders guardian detail page with identity and linked students', async () => {
    vi.mocked(GuardianServerService.getById).mockResolvedValue(mockGuardian);
    vi.mocked(GuardianServerService.getStudentsForGuardian).mockResolvedValue([
      {
        studentId: 's-1',
        firstName: 'Léo',
        lastName: 'Dubois',
        fullName: 'Léo Dubois',
        birthDate: '2018-05-12',
        relationship: 'MERE',
        relationshipCustom: null,
        isPrimary: true,
      },
    ]);

    const Page = await GuardianDetailPage({ params: Promise.resolve({ id: 'g-1' }) });
    render(<NotificationProvider>{Page}</NotificationProvider>);

    expect(screen.getByRole('heading', { level: 1, name: 'Sophie Dubois' })).toBeInTheDocument();
    expect(screen.getAllByText('sophie.d@example.fr').length).toBeGreaterThanOrEqual(1);
    expect(screen.getByText('Léo Dubois')).toBeInTheDocument();
  });
});
