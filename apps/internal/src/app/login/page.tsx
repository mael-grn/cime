import Image from "next/image";
import type { Metadata } from "next";
import { getSchoolName } from "@/utils/env";
import { LoginForm } from "@/components/forms/LoginForm";

export const dynamic = 'force-dynamic';

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = getSchoolName();
  return {
    title: `Connexion | ${schoolName}`,
  };
}

export default function LoginPage() {
  return (
    <main className="relative min-h-screen w-full flex items-center justify-center p-6 overflow-hidden bg-fond">
      <div className="absolute inset-0 z-0 pointer-events-none">
        <Image
          src="/images/school-facade.jpg"
          alt="Façade de l'établissement"
          fill
          priority
          sizes="100vw"
          className="object-cover opacity-30"
        />
      </div>

      <div className="relative z-10 w-full flex justify-center">
        <LoginForm />
      </div>
    </main>
  );
}
