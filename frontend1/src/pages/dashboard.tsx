import { useEffect, useRef, useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import { Area, AreaChart, Bar, BarChart, CartesianGrid, XAxis, YAxis } from 'recharts'
import { ArrowRight, CarFront, Check, Cpu, Send, ShieldAlert, Terminal, Volume2, VolumeX } from 'lucide-react'
import type { LucideIcon } from 'lucide-react'

import { FleetMap } from '@/components/fleet-map'
import { PageHeader } from '@/components/page'
import { IncidentStatusBadge, SeverityBadge } from '@/components/status'
import { Button } from '@/components/ui/button'
import { Card, CardAction, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card'
import { ChartContainer, ChartTooltip, ChartTooltipContent, type ChartConfig } from '@/components/ui/chart'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { Label } from '@/components/ui/label'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { Skeleton } from '@/components/ui/skeleton'
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table'
import { Textarea } from '@/components/ui/textarea'
import { api } from '@/lib/api'
import { LIVE_MS, useAction } from '@/lib/queries'
import type { Dashboard } from '@/lib/types'
import { label, timeAgo } from '@/lib/utils'

function Stat({ title, value, sub, icon: Icon, tone }: {
  title: string
  value: number | string
  sub: string
  icon: LucideIcon
  tone?: 'danger'
}) {
  return (
    <Card className="gap-3 py-5">
      <CardHeader className="px-5">
        <CardDescription>{title}</CardDescription>
        <CardAction>
          <Icon className={tone === 'danger' ? 'text-destructive size-4' : 'text-primary size-4'} />
        </CardAction>
        <CardTitle className="text-3xl font-semibold tabular-nums">{value}</CardTitle>
      </CardHeader>
      <CardContent className="text-muted-foreground px-5 text-xs">{sub}</CardContent>
    </Card>
  )
}

const trendConfig = { incidents: { label: 'Incidents', color: 'var(--chart-1)' } } satisfies ChartConfig
const typeConfig = { count: { label: 'Incidents', color: 'var(--chart-2)' } } satisfies ChartConfig

function playDashboardVoiceAlarm(text: string) {
  try {
    const AudioCtx = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext
    if (AudioCtx) {
      const ctx = new AudioCtx()
      const osc = ctx.createOscillator()
      const gain = ctx.createGain()
      osc.type = 'sawtooth'
      osc.frequency.value = 880
      gain.gain.value = 0.15
      osc.connect(gain)
      gain.connect(ctx.destination)
      osc.start()
      osc.stop(ctx.currentTime + 0.4)
    }
  } catch { /* ignore audio autoplay blocks */ }
  try {
    if ('speechSynthesis' in window) {
      window.speechSynthesis.cancel()
      window.speechSynthesis.speak(new SpeechSynthesisUtterance(text))
    }
  } catch { /* ignore */ }
}

export function DashboardPage() {
  const { data, isLoading, error } = useQuery({
    queryKey: ['/admin/dashboard/'],
    queryFn: () => api<Dashboard>('/admin/dashboard/'),
    refetchInterval: LIVE_MS,
  })
  const announcedRef = useRef<Set<string>>(new Set())
  const [sosDialogOpen, setSosDialogOpen] = useState(false)
  const [sosStatus, setSosStatus] = useState<'acknowledged' | 'investigating' | 'resolved'>('acknowledged')
  const [sosNotes, setSosNotes] = useState('Help is on the way. Police and ambulance have been notified.')
  const [readIds, setReadIds] = useState<string[]>([])

  const urgentIncident = data?.recent_incidents.find(
    (i) =>
      i.status === 'new' &&
      !readIds.includes(i.id) &&
      (i.event_type === 'crash_detected' || i.event_type === 'sos_emergency' || i.severity === 'critical'),
  )
  const urgentFleet = urgentIncident
    ? data?.fleet.find((v) => v.plate_number === urgentIncident.vehicle_plate)
    : undefined
  const sosLat = urgentIncident?.latitude ?? urgentFleet?.latitude ?? null
  const sosLng = urgentIncident?.longitude ?? urgentFleet?.longitude ?? null
  const sosNearby = useQuery({
    queryKey: ['/admin/emergency/nearby/', sosLat, sosLng],
    queryFn: () => api<{
      hospitals: { name: string; distance_km: number; lat: number; lng: number }[]
      police_stations: { name: string; distance_km: number; lat: number; lng: number }[]
    }>('/admin/emergency/nearby/', { params: { lat: sosLat!, lng: sosLng! } }),
    enabled: sosLat != null && sosLng != null,
  })
  const markRead = useAction(
    (id: string) => api(`/admin/incidents/${id}/`, { method: 'PATCH', body: { status: 'acknowledged', notes: 'Marked as read by operator.' } }),
    { invalidate: ['/admin/dashboard/', '/admin/incidents/'] },
  )
  const respondSos = useAction(
    () => api(`/admin/incidents/${urgentIncident!.id}/`, {
      method: 'PATCH',
      body: { status: sosStatus, notes: sosNotes },
    }),
    {
      success: 'SOS response sent to vehicle owner',
      invalidate: ['/admin/dashboard/', '/admin/incidents/'],
      onSuccess: () => {
        if (urgentIncident) setReadIds((prev) => [...prev, urgentIncident.id])
        setSosDialogOpen(false)
      },
    },
  )
  const hasCriticalAlert = Boolean(urgentIncident)
  const alarmMessage = urgentIncident
    ? `Emergency alert! ${label(urgentIncident.event_type)} on vehicle ${urgentIncident.vehicle_plate}. Nearest hospital and police office notified.`
    : ''

  useEffect(() => {
    if (!hasCriticalAlert) return
    const key = urgentIncident?.id ?? `critical-${data?.incidents.critical_open}`
    if (announcedRef.current.has(key)) return
    announcedRef.current.add(key)
    playDashboardVoiceAlarm(alarmMessage)
  }, [hasCriticalAlert, urgentIncident?.id, data?.incidents.critical_open, alarmMessage])

  if (error) return <p className="text-destructive">{(error as Error).message}</p>

  return (
    <>
      <PageHeader title="Dashboard" description="Fleet security at a glance." />
      {hasCriticalAlert && (
        <div className="mb-4 flex flex-wrap items-center justify-between gap-3 rounded-xl border border-red-500/60 bg-red-950/50 px-4 py-3 text-red-100">
          <div className="flex items-center gap-3">
            <ShieldAlert className="size-6 shrink-0 text-red-400" />
            <div>
              <div className="text-sm font-bold tracking-wide uppercase">
                {urgentIncident ? `EMERGENCY: ${label(urgentIncident.event_type)} (${urgentIncident.vehicle_plate})` : 'CRITICAL INCIDENT ACTIVE'}
              </div>
              <div className="text-xs text-red-200/80">
                Voice alarm triggered ·{' '}
                {sosNearby.data?.hospitals[0]
                  ? `Nearest hospital: ${sosNearby.data.hospitals[0].name} (${sosNearby.data.hospitals[0].distance_km} km)`
                  : 'Nearest hospital and police dispatch announced.'}
              </div>
            </div>
          </div>
          <div className="flex items-center gap-2">
            {urgentIncident && (
              <Button size="sm" variant="destructive" onClick={() => setSosDialogOpen(true)}>
                <Send className="mr-1.5 size-4" /> Respond to SOS
              </Button>
            )}
            <Button size="sm" variant="outline" onClick={() => playDashboardVoiceAlarm(alarmMessage)}>
              <Volume2 className="mr-1.5 size-4" /> Voice Alarm
            </Button>
            <Button size="sm" variant="ghost" onClick={() => 'speechSynthesis' in window && window.speechSynthesis.cancel()}>
              <VolumeX className="mr-1.5 size-4" /> Silence
            </Button>
            {urgentIncident && (
              <Button
                size="sm"
                variant="outline"
                onClick={() => {
                  const id = urgentIncident.id
                  setReadIds((prev) => [...prev, id])
                  if ('speechSynthesis' in window) window.speechSynthesis.cancel()
                  markRead.mutate(id)
                }}
              >
                <Check className="mr-1.5 size-4" /> Mark Read
              </Button>
            )}
          </div>
        </div>
      )}
      <Dialog open={sosDialogOpen} onOpenChange={setSosDialogOpen}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Respond to {urgentIncident ? `${label(urgentIncident.event_type)} (${urgentIncident.vehicle_plate})` : 'SOS'}</DialogTitle>
            <DialogDescription>Send an operator response that appears immediately in the owner&apos;s mobile app.</DialogDescription>
          </DialogHeader>
          <div className="space-y-3">
            <div className="space-y-1.5">
              <Label>Incident Status</Label>
              <Select value={sosStatus} onValueChange={(v) => setSosStatus(v as 'acknowledged' | 'investigating' | 'resolved')}>
                <SelectTrigger className="w-full"><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="acknowledged">Acknowledged</SelectItem>
                  <SelectItem value="investigating">Investigating / Dispatched</SelectItem>
                  <SelectItem value="resolved">Resolved</SelectItem>
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label>Response Message</Label>
              <Textarea value={sosNotes} onChange={(e) => setSosNotes(e.target.value)} rows={3} />
            </div>
          </div>
          <DialogFooter>
            <Button variant="outline" onClick={() => setSosDialogOpen(false)}>Cancel</Button>
            <Button disabled={respondSos.isPending || !urgentIncident || !sosNotes.trim()} onClick={() => respondSos.mutate(undefined)}>
              {respondSos.isPending ? 'Sending…' : 'Send Response'}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
      {isLoading || !data ? (
        <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
          {Array.from({ length: 4 }).map((_, i) => <Skeleton key={i} className="h-32" />)}
        </div>
      ) : (
        <>
          <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <Stat title="Vehicles" value={data.vehicles.total} icon={CarFront}
              sub={`${data.vehicles.moving} moving · ${data.vehicles.immobilized} immobilized`} />
            <Stat title="Devices online" value={`${data.devices.online}/${data.devices.total}`} icon={Cpu}
              sub={`${data.devices.unpaired} not paired to a vehicle`} />
            <Stat title="Open incidents" value={data.incidents.open} icon={ShieldAlert}
              tone={data.incidents.critical_open ? 'danger' : undefined}
              sub={`${data.incidents.critical_open} critical · ${data.incidents.last_24h} in last 24 h`} />
            <Stat title="Commands (24 h)" value={data.commands_24h} icon={Terminal}
              sub={`${data.owners} vehicle owner${data.owners === 1 ? '' : 's'} registered`} />
          </div>

          <div className="grid gap-4 xl:grid-cols-5">
            <Card className="xl:col-span-3">
              <CardHeader>
                <CardTitle>Live fleet</CardTitle>
                <CardDescription>Last reported position of every vehicle</CardDescription>
              </CardHeader>
              <CardContent>
                <FleetMap
                  className="h-80"
                  points={[
                    ...(urgentIncident && sosLat != null && sosLng != null
                      ? [{
                          id: `sos-${urgentIncident.id}`,
                          lat: sosLat,
                          lng: sosLng,
                          title: `SOS: ${urgentIncident.vehicle_plate}`,
                          subtitle: urgentIncident.location_name || `${sosLat.toFixed(5)}, ${sosLng.toFixed(5)}`,
                          tone: 'critical' as const,
                        }]
                      : []),
                    ...(sosNearby.data?.hospitals ?? []).map((h, idx) => ({
                      id: `dash-hosp-${idx}-${h.name}`,
                      lat: h.lat,
                      lng: h.lng,
                      title: `Hospital: ${h.name}`,
                      subtitle: `${h.distance_km} km from SOS`,
                      tone: 'hospital' as const,
                    })),
                    ...(sosNearby.data?.police_stations ?? []).map((p, idx) => ({
                      id: `dash-pol-${idx}-${p.name}`,
                      lat: p.lat,
                      lng: p.lng,
                      title: `Police: ${p.name}`,
                      subtitle: `${p.distance_km} km from SOS`,
                      tone: 'police' as const,
                    })),
                    ...data.fleet.map((v) => ({
                      id: v.id,
                      lat: v.latitude,
                      lng: v.longitude,
                      title: `${v.plate_number} · ${v.name}`,
                      subtitle: v.is_moving ? `Moving ${Math.round(v.speed)} km/h` : 'Parked',
                      tone: (v.security_status as 'normal' | 'warning' | 'critical') ?? 'normal',
                    })),
                  ]}
                />
              </CardContent>
            </Card>
            <Card className="xl:col-span-2">
              <CardHeader>
                <CardTitle>Incidents, last 7 days</CardTitle>
                <CardDescription>All severities</CardDescription>
              </CardHeader>
              <CardContent>
                <ChartContainer config={trendConfig} className="aspect-auto h-40 w-full">
                  <AreaChart data={data.trend} margin={{ left: -20, right: 8 }}>
                    <CartesianGrid vertical={false} />
                    <XAxis dataKey="date" tickLine={false} axisLine={false}
                      tickFormatter={(d: string) => new Date(d).toLocaleDateString(undefined, { weekday: 'short' })} />
                    <YAxis allowDecimals={false} tickLine={false} axisLine={false} />
                    <ChartTooltip content={<ChartTooltipContent config={trendConfig} />} />
                    <Area dataKey="incidents" type="monotone" stroke="var(--color-incidents)"
                      fill="var(--color-incidents)" fillOpacity={0.2} strokeWidth={2} />
                  </AreaChart>
                </ChartContainer>
                <div className="mt-4 text-sm font-medium">By type (30 days)</div>
                <ChartContainer config={typeConfig} className="aspect-auto h-36 w-full">
                  <BarChart data={data.by_type.map((t) => ({ ...t, name: label(t.event_type) }))} layout="vertical"
                    margin={{ left: 10, right: 8 }}>
                    <XAxis type="number" hide allowDecimals={false} />
                    <YAxis type="category" dataKey="name" tickLine={false} axisLine={false} width={130} />
                    <ChartTooltip content={<ChartTooltipContent config={typeConfig} />} />
                    <Bar dataKey="count" fill="var(--color-count)" radius={4} />
                  </BarChart>
                </ChartContainer>
              </CardContent>
            </Card>
          </div>

          <Card className="gap-2">
            <CardHeader>
              <CardTitle>Recent incidents</CardTitle>
              <CardAction>
                <Button asChild variant="ghost" size="sm">
                  <Link to="/incidents">View all <ArrowRight /></Link>
                </Button>
              </CardAction>
            </CardHeader>
            <CardContent className="px-2">
              <Table>
                <TableHeader>
                  <TableRow>
                    <TableHead>Type</TableHead>
                    <TableHead>Vehicle</TableHead>
                    <TableHead>Severity</TableHead>
                    <TableHead>Status</TableHead>
                    <TableHead className="text-right">When</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {data.recent_incidents.length === 0 && (
                    <TableRow><TableCell colSpan={5} className="text-muted-foreground py-6 text-center">No incidents yet.</TableCell></TableRow>
                  )}
                  {data.recent_incidents.map((i) => (
                    <TableRow key={i.id}>
                      <TableCell className="font-medium">{label(i.event_type)}</TableCell>
                      <TableCell>{i.vehicle_plate}</TableCell>
                      <TableCell><SeverityBadge value={i.severity} /></TableCell>
                      <TableCell><IncidentStatusBadge value={i.status} /></TableCell>
                      <TableCell className="text-muted-foreground text-right">{timeAgo(i.occurred_at)}</TableCell>
                    </TableRow>
                  ))}
                </TableBody>
              </Table>
            </CardContent>
          </Card>
        </>
      )}
    </>
  )
}
