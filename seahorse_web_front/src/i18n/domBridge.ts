const ATTRS = ['placeholder', 'title', 'aria-label'] as const
const SKIP_TAGS = new Set(['SCRIPT', 'STYLE', 'TEXTAREA', 'CODE', 'PRE', 'SVG', 'NOSCRIPT'])
const SKIP_SELECTOR = '.el-table__body, [data-i18n-skip]'

const origTextMap = new WeakMap<Text, string>()
const lastAppliedTextMap = new WeakMap<Text, string>()
const origAttrMap = new WeakMap<Element, Record<string, string>>()
const lastAppliedAttrMap = new WeakMap<Element, Record<string, string>>()

let activePhrases: Record<string, string> = {}
let activeLocale = 'zh-CN'
let observer: MutationObserver | null = null
let rafId: number | null = null
const pendingRoots = new Set<Node>()
const pendingTextNodes = new Set<Text>()

function isSkippedElement(el: Element | null): boolean {
  if (!el) return true
  if (SKIP_TAGS.has(el.tagName)) return true
  if (el.hasAttribute('data-i18n-skip')) return true
  if (typeof el.closest === 'function' && el.closest(SKIP_SELECTOR)) return true
  return false
}

function translateString(raw: string): string {
  if (!raw || activeLocale === 'zh-CN') return raw
  const trimmed = raw.trim()
  if (!trimmed) return raw
  const direct = activePhrases[trimmed]
  if (direct && direct !== trimmed) {
    return raw.replace(trimmed, direct)
  }
  return raw
}

function processTextNode(node: Text): void {
  const parent = node.parentElement
  if (!parent || isSkippedElement(parent)) return
  const current = node.nodeValue ?? ''
  if (!origTextMap.has(node) || lastAppliedTextMap.get(node) !== current) {
    origTextMap.set(node, current)
  }
  const orig = origTextMap.get(node) ?? current
  const next = activeLocale === 'zh-CN' ? orig : translateString(orig)
  lastAppliedTextMap.set(node, next)
  if (node.nodeValue !== next) {
    node.nodeValue = next
  }
}

function processElementAttrs(el: Element): void {
  if (isSkippedElement(el)) return
  let stored = origAttrMap.get(el)
  let applied = lastAppliedAttrMap.get(el)
  for (const attr of ATTRS) {
    const val = el.getAttribute(attr)
    if (val == null) continue
    if (!stored) {
      stored = {}
      origAttrMap.set(el, stored)
    }
    if (!applied) {
      applied = {}
      lastAppliedAttrMap.set(el, applied)
    }
    if (!(attr in stored) || applied[attr] !== val) {
      stored[attr] = val
    }
    const orig = stored[attr]
    const next = activeLocale === 'zh-CN' ? orig : translateString(orig)
    applied[attr] = next
    if (val !== next) {
      el.setAttribute(attr, next)
    }
  }
}

export function applyDomTranslations(
  root: Node | null = typeof document !== 'undefined' ? document.body : null
): void {
  if (!root || typeof document === 'undefined' || typeof NodeFilter === 'undefined') return
  if (root.nodeType === Node.TEXT_NODE) {
    processTextNode(root as Text)
    return
  }
  if (root.nodeType === Node.ELEMENT_NODE) {
    const el = root as Element
    if (isSkippedElement(el)) return
    processElementAttrs(el)
  }
  const elWalker = document.createTreeWalker(root, NodeFilter.SHOW_ELEMENT)
  let curEl = elWalker.nextNode()
  while (curEl) {
    processElementAttrs(curEl as Element)
    curEl = elWalker.nextNode()
  }
  const textWalker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT)
  let curText = textWalker.nextNode()
  while (curText) {
    processTextNode(curText as Text)
    curText = textWalker.nextNode()
  }
}

function flushPendingTranslations(): void {
  if (activeLocale === 'zh-CN') {
    pendingRoots.clear()
    pendingTextNodes.clear()
    return
  }
  const roots = Array.from(pendingRoots)
  const texts = Array.from(pendingTextNodes)
  pendingRoots.clear()
  pendingTextNodes.clear()

  for (const root of roots) {
    if (root.isConnected) {
      applyDomTranslations(root)
    }
  }
  for (const textNode of texts) {
    if (textNode.isConnected) {
      processTextNode(textNode)
    }
  }
}

function scheduleApply(): void {
  if (typeof window === 'undefined' || rafId !== null) return
  rafId = window.requestAnimationFrame(() => {
    rafId = null
    flushPendingTranslations()
  })
}

export function syncDomLocale(locale: string, phrases: Record<string, string>): void {
  activeLocale = locale
  activePhrases = phrases || {}
  pendingRoots.clear()
  pendingTextNodes.clear()
  if (typeof document === 'undefined') return
  applyDomTranslations()
  if (!observer && typeof MutationObserver !== 'undefined' && document.body) {
    observer = new MutationObserver((mutations) => {
      if (activeLocale === 'zh-CN') return
      let hasWork = false
      for (const m of mutations) {
        if (m.type === 'characterData' && m.target.nodeType === Node.TEXT_NODE) {
          const parent = (m.target as Text).parentElement
          if (parent && !isSkippedElement(parent)) {
            pendingTextNodes.add(m.target as Text)
            hasWork = true
          }
        } else if (m.type === 'childList') {
          for (let i = 0; i < m.addedNodes.length; i++) {
            const added = m.addedNodes[i]
            if (added.nodeType === Node.TEXT_NODE) {
              const parent = (added as Text).parentElement
              if (parent && !isSkippedElement(parent)) {
                pendingTextNodes.add(added as Text)
                hasWork = true
              }
            } else if (added.nodeType === Node.ELEMENT_NODE && !isSkippedElement(added as Element)) {
              pendingRoots.add(added)
              hasWork = true
            }
          }
        }
      }
      if (hasWork) {
        scheduleApply()
      }
    })
    observer.observe(document.body, {
      childList: true,
      subtree: true,
      characterData: true
    })
  }
}
