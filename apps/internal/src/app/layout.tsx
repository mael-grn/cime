import type { Metadata } from "next";
import type { ReactNode } from "react";
import { Bricolage_Grotesque, Figtree } from "next/font/google";
import "./global.css";
import { getSchoolName } from "@/utils/env";

const titre = Bricolage_Grotesque({
  subsets: ["latin"],
  axes: ["opsz"],
  variable: "--police-titre",
  display: "swap",
});

const texte = Figtree({
  subsets: ["latin"],
  variable: "--police-texte",
  display: "swap",
});

export async function generateMetadata(): Promise<Metadata> {
  const schoolName = getSchoolName();
  return {
    title: {
      default: `Gestion Interne | ${schoolName}`,
      template: `%s | ${schoolName}`,
    },
    description: `Portail intranet de gestion interne - ${schoolName}.`,
  };
}

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="fr" className={`${titre.variable} ${texte.variable} h-full`}>
      <body className="h-full min-h-screen bg-fond text-encre font-texte antialiased">
        {children}
      </body>
    </html>
  );
}
