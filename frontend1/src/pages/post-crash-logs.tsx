import { useState } from 'react'
import { Download, FileText, MapPin, Phone, MessageSquare } from 'lucide-react'
import { toast } from 'sonner'

import { FleetMap } from '@/components/fleet-map'
import { FilterSelect, KV, PageHeader, Pager, SearchInput, TableCard, TableState } from '@/components/page'
import { SeverityBadge } from '@/components/status'
import { Badge } from '@/components/ui/badge'
import { Button } from '@/components/ui/button'
import { Sheet, SheetContent, SheetDescription, SheetHeader, SheetTitle } from '@/components/ui/sheet'
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table'
import { useDebounce } from '@/hooks/use-debounce'
import { downloadBlob } from '@/lib/api'
import { useList } from '@/lib/queries'
import type { PostCrashLog } from '@/lib/types'
import { formatDate, label, timeAgo } from '@/lib/utils'

const TYPES = [
  ['crash_detected', 'Crash detected'],
  ['sos_emergency', 'SOS emergency'],
] as const

export function PostCrashLogsPage() {
  const [search, setSearch] = useState('')
  const [type, setType] = useState('all')
  const [page, setPage] = useState(1)
  const [selected, setSelected] = useState<PostCrashLog | null>(null)
  const [downloading, setDownloading] = useState<string | null>(null)
  const q = useDebounce(search)
  const list = useList<PostCrashLog>('/admin/post-crash-logs/', { search: q, event_type: type, page })
  const rows = list.data?.results ?? []

  async function handleDownload(log?: PostCrashLog) {
    const key = log ? log.id : 'all'
    setDownloading(key)
    try {
      if (log) {
        await downloadBlob(`/admin/post-crash-logs/${log.id}/pdf/`, `post-crash-${log.vehicle_plate}.pdf`)
      } else {
        await downloadBlob('/admin/post-crash-logs/pdf/', 'smrod-post-crash-logs.pdf')
      }
      toast.success('PDF downloaded')
    } catch (e) {
      toast.error((e as Error).message)
    } finally {
      setDownloading(null)
    }
  }

  return (
    <>
      <PageHeader
        title="Post-Crash Logs"
        description="Dedicated registry of every crash & SOS emergency, nearest hospital dispatch, and PDF reports."
        actions={
          <Button onClick={() => handleDownload()} disabled={downloading === 'all'}>
            <Download /> {downloading === 'all' ? 'Preparing PDF…' : 'Download All PDF'}
          </Button>
        }
      />
      <TableCard
        toolbar={
          <>
            <SearchInput
              value={search}
              onChange={(v) => { setSearch(v); setPage(1) }}
              placeholder="Plate, owner, hospital…"
            />
            <FilterSelect
              value={type}
              onChange={(v) => { setType(v); setPage(1) }}
              options={TYPES}
              placeholder="All event types"
            />
          </>
        }
      >
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead className="pl-4">Vehicle / Owner</TableHead>
              <TableHead>Event</TableHead>
              <TableHead>Nearest Hospital &amp; Phone</TableHead>
              <TableHead>Call / SMS</TableHead>
              <TableHead>Occurred</TableHead>
              <TableHead className="pr-4 text-right">PDF</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            <TableState cols={6} loading={list.isLoading} error={list.error} empty={!rows.length} onRetry={() => list.refetch()} />
            {rows.map((log) => (
              <TableRow key={log.id} className="cursor-pointer" onClick={() => setSelected(log)}>
                <TableCell className="pl-4">
                  <div className="font-medium">{log.vehicle_plate}</div>
                  <div className="text-muted-foreground text-xs">{log.owner_name || '—'} · {log.owner_phone || '—'}</div>
                </TableCell>
                <TableCell>
                  <div className="flex items-center gap-2">
                    <span className="font-medium text-sm">{label(log.event_type)}</span>
                    <SeverityBadge value={log.severity as 'critical' | 'high'} />
                  </div>
                </TableCell>
                <TableCell>
                  <div className="text-sm font-medium">{log.nearest_hospital_name || '—'}</div>
                  <div className="text-muted-foreground text-xs">
                    {log.nearest_hospital_phone || 'No phone'}
                    {log.hospital_distance_km != null ? ` · ${log.hospital_distance_km} km` : ''}
                  </div>
                </TableCell>
                <TableCell>
                  <div className="flex flex-wrap gap-1.5">
                    <Badge variant="outline" className="text-xs">
                      <Phone className="mr-1 size-3" /> {log.call_status}
                    </Badge>
                    <Badge variant="outline" className="text-xs">
                      <MessageSquare className="mr-1 size-3" /> {log.sms_status}
                    </Badge>
                  </div>
                </TableCell>
                <TableCell className="text-muted-foreground text-xs">{timeAgo(log.occurred_at)}</TableCell>
                <TableCell className="pr-4 text-right" onClick={(e) => e.stopPropagation()}>
                  <Button
                    size="sm"
                    variant="outline"
                    disabled={downloading === log.id}
                    onClick={() => handleDownload(log)}
                  >
                    <FileText className="mr-1 size-3.5" />
                    {downloading === log.id ? '…' : 'PDF'}
                  </Button>
                </TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
        <Pager page={page} count={list.data?.count ?? 0} onPage={setPage} />
      </TableCard>

      <Sheet open={!!selected} onOpenChange={(o) => !o && setSelected(null)}>
        <SheetContent className="overflow-y-auto sm:max-w-lg">
          {selected && (
            <>
              <SheetHeader>
                <SheetTitle className="text-xl">{selected.vehicle_plate} · {label(selected.event_type)}</SheetTitle>
                <SheetDescription>{formatDate(selected.occurred_at)}</SheetDescription>
              </SheetHeader>
              <div className="space-y-4 px-4 pb-6">
                {selected.latitude != null && selected.longitude != null && (
                  <FleetMap
                    className="h-48"
                    points={[{
                      id: selected.id,
                      lat: selected.latitude,
                      lng: selected.longitude,
                      title: `${selected.vehicle_plate} Crash/SOS`,
                      tone: 'critical',
                    }]}
                  />
                )}
                <Button className="w-full" onClick={() => handleDownload(selected)} disabled={downloading === selected.id}>
                  <Download /> {downloading === selected.id ? 'Generating PDF…' : 'Download Post-Crash PDF'}
                </Button>
                <div>
                  <KV k="Owner" v={selected.owner_name || '—'} />
                  <KV k="Owner Phone" v={selected.owner_phone || '—'} />
                  <KV k="Device Serial" v={<span className="font-mono text-xs">{selected.device_serial || '—'}</span>} />
                  <KV
                    k="Location"
                    v={
                      <span className="inline-flex items-center gap-1">
                        <MapPin className="size-3" />
                        {selected.location_name || (selected.latitude != null ? `${selected.latitude.toFixed(5)}, ${selected.longitude?.toFixed(5)}` : '—')}
                      </span>
                    }
                  />
                  <KV k="Nearest Hospital" v={selected.nearest_hospital_name || '—'} />
                  <KV k="Hospital Phone" v={selected.nearest_hospital_phone || '—'} />
                  <KV k="Call Status" v={selected.call_status} />
                  <KV k="SMS Status" v={selected.sms_status} />
                </div>
                {selected.sms_message && (
                  <div className="bg-muted/40 rounded-lg border p-3 text-xs">
                    <div className="mb-1 font-semibold">SMS Dispatch Message</div>
                    <p className="text-muted-foreground leading-relaxed">{selected.sms_message}</p>
                  </div>
                )}
                {Object.keys(selected.telemetry_snapshot ?? {}).length > 0 && (
                  <div>
                    <div className="mb-1 text-sm font-medium">Telemetry Snapshot</div>
                    <pre className="bg-muted overflow-x-auto rounded-md p-3 text-xs">
                      {JSON.stringify(selected.telemetry_snapshot, null, 2)}
                    </pre>
                  </div>
                )}
              </div>
            </>
          )}
        </SheetContent>
      </Sheet>
    </>
  )
}
