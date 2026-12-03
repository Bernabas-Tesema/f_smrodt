import { keepPreviousData, useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { toast } from 'sonner'

import { api } from './api'
import type { Paginated } from './types'

export const LIVE_MS = 10_000

/** A paginated admin list, refreshed every 10 s. */
export function useList<T>(path: string, params: Record<string, string | number | undefined>, live = true) {
  return useQuery({
    queryKey: [path, params],
    queryFn: () => api<Paginated<T>>(path, { params }),
    placeholderData: keepPreviousData,
    refetchInterval: live ? LIVE_MS : false,
  })
}

/** Every page of a list (for dropdowns). */
export function useAll<T>(path: string) {
  return useQuery({
    queryKey: [path, 'all'],
    queryFn: async () => {
      const out: T[] = []
      for (let page = 1; page < 50; page++) {
        const res = await api<Paginated<T>>(path, { params: { page } })
        out.push(...res.results)
        if (!res.next) break
      }
      return out
    },
    staleTime: 30_000,
  })
}

/** Mutation that toasts and refreshes the given query prefixes. */
export function useAction<V, R = unknown>(fn: (v: V) => Promise<R>, opts: {
  success?: string | ((r: R) => string)
  invalidate?: string[]
  onSuccess?: (r: R) => void
} = {}) {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: fn,
    onSuccess: (r) => {
      const msg = typeof opts.success === 'function' ? opts.success(r) : opts.success
      if (msg) toast.success(msg)
      for (const key of opts.invalidate ?? []) qc.invalidateQueries({ queryKey: [key] })
      opts.onSuccess?.(r)
    },
    onError: (e) => toast.error((e as Error).message),
  })
}
