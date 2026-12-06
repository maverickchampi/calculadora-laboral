"use client";

import Link from "next/link";
import { useSyncExternalStore } from "react";
import { CALCULATORS } from "@/lib/constants/calculators";

const subscribe = () => () => {};
const getClientYear = () => new Date().getFullYear();
const getServerYear = () => null;

export default function SiteFooter() {
  const year = useSyncExternalStore<number | null>(
    subscribe,
    getClientYear,
    getServerYear
  );
  const version = process.env.NEXT_PUBLIC_APP_VERSION;

  return (
    <footer className="border-t border-line bg-card">
      <div className="mx-auto w-full max-w-[1024px] px-4 py-5 sm:px-6 sm:py-6">
        <nav
          aria-label="Otras calculadoras"
          className="flex flex-wrap items-center justify-center gap-x-4 gap-y-2 text-xs"
        >
          {CALCULATORS.map((calculator) => (
            <Link
              key={calculator.href}
              href={calculator.href}
              className="text-muted underline-offset-4 transition-colors hover:text-brand hover:underline focus-visible:rounded-sm focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand"
            >
              {calculator.title}
            </Link>
          ))}
        </nav>
        <p className="mt-3 text-center text-xs text-muted">
          Fuente: SUNAT y SBS{year ? ` · Actualizado ${year}` : ""}
        </p>
        {version ? (
          <p className="mt-1 text-center text-[11px] text-muted/60">
            v{version}
          </p>
        ) : null}
      </div>
    </footer>
  );
}
