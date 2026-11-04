'use client';

import { motion } from 'framer-motion';
import Link from 'next/link';

interface HeaderProps {
  schoolName: string;
  internalUrl: string;
}

export function Header({ schoolName, internalUrl }: HeaderProps) {
  return (
    <header className="sticky top-0 z-50 bg-white/90 backdrop-blur-md border-b border-slate-200">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-16 flex items-center justify-between">
        <Link href="/" className="flex items-center gap-2">
          <div className="w-9 h-9 rounded-lg bg-blue-600 flex items-center justify-center text-white font-bold text-lg">
            {schoolName.charAt(0)}
          </div>
          <span className="font-bold text-lg text-slate-900 tracking-tight">{schoolName}</span>
        </Link>

        <nav className="hidden md:flex items-center gap-8 text-sm font-medium text-slate-600">
          <Link href="#programs" className="hover:text-blue-600">
            Formations
          </Link>
          <Link href="#campus" className="hover:text-blue-600">
            Campus
          </Link>
          <Link href="#admissions" className="hover:text-blue-600">
            Admissions
          </Link>
          <Link href="#contact" className="hover:text-blue-600">
            Contact
          </Link>
        </nav>

        <div className="flex items-center gap-3">
          <motion.a
            href={internalUrl}
            target="_blank"
            rel="noopener noreferrer"
            whileHover={{ scale: 1.03 }}
            whileTap={{ scale: 0.97 }}
            className="inline-flex items-center justify-center px-4 py-2 text-sm font-medium rounded-lg bg-slate-900 text-white"
          >
            Accès Intranet
          </motion.a>
        </div>
      </div>
    </header>
  );
}
