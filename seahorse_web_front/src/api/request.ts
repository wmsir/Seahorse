import axios, { type AxiosInstance, type AxiosRequestConfig } from 'axios'
import { ElMessage } from 'element-plus'
import router from '../router'
import { recordApiCall } from '../utils/tenantQuotaService'
import { clearAllSeahorseSessionState, getApiBaseUrl, isPlatformAdminRole } from '../utils/systemConfig'

export interface SeahorseRequestConfig extends AxiosRequestConfig {
  silentError?: boolean
}

interface UnwrappedAxiosInstance extends Omit<AxiosInstance, 'get' | 'post' | 'put' | 'delete' | 'patch' | 'request'> {
  request<T = any>(config: SeahorseRequestConfig): Promise<T>
  get<T = any>(url: string, config?: SeahorseRequestConfig): Promise<T>
  delete<T = any>(url: string, config?: SeahorseRequestConfig): Promise<T>
  post<T = any>(url: string, data?: any, config?: SeahorseRequestConfig): Promise<T>
  put<T = any>(url: string, data?: any, config?: SeahorseRequestConfig): Promise<T>
  patch<T = any>(url: string, data?: any, config?: SeahorseRequestConfig): Promise<T>
}

const checkIsSilent = (config?: any): boolean => {
  if (!config) return false
  if (config.silentError === true) return true
  const headers = config.headers
  if (!headers) return false
  if (typeof headers.get === 'function') {
    return headers.get('X-Silent-Error') === 'true' || headers.get('x-silent-error') === 'true'
  }
  return headers['X-Silent-Error'] === 'true' || headers['x-silent-error'] === 'true'
}

const stripInternalHeaders = (config: any) => {
  if (checkIsSilent(config)) {
    config.silentError = true
  }
  const headers = config?.headers
  if (!headers) return
  if (typeof headers.delete === 'function') {
    headers.delete('X-Silent-Error')
    headers.delete('x-silent-error')
  } else {
    delete headers['X-Silent-Error']
    delete headers['x-silent-error']
  }
}

const PUBLIC_AUTH_PATHS = ['/login', '/tenant-register', '/register', '/member-register', '/self-register', '/staff-register', '/job-apply', '/table-order', '/member/benefits', '/member-benefits']

let isHandlingUnauthorized = false

const handleUnauthorized = (message?: string) => {
  if (isHandlingUnauthorized) return
  isHandlingUnauthorized = true
  try {
    clearAllSeahorseSessionState()
    const currentRoute = router.currentRoute.value
    const currentPath = currentRoute?.path || ''
    if (!PUBLIC_AUTH_PATHS.includes(currentPath)) {
      ElMessage.warning({ message: message || '登录状态已失效，请重新登录', grouping: true })
      const redirect = currentRoute?.fullPath && currentRoute.fullPath !== '/login' ? currentRoute.fullPath : undefined
      void router.push(redirect ? { path: '/login', query: { redirect } } : { path: '/login' }).finally(() => {
        setTimeout(() => {
          isHandlingUnauthorized = false
        }, 1200)
      })
      return
    }
  } catch {
    // ignore router redirect errors
  }
  setTimeout(() => {
    isHandlingUnauthorized = false
  }, 1200)
}

const resolveFriendlyHttpError = (error: any): string => {
  const serverMsg = error?.response?.data?.message
  if (typeof serverMsg === 'string' && serverMsg.trim()) {
    return serverMsg.trim()
  }
  const status = error?.response?.status
  if (status === 401) return '登录状态已过期，请重新登录'
  if (status === 403) return '当前账号无权执行该操作'
  if (status === 404) return '请求的业务数据或服务接口不存在'
  if (status === 408) return '服务响应超时，请稍后重试'
  if (status === 409) return '数据状态冲突或已被其他终端更新，请刷新后重试'
  if (status === 429) return '操作过于频繁，请稍后再试'
  if (typeof status === 'number' && status >= 500) return '服务暂时繁忙或不可用，请稍后重试'
  const code = error?.code
  const rawMsg = String(error?.message || '')
  if (code === 'ECONNABORTED' || rawMsg.toLowerCase().includes('timeout')) {
    return '网络连接超时，请检查网络状况后重试'
  }
  if (code === 'ERR_NETWORK' || rawMsg === 'Network Error') {
    return '无法连接至服务器，请检查网络连接或服务地址配置'
  }
  if (/Request failed with status code/i.test(rawMsg)) {
    return '请求处理失败，请稍后重试'
  }
  return rawMsg || '网络连接异常，请稍后重试'
}

