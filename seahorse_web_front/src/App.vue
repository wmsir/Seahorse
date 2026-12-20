<template>
  <el-config-provider :locale="elementLocale">
    <router-view />
  </el-config-provider>
</template>

<script setup lang="ts">
import { onMounted, shallowRef, watch } from 'vue'
import type { Language } from 'element-plus/es/locale'
import zhCnLocale from 'element-plus/es/locale/lang/zh-cn'
import { currentLocale, initLocaleFromHost, type AppLocale } from './i18n'

const ELEMENT_LOCALE_CACHE = new Map<AppLocale, Language>([['zh-CN', zhCnLocale]])

const ELEMENT_LOCALE_LOADERS: Record<AppLocale, () => Promise<{ default: Language }>> = {
  'zh-CN': async () => ({ default: zhCnLocale }),
  en: () => import('element-plus/es/locale/lang/en'),
  'zh-TW': () => import('element-plus/es/locale/lang/zh-tw'),
  de: () => import('element-plus/es/locale/lang/de'),
  ja: () => import('element-plus/es/locale/lang/ja'),
  hi: () => import('element-plus/es/locale/lang/hi'),
  fr: () => import('element-plus/es/locale/lang/fr'),
  ru: () => import('element-plus/es/locale/lang/ru'),
  it: () => import('element-plus/es/locale/lang/it'),
  pt: () => import('element-plus/es/locale/lang/pt'),
  ko: () => import('element-plus/es/locale/lang/ko'),
  es: () => import('element-plus/es/locale/lang/es'),
  tr: () => import('element-plus/es/locale/lang/tr'),
  id: () => import('element-plus/es/locale/lang/id'),
  nl: () => import('element-plus/es/locale/lang/nl'),
  ar: () => import('element-plus/es/locale/lang/ar'),
  vi: () => import('element-plus/es/locale/lang/vi')
}

const elementLocale = shallowRef<Language>(zhCnLocale)
let localeLoadSeq = 0

watch(
  currentLocale,
  async (locale) => {
    const seq = ++localeLoadSeq
    const cached = ELEMENT_LOCALE_CACHE.get(locale)
    if (cached) {
      elementLocale.value = cached
      return
    }
    const loader = ELEMENT_LOCALE_LOADERS[locale] ?? ELEMENT_LOCALE_LOADERS['zh-CN']
    try {
      const mod = await loader()
      const lang = mod.default ?? zhCnLocale
      ELEMENT_LOCALE_CACHE.set(locale, lang)
      if (seq === localeLoadSeq) {
        elementLocale.value = lang
      }
    } catch {
      if (seq === localeLoadSeq) {
        elementLocale.value = zhCnLocale
      }
    }
  },
  { immediate: true }
)

onMounted(() => {
  void initLocaleFromHost()
})
</script>

<style>
html, body, #app {
  margin: 0;
  padding: 0;
  width: 100%;
  height: 100%;
  font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif;
  background-color: #f8fafc;
  color: #0f172a;
  -webkit-font-smoothing: antialiased;
  -moz-osx-font-smoothing: grayscale;
}
* {
  box-sizing: border-box;
}

.seahorse-lang-select {
  width: 138px;
  flex-shrink: 0;
}

.el-button,
.el-menu-item,
.el-sub-menu__title {
  min-width: 0;
  max-width: 100%;
}

html[dir='rtl'] .layout-container,
html[dir='rtl'] .layout-header,
html[dir='rtl'] .header-right-actions,
html[dir='rtl'] .el-dialog,
html[dir='rtl'] .el-form {
  direction: rtl;
}

html[dir='rtl'] pre,
html[dir='rtl'] code,
html[dir='rtl'] input[type='password'],
html[dir='rtl'] input[type='url'] {
  direction: ltr;
  text-align: left;
  unicode-bidi: isolate;
}

@media print {
  /* 隐藏管理后台导航、侧栏、卡片头部与操作按钮，确保小票打印纯净无泄露 */
  .layout-aside,
  .layout-header,
  .el-card__header,
  .post-sub-nav-bar,
  .form-actions-bar,
  .printer-form-col,
  .preview-header-bar,
  .el-tabs__header {
    display: none !important;
  }
}
</style>
