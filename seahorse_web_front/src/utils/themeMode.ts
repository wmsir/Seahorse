import { ref } from 'vue'

export type WebThemeMode = 'system' | 'light' | 'dark'

const STORAGE_KEY = 'seahorse_web_theme_mode'

const readStoredMode = (): WebThemeMode => {
  try {
    const raw = localStorage.getItem(STORAGE_KEY)
    if (raw === 'light' || raw === 'dark') return raw
  } catch {
    // ignore storage errors
  }
  return 'system'
}

export const webThemeMode = ref<WebThemeMode>(readStoredMode())
export const isWebDark = ref<boolean>(false)

let mediaQuery: MediaQueryList | null = null
let initialized = false

const resolveDark = (mode: WebThemeMode): boolean => {
  if (mode === 'dark') return true
  if (mode === 'light') return false
  if (typeof window !== 'undefined' && window.matchMedia) {
    return window.matchMedia('(prefers-color-scheme: dark)').matches
  }
  return false
}

export const applyWebTheme = (mode: WebThemeMode = webThemeMode.value) => {
  const dark = resolveDark(mode)
  isWebDark.value = dark

  if (typeof document === 'undefined') return
  const root = document.documentElement
  root.classList.toggle('dark', dark)
  root.setAttribute('data-theme', dark ? 'dark' : 'light')

  const meta = document.querySelector<HTMLMetaElement>('meta[name="color-scheme"]')
  if (meta) {
    meta.content = mode === 'system' ? 'light dark' : mode
  }
}

export const setWebThemeMode = (mode: WebThemeMode) => {
  webThemeMode.value = mode
  try {
    if (mode === 'system') {
      localStorage.removeItem(STORAGE_KEY)
    } else {
      localStorage.setItem(STORAGE_KEY, mode)
    }
  } catch {
    // ignore storage errors
  }
  applyWebTheme(mode)
}

/** Two-state header toggle: flip rendered scheme, revert to system if matching OS */
export const toggleWebDarkQuick = () => {
  const systemDark = resolveDark('system')
  const targetDark = !isWebDark.value
  if (targetDark === systemDark) {
    setWebThemeMode('system')
  } else {
    setWebThemeMode(targetDark ? 'dark' : 'light')
  }
}

export const initWebTheme = () => {
  applyWebTheme(webThemeMode.value)
  if (initialized || typeof window === 'undefined') return
  initialized = true

  if (window.matchMedia) {
    mediaQuery = window.matchMedia('(prefers-color-scheme: dark)')
    const onChange = () => {
      if (webThemeMode.value === 'system') {
        applyWebTheme('system')
      }
    }
    if (mediaQuery.addEventListener) {
      mediaQuery.addEventListener('change', onChange)
    }
  }

  window.addEventListener('storage', (e) => {
    if (e.key === STORAGE_KEY) {
      webThemeMode.value = readStoredMode()
      applyWebTheme(webThemeMode.value)
    }
  })
}
