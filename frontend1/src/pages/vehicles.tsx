import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { BrainCircuit, MoreHorizontal, Pencil, Plus, Terminal, Trash2 } from 'lucide-react'

import { FleetMap } from '@/components/fleet-map'
import { Field, FilterSelect, KV, PageHeader, Pager, SearchInput, TableCard, TableState } from '@/components/page'
import { SendCommandDialog } from '@/components/send-command-dialog'
import { CommandStatusBadge, OnlineBadge, SecurityBadge, SeverityBadge } from '@/components/status'
import { Badge } from '@/components/ui/badge'
import { Button } from '@/components/ui/button'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import {
  DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuSeparator, DropdownMenuTrigger,
} from '@/components/ui/dropdown-menu'
import { Input } from '@/components/ui/input'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { Sheet, SheetContent, SheetDescription, SheetHeader, SheetTitle } from '@/components/ui/sheet'
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table'
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs'
import { useDebounce } from '@/hooks/use-debounce'
import { api } from '@/lib/api'
import { useAuth } from '@/lib/auth'
import { useAction, useList } from '@/lib/queries'
import { commandLabel, type Command, type Incident, type Vehicle } from '@/lib/types'
import { formatDate, label, timeAgo } from '@/lib/utils'

const SECURITY = [['normal', 'Normal'], ['warning', 'Warning'], ['critical', 'Critical']] as const

