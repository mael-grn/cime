import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen } from '@testing-library/react';
import StudentDetailPage, { generateMetadata } from '@/app/secure/eleves/[id]/page';
import { NotificationProvider } from '@/components/ui/NotificationProvider';
import { StudentServerService } from '@/services/server/StudentServerService';
import { Student } from '@/models/Student';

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

vi.mock('@/services/server/StudentServerService', () => ({
  StudentServerService: {
    getById: vi.fn(),
  },
}));

describe('StudentDetailPage', () => {
  const mockStudent = new Student(
    's-123',
    'Alice',
    'Renard',
    '2015-04-10',
    [],
    '2026-01-01T00:00:00Z',
    '2026-01-01T00:00:00Z'
  );

  beforeEach(() => {
    vi.clearAllMocks();
    process.env.NEXT_PUBLIC_SCHOOL_NAME = 'École Test';
  });

  it('generates metadata with student name', async () => {
    vi.mocked(StudentServerService.getById).mockResolvedValue(mockStudent);

    const meta = await generateMetadata({ params: Promise.resolve({ id: 's-123' }) });
    expect(meta.title).toContain('Alice Renard');
  });

  it('renders student detail page with student info', async () => {
    vi.mocked(StudentServerService.getById).mockResolvedValue(mockStudent);

    const Page = await StudentDetailPage({ params: Promise.resolve({ id: 's-123' }) });
    render(<NotificationProvider>{Page}</NotificationProvider>);

    expect(screen.getByRole('heading', { level: 1, name: 'Alice Renard' })).toBeInTheDocument();
    expect(screen.getByRole('link', { name: /Retour aux élèves/i })).toBeInTheDocument();
  });
});
