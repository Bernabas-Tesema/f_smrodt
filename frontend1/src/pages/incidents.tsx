import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { BrainCircuit, MapPin } from 'lucide-react'

import { AnalysisDialog } from '@/components/analysis-dialog'
import { FleetMap } from '@/components/fleet-map'
import { Field, FilterSelect, KV, PageHeader, Pager, SearchInput, TableCard, TableState } from '@/components/page'
import { IncidentStatusBadge, SeverityBadge } from '@/components/status'
import { Button } from '@/components/ui/button'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { Sheet, SheetContent, SheetDescription, SheetHeader, SheetTitle } from '@/components/ui/sheet'
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table'
import { Textarea } from '@/components/ui/textarea'
import { useDebounce } from '@/hooks/use-debounce'
import { api } from '@/lib/api'
import { useAuth } from '@/lib/auth'
import { useAction, useList } from '@/lib/queries'
import type { Incident } from '@/lib/types'
import { formatDate, label, timeAgo } from '@/lib/utils'

const STATUS = [['open', 'Open'], ['new', 'New'], ['acknowledged', 'Acknowledged'], ['investigating', 'Investigating'], ['resolved', 'Resolved']] as const
const SEVERITY = [['critical', 'Critical'], ['high', 'High'], ['moderate', 'Moderate'], ['low', 'Low']] as const
const TYPES = [
  ['unauthorized_movement', 'Unauthorized movement'], ['tampering', 'Tampering'], ['power_loss', 'Power loss'],
  ['crash_detected', 'Crash detected'], ['geofence_breach', 'Geofence breach'], ['device_offline', 'Device offline'],
  ['sos_emergency', 'SOS emergency'],
] as const

