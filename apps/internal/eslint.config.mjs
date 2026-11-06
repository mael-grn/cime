import tsParser from "@typescript-eslint/parser";

const eslintConfig = [
  {
    files: ["**/*.ts", "**/*.tsx"],
    languageOptions: {
      parser: tsParser,
      parserOptions: {
        ecmaVersion: "latest",
        sourceType: "module",
        ecmaFeatures: {
          jsx: true,
        },
      },
    },
    rules: {
      "no-restricted-syntax": [
        "error",
        {
          selector:
            "ExportNamedDeclaration > VariableDeclaration > VariableDeclarator[id.name='dynamic'][init.value='force-dynamic']",
          message:
            "L'utilisation de `export const dynamic = 'force-dynamic'` est interdite. Next.js gère la dynamicité automatiquement.",
        },
      ],
    },
  },
  {
    files: ["src/app/**/page.tsx", "src/app/**/layout.tsx"],
    rules: {
      "no-restricted-imports": [
        "error",
        {
          paths: [
            {
              name: "@/utils/db",
              message:
                "L'accès direct à la base de données depuis les pages et layouts est interdit. Utilisez la couche de service dans src/services/server/.",
            },
          ],
        },
      ],
    },
  },
];

export default eslintConfig;
