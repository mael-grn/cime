import type { Metadata } from "next";
import { getSchoolName } from "@/utils/env";

export const dynamic = 'force-dynamic';

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = getSchoolName();
  return {
    title: `Tableau de bord | ${schoolName}`,
  };
}

export default function SecureDashboardPage() {
  // Page blanche temporaire selon les spécifications
  return <div className="min-h-screen bg-surface" />;
}
