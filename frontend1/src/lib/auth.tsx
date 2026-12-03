import { createContext, useCallback, useContext, useEffect, useState, type ReactNode } from 'react'
import { useQueryClient } from '@tanstack/react-query'

import { api, tokens } from './api'
import type { Me, Role } from './types'

interface AuthState {
  user: Me | null
  loading: boolean
  login: (email: string, password: string) => Promise<void>
  logout: () => Promise<void>
  can: (level: 'write' | 'admin') => boolean
}

const AuthContext = createContext<AuthState | null>(null)

const OPERATOR: Role[] = ['super_admin', 'admin', 'operations']
const ADMIN: Role[] = ['super_admin', 'admin']

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<Me | null>(null)
  const [loading, setLoading] = useState(tokens.hasSession)
  const qc = useQueryClient()

  useEffect(() => {
    if (!tokens.hasSession) return
    api<Me>('/auth/me/')
      .then((me) => (me.is_staff_role ? setUser(me) : tokens.set(null, null)))
      .catch(() => tokens.set(null, null))
      .finally(() => setLoading(false))
  }, [])

  useEffect(() => tokens.onExpired(() => setUser(null)), [])

  const login = useCallback(async (email: string, password: string) => {
    const data = await api<{ access: string; refresh: string; user: Me }>('/auth/login/', {
      body: { email, password },
      auth: false,
      params: { scope: 'admin' },
    })
    tokens.set(data.access, data.refresh)
    setUser(data.user)
  }, [])

  const logout = useCallback(async () => {
    const r = tokens.refresh
    if (r) await api('/auth/logout/', { body: { refresh: r } }).catch(() => undefined)
    tokens.set(null, null)
    qc.clear()
    setUser(null)
  }, [qc])

  const can = useCallback(
    (level: 'write' | 'admin') => !!user && (level === 'admin' ? ADMIN : OPERATOR).includes(user.role),
    [user],
  )

  return <AuthContext.Provider value={{ user, loading, login, logout, can }}>{children}</AuthContext.Provider>
}

export function useAuth() {
  const ctx = useContext(AuthContext)
  if (!ctx) throw new Error('useAuth must be used inside AuthProvider')
  return ctx
}
