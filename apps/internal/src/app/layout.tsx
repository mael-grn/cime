import type { Metadata } from "next";
import type { ReactNode } from "react";
import { cookies } from "next/headers";
import { Bricolage_Grotesque, Figtree } from "next/font/google";
import "./global.css";
import { getSchoolName } from "@/utils/env";
import { THEME_COOKIE_NAME, ACCENT_COOKIE_NAME, ANIMATIONS_COOKIE_NAME } from "@/utils/theme";
import { NotificationProvider } from "@/components/ui/NotificationProvider";
import { AnimationProvider } from "@/components/animations/AnimationProvider";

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
  const animationsCookie = cookieStore.get(ANIMATIONS_COOKIE_NAME)?.value;
  const initialAnimations = animationsCookie !== 'false';

  return (
    <html
      lang="fr"
      data-theme={dataTheme}
      data-accent={dataAccent}
      data-reduced-motion={!initialAnimations ? 'true' : undefined}
      suppressHydrationWarning
      className={`${titre.variable} ${texte.variable} h-full`}
    >
      <head>
        <script
          dangerouslySetInnerHTML={{
            __html: `
              (function() {
                try {
                  var t = localStorage.getItem('cime-theme');
                  if (t === 'dark' || t === 'light') {
                    document.documentElement.setAttribute('data-theme', t);
                  } else if (t === 'system') {
                    document.documentElement.removeAttribute('data-theme');
                  }
                  var a = localStorage.getItem('cime-accent');
                  if (a && ['lilas','menthe','peche','citron','ciel','rose'].indexOf(a) !== -1) {
                    document.documentElement.setAttribute('data-accent', a);
                  }
                  var anim = localStorage.getItem('cime-animations');
                  if (anim === 'false') {
                    document.documentElement.setAttribute('data-reduced-motion', 'true');
                  } else if (anim === 'true') {
                    document.documentElement.removeAttribute('data-reduced-motion');
                  }
                } catch(e) {}
              })();
            `,
          }}
        />
      </head>
      <body className="h-full min-h-screen bg-fond text-encre font-texte antialiased">
        <AnimationProvider initialEnabled={initialAnimations}>
          <NotificationProvider>{children}</NotificationProvider>
        </AnimationProvider>
      </body>
    </html>
  );
}
