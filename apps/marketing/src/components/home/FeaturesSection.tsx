'use client';

import { motion } from 'framer-motion';
import { Card } from '@/components/ui/Card';

const features = [
  {
    title: 'Pédagogie par projet & IA',
    description:
      'Apprenez en résolvant des cas réels d’entreprises grâce aux méthodologies agiles et aux outils d’IA de pointe.',
    badge: 'Innovation',
  },
  {
    title: 'Réseau d’entreprises partenaires',
    description:
      'Plus de 150 entreprises partenaires accompagnent nos étudiants pour leurs contrats d’alternance et de stage.',
    badge: 'Carrière',
  },
  {
    title: 'Diplômes & Titres certifiés',
    description:
      'Des formations reconnues par l’État (RNCP Niveaux 6 et 7) garantissant une valeur forte sur le marché du travail.',
    badge: 'Reconnaissance',
  },
];

export function FeaturesSection() {
  return (
    <section id="programs" className="py-20 bg-slate-50">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <div className="text-center max-w-3xl mx-auto mb-16">
          <h2 className="text-3xl font-bold text-slate-900">Pourquoi choisir notre établissement ?</h2>
          <p className="mt-4 text-slate-600">
            Un écosystème conçu pour transformer le potentiel de chaque étudiant en expertise professionnelle durable.
          </p>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-3 gap-8">
          {features.map((feature, index) => (
            <motion.div
              key={feature.title}
              initial={{ opacity: 0, y: 30 }}
              whileInView={{ opacity: 1, y: 0 }}
              viewport={{ once: true }}
              transition={{ duration: 0.5, delay: index * 0.15 }}
            >
              <Card className="h-full">
                <span className="inline-block text-xs font-semibold px-2.5 py-1 rounded bg-blue-50 text-blue-700 mb-4">
                  {feature.badge}
                </span>
                <h3 className="text-xl font-semibold text-slate-900 mb-2">{feature.title}</h3>
                <p className="text-sm text-slate-600">{feature.description}</p>
              </Card>
            </motion.div>
          ))}
        </div>
      </div>
    </section>
  );
}
