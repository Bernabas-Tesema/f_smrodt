import { useState } from 'react'
import { Send } from 'lucide-react'

import { FilterSelect, PageHeader, Pager, SearchInput, TableCard, TableState } from '@/components/page'
import { SendCommandDialog } from '@/components/send-command-dialog'
import { CommandStatusBadge } from '@/components/status'
import { Button } from '@/components/ui/button'
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table'
import { useDebounce } from '@/hooks/use-debounce'
import { useAuth } from '@/lib/auth'
import { useList } from '@/lib/queries'
import { COMMAND_TYPES, commandLabel, type Command } from '@/lib/types'
import { formatDate, label } from '@/lib/utils'

const STATUS = [['queued', 'Queued'], ['dispatched', 'Dispatched'], ['acknowledged', 'Acknowledged'], ['executed', 'Executed'], ['failed', 'Failed']] as const

export function CommandsPage() {
  const { can } = useAuth()
  const [search, setSearch] = useState('')
  const [status, setStatus] = useState('all')
  const [type, setType] = useState('all')
  const [page, setPage] = useState(1)
  const [open, setOpen] = useState(false)
  const q = useDebounce(search)
  const list = useList<Command>('/admin/commands/', { search: q, status, command_type: type, page })
  const rows = list.data?.results ?? []
  return (
    <>
      <PageHeader
        title="Remote commands"
        description="Commands from operators and owners: queued → dispatched to the device → executed."
        actions={can('write') && <Button onClick={() => setOpen(true)}><Send /> Send command</Button>}
      />
      <TableCard
        toolbar={
          <>
            <SearchInput value={search} onChange={(v) => { setSearch(v); setPage(1) }} placeholder="Plate or issuer…" />
            <FilterSelect value={status} onChange={(v) => { setStatus(v); setPage(1) }} options={STATUS} placeholder="Any status" />
            <FilterSelect value={type} onChange={(v) => { setType(v); setPage(1) }} options={COMMAND_TYPES} placeholder="Any command" />
          </>
        }
      >
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead className="pl-4">Command</TableHead>
              <TableHead>Vehicle</TableHead>
              <TableHead>Issued by</TableHead>
              <TableHead>Status</TableHead>
              <TableHead>Latency</TableHead>
              <TableHead>Result</TableHead>
              <TableHead>Sent</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            <TableState cols={7} loading={list.isLoading} error={list.error} empty={!rows.length} onRetry={() => list.refetch()} />
            {rows.map((c) => (
              <TableRow key={c.id}>
                <TableCell className="pl-4 font-medium">{commandLabel(c.command_type)}</TableCell>
                <TableCell>{c.vehicle_plate}</TableCell>
                <TableCell>
                  <div>{c.issued_by}</div>
                  <div className="text-muted-foreground text-xs">{label(c.operator_role)}</div>
                </TableCell>
                <TableCell><CommandStatusBadge value={c.status} /></TableCell>
                <TableCell className="tabular-nums">{c.delivery_latency_ms != null ? `${c.delivery_latency_ms} ms` : '—'}</TableCell>
                <TableCell className="text-muted-foreground max-w-60 truncate">{c.execution_result || '—'}</TableCell>
                <TableCell className="text-muted-foreground">{formatDate(c.created_at)}</TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
        <Pager page={page} count={list.data?.count ?? 0} onPage={setPage} />
      </TableCard>
      <SendCommandDialog open={open} onOpenChange={setOpen} />
    </>
  )
}
