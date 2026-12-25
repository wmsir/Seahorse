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
  font-family: var(--fwpt-font-sans);
  background-color: var(--fwpt-bg-page);
  color: var(--fwpt-text-main);
  -webkit-font-smoothing: antialiased;
  -moz-osx-font-smoothing: grayscale;
  overflow-wrap: break-word;
  scroll-padding-bottom: calc(4.5rem + env(safe-area-inset-bottom, 0px));
}
* {
  box-sizing: border-box;
}

h1, h2, h3 {
  text-wrap: balance;
}

img, video {
  max-inline-size: 100%;
  block-size: auto;
}

.seahorse-lang-select {
  width: 132px;
  flex-shrink: 0;
}

.el-button,
.el-menu-item,
.el-sub-menu__title {
  min-width: 0;
  max-width: 100%;
}

/* 等宽表格与金额数字，防止动态刷新抖动 */
.el-table,
.stat-value,
.due-val-big,
.cell-price {
  font-variant-numeric: tabular-nums;
}

/* 移动端与窄屏表格滚动顺滑 + 弹窗宽度保护 */
.el-table {
  max-width: 100%;
}

@media (max-width: 768px) {
  .el-dialog {
    --el-dialog-width: 94vw !important;
    max-width: calc(100dvw - 24px) !important;
    margin-left: auto !important;
    margin-right: auto !important;
  }

  .el-drawer.rtl,
  .el-drawer.ltr {
    max-width: min(88dvw, 380px) !important;
  }

  .el-card__header,
  .el-card__body {
    padding: 12px 14px !important;
  }

  .page-hero-header,
  .filter-bar,
  .toolbar-row,
  .action-bar,
  .search-bar,
  .header-right-actions {
    flex-wrap: wrap !important;
    gap: 10px !important;
  }

  .el-input,
  .el-select,
  .el-date-editor {
    max-width: 100% !important;
  }

  .el-table__body-wrapper {
    overflow-x: auto !important;
    -webkit-overflow-scrolling: touch;
  }
}

/* 深色模式全站次级视图、卡片、表格、弹窗与表单组件统一护眼覆盖 */
html.dark .el-card {
  background-color: var(--fwpt-bg-surface);
  border-color: var(--fwpt-border-color);
  color: var(--fwpt-text-main);
}

html.dark .el-card__header {
  border-bottom-color: var(--fwpt-border-subtle);
}

html.dark .el-dialog,
html.dark .el-drawer,
html.dark .el-message-box,
html.dark .el-popover.el-popper,
html.dark .el-select-dropdown,
html.dark .el-dropdown-menu {
  background-color: var(--fwpt-bg-surface);
  border-color: var(--fwpt-border-color);
  color: var(--fwpt-text-main);
}

html.dark .el-dialog__title,
html.dark .el-drawer__header,
html.dark .el-message-box__title,
html.dark .el-message-box__message,
html.dark .el-form-item__label,
html.dark .el-tabs__item {
  color: var(--fwpt-text-main);
}

html.dark .el-tabs__item.is-active {
  color: var(--fwpt-brand-seahorse);
}

html.dark .el-tabs--border-card {
  background-color: var(--fwpt-bg-surface);
  border-color: var(--fwpt-border-color);
}

html.dark .el-tabs--border-card > .el-tabs__header {
  background-color: var(--fwpt-bg-surface-subtle);
  border-bottom-color: var(--fwpt-border-color);
}

html.dark .el-tabs--border-card > .el-tabs__header .el-tabs__item.is-active {
  background-color: var(--fwpt-bg-surface);
  border-right-color: var(--fwpt-border-color);
  border-left-color: var(--fwpt-border-color);
}

html.dark .el-descriptions__body,
html.dark .el-descriptions__cell {
  background-color: var(--fwpt-bg-surface) !important;
  color: var(--fwpt-text-main) !important;
  border-color: var(--fwpt-border-color) !important;
}

html.dark .el-descriptions__label.el-descriptions__cell.is-bordered-label {
  background-color: var(--fwpt-bg-surface-subtle) !important;
  color: var(--fwpt-text-secondary) !important;
}

html.dark .el-table {
  --el-table-bg-color: var(--fwpt-bg-surface);
  --el-table-tr-bg-color: var(--fwpt-bg-surface);
  --el-table-header-bg-color: var(--fwpt-bg-surface-subtle);
  --el-table-row-hover-bg-color: rgba(20, 184, 166, 0.1);
  --el-table-border-color: var(--fwpt-border-subtle);
  --el-table-text-color: var(--fwpt-text-main);
  --el-table-header-text-color: var(--fwpt-text-secondary);
}

html.dark .el-table th.el-table__cell {
  background-color: var(--fwpt-bg-surface-subtle) !important;
  color: var(--fwpt-text-secondary) !important;
}

html.dark .el-table--striped .el-table__body tr.el-table__row--striped td.el-table__cell {
  background-color: rgba(30, 41, 59, 0.55);
}

html.dark .el-pagination button,
html.dark .el-pager li {
  background-color: var(--fwpt-bg-surface);
  color: var(--fwpt-text-secondary);
}

html.dark .el-pager li.is-active {
  color: var(--fwpt-brand-seahorse);
}

html.dark [class*="-container"],
html.dark [class*="-page"] {
  color: var(--fwpt-text-main);
}

html.dark .vendor-permissions-container,
html.dark .vendor-feedback-container,
html.dark .vendor-tenants-container,
html.dark .vendor-billings-container,
html.dark .vendor-campaigns-container,
html.dark .vendor-activity-container,
html.dark .vendor-plans-container,
html.dark .vendor-presets-container,
html.dark .vendor-notif-container,
html.dark .card-template-page,
html.dark .staff-management-container,
html.dark .member-center-container,
html.dark .product-management-container,
html.dark .marketing-center-container,
html.dark .micro-mall-container,
html.dark .chain-management-container,
html.dark .store-ledger-container,
html.dark .inventory-management-container,
html.dark .report-analytics-container,
html.dark .store-regulations-container,
html.dark .sms-records-container,
html.dark .system-settings-container,
html.dark .user-profile-container,
html.dark .session-board-container,
html.dark .industry-config-container,
html.dark .member-portal-container,
html.dark .member-detail-container,
html.dark .platform-dashboard-container,
html.dark .appointment-management-container,
html.dark .room-management-container {
  background-color: var(--fwpt-bg-page) !important;
}

html.dark .page-hero-header {
  background: linear-gradient(135deg, var(--fwpt-bg-surface) 0%, var(--fwpt-bg-surface-subtle) 100%) !important;
  border-color: var(--fwpt-border-color) !important;
}

html.dark .page-hero-header .hero-title,
html.dark .stat-card .stat-num,
html.dark .kpi-card .kpi-val {
  color: var(--fwpt-text-main) !important;
}

html.dark .page-hero-header .hero-subtitle,
html.dark .stat-card .stat-title,
html.dark .stat-card .stat-tip {
  color: var(--fwpt-text-secondary) !important;
}

html.dark .el-menu {
  background-color: var(--fwpt-bg-surface) !important;
  --el-menu-bg-color: var(--fwpt-bg-surface);
  --el-menu-text-color: var(--fwpt-text-secondary);
  --el-menu-hover-bg-color: rgba(20, 184, 166, 0.12);
  --el-menu-active-color: var(--fwpt-brand-seahorse);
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