export function IncidentsPage() {
  const [search, setSearch] = useState('')
  const [status, setStatus] = useState('open')
  const [severity, setSeverity] = useState('all')
  const [type, setType] = useState('all')
  const [page, setPage] = useState(1)
  const q = useDebounce(search)
  const list = useList<Incident>('/admin/incidents/', { search: q, status, severity, event_type: type, page })
  const [selected, setSelected] = useState<Incident | null>(null)
  const [analyze, setAnalyze] = useState<Incident | null>(null)
  const reset = () => setPage(1)
  const rows = list.data?.results ?? []

  return (
    <>
      <PageHeader title="Incidents" description="Security events raised by devices, geofences and owners." />
      <TableCard
        toolbar={
          <>
            <SearchInput value={search} onChange={(v) => { setSearch(v); reset() }} placeholder="Plate, description…" />
            <FilterSelect value={status} onChange={(v) => { setStatus(v); reset() }} options={STATUS} placeholder="Any status" />
            <FilterSelect value={severity} onChange={(v) => { setSeverity(v); reset() }} options={SEVERITY} placeholder="Any severity" />
            <FilterSelect value={type} onChange={(v) => { setType(v); reset() }} options={TYPES} placeholder="Any type" />
          </>
        }
      >
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead className="pl-4">Incident</TableHead>
              <TableHead>Vehicle</TableHead>
              <TableHead>Severity</TableHead>
              <TableHead>Risk</TableHead>
              <TableHead>Status</TableHead>
              <TableHead>Operator</TableHead>
              <TableHead>Occurred</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            <TableState cols={7} loading={list.isLoading} error={list.error} empty={!rows.length} onRetry={() => list.refetch()} />
            {rows.map((i) => (
              <TableRow key={i.id} className="cursor-pointer" onClick={() => setSelected(i)}>
                <TableCell className="max-w-80 pl-4">
                  <div className="font-medium">{label(i.event_type)}</div>
                  <div className="text-muted-foreground truncate text-xs">{i.description}</div>
                </TableCell>
                <TableCell>{i.vehicle_plate}</TableCell>
                <TableCell><SeverityBadge value={i.severity} /></TableCell>
                <TableCell className="tabular-nums">{i.risk_score}</TableCell>
                <TableCell><IncidentStatusBadge value={i.status} /></TableCell>
                <TableCell className="text-muted-foreground">{i.assigned_operator || '—'}</TableCell>
                <TableCell className="text-muted-foreground">{timeAgo(i.occurred_at)}</TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
        <Pager page={page} count={list.data?.count ?? 0} onPage={setPage} />
      </TableCard>
      <IncidentSheet incident={selected} onClose={() => setSelected(null)} onAnalyze={setAnalyze} />
      <AnalysisDialog incident={analyze} onClose={() => setAnalyze(null)} />
    </>
  )
}

function IncidentSheet({ incident, onClose, onAnalyze }: {
  incident: Incident | null
  onClose: () => void
  onAnalyze: (i: Incident) => void
}) {
  const { can } = useAuth()
  const [status, setStatus] = useState('')
  const [notes, setNotes] = useState('')
  const [loadedFor, setLoadedFor] = useState<Incident | null>(null)
  if (incident !== loadedFor) {
    setLoadedFor(incident)
    setStatus(incident?.status ?? '')
    setNotes('')
  }
  const history = useQuery({
    queryKey: ['/admin/incidents/', incident?.id, 'history'],
    queryFn: () => api<{ from_status: string; to_status: string; actor_email: string; notes: string; created_at: string }[]>(
      `/admin/incidents/${incident!.id}/history/`),
    enabled: !!incident,
  })
  const nearby = useQuery({
    queryKey: ['/admin/emergency/nearby/', incident?.latitude, incident?.longitude],
    queryFn: () => api<{
      hospitals: { name: string; distance_km: number; lat: number; lng: number }[]
      police_stations: { name: string; distance_km: number; lat: number; lng: number }[]
    }>('/admin/emergency/nearby/', { params: { lat: incident!.latitude!, lng: incident!.longitude! } }),
    enabled: !!incident && incident.latitude != null && incident.longitude != null,
  })
  const update = useAction(
    () => api<Incident>(`/admin/incidents/${incident!.id}/`, { method: 'PATCH', body: { status, notes } }),
    { success: 'Incident updated', invalidate: ['/admin/incidents/', '/admin/dashboard/'], onSuccess: onClose },
  )
  const i = incident
  return (
    <Sheet open={!!i} onOpenChange={(o) => !o && onClose()}>
      <SheetContent className="overflow-y-auto">
        {i && (
          <>
            <SheetHeader>
              <SheetTitle className="text-xl">{label(i.event_type)}</SheetTitle>
              <SheetDescription>{i.vehicle_plate} · {formatDate(i.occurred_at)}</SheetDescription>
              <div className="flex gap-2 pt-1">
                <SeverityBadge value={i.severity} />
                <IncidentStatusBadge value={i.status} />
              </div>
            </SheetHeader>
            <div className="space-y-5 px-4 pb-6">
              <p className="text-sm">{i.description}</p>
              {i.latitude != null && i.longitude != null && (
                <div className="space-y-2">
                  <FleetMap
                    className="h-56"
                    points={[
                      {
                        id: i.id,
                        lat: i.latitude,
                        lng: i.longitude,
                        title: `${i.vehicle_plate} (${label(i.event_type)})`,
                        subtitle: i.location_name || `${i.latitude.toFixed(5)}, ${i.longitude.toFixed(5)}`,
                        tone: i.severity === 'critical' || i.severity === 'high' ? 'critical' : 'warning',
                      },
                      ...(nearby.data?.hospitals ?? []).map((h, idx) => ({
                        id: `hosp-${idx}-${h.name}`,
                        lat: h.lat,
                        lng: h.lng,
                        title: `Hospital: ${h.name}`,
                        subtitle: `${h.distance_km} km from device`,
                        tone: 'hospital' as const,
                      })),
                      ...(nearby.data?.police_stations ?? []).map((p, idx) => ({
                        id: `pol-${idx}-${p.name}`,
                        lat: p.lat,
                        lng: p.lng,
                        title: `Police: ${p.name}`,
                        subtitle: `${p.distance_km} km from device`,
                        tone: 'police' as const,
                      })),
                    ]}
                  />
                  {(nearby.data?.hospitals.length || nearby.data?.police_stations.length) ? (
                    <div className="bg-muted/40 rounded-md border p-2.5 text-xs space-y-1">
                      <div className="font-semibold">Nearby Emergency Services</div>
                      {nearby.data?.hospitals.map((h, idx) => (
                        <div key={`h-${idx}`} className="flex justify-between gap-2">
                          <span className="text-rose-400">Hospital: {h.name}</span>
                          <span className="text-muted-foreground tabular-nums">{h.distance_km} km</span>
                        </div>
                      ))}
                      {nearby.data?.police_stations.map((p, idx) => (
                        <div key={`p-${idx}`} className="flex justify-between gap-2">
                          <span className="text-blue-400">Police: {p.name}</span>
                          <span className="text-muted-foreground tabular-nums">{p.distance_km} km</span>
                        </div>
                      ))}
                    </div>
                  ) : null}
                </div>
              )}
              <div>
                <KV k="Risk score" v={i.risk_score} />
                <KV k="Location" v={<span className="inline-flex items-center gap-1"><MapPin className="size-3" />{i.location_name || '—'}</span>} />
                <KV k="Device" v={<span className="font-mono text-xs">{i.device_serial ?? '—'}</span>} />
                <KV k="Operator" v={i.assigned_operator || '—'} />
                {i.resolution_notes && <KV k="Notes" v={i.resolution_notes} />}
              </div>
              {Object.keys(i.telemetry_snapshot ?? {}).length > 0 && (
                <div>
                  <div className="mb-1 text-sm font-medium">Telemetry snapshot</div>
                  <pre className="bg-muted overflow-x-auto rounded-md p-3 text-xs">{JSON.stringify(i.telemetry_snapshot, null, 2)}</pre>
                </div>
              )}
              <Button variant="outline" className="w-full" onClick={() => onAnalyze(i)}>
                <BrainCircuit /> Investigate with AI
              </Button>
              {can('write') && (
                <div className="space-y-3 rounded-lg border p-3">
                  <Field label="Update status">
                    <Select value={status} onValueChange={setStatus}>
                      <SelectTrigger className="w-full"><SelectValue /></SelectTrigger>
                      <SelectContent>
                        {STATUS.filter(([v]) => v !== 'open').map(([v, l]) => <SelectItem key={v} value={v}>{l}</SelectItem>)}
                      </SelectContent>
                    </Select>
                  </Field>
                  <Field label="Admin response / notes">
                    <div className="mb-2 flex flex-wrap gap-1.5">
                      {[
                        'Help is on the way. Police and ambulance notified.',
                        'Emergency services dispatched to vehicle GPS location.',
                        'Owner contacted and confirmed safe.',
                      ].map((preset) => (
                        <Button key={preset} type="button" size="sm" variant="outline" className="h-7 text-xs"
                          onClick={() => setNotes(preset)}>
                          {preset.split('.')[0]}
                        </Button>
                      ))}
                    </div>
                    <Textarea value={notes} onChange={(e) => setNotes(e.target.value)} placeholder="Write your response to the vehicle owner…" />
                  </Field>
                  <Button className="w-full" disabled={update.isPending || (status === i.status && !notes)}
                    onClick={() => update.mutate(undefined)}>
                    Save
                  </Button>
                </div>
              )}
              {!!history.data?.length && (
                <div>
                  <div className="mb-2 text-sm font-medium">History</div>
                  <ol className="border-muted space-y-3 border-l pl-4">
                    {history.data.map((h, n) => (
                      <li key={n} className="text-sm">
                        <div>{label(h.from_status)} → <span className="font-medium">{label(h.to_status)}</span></div>
                        <div className="text-muted-foreground text-xs">{h.actor_email} · {formatDate(h.created_at)}</div>
                        {h.notes && <div className="text-muted-foreground text-xs">{h.notes}</div>}
                      </li>
                    ))}
                  </ol>
                </div>
              )}
            </div>
          </>
        )}
      </SheetContent>
    </Sheet>
  )
}
