import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { render, screen } from '@testing-library/react';
import ElevesPage, { generateMetadata } from '@/app/secure/eleves/page';
import { NotificationProvider } from '@/components/ui/NotificationProvider';
import * as db from '@/utils/db';

vi.mock('next/navigation', () => ({
  useRouter: () => ({
    push: vi.fn(),
  }),
}));

vi.mock('@/utils/db', () => ({
  query: vi.fn(),
  getDbPool: vi.fn(),
}));

describe('ElevesPage', () => {
  const originalSchoolName = process.env.NEXT_PUBLIC_SCHOOL_NAME;

  beforeEach(() => {
    process.env.NEXT_PUBLIC_SCHOOL_NAME = 'École Test';
    vi.mocked(db.query).mockResolvedValue({
      rows: [],
      command: 'SELECT',
      rowCount: 0,
      oid: 0,
      fields: [],
    });
  });

  afterEach(() => {
    if (originalSchoolName) {
      process.env.NEXT_PUBLIC_SCHOOL_NAME = originalSchoolName;
    } else {
      delete process.env.NEXT_PUBLIC_SCHOOL_NAME;
    }
  });

  it('generates proper metadata using environment school name', async () => {
    const meta = await generateMetadata();
    expect(meta.title).toBe('Élèves | École Test');
  });

  it('renders student list client within page', async () => {
    const Page = await ElevesPage();
    render(<NotificationProvider>{Page}</NotificationProvider>);

    expect(screen.getByRole('heading', { level: 1, name: 'Élèves' })).toBeInTheDocument();
    expect(screen.getAllByRole('button', { name: /Ajouter un élève/i })[0]).toBeInTheDocument();
  });
});
