import { getSchoolName, getSchoolTagline, getInternalAppUrl } from '@/utils/env';
import { HeroSection } from '@/components/home/HeroSection';
import { FeaturesSection } from '@/components/home/FeaturesSection';
import { ContactForm } from '@/components/forms/ContactForm';
import { FadeIn } from '@/components/animations/FadeIn';

export default function HomePage() {
  const schoolName = getSchoolName();
  const tagline = getSchoolTagline();
  const internalUrl = getInternalAppUrl();

  return (
    <div>
      <HeroSection
        schoolName={schoolName}
        tagline={tagline}
        internalUrl={internalUrl}
      />
      <FeaturesSection />

      <section id="contact" className="py-20 bg-white">
        <div className="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8">
          <FadeIn>
            <ContactForm />
          </FadeIn>
        </div>
      </section>
    </div>
  );
}
