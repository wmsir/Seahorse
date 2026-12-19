import { ref } from 'vue'
import { syncDomLocale } from './domBridge'

import enJson from './locales/en.json'
import zhCNJson from './locales/zh-CN.json'
import zhTWJson from './locales/zh-TW.json'
import deJson from './locales/de.json'
import jaJson from './locales/ja.json'
import hiJson from './locales/hi.json'
import frJson from './locales/fr.json'
import ruJson from './locales/ru.json'
import itJson from './locales/it.json'
import ptJson from './locales/pt.json'
import koJson from './locales/ko.json'
import esJson from './locales/es.json'
import trJson from './locales/tr.json'
import idJson from './locales/id.json'
import nlJson from './locales/nl.json'
import arJson from './locales/ar.json'
import viJson from './locales/vi.json'

export type AppLocale =
  | 'en'
  | 'zh-CN'
  | 'zh-TW'
  | 'de'
  | 'ja'
  | 'hi'
  | 'fr'
  | 'ru'
  | 'it'
  | 'pt'
  | 'ko'
  | 'es'
  | 'tr'
  | 'id'
  | 'nl'
  | 'ar'
  | 'vi'

export interface LocaleOption {
  code: AppLocale
  nativeName: string
  dir: 'ltr' | 'rtl'
}

export const SUPPORTED_LOCALES: readonly LocaleOption[] = [
  { code: 'en', nativeName: 'English', dir: 'ltr' },
  { code: 'zh-CN', nativeName: '简体中文', dir: 'ltr' },
  { code: 'zh-TW', nativeName: '繁體中文', dir: 'ltr' },
  { code: 'de', nativeName: 'Deutsch', dir: 'ltr' },
  { code: 'ja', nativeName: '日本語', dir: 'ltr' },
  { code: 'hi', nativeName: 'हिन्दी', dir: 'ltr' },
  { code: 'fr', nativeName: 'Français', dir: 'ltr' },
  { code: 'ru', nativeName: 'Русский', dir: 'ltr' },
  { code: 'it', nativeName: 'Italiano', dir: 'ltr' },
  { code: 'pt', nativeName: 'Português', dir: 'ltr' },
  { code: 'ko', nativeName: '한국어', dir: 'ltr' },
  { code: 'es', nativeName: 'Español', dir: 'ltr' },
  { code: 'tr', nativeName: 'Türkçe', dir: 'ltr' },
  { code: 'id', nativeName: 'Bahasa Indonesia', dir: 'ltr' },
  { code: 'nl', nativeName: 'Nederlands', dir: 'ltr' },
  { code: 'ar', nativeName: 'العربية', dir: 'rtl' },
  { code: 'vi', nativeName: 'Tiếng Việt', dir: 'ltr' }
] as const

type LocaleBundle = {
  common: Record<string, string>
  phrases: Record<string, string>
}

const BUNDLES: Record<AppLocale, LocaleBundle> = {
  en: enJson as LocaleBundle,
  'zh-CN': zhCNJson as LocaleBundle,
  'zh-TW': zhTWJson as LocaleBundle,
  de: deJson as LocaleBundle,
  ja: jaJson as LocaleBundle,
  hi: hiJson as LocaleBundle,
  fr: frJson as LocaleBundle,
  ru: ruJson as LocaleBundle,
  it: itJson as LocaleBundle,
  pt: ptJson as LocaleBundle,
  ko: koJson as LocaleBundle,
  es: esJson as LocaleBundle,
  tr: trJson as LocaleBundle,
  id: idJson as LocaleBundle,
  nl: nlJson as LocaleBundle,
  ar: arJson as LocaleBundle,
  vi: viJson as LocaleBundle
}

const STORAGE_KEY = 'seahorse_locale_v1'
const SUPPORTED_SET = new Set<string>(SUPPORTED_LOCALES.map((i) => i.code))

export function normalizeLocale(raw?: string | null): AppLocale {
  if (!raw) return 'en'
  const cleaned = String(raw).trim().replace(/_/g, '-')
  if (!cleaned) return 'en'
  if (SUPPORTED_SET.has(cleaned)) return cleaned as AppLocale
  const lower = cleaned.toLowerCase()
  if (lower === 'en' || lower.startsWith('en-')) return 'en'
  if (lower === 'zh' || lower === 'zh-cn' || lower === 'zh-sg' || lower.startsWith('zh-hans')) {
    return 'zh-CN'
  }
  if (lower === 'zh-tw' || lower === 'zh-hk' || lower === 'zh-mo' || lower.startsWith('zh-hant')) {
    return 'zh-TW'
  }
  const base = lower.split('-')[0]
  if (SUPPORTED_SET.has(base)) return base as AppLocale
  return 'en'
}

