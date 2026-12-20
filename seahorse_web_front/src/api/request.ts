import axios, { type AxiosInstance, type AxiosRequestConfig } from 'axios'
import { ElMessage } from 'element-plus'
import router from '../router'
import { recordApiCall } from '../utils/tenantQuotaService'
import { getApiBaseUrl } from '../utils/systemConfig'

interface UnwrappedAxiosInstance extends Omit<AxiosInstance, 'get' | 'post' | 'put' | 'delete' | 'patch' | 'request'> {
  request<T = any>(config: AxiosRequestConfig): Promise<T>
  get<T = any>(url: string, config?: AxiosRequestConfig): Promise<T>
  delete<T = any>(url: string, config?: AxiosRequestConfig): Promise<T>
  post<T = any>(url: string, data?: any, config?: AxiosRequestConfig): Promise<T>
  put<T = any>(url: string, data?: any, config?: AxiosRequestConfig): Promise<T>
  patch<T = any>(url: string, data?: any, config?: AxiosRequestConfig): Promise<T>
}

const checkIsSilent = (headers: any) => {
  if (!headers) return false
  if (typeof headers.get === 'function') {
    return headers.get('X-Silent-Error') === 'true' || headers.get('x-silent-error') === 'true'
  }
  return headers['X-Silent-Error'] === 'true' || headers['x-silent-error'] === 'true'
}

const PUBLIC_AUTH_PATHS = ['/login', '/tenant-register', '/register', '/member-register', '/self-register', '/staff-register', '/job-apply', '/table-order', '/member/benefits', '/member-benefits']

let isHandlingUnauthorized = false

const handleUnauthorized = (message?: string) => {
  if (isHandlingUnauthorized) return
  isHandlingUnauthorized = true
  try {
    localStorage.removeItem('seahorse_token')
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
  timeout: 10000
})

service.interceptors.request.use(
  config => {
    config.baseURL = getApiBaseUrl()
    const token = localStorage.getItem('seahorse_token')
    if (token) {
      config.headers['Authorization'] = `Bearer ${token}`
    }
    const storeId = localStorage.getItem('seahorse_store_id') || 'S001'
    const tenantId = localStorage.getItem('seahorse_tenant_id') || 'T001'
    config.headers['X-Store-Id'] = storeId
    config.headers['X-Tenant-Id'] = tenantId
    const uname = localStorage.getItem('seahorse_username') || localStorage.getItem('seahorse_user') || ''
    if (uname) {
      config.headers['X-User-Name'] = encodeURIComponent(uname)
    }

    // 非开发维护人且非后台静默轮询时，自动累计租户后台接口操作调用
    const role = localStorage.getItem('seahorse_role')
    if (role !== 'PLATFORM_DEVELOPER' && !checkIsSilent(config.headers)) {
      try {
        recordApiCall(tenantId)
      } catch (e) {
        // ignore
      }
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
    const isSilent = checkIsSilent(response.config?.headers)
    if (res && typeof res === 'object' && 'code' in res && res.code !== 200) {
      const msg = res.message || (res.code === 401 ? '登录状态已过期，请重新登录' : '请求处理异常')
      if (res.code === 401) {
        handleUnauthorized(msg)
      } else if (!isSilent) {
        ElMessage.error({ message: msg, grouping: true })
      }
      const err: any = new Error(msg)
      err.code = res.code
      err.friendlyMessage = msg
      return Promise.reject(err)
    }
    return res?.data !== undefined ? res.data : res
  },
  error => {
    const isSilent = checkIsSilent(error.config?.headers)
    const status = error?.response?.status
    const friendlyMsg = resolveFriendlyHttpError(error)
    if (error && typeof error === 'object') {
      error.friendlyMessage = friendlyMsg
      error.message = friendlyMsg
    }
    if (status === 401) {
      handleUnauthorized(friendlyMsg)
    } else if (!isSilent) {
      ElMessage.error({ message: friendlyMsg, grouping: true })
    }
    return Promise.reject(error)
  }
)

export default service as unknown as UnwrappedAxiosInstance
