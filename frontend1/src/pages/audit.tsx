import { useState } from 'react'

import { FilterSelect, PageHeader, Pager, SearchInput, TableCard, TableState } from '@/components/page'
import { Badge } from '@/components/ui/badge'
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table'
import { useDebounce } from '@/hooks/use-debounce'
import { useList } from '@/lib/queries'
import type { AuditRecord } from '@/lib/types'
import { formatDate, label } from '@/lib/utils'

const STATUS = [['success', 'Success'], ['failure', 'Failure']] as const

export function AuditPage() {
  const [search, setSearch] = useState('')
  const [status, setStatus] = useState('all')
  const [page, setPage] = useState(1)
  const q = useDebounce(search)
  const list = useList<AuditRecord>('/admin/audit-logs/', { search: q, status, page })
  const rows = list.data?.results ?? []
  return (
    <>
      <PageHeader title="Audit log" description="Every sign-in, command, pairing and change, newest first." />
      <TableCard
        toolbar={
          <>
            <SearchInput value={search} onChange={(v) => { setSearch(v); setPage(1) }} placeholder="Actor, action, target…" />
            <FilterSelect value={status} onChange={(v) => { setStatus(v); setPage(1) }} options={STATUS} placeholder="Any result" />
          </>
        }
      >
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead className="pl-4">When</TableHead>
              <TableHead>Actor</TableHead>
              <TableHead>Action</TableHead>
              <TableHead>Target</TableHead>
              <TableHead>Details</TableHead>
              <TableHead>IP</TableHead>
              <TableHead>Result</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            <TableState cols={7} loading={list.isLoading} error={list.error} empty={!rows.length} onRetry={() => list.refetch()} />
            {rows.map((a) => (
              <TableRow key={a.id}>
                <TableCell className="text-muted-foreground pl-4">{formatDate(a.timestamp)}</TableCell>
                <TableCell>
                  <div>{a.actor_email}</div>
                  <div className="text-muted-foreground text-xs">{label(a.actor_role)}</div>
                </TableCell>
                <TableCell><code className="text-xs">{a.action}</code></TableCell>
                <TableCell>{a.target_resource}</TableCell>
                <TableCell className="text-muted-foreground max-w-72 truncate">{a.details || '—'}</TableCell>
                <TableCell className="text-muted-foreground font-mono text-xs">{a.ip_address ?? '—'}</TableCell>
                <TableCell><Badge variant={a.status === 'success' ? 'success' : 'danger'}>{label(a.status)}</Badge></TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
        <Pager page={page} count={list.data?.count ?? 0} onPage={setPage} />
      </TableCard>
    </>
  )
}
