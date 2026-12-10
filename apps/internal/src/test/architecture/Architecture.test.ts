import { describe, it, expect } from 'vitest';
import fs from 'fs';
import path from 'path';

function getFilesRecursively(dir: string, extension: string = ''): string[] {
  let results: string[] = [];
  if (!fs.existsSync(dir)) return results;

  const list = fs.readdirSync(dir);
  for (const file of list) {
    const fullPath = path.join(dir, file);
    const stat = fs.statSync(fullPath);
    if (stat && stat.isDirectory()) {
      results = results.concat(getFilesRecursively(fullPath, extension));
    } else if (!extension || fullPath.endsWith(extension)) {
      results.push(fullPath);
    }
  }
  return results;
}

describe('Règles d’architecture et de qualité de code (GEMINI.md & Next.js Best Practices)', () => {
  const srcDir = path.resolve(__dirname, '../../');
  const appDir = path.join(srcDir, 'app');
  const componentsDir = path.join(srcDir, 'components');

  it('Règle 1: Aucune mention de dynamic = "force-dynamic" dans toute l’application', () => {
    const allTsFiles = getFilesRecursively(srcDir, '.ts')
      .concat(getFilesRecursively(srcDir, '.tsx'))
      .filter((f) => !f.endsWith('Architecture.test.ts'));

    const violations: string[] = [];

    for (const file of allTsFiles) {
      const content = fs.readFileSync(file, 'utf-8');
      if (content.includes("export const dynamic = 'force-dynamic'") || content.includes('export const dynamic = "force-dynamic"')) {
        violations.push(path.relative(srcDir, file));
      }
    }

    expect(
      violations,
      `Les fichiers suivants utilisent encore 'force-dynamic' : ${violations.join(', ')}`
    ).toEqual([]);
  });

  it('Règle 2: Les pages (page.tsx) et layouts (layout.tsx) ne doivent pas importer @/utils/db ni exécuter de requêtes SQL brutes', () => {
    const appFiles = getFilesRecursively(appDir, '.tsx');
    const pageAndLayoutFiles = appFiles.filter(
      (f) => f.endsWith('page.tsx') || f.endsWith('layout.tsx')
    );

    const violations: string[] = [];

    for (const file of pageAndLayoutFiles) {
      const content = fs.readFileSync(file, 'utf-8');
      if (content.includes('@/utils/db') || content.includes("from '@/utils/db'")) {
        violations.push(`${path.relative(srcDir, file)} (import direct @/utils/db)`);
      }
      if (/\b(SELECT|INSERT INTO|UPDATE\s+\w+\s+SET|DELETE FROM)\b/i.test(content)) {
        violations.push(`${path.relative(srcDir, file)} (requête SQL brute détectée)`);
      }
    }

    expect(
      violations,
      `Les pages/layouts suivants violent la séparation MVC et accèdent directement à la BD : ${violations.join(', ')}`
    ).toEqual([]);
  });

  it('Règle 3: Les pages et layouts doivent rester des React Server Components (aucun "use client")', () => {
    const appFiles = getFilesRecursively(appDir, '.tsx');
    const pageAndLayoutFiles = appFiles.filter(
      (f) => f.endsWith('page.tsx') || f.endsWith('layout.tsx')
    );

    const violations: string[] = [];

    for (const file of pageAndLayoutFiles) {
      const content = fs.readFileSync(file, 'utf-8');
      if (content.includes("'use client'") || content.includes('"use client"')) {
        violations.push(path.relative(srcDir, file));
      }
    }

    expect(
      violations,
      `Les pages/layouts suivants ont la directive 'use client' et détruisent le SSR : ${violations.join(', ')}`
    ).toEqual([]);
  });

  it('Règle 4: Les composants de présentation purs (Badge, Card, DataSettings) ne doivent pas avoir "use client"', () => {
    const pureDisplayFiles = [
      path.join(componentsDir, 'ui/Badge.tsx'),
      path.join(componentsDir, 'ui/Card.tsx'),
      path.join(componentsDir, 'settings/DataSettings.tsx'),
    ];

    const violations: string[] = [];

    for (const file of pureDisplayFiles) {
      if (fs.existsSync(file)) {
        const content = fs.readFileSync(file, 'utf-8');
        if (content.includes("'use client'") || content.includes('"use client"')) {
          violations.push(path.relative(srcDir, file));
        }
      }
    }

    expect(
      violations,
      `Les composants de présentation suivants ne doivent pas être marqués 'use client' : ${violations.join(', ')}`
    ).toEqual([]);
  });

  it('Règle 5: Le conteneur de notifications (NotificationContainer) ne doit être monté qu’une seule fois (NotificationProvider)', () => {
    const allComponentFiles = getFilesRecursively(componentsDir, '.tsx');

    const violations: string[] = [];

    for (const file of allComponentFiles) {
      if (file.endsWith('NotificationToast.tsx') || file.endsWith('NotificationProvider.tsx')) {
        continue;
      }
      const content = fs.readFileSync(file, 'utf-8');
      if (content.includes('<NotificationContainer') || content.includes('NotificationContainer')) {
        violations.push(path.relative(srcDir, file));
      }
    }

    expect(
      violations,
      `Les composants suivants contiennent un conteneur de toast en double : ${violations.join(', ')}`
    ).toEqual([]);
  });
});
