import type { Config } from "tailwindcss";

const config: Config = {
  content: ["./src/app/**/*.{ts,tsx}", "./src/components/**/*.{ts,tsx}"],
  theme: {
    extend: {
      colors: {
        fond: "var(--fond)",
        surface: "var(--surface)",
        "surface-2": "var(--surface-2)",
        trait: "var(--trait)",
        encre: "var(--encre)",
        "encre-2": "var(--encre-2)",
        primaire: "var(--primaire)",
        "sur-primaire": "var(--sur-primaire)",
        accent: "var(--accent)",
        "sur-accent": "var(--sur-accent)",
        "vif-accent": "var(--vif-accent)",
        lilas: "var(--lilas)",
        "sur-lilas": "var(--sur-lilas)",
        menthe: "var(--menthe)",
        "sur-menthe": "var(--sur-menthe)",
        peche: "var(--peche)",
        "sur-peche": "var(--sur-peche)",
        citron: "var(--citron)",
        "sur-citron": "var(--sur-citron)",
        ciel: "var(--ciel)",
        "sur-ciel": "var(--sur-ciel)",
        rose: "var(--rose)",
        "sur-rose": "var(--sur-rose)",
        "vif-lilas": "var(--vif-lilas)",
        "vif-menthe": "var(--vif-menthe)",
        "vif-peche": "var(--vif-peche)",
        "vif-citron": "var(--vif-citron)",
        "vif-ciel": "var(--vif-ciel)",
        "vif-rose": "var(--vif-rose)",
      },
      fontFamily: {
        titre: ["var(--police-titre)", "system-ui", "sans-serif"],
        texte: ["var(--police-texte)", "system-ui", "sans-serif"],
      },
      fontSize: {
        affiche: [
          "4rem",
          { lineHeight: "1", letterSpacing: "-0.03em", fontWeight: "800" },
        ],
        titre: [
          "2.75rem",
          { lineHeight: "1.05", letterSpacing: "-0.02em", fontWeight: "800" },
        ],
        section: [
          "2rem",
          {
            lineHeight: "2.25rem",
            letterSpacing: "-0.02em",
            fontWeight: "800",
          },
        ],
        carte: [
          "1.375rem",
          {
            lineHeight: "1.75rem",
            letterSpacing: "-0.01em",
            fontWeight: "700",
          },
        ],
        chiffre: [
          "2.25rem",
          { lineHeight: "1", letterSpacing: "-0.02em", fontWeight: "800" },
        ],
        "corps-l": ["1.0625rem", { lineHeight: "1.625rem", fontWeight: "500" }],
        corps: ["0.875rem", { lineHeight: "1.25rem", fontWeight: "500" }],
        bouton: ["0.9375rem", { lineHeight: "1", fontWeight: "700" }],
        etiquette: [
          "0.8125rem",
          { lineHeight: "1rem", letterSpacing: "0.02em", fontWeight: "700" },
        ],
        mini: ["0.75rem", { lineHeight: "1rem", fontWeight: "600" }],
      },
      borderRadius: {
        xs: "0.5rem",
        s: "0.75rem",
        m: "1rem",
        champ: "1.125rem",
        l: "1.5rem",
        xl: "2rem",
        xxl: "2.5rem",
        goutte: "2.25rem 2.25rem 2.25rem 0.625rem",
        arche: "999px 999px 1rem 1rem",
      },
    },
  },
  plugins: [],
};

export default config;