const service = axios.create({
  baseURL: getApiBaseUrl(),
  timeout: 12000
})

service.interceptors.request.use(
  config => {
    stripInternalHeaders(config)
    config.baseURL = getApiBaseUrl()
    const token = localStorage.getItem('seahorse_token')
    const role = localStorage.getItem('seahorse_role') || ''
    const uname = localStorage.getItem('seahorse_username') || localStorage.getItem('seahorse_user') || ''
    const isPlatformAdmin = isPlatformAdminRole(role, uname)

    if (token) {
      config.headers['Authorization'] = `Bearer ${token}`
    }

    // 仅在明确存在门店/租户会话时附带上下文头，避免匿名或平台超管默认误注入 T001/S001
    const storeId = localStorage.getItem('seahorse_store_id')
    const tenantId = localStorage.getItem('seahorse_tenant_id')
    if (storeId && (!isPlatformAdmin || storeId !== 'S001')) {
      config.headers['X-Store-Id'] = storeId
    }
    if (tenantId && !isPlatformAdmin) {
      config.headers['X-Tenant-Id'] = tenantId
    }
    if (uname && token) {
      config.headers['X-User-Name'] = encodeURIComponent(uname)
    }

    if (!isPlatformAdmin && tenantId && !checkIsSilent(config)) {
      try {
        recordApiCall(tenantId)
      } catch (_e) {}
    }

    return config
  },
  error => {
    return Promise.reject(error)
  }
)

service.interceptors.response.use(
  response => {
    const res = response.data
    const isSilent = checkIsSilent(response.config)

    // 拦截网关或静态站点误返回 HTML 页面（如 Nginx SPA fallback）导致的伪成功
    if (typeof res === 'string' && /^\s*(<!doctype\s+html|<html[\s>])/i.test(res)) {
      const msg = '接口服务暂不可达或地址配置有误，请检查服务器连接'
      if (!isSilent) {
        ElMessage.error({ message: msg, grouping: true })
      }
      const err: any = new Error(msg)
      err.code = 502
      err.friendlyMessage = msg
      err._handledByInterceptor = !isSilent
      return Promise.reject(err)
    }

    if (res && typeof res === 'object' && 'code' in res && res.code !== 200) {
      const msg = res.message || (res.code === 401 ? '登录状态已过期，请重新登录' : '请求处理异常')
      const reqUrl = String(response.config?.url || '')
      const isAuthEndpoint = /\/auth\/(login|member-login|send-reset-code|reset-password|register-merchant)/i.test(reqUrl)
      if (res.code === 401 && !isAuthEndpoint) {
        handleUnauthorized(msg)
      } else if (!isSilent) {
        ElMessage.error({ message: msg, grouping: true })
      }
      const err: any = new Error(msg)
      err.code = res.code
      err.friendlyMessage = msg
      err._handledByInterceptor = !isSilent || (res.code === 401 && !isAuthEndpoint)
      return Promise.reject(err)
    }
    return res?.data !== undefined ? res.data : res
  },
  error => {
    const isSilent = checkIsSilent(error.config)
    const status = error?.response?.status
    const friendlyMsg = resolveFriendlyHttpError(error)
    if (error && typeof error === 'object') {
      error.friendlyMessage = friendlyMsg
      error.message = friendlyMsg
    }
    const reqUrl = String(error?.config?.url || '')
    const isAuthEndpoint = /\/auth\/(login|member-login|send-reset-code|reset-password|register-merchant)/i.test(reqUrl)
    if (status === 401 && !isAuthEndpoint) {
      handleUnauthorized(friendlyMsg)
      if (error && typeof error === 'object') error._handledByInterceptor = true
    } else if (!isSilent) {
      ElMessage.error({ message: friendlyMsg, grouping: true })
      if (error && typeof error === 'object') error._handledByInterceptor = true
    }
    return Promise.reject(error)
  }
)

export default service as unknown as UnwrappedAxiosInstance
