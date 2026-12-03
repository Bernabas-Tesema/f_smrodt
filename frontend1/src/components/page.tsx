import type { ReactNode } from 'react'
import { AlertTriangle, Inbox, Search } from 'lucide-react'

import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { Skeleton } from '@/components/ui/skeleton'
import { TableCell, TableRow } from '@/components/ui/table'

export function PageHeader({ title, description, actions }: { title: string; description?: string; actions?: ReactNode }) {
  return (
    <div className="flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
      <div>
        <h1 className="text-2xl font-semibold tracking-tight">{title}</h1>
        {description && <p className="text-muted-foreground text-sm">{description}</p>}
      </div>
      {actions && <div className="flex flex-wrap gap-2">{actions}</div>}
    </div>
  )
}

export function SearchInput({ value, onChange, placeholder = 'Search…' }: {
  value: string
  onChange: (v: string) => void
  placeholder?: string
}) {
  return (
    <div className="relative w-full sm:w-72">
      <Search className="text-muted-foreground absolute top-2.5 left-2.5 size-4" />
      <Input value={value} onChange={(e) => onChange(e.target.value)} placeholder={placeholder} className="pl-8" />
    </div>
  )
}

export function FilterSelect({ value, onChange, options, placeholder }: {
  value: string
  onChange: (v: string) => void
  options: readonly (readonly [string, string])[]
  placeholder: string
}) {
  return (
    <Select value={value} onValueChange={onChange}>
      <SelectTrigger className="w-full sm:w-44">
        <SelectValue placeholder={placeholder} />
      </SelectTrigger>
      <SelectContent>
        <SelectItem value="all">{placeholder}</SelectItem>
        {options.map(([v, l]) => (
          <SelectItem key={v} value={v}>{l}</SelectItem>
        ))}
      </SelectContent>
    </Select>
  )
}

export function TableCard({ toolbar, children }: { toolbar?: ReactNode; children: ReactNode }) {
  return (
    <Card className="gap-0 py-0">
      {toolbar && <div className="flex flex-col gap-2 border-b p-3 sm:flex-row sm:items-center">{toolbar}</div>}
      {children}
    </Card>
  )
}

/** Loading, error and empty rows for a table body. Returns null when rows exist. */
export function TableState({ cols, loading, error, empty, onRetry }: {
  cols: number
  loading: boolean
  error: unknown
  empty: boolean
  onRetry?: () => void
}) {
  if (loading)
    return (
      <>
        {Array.from({ length: 5 }).map((_, i) => (
          <TableRow key={i}>
            <TableCell colSpan={cols}><Skeleton className="h-5 w-full" /></TableCell>
          </TableRow>
        ))}
      </>
    )
  if (error)
    return (
      <TableRow>
        <TableCell colSpan={cols} className="text-destructive py-10 text-center whitespace-normal">
          <AlertTriangle className="mx-auto mb-2 size-5" />
          {(error as Error).message}
          {onRetry && <div><Button variant="link" onClick={onRetry}>Retry</Button></div>}
        </TableCell>
      </TableRow>
    )
  if (empty)
    return (
      <TableRow>
        <TableCell colSpan={cols} className="text-muted-foreground py-10 text-center">
          <Inbox className="mx-auto mb-2 size-5" />
          Nothing here yet.
        </TableCell>
      </TableRow>
    )
  return null
}

export function Pager({ page, count, pageSize = 50, onPage }: {
  page: number
  count: number
  pageSize?: number
  onPage: (p: number) => void
}) {
  const pages = Math.max(1, Math.ceil(count / pageSize))
  return (
    <div className="text-muted-foreground flex items-center justify-between border-t px-3 py-2 text-sm">
      <span>{count} total</span>
      <div className="flex items-center gap-2">
        <Button variant="outline" size="sm" disabled={page <= 1} onClick={() => onPage(page - 1)}>Previous</Button>
        <span className="tabular-nums">{page} / {pages}</span>
        <Button variant="outline" size="sm" disabled={page >= pages} onClick={() => onPage(page + 1)}>Next</Button>
      </div>
    </div>
  )
}

export function Field({ label, children, hint }: { label: string; children: ReactNode; hint?: string }) {
  return (
    <div className="grid gap-1.5">
      <span className="text-sm font-medium">{label}</span>
      {children}
      {hint && <span className="text-muted-foreground text-xs">{hint}</span>}
    </div>
  )
}

export function KV({ k, v }: { k: string; v: ReactNode }) {
  return (
    <div className="flex items-start justify-between gap-4 py-1.5 text-sm">
      <span className="text-muted-foreground">{k}</span>
      <span className="text-right font-medium">{v}</span>
    </div>
  )
}
