import { useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import { Area, AreaChart, Bar, BarChart, CartesianGrid, XAxis, YAxis } from 'recharts'
import { ArrowRight, CarFront, Cpu, ShieldAlert, Terminal } from 'lucide-react'
import type { LucideIcon } from 'lucide-react'

import { FleetMap } from '@/components/fleet-map'
import { PageHeader } from '@/components/page'
import { IncidentStatusBadge, SeverityBadge } from '@/components/status'
import { Button } from '@/components/ui/button'
import { Card, CardAction, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card'
import { ChartContainer, ChartTooltip, ChartTooltipContent, type ChartConfig } from '@/components/ui/chart'
import { Skeleton } from '@/components/ui/skeleton'
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table'
import { api } from '@/lib/api'
import { LIVE_MS } from '@/lib/queries'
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

export function DashboardPage() {
  const { data, isLoading, error } = useQuery({
    queryKey: ['/admin/dashboard/'],
    queryFn: () => api<Dashboard>('/admin/dashboard/'),
    refetchInterval: LIVE_MS,
  })

  if (error) return <p className="text-destructive">{(error as Error).message}</p>

  return (
    <>
      <PageHeader title="Dashboard" description="Fleet security at a glance." />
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
                  points={data.fleet.map((v) => ({
                    id: v.id,
                    lat: v.latitude,
                    lng: v.longitude,
                    title: `${v.plate_number} · ${v.name}`,
                    subtitle: v.is_moving ? `Moving ${Math.round(v.speed)} km/h` : 'Parked',
                    tone: (v.security_status as 'normal' | 'warning' | 'critical') ?? 'normal',
                  }))}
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
