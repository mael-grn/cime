import { describe, it, expect, beforeEach, afterEach } from 'vitest';
import { render } from '@testing-library/react';
import ParentsPage, { generateMetadata } from '@/app/secure/parents/page';

describe('ParentsPage', () => {
  const originalSchoolName = process.env.NEXT_PUBLIC_SCHOOL_NAME;

  beforeEach(() => {
    process.env.NEXT_PUBLIC_SCHOOL_NAME = 'École Test';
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
    expect(meta.title).toBe('Parents | École Test');
  });

  it('renders empty container without throwing', () => {
    const { container } = render(<ParentsPage />);
    expect(container).toBeInTheDocument();
  });
});
