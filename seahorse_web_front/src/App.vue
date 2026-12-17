<template>
  <el-config-provider :locale="elementLocale">
    <router-view />
  </el-config-provider>
</template>

<script setup lang="ts">
import { computed, onMounted } from 'vue'
import type { Language } from 'element-plus/es/locale'
import enLocale from 'element-plus/es/locale/lang/en'
import zhCnLocale from 'element-plus/es/locale/lang/zh-cn'
import zhTwLocale from 'element-plus/es/locale/lang/zh-tw'
import deLocale from 'element-plus/es/locale/lang/de'
import jaLocale from 'element-plus/es/locale/lang/ja'
import hiLocale from 'element-plus/es/locale/lang/hi'
import frLocale from 'element-plus/es/locale/lang/fr'
import ruLocale from 'element-plus/es/locale/lang/ru'
import itLocale from 'element-plus/es/locale/lang/it'
import ptLocale from 'element-plus/es/locale/lang/pt'
import koLocale from 'element-plus/es/locale/lang/ko'
import esLocale from 'element-plus/es/locale/lang/es'
import trLocale from 'element-plus/es/locale/lang/tr'
import idLocale from 'element-plus/es/locale/lang/id'
import nlLocale from 'element-plus/es/locale/lang/nl'
import arLocale from 'element-plus/es/locale/lang/ar'
import viLocale from 'element-plus/es/locale/lang/vi'
import { currentLocale, initLocaleFromHost, type AppLocale } from './i18n'

const ELEMENT_LOCALES: Record<AppLocale, Language> = {
  en: enLocale,
  'zh-CN': zhCnLocale,
  'zh-TW': zhTwLocale,
  de: deLocale,
  ja: jaLocale,
  hi: hiLocale,
  fr: frLocale,
  ru: ruLocale,
  it: itLocale,
  pt: ptLocale,
  ko: koLocale,
  es: esLocale,
  tr: trLocale,
  id: idLocale,
  nl: nlLocale,
  ar: arLocale,
  vi: viLocale
}

const elementLocale = computed<Language>(() => ELEMENT_LOCALES[currentLocale.value] ?? enLocale)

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
