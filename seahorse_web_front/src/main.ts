import { createApp } from 'vue'
import { createPinia } from 'pinia'
import ElementPlus from 'element-plus'
import 'element-plus/dist/index.css'
import 'element-plus/theme-chalk/dark/css-vars.css'
import './styles/design-tokens.css'
import * as ElementPlusIconsVue from '@element-plus/icons-vue'

import App from './App.vue'
import router from './router'
import { initLocale } from './i18n'
import { initWebTheme } from './utils/themeMode'
import { initDesktopApiConfig, isDesktopTauriEnv } from './utils/systemConfig'
import { startFwptTelemetry } from './utils/fwptTelemetry'

const revealDesktopMainWindow = async () => {
  if (!isDesktopTauriEnv() || typeof window === 'undefined') return
  const w = window as any
  const invokeFn = w.__TAURI__?.core?.invoke || w.__TAURI_INTERNALS__?.invoke
  if (typeof invokeFn !== 'function') return
  try {
    await invokeFn('show_main_window')
  } catch {
    // 2200ms Rust fallback will also reveal the window
  }
}

const bootstrap = async () => {
  initWebTheme()
  await initDesktopApiConfig()
  initLocale()

  const app = createApp(App)

  for (const [key, component] of Object.entries(ElementPlusIconsVue)) {
    app.component(key, component)
  }

  app.use(createPinia())
  app.use(router)
  app.use(ElementPlus)

  app.mount('#app')

  requestAnimationFrame(() => {
    void revealDesktopMainWindow()
  })
  startFwptTelemetry()
}

void bootstrap()
