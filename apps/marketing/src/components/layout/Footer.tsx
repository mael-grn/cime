'use client';

interface FooterProps {
  schoolName: string;
}

export function Footer({ schoolName }: FooterProps) {
  const currentYear = new Date().getFullYear();

  return (
    <footer className="bg-slate-900 text-slate-400 py-12 border-t border-slate-800">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <div className="grid grid-cols-1 md:grid-cols-4 gap-8 mb-8">
          <div className="md:col-span-2">
            <span className="text-white font-bold text-lg">{schoolName}</span>
            <p className="mt-3 text-sm text-slate-400 max-w-md">
              Établissement d’enseignement supérieur dédié à l’excellence pédagogique,
              à l’innovation et à l’insertion professionnelle durable de nos étudiants.
            </p>
          </div>
          <div>
            <h4 className="text-white text-sm font-semibold mb-3">Navigation</h4>
            <ul className="space-y-2 text-sm">
              <li><a href="#programs" className="hover:text-white">Formations</a></li>
              <li><a href="#admissions" className="hover:text-white">Candidatures</a></li>
              <li><a href="#contact" className="hover:text-white">Contact</a></li>
            </ul>
          </div>
          <div>
            <h4 className="text-white text-sm font-semibold mb-3">Mentions Légales</h4>
            <ul className="space-y-2 text-sm">
              <li><span className="hover:text-white cursor-pointer">Politique de confidentialité</span></li>
              <li><span className="hover:text-white cursor-pointer">Gestion des cookies</span></li>
              <li><span className="hover:text-white cursor-pointer">Conditions générales</span></li>
            </ul>
          </div>
        </div>
        <div className="border-t border-slate-800 pt-8 text-xs text-center text-slate-500">
          © {currentYear} {schoolName}. Tous droits réservés. Plateforme CIME.
        </div>
      </div>
    </footer>
  );
}
