<script lang="ts">
export type { SeahorseLegalTab } from '../i18n/legalDocs'
</script>

<script setup lang="ts">
import { computed, nextTick, ref, watch } from 'vue'
import { currentLocale, tp } from '../i18n'
import { getLegalDocument, resolveLegalDocLocale, type SeahorseLegalTab } from '../i18n/legalDocs'

const props = withDefaults(
  defineProps<{
    modelValue: boolean
    initialTab?: SeahorseLegalTab
  }>(),
  {
    initialTab: 'privacy'
  }
)

const emit = defineEmits<{
  (e: 'update:modelValue', value: boolean): void
}>()

const visible = computed({
  get: () => props.modelValue,
  set: (val: boolean) => emit('update:modelValue', val)
})

const activeTab = ref<SeahorseLegalTab>(props.initialTab)
const scrollBodyRef = ref<HTMLElement | null>(null)

const activeDocument = computed(() => getLegalDocument(currentLocale.value, activeTab.value))
const docLocale = computed(() => resolveLegalDocLocale(currentLocale.value))
const showEnglishFallbackNotice = computed(
  () => docLocale.value === 'en' && currentLocale.value !== 'en'
)

const scrollToTop = () => {
  nextTick(() => {
    if (scrollBodyRef.value) {
      scrollBodyRef.value.scrollTop = 0
    }
  })
}

watch(
  () => [props.modelValue, props.initialTab] as const,
  ([open, tab]) => {
    if (open) {
      activeTab.value = tab || 'privacy'
      scrollToTop()
    }
  }
)

watch(activeTab, () => {
  scrollToTop()
})
</script>

<template>
  <el-dialog
    v-model="visible"
    :title="tp('海马智慧门店 · 隐私政策与服务条款')"
    width="min(760px, 92vw)"
    align-center
    append-to-body
    :close-on-click-modal="true"
    :close-on-press-escape="true"
    class="seahorse-legal-dialog"
  >
    <template #header>
      <span class="el-dialog__title" data-i18n-skip>
        {{ tp('海马智慧门店 · 隐私政策与服务条款') }}
      </span>
    </template>

    <div class="legal-meta-bar" data-i18n-skip>
      <span>{{ tp('更新与生效日期：2026 年 12 月 9 日') }}</span>
      <span>·</span>
      <span>{{ tp('运营主体：fwpt.cn（海马智慧门店团队）') }}</span>
      <span>·</span>
      <span>{{ tp('软件内置全文，随时查阅') }}</span>
    </div>

    <el-tabs v-model="activeTab" class="legal-tabs" data-i18n-skip>
      <el-tab-pane :label="tp('隐私政策')" name="privacy" />
      <el-tab-pane :label="tp('SaaS 服务条款')" name="terms" />
      <el-tab-pane :label="tp('会员服务章程')" name="member" />
    </el-tabs>

    <div v-if="showEnglishFallbackNotice" class="legal-locale-note" data-i18n-skip>
      {{ tp('完整法律正文提供英文版本，供查阅参考。') }}
    </div>

    <div
      ref="scrollBodyRef"
      class="legal-scroll-body"
      :lang="docLocale"
      dir="ltr"
      data-i18n-skip
    >
      <article class="legal-article">
        <div class="legal-summary-box">
          <template v-for="(run, rIdx) in activeDocument.summary" :key="`s-${rIdx}`">
            <strong v-if="run.strong">{{ run.text }}</strong>
            <template v-else>{{ run.text }}</template>
          </template>
        </div>

        <section v-for="(section, sIdx) in activeDocument.sections" :key="`sec-${sIdx}`">
          <h3>{{ section.heading }}</h3>

          <p v-for="(para, pIdx) in section.paragraphs || []" :key="`p-${sIdx}-${pIdx}`">
            <template v-for="(run, rIdx) in para" :key="`pr-${sIdx}-${pIdx}-${rIdx}`">
              <strong v-if="run.strong">{{ run.text }}</strong>
              <template v-else>{{ run.text }}</template>
            </template>
          </p>

          <ul v-if="section.bullets && section.bullets.length">
            <li v-for="(bullet, bIdx) in section.bullets" :key="`b-${sIdx}-${bIdx}`">
              <template v-for="(run, rIdx) in bullet" :key="`br-${sIdx}-${bIdx}-${rIdx}`">
                <strong v-if="run.strong">{{ run.text }}</strong>
                <template v-else>{{ run.text }}</template>
              </template>
            </li>
          </ul>
        </section>
      </article>
    </div>

    <template #footer>
      <div class="legal-dialog-footer" data-i18n-skip>
        <span class="legal-foot-note">
          {{ tp('fwpt.cn · 海马智慧门店 · 陕ICP备2026025219号-1 · admin@fwpt.cn') }}
        </span>
        <el-button type="primary" @click="visible = false">{{ tp('我已阅读并了解') }}</el-button>
      </div>
    </template>
  </el-dialog>
</template>

<style scoped>
.legal-meta-bar {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  font-size: 12px;
  color: #64748b;
  margin-bottom: 10px;
}

.legal-tabs {
  margin-bottom: 6px;
}

.legal-tabs :deep(.el-tabs__header) {
  margin-bottom: 8px;
}

.legal-locale-note {
  font-size: 12px;
  color: #475569;
  background: #f8fafc;
  border: 1px solid #e2e8f0;
  border-radius: 8px;
  padding: 6px 10px;
  margin-bottom: 8px;
}

.legal-scroll-body {
  max-height: min(56vh, 480px);
  overflow-y: auto;
  padding: 6px 10px 10px 4px;
  border-top: 1px solid #e2e8f0;
  border-bottom: 1px solid #e2e8f0;
  user-select: text;
}

.legal-summary-box {
  background: #f0f9ff;
  border: 1px solid #bae6fd;
  border-radius: 10px;
  padding: 12px 14px;
  margin: 8px 0 14px;
  font-size: 13px;
  line-height: 1.75;
  color: #0c4a6e;
}

.legal-article h3 {
  font-size: 14.5px;
  font-weight: 700;
  color: #0f172a;
  margin: 16px 0 6px;
}

.legal-article p,
.legal-article li {
  font-size: 13.5px;
  line-height: 1.78;
  color: #334155;
}

.legal-article p {
  margin: 6px 0;
}

.legal-article ul {
  margin: 6px 0 10px;
  padding-left: 20px;
}

.legal-article li {
  margin: 5px 0;
}

.legal-dialog-footer {
  display: flex;
  align-items: center;
  justify-content: space-between;
  flex-wrap: wrap;
  gap: 10px;
}

.legal-foot-note {
  font-size: 12px;
  color: #64748b;
  user-select: text;
}
</style>
