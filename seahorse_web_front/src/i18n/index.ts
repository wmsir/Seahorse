import { ref } from 'vue'
import { syncDomLocale } from './domBridge'
import zhCNJson from './locales/zh-CN.json'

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

const ZH_CN_BUNDLE = zhCNJson as LocaleBundle

const LOADED_BUNDLES = new Map<AppLocale, LocaleBundle>([
  ['zh-CN', ZH_CN_BUNDLE]
])

const PENDING_LOADS = new Map<AppLocale, Promise<LocaleBundle>>()

const LOCALE_LOADERS: Record<AppLocale, () => Promise<{ default: LocaleBundle }>> = {
  'zh-CN': async () => ({ default: ZH_CN_BUNDLE }),
  en: () => import('./locales/en.json') as Promise<{ default: LocaleBundle }>,
  'zh-TW': () => import('./locales/zh-TW.json') as Promise<{ default: LocaleBundle }>,
  de: () => import('./locales/de.json') as Promise<{ default: LocaleBundle }>,
  ja: () => import('./locales/ja.json') as Promise<{ default: LocaleBundle }>,
  hi: () => import('./locales/hi.json') as Promise<{ default: LocaleBundle }>,
  fr: () => import('./locales/fr.json') as Promise<{ default: LocaleBundle }>,
  ru: () => import('./locales/ru.json') as Promise<{ default: LocaleBundle }>,
  it: () => import('./locales/it.json') as Promise<{ default: LocaleBundle }>,
  pt: () => import('./locales/pt.json') as Promise<{ default: LocaleBundle }>,
  ko: () => import('./locales/ko.json') as Promise<{ default: LocaleBundle }>,
  es: () => import('./locales/es.json') as Promise<{ default: LocaleBundle }>,
  tr: () => import('./locales/tr.json') as Promise<{ default: LocaleBundle }>,
  id: () => import('./locales/id.json') as Promise<{ default: LocaleBundle }>,
  nl: () => import('./locales/nl.json') as Promise<{ default: LocaleBundle }>,
  ar: () => import('./locales/ar.json') as Promise<{ default: LocaleBundle }>,
  vi: () => import('./locales/vi.json') as Promise<{ default: LocaleBundle }>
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
const bundleRevision = ref(0)

async function ensureLocaleBundle(locale: AppLocale): Promise<LocaleBundle> {
  const cached = LOADED_BUNDLES.get(locale)
  if (cached) return cached
  let pending = PENDING_LOADS.get(locale)
  if (!pending) {
    const loader = LOCALE_LOADERS[locale] ?? LOCALE_LOADERS['zh-CN']
    pending = loader()
      .then((mod) => {
        const bundle = (mod?.default ?? mod) as LocaleBundle
        LOADED_BUNDLES.set(locale, bundle)
        bundleRevision.value += 1
        return bundle
      })
      .catch(() => ZH_CN_BUNDLE)
      .finally(() => {
        PENDING_LOADS.delete(locale)
      })
    PENDING_LOADS.set(locale, pending)
  }
  return pending
}

function applyLocale(locale: AppLocale): Promise<void> {
  if (typeof document !== 'undefined') {
    document.documentElement.lang = locale
    document.documentElement.dir = isRtlLocale(locale) ? 'rtl' : 'ltr'
  }
  const cached = LOADED_BUNDLES.get(locale)
  if (cached) {
    syncDomLocale(locale, cached.phrases)
    return Promise.resolve()
  }
  return ensureLocaleBundle(locale).then((bundle) => {
    if (currentLocale.value === locale) {
      syncDomLocale(locale, bundle.phrases)
    }
  })
}

export function initLocale(): AppLocale {
  void applyLocale(currentLocale.value)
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
  void applyLocale(resolved)
  return resolved
}

export async function initLocaleFromHost(): Promise<AppLocale> {
  const saved = readSavedLocale()
  if (saved) {
    await applyLocale(saved)
    return saved
  }
  try {
    const tauri = (window as unknown as { __TAURI__?: { core?: { invoke?: (cmd: string) => Promise<string | null> } } }).__TAURI__
    if (tauri?.core?.invoke) {
      const hostLocale = await tauri.core.invoke('get_initial_locale')
      if (hostLocale) {
        const resolved = normalizeLocale(hostLocale)
        currentLocale.value = resolved
        await applyLocale(resolved)
        return resolved
      }
    }
  } catch {
    // fallback to browser locale
  }
  await applyLocale(currentLocale.value)
  return currentLocale.value
}

export function t(key: string): string {
  void bundleRevision.value
  const bundle = LOADED_BUNDLES.get(currentLocale.value)
  const enBundle = LOADED_BUNDLES.get('en')
  return bundle?.common?.[key] ?? enBundle?.common?.[key] ?? ZH_CN_BUNDLE.common[key] ?? key
}

export function tp(phrase: string): string {
  void bundleRevision.value
  const trimmed = phrase.trim()
  if (!trimmed || currentLocale.value === 'zh-CN') return phrase
  const bundle = LOADED_BUNDLES.get(currentLocale.value)
  const enBundle = LOADED_BUNDLES.get('en')
  const translated = bundle?.phrases?.[trimmed] ?? enBundle?.phrases?.[trimmed]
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