export function VehiclesPage() {
  const { can } = useAuth()
  const [search, setSearch] = useState('')
  const [security, setSecurity] = useState('all')
  const [page, setPage] = useState(1)
  const q = useDebounce(search)
  const list = useList<Vehicle>('/admin/vehicles/', { search: q, security_status: security, page })
  const [detail, setDetail] = useState<Vehicle | null>(null)
  const [edit, setEdit] = useState<Vehicle | 'new' | null>(null)
  const [command, setCommand] = useState<Vehicle | null>(null)

  const remove = useAction((v: Vehicle) => api(`/admin/vehicles/${v.id}/`, { method: 'DELETE' }), {
    success: 'Vehicle deleted',
    invalidate: ['/admin/vehicles/', '/admin/dashboard/'],
  })

  const rows = list.data?.results ?? []
  return (
    <>
      <PageHeader
        title="Vehicles"
        description="Every vehicle protected by a VSCU-100."
        actions={can('write') && <Button onClick={() => setEdit('new')}><Plus /> Add vehicle</Button>}
      />
      <TableCard
        toolbar={
          <>
            <SearchInput value={search} onChange={(v) => { setSearch(v); setPage(1) }} placeholder="Plate, VIN, owner…" />
            <FilterSelect value={security} onChange={(v) => { setSecurity(v); setPage(1) }} options={SECURITY} placeholder="All security states" />
          </>
        }
      >
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead className="pl-4">Vehicle</TableHead>
              <TableHead>Owner</TableHead>
              <TableHead>Device</TableHead>
              <TableHead>Security</TableHead>
              <TableHead>Speed</TableHead>
              <TableHead>Last report</TableHead>
              <TableHead className="w-10" />
            </TableRow>
          </TableHeader>
          <TableBody>
            <TableState cols={7} loading={list.isLoading} error={list.error} empty={!rows.length} onRetry={() => list.refetch()} />
            {rows.map((v) => (
              <TableRow key={v.id} className="cursor-pointer" onClick={() => setDetail(v)}>
                <TableCell className="pl-4">
                  <div className="font-medium">{v.plate_number}</div>
                  <div className="text-muted-foreground text-xs">{[v.make, v.model, v.year].filter(Boolean).join(' ')}</div>
                </TableCell>
                <TableCell>
                  <div>{v.owner_name || '—'}</div>
                  <div className="text-muted-foreground text-xs">{v.owner_email}</div>
                </TableCell>
                <TableCell>
                  {v.device ? (
                    <div className="flex items-center gap-2">
                      <span className="font-mono text-xs">{v.device.serial_number}</span>
                      <OnlineBadge online={v.device.online} />
                    </div>
                  ) : <span className="text-muted-foreground">Not paired</span>}
                </TableCell>
                <TableCell>
                  <div className="flex gap-1">
                    <SecurityBadge value={v.security_status} />
                    {v.is_immobilized && <Badge variant="danger">Immobilized</Badge>}
                  </div>
                </TableCell>
                <TableCell className="tabular-nums">{Math.round(v.current_speed)} km/h</TableCell>
                <TableCell className="text-muted-foreground">{timeAgo(v.last_telemetry_at)}</TableCell>
                <TableCell onClick={(e) => e.stopPropagation()}>
                  {can('write') && (
                    <DropdownMenu>
                      <DropdownMenuTrigger asChild>
                        <Button variant="ghost" size="icon" aria-label="Actions"><MoreHorizontal /></Button>
                      </DropdownMenuTrigger>
                      <DropdownMenuContent align="end">
                        <DropdownMenuItem onSelect={() => setCommand(v)} disabled={!v.device}><Terminal /> Send command</DropdownMenuItem>
                        <DropdownMenuItem onSelect={() => setEdit(v)}><Pencil /> Edit</DropdownMenuItem>
                        <DropdownMenuSeparator />
                        <DropdownMenuItem variant="destructive"
                          onSelect={() => confirm(`Delete ${v.plate_number}? Its incidents and commands are deleted too.`) && remove.mutate(v)}>
                          <Trash2 /> Delete
                        </DropdownMenuItem>
                      </DropdownMenuContent>
                    </DropdownMenu>
                  )}
                </TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
        <Pager page={page} count={list.data?.count ?? 0} onPage={setPage} />
      </TableCard>

      <VehicleSheet vehicle={detail} onClose={() => setDetail(null)} onCommand={(v) => setCommand(v)} />
      <VehicleDialog vehicle={edit} onClose={() => setEdit(null)} />
      <SendCommandDialog open={!!command} onOpenChange={(o) => !o && setCommand(null)} vehicle={command ?? undefined} />
    </>
  )
}

function VehicleSheet({ vehicle, onClose, onCommand }: {
  vehicle: Vehicle | null
  onClose: () => void
  onCommand: (v: Vehicle) => void
}) {
  const { can } = useAuth()
  const timeline = useQuery({
    queryKey: ['/admin/vehicles/', vehicle?.id, 'timeline'],
    queryFn: () => api<{ incidents: Incident[]; commands: Command[] }>(`/admin/vehicles/${vehicle!.id}/timeline/`),
    enabled: !!vehicle,
    refetchInterval: 10_000,
  })
  const [diag, setDiag] = useState<{
    health_status: string
    detected_problems: string[]
    executive_summary: string
    root_cause_hypothesis: string
    recommended_next_steps: string[]
    provider?: string
    model_version?: string
  } | null>(null)
  const [diagFor, setDiagFor] = useState<string | null>(null)
  if (vehicle?.id !== diagFor) {
    setDiagFor(vehicle?.id ?? null)
    setDiag(null)
  }
  const runDiag = useAction(
    () => api<NonNullable<typeof diag>>(`/ai/vehicles/${vehicle!.id}/diagnose/`, { method: 'POST' }),
    { onSuccess: (r) => setDiag(r) },
  )
  const v = vehicle
  return (
    <Sheet open={!!v} onOpenChange={(o) => !o && onClose()}>
      <SheetContent className="overflow-y-auto sm:max-w-xl">
        {v && (
          <>
            <SheetHeader>
              <SheetTitle className="text-xl">{v.plate_number}</SheetTitle>
              <SheetDescription>{[v.make, v.model, v.year, v.color].filter(Boolean).join(' · ')}</SheetDescription>
              <div className="flex flex-wrap gap-2 pt-1">
                <SecurityBadge value={v.security_status} />
                {v.is_immobilized && <Badge variant="danger">Immobilized</Badge>}
                {v.device && <OnlineBadge online={v.device.online} />}
              </div>
            </SheetHeader>
            <div className="space-y-5 px-4 pb-6">
              {v.latitude != null && v.longitude != null && (
                <FleetMap className="h-56" points={[{ id: v.id, lat: v.latitude, lng: v.longitude, title: v.plate_number,
                  tone: v.security_status as 'normal' }]} />
              )}
              <div className="flex flex-wrap gap-2">
                {can('write') && v.device && (
                  <Button className="flex-1" onClick={() => onCommand(v)}><Terminal /> Send command</Button>
                )}
                <Button variant="outline" className="flex-1" disabled={runDiag.isPending} onClick={() => runDiag.mutate(undefined)}>
                  <BrainCircuit /> {runDiag.isPending ? 'Diagnosing…' : 'AI Diagnose Vehicle'}
                </Button>
              </div>
              {diag && (
                <div className="bg-muted/40 space-y-2 rounded-lg border p-3 text-sm">
                  <div className="flex items-center justify-between gap-2">
                    <span className="font-semibold">AI Vehicle Diagnosis</span>
                    <Badge variant={diag.health_status === 'critical' ? 'danger' : diag.health_status === 'warning' ? 'secondary' : 'default'}>
                      {diag.health_status.toUpperCase()}
                    </Badge>
                  </div>
                  <p className="leading-relaxed">{diag.executive_summary}</p>
                  {diag.detected_problems.length > 0 && (
                    <ul className="list-disc pl-5 text-xs space-y-0.5 text-amber-400">
                      {diag.detected_problems.map((p, idx) => <li key={idx}>{p}</li>)}
                    </ul>
                  )}
                  <p className="text-muted-foreground text-xs">{diag.root_cause_hypothesis}</p>
                  <ol className="list-decimal pl-5 text-xs space-y-0.5">
                    {diag.recommended_next_steps.map((s, idx) => <li key={idx}>{s}</li>)}
                  </ol>
                </div>
              )}
              <div className="grid gap-x-8 sm:grid-cols-2">
                <div>
                  <KV k="Owner" v={v.owner_name || '—'} />
                  <KV k="Email" v={v.owner_email || '—'} />
                  <KV k="Phone" v={v.owner_phone || '—'} />
                  <KV k="VIN" v={<span className="font-mono text-xs">{v.vin || '—'}</span>} />
                </div>
                <div>
                  <KV k="Speed" v={`${Math.round(v.current_speed)} km/h`} />
                  <KV k="Battery" v={v.battery_voltage != null ? `${v.battery_voltage.toFixed(1)} V` : '—'} />
                  <KV k="Fuel" v={v.fuel_level != null ? `${Math.round(v.fuel_level)} %` : '—'} />
                  <KV k="Odometer" v={v.odometer_km != null ? `${Math.round(v.odometer_km).toLocaleString()} km` : '—'} />
                </div>
              </div>
              {v.device && (
                <div className="rounded-lg border p-3">
                  <div className="mb-1 text-sm font-medium">VSCU-100 {v.device.serial_number}</div>
                  <KV k="Firmware" v={v.device.firmware_version} />
                  <KV k="LTE signal" v={`${v.device.lte_signal_rssi} dBm`} />
                  <KV k="GNSS satellites" v={v.device.gnss_satellites} />
                  <KV k="Last ping" v={timeAgo(v.device.last_ping_at)} />
                </div>
              )}
              <Tabs defaultValue="incidents">
                <TabsList className="w-full">
                  <TabsTrigger value="incidents">Incidents ({timeline.data?.incidents.length ?? 0})</TabsTrigger>
                  <TabsTrigger value="commands">Commands ({timeline.data?.commands.length ?? 0})</TabsTrigger>
                </TabsList>
                <TabsContent value="incidents" className="space-y-2">
                  {timeline.data?.incidents.map((i) => (
                    <div key={i.id} className="rounded-md border p-3 text-sm">
                      <div className="flex items-center justify-between gap-2">
                        <span className="font-medium">{label(i.event_type)}</span>
                        <SeverityBadge value={i.severity} />
                      </div>
                      <p className="text-muted-foreground mt-1 text-xs">{i.description}</p>
                      <p className="text-muted-foreground mt-1 text-xs">{formatDate(i.occurred_at)} · {label(i.status)}</p>
                    </div>
                  ))}
                  {timeline.data?.incidents.length === 0 && <p className="text-muted-foreground py-4 text-center text-sm">No incidents.</p>}
                </TabsContent>
                <TabsContent value="commands" className="space-y-2">
                  {timeline.data?.commands.map((c) => (
                    <div key={c.id} className="flex items-center justify-between rounded-md border p-3 text-sm">
                      <div>
                        <div className="font-medium">{commandLabel(c.command_type)}</div>
                        <div className="text-muted-foreground text-xs">{c.issued_by} · {formatDate(c.created_at)}</div>
                      </div>
                      <CommandStatusBadge value={c.status} />
                    </div>
                  ))}
                  {timeline.data?.commands.length === 0 && <p className="text-muted-foreground py-4 text-center text-sm">No commands.</p>}
                </TabsContent>
              </Tabs>
            </div>
          </>
        )}
      </SheetContent>
    </Sheet>
  )
}

const EMPTY = { plate_number: '', vin: '', make: '', model: '', year: '', color: '', owner_name: '', owner_email: '', owner_phone: '', status: 'active' }

function VehicleDialog({ vehicle, onClose }: { vehicle: Vehicle | 'new' | null; onClose: () => void }) {
  const isNew = vehicle === 'new'
  const [form, setForm] = useState(EMPTY)
  const [loadedFor, setLoadedFor] = useState<Vehicle | 'new' | null>(null)
  if (vehicle !== loadedFor) {
    setLoadedFor(vehicle)
    if (vehicle && vehicle !== 'new')
      setForm({
        plate_number: vehicle.plate_number, vin: vehicle.vin ?? '', make: vehicle.make, model: vehicle.model,
        year: vehicle.year ? String(vehicle.year) : '', color: vehicle.color, owner_name: vehicle.owner_name,
        owner_email: vehicle.owner_email, owner_phone: vehicle.owner_phone, status: vehicle.status,
      })
    else setForm(EMPTY)
  }
  const set = (k: keyof typeof EMPTY) => (e: React.ChangeEvent<HTMLInputElement>) => setForm({ ...form, [k]: e.target.value })

  const save = useAction(
    () => {
      const body = { ...form, vin: form.vin || null, year: form.year ? Number(form.year) : null }
      return isNew
        ? api('/admin/vehicles/', { body })
        : api(`/admin/vehicles/${(vehicle as Vehicle).id}/`, { method: 'PATCH', body })
    },
    { success: isNew ? 'Vehicle added' : 'Vehicle updated', invalidate: ['/admin/vehicles/', '/admin/dashboard/'], onSuccess: onClose },
  )

  return (
    <Dialog open={!!vehicle} onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="sm:max-w-xl">
        <form onSubmit={(e) => { e.preventDefault(); save.mutate(undefined) }} className="grid gap-4">
          <DialogHeader>
            <DialogTitle>{isNew ? 'Add vehicle' : 'Edit vehicle'}</DialogTitle>
            <DialogDescription>Pair a device to it from the Devices page.</DialogDescription>
          </DialogHeader>
          <div className="grid gap-3 sm:grid-cols-2">
            <Field label="Plate number"><Input value={form.plate_number} onChange={set('plate_number')} required /></Field>
            <Field label="VIN"><Input value={form.vin} onChange={set('vin')} maxLength={17} /></Field>
            <Field label="Make"><Input value={form.make} onChange={set('make')} required /></Field>
            <Field label="Model"><Input value={form.model} onChange={set('model')} required /></Field>
            <Field label="Year"><Input type="number" value={form.year} onChange={set('year')} min={1980} max={2100} /></Field>
            <Field label="Color"><Input value={form.color} onChange={set('color')} /></Field>
            <Field label="Owner name"><Input value={form.owner_name} onChange={set('owner_name')} /></Field>
            <Field label="Owner email"><Input type="email" value={form.owner_email} onChange={set('owner_email')} /></Field>
            <Field label="Owner phone"><Input value={form.owner_phone} onChange={set('owner_phone')} /></Field>
            <Field label="Status">
              <Select value={form.status} onValueChange={(status) => setForm({ ...form, status })}>
                <SelectTrigger className="w-full"><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="active">Active</SelectItem>
                  <SelectItem value="inactive">Inactive</SelectItem>
                  <SelectItem value="maintenance">Maintenance</SelectItem>
                </SelectContent>
              </Select>
            </Field>
          </div>
          <DialogFooter>
            <Button type="button" variant="outline" onClick={onClose}>Cancel</Button>
            <Button type="submit" disabled={save.isPending}>{save.isPending ? 'Saving…' : 'Save'}</Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  )
}
