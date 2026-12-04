"use client";

import { create } from "zustand";
import { createJSONStorage, persist } from "zustand/middleware";
import { STORAGE_KEYS } from "@/lib/constants/storage";

export interface NetSalarySettings {
  pensionFundId: string;
  commissionType: string;
  familyAllowance: string;
}

export interface CtsSettings {
  entryDate: string;
  familyAllowance: string;
}

export interface GratificationSettings {
  entryDate: string;
  familyAllowance: string;
}

export interface FormSettings {
  netSalary: NetSalarySettings;
  cts: CtsSettings;
  gratification: GratificationSettings;
}

export const DEFAULT_FORM_SETTINGS: FormSettings = {
  netSalary: {
    pensionFundId: "onp",
    commissionType: "flow",
    familyAllowance: "no"
  },
  cts: {
    entryDate: "",
    familyAllowance: "no"
  },
  gratification: {
    entryDate: "",
    familyAllowance: "no"
  }
};

function migratePersistedState(persisted: unknown): FormSettings {
  if (!persisted || typeof persisted !== "object") {
    return DEFAULT_FORM_SETTINGS;
  }

  const legacy = persisted as Record<string, unknown>;

  if (legacy.netSalary || legacy.cts || legacy.gratification) {
    return persisted as FormSettings;
  }

  return {
    netSalary: {
      pensionFundId:
        typeof legacy.pensionFundId === "string"
          ? legacy.pensionFundId
          : DEFAULT_FORM_SETTINGS.netSalary.pensionFundId,
      commissionType:
        typeof legacy.commissionType === "string"
          ? legacy.commissionType
          : DEFAULT_FORM_SETTINGS.netSalary.commissionType,
      familyAllowance:
        typeof legacy.familyAllowance === "string"
          ? legacy.familyAllowance
          : DEFAULT_FORM_SETTINGS.netSalary.familyAllowance
    },
    cts: {
      entryDate:
        typeof legacy.ctsEntryDate === "string"
          ? legacy.ctsEntryDate
          : DEFAULT_FORM_SETTINGS.cts.entryDate,
      familyAllowance:
        typeof legacy.ctsFamilyAllowance === "string"
          ? legacy.ctsFamilyAllowance
          : DEFAULT_FORM_SETTINGS.cts.familyAllowance
    },
    gratification: {
      entryDate:
        typeof legacy.gratificationEntryDate === "string"
          ? legacy.gratificationEntryDate
          : DEFAULT_FORM_SETTINGS.gratification.entryDate,
      familyAllowance:
        typeof legacy.gratificationFamilyAllowance === "string"
          ? legacy.gratificationFamilyAllowance
          : DEFAULT_FORM_SETTINGS.gratification.familyAllowance
    }
  };
}

interface FormSettingsState extends FormSettings {
  updateNetSalary: (patch: Partial<NetSalarySettings>) => void;
  updateCts: (patch: Partial<CtsSettings>) => void;
  updateGratification: (patch: Partial<GratificationSettings>) => void;
}

export const useFormSettingsStore = create<FormSettingsState>()(
  persist(
    (set) => ({
      ...DEFAULT_FORM_SETTINGS,
      updateNetSalary: (patch) =>
        set((state) => ({
          netSalary: { ...state.netSalary, ...patch }
        })),
      updateCts: (patch) =>
        set((state) => ({
          cts: { ...state.cts, ...patch }
        })),
      updateGratification: (patch) =>
        set((state) => ({
          gratification: { ...state.gratification, ...patch }
        }))
    }),
    {
      name: STORAGE_KEYS.form,
      storage: createJSONStorage(() => localStorage),
      version: 1,
      skipHydration: true,
      migrate: (persisted) => migratePersistedState(persisted),
      partialize: ({ netSalary, cts, gratification }) => ({
        netSalary,
        cts,
        gratification
      })
    }
  )
);