export function isRtlLocale(locale: AppLocale): boolean {
  return locale === 'ar'
}

export function detectSystemLocale(): AppLocale {
  if (typeof navigator !== 'undefined') {
    const langs =
      Array.isArray(navigator.languages) && navigator.languages.length > 0
        ? navigator.languages
        : [navigator.language]
    for (const candidate of langs) {
      if (!candidate) continue
      const mapped = normalizeLocale(candidate)
      if (mapped !== 'en' || candidate.toLowerCase().startsWith('en')) {
        return mapped
      }
    }
  }
  return 'en'
}

function readSavedLocale(): AppLocale | null {
  try {
    if (typeof localStorage === 'undefined') return null
    const raw = localStorage.getItem(STORAGE_KEY)
    if (!raw || raw === 'auto') return null
    return normalizeLocale(raw)
  } catch {
    return null
  }
}

export const currentLocale = ref<AppLocale>(readSavedLocale() ?? detectSystemLocale())

function applyLocale(locale: AppLocale): void {
  if (typeof document !== 'undefined') {
    document.documentElement.lang = locale
    document.documentElement.dir = isRtlLocale(locale) ? 'rtl' : 'ltr'
  }
  const bundle = BUNDLES[locale] ?? BUNDLES.en
  syncDomLocale(locale, bundle.phrases)
}

export function initLocale(): AppLocale {
  applyLocale(currentLocale.value)
  return currentLocale.value
}

export function setLocale(locale: string, persist = true): AppLocale {
  const resolved = normalizeLocale(locale)
  currentLocale.value = resolved
  if (persist) {
    try {
      if (typeof localStorage !== 'undefined') {
        localStorage.setItem(STORAGE_KEY, resolved)
      }
    } catch {
      // ignore
    }
  }
  applyLocale(resolved)
  return resolved
}

export async function initLocaleFromHost(): Promise<AppLocale> {
  const saved = readSavedLocale()
  if (saved) {
    applyLocale(saved)
    return saved
  }
  try {
    const tauri = (window as unknown as { __TAURI__?: { core?: { invoke?: (cmd: string) => Promise<string | null> } } }).__TAURI__
    if (tauri?.core?.invoke) {
      const hostLocale = await tauri.core.invoke('get_initial_locale')
      if (hostLocale) {
        return setLocale(hostLocale, false)
      }
    }
  } catch {
    // fallback to browser locale
  }
  return initLocale()
}

export function t(key: string): string {
  const bundle = BUNDLES[currentLocale.value] ?? BUNDLES.en
  return bundle.common[key] ?? BUNDLES.en.common[key] ?? BUNDLES['zh-CN'].common[key] ?? key
}

export function tp(phrase: string): string {
  const trimmed = phrase.trim()
  if (!trimmed || currentLocale.value === 'zh-CN') return phrase
  const bundle = BUNDLES[currentLocale.value] ?? BUNDLES.en
  const translated = bundle.phrases[trimmed] ?? BUNDLES.en.phrases[trimmed]
  if (translated && translated !== trimmed) {
    return phrase.replace(trimmed, translated)
  }
  return phrase
}

export function getLocaleNativeName(locale: string): string {
  const norm = normalizeLocale(locale)
  return SUPPORTED_LOCALES.find((l) => l.code === norm)?.nativeName ?? norm
}

export function formatLocaleDate(
  value: Date | number | string,
  options?: Intl.DateTimeFormatOptions
): string {
  const d = value instanceof Date ? value : new Date(value)
  if (Number.isNaN(d.getTime())) return String(value ?? '')
  try {
    return new Intl.DateTimeFormat(currentLocale.value, options ?? { dateStyle: 'medium' }).format(d)
  } catch {
    return d.toISOString().slice(0, 10)
  }
}

export function formatLocaleNumber(value: number, options?: Intl.NumberFormatOptions): string {
  if (!Number.isFinite(value)) return String(value)
  try {
    return new Intl.NumberFormat(currentLocale.value, options).format(value)
  } catch {
    return String(value)
  }
}

export function formatLocaleCurrency(value: number, currency = 'CNY'): string {
  if (!Number.isFinite(value)) return String(value)
  try {
    return new Intl.NumberFormat(currentLocale.value, { style: 'currency', currency }).format(value)
  } catch {
    return `${currency} ${value}`
  }
}
