import type { Metadata } from "next";
import type { ReactNode } from "react";
import { cookies } from "next/headers";
import { Bricolage_Grotesque, Figtree } from "next/font/google";
import "./global.css";
import { getSchoolName } from "@/utils/env";
import { THEME_COOKIE_NAME, ACCENT_COOKIE_NAME } from "@/utils/theme";
import { NotificationProvider } from "@/components/ui/NotificationProvider";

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

export default async function RootLayout({ children }: { children: ReactNode }) {
  const cookieStore = await cookies();
  const theme = cookieStore.get(THEME_COOKIE_NAME)?.value;
  const dataTheme = theme && theme !== "system" ? theme : undefined;
  const accent = cookieStore.get(ACCENT_COOKIE_NAME)?.value;
  const dataAccent = accent && ['lilas', 'menthe', 'peche', 'citron', 'ciel', 'rose'].includes(accent) ? accent : undefined;

  return (
    <html
      lang="fr"
      data-theme={dataTheme}
      data-accent={dataAccent}
      className={`${titre.variable} ${texte.variable} h-full`}
    >
      <body className="h-full min-h-screen bg-fond text-encre font-texte antialiased">
        <NotificationProvider>{children}</NotificationProvider>
      </body>
    </html>
  );
}
