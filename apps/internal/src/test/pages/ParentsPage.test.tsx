import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen } from '@testing-library/react';
import ParentsPage, { generateMetadata } from '@/app/secure/parents/page';
import { GuardianServerService } from '@/services/server/GuardianServerService';
import { Guardian } from '@/models/Guardian';

vi.mock('next/navigation', () => ({
  useRouter: () => ({
    push: vi.fn(),
  }),
}));

describe('ParentsPage', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    process.env.NEXT_PUBLIC_SCHOOL_NAME = 'École Test';
  });

  const mockGuardians = [
    new Guardian('g-1', 'Sophie', 'Dubois', 'sophie.d@example.fr', '0600000000'),
  ];

  it('generates proper metadata using environment school name', async () => {
    const meta = await generateMetadata();
    expect(meta.title).toBe('Parents & Responsables | École Test');
  });

  it('renders SSR list with guardians from GuardianServerService', async () => {
    vi.spyOn(GuardianServerService, 'getAll').mockResolvedValue(mockGuardians);

    const Page = await ParentsPage();
    render(Page);

    expect(screen.getByRole('heading', { level: 1, name: 'Parents' })).toBeInTheDocument();
    expect(screen.getByText('Sophie Dubois')).toBeInTheDocument();
  });
});
