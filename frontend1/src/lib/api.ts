/**
 * Client for the SMROD Django REST API. JWT access tokens are kept in memory
 * and localStorage; a 401 triggers one refresh with the refresh token.
 */
const rawBase = (import.meta.env.VITE_API_BASE_URL as string | undefined)?.trim().replace(/\/$/, '') ||
  'http://localhost:8000/api/v1'
export const API_BASE = rawBase.endsWith('/api/v1') ? rawBase : `${rawBase}/api/v1`

const ACCESS = 'smrod.admin.access'
const REFRESH = 'smrod.admin.refresh'

function read(key: string) {
  try {
    return localStorage.getItem(key)
  } catch {
    return null
  }
}
function write(key: string, value: string | null) {
  try {
    if (value) localStorage.setItem(key, value)
    else localStorage.removeItem(key)
  } catch {
    /* storage unavailable */
  }
}

let access = read(ACCESS)
let refresh = read(REFRESH)
let refreshing: Promise<boolean> | null = null
const expiredListeners = new Set<() => void>()

export const tokens = {
  get hasSession() {
    return !!refresh
  },
  set(a: string | null, r: string | null) {
    access = a
    refresh = r
    write(ACCESS, a)
    write(REFRESH, r)
  },
  get refresh() {
    return refresh
  },
  onExpired(fn: () => void) {
    expiredListeners.add(fn)
    return () => {
      expiredListeners.delete(fn)
    }
  },
}

export class ApiError extends Error {
  status: number
  data: unknown
  constructor(status: number, data: unknown) {
    super(messageFrom(status, data))
    this.status = status
    this.data = data
  }
}

function messageFrom(status: number, data: unknown): string {
  if (data && typeof data === 'object') {
    const d = data as Record<string, unknown>
    if (typeof d.detail === 'string') return d.detail
    for (const [k, v] of Object.entries(d)) {
      if (Array.isArray(v) && v.length) return k === 'non_field_errors' ? String(v[0]) : `${k.replace(/_/g, ' ')}: ${v[0]}`
      if (typeof v === 'string') return v
    }
  }
  if (status >= 500) return `Server error (${status}). Try again shortly.`
  if (status === 0) return 'Cannot reach the SMROD API. Check VITE_API_BASE_URL and that Django is running.'
  return `Request failed (${status})`
}

async function doRefresh(): Promise<boolean> {
  if (!refresh) return false
  refreshing ??= (async () => {
    try {
      const res = await fetch(`${API_BASE}/auth/refresh/`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ refresh }),
      })
      if (!res.ok) return false
      const data = await res.json()
      tokens.set(data.access, data.refresh ?? refresh)
      return true
    } catch {
      return false
    } finally {
      setTimeout(() => (refreshing = null), 0)
    }
  })()
  return refreshing
}

type Opts = { method?: string; body?: unknown; auth?: boolean; params?: Record<string, string | number | undefined> }

export async function api<T = unknown>(path: string, opts: Opts = {}, retried = false): Promise<T> {
  const url = new URL(`${API_BASE}${path}`)
  for (const [k, v] of Object.entries(opts.params ?? {})) {
    if (v !== undefined && v !== '' && v !== 'all') url.searchParams.set(k, String(v))
  }
  const headers: Record<string, string> = { Accept: 'application/json' }
  if (opts.body !== undefined) headers['Content-Type'] = 'application/json'
  if (opts.auth !== false && access) headers.Authorization = `Bearer ${access}`

  let res: Response
  try {
    res = await fetch(url, {
      method: opts.method ?? (opts.body !== undefined ? 'POST' : 'GET'),
      headers,
      body: opts.body !== undefined ? JSON.stringify(opts.body) : undefined,
    })
  } catch {
    throw new ApiError(0, null)
  }

  if (res.status === 401 && opts.auth !== false && !retried) {
    if (await doRefresh()) return api<T>(path, opts, true)
    tokens.set(null, null)
    expiredListeners.forEach((fn) => fn())
  }
  if (res.status === 204) return undefined as T
  const text = await res.text()
  const data = text ? JSON.parse(text) : undefined
  if (!res.ok) throw new ApiError(res.status, data)
  return data as T
}

export async function downloadBlob(path: string, filename: string, retried = false): Promise<void> {
  const headers: Record<string, string> = {}
  if (access) headers.Authorization = `Bearer ${access}`
  const res = await fetch(`${API_BASE}${path}`, { headers })
  if (res.status === 401 && !retried && (await doRefresh())) {
    return downloadBlob(path, filename, true)
  }
  if (!res.ok) throw new ApiError(res.status, null)
  const blob = await res.blob()
  const href = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = href
  a.download = filename
  document.body.appendChild(a)
  a.click()
  a.remove()
  URL.revokeObjectURL(href)
}
