import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Bar, BarChart, Cell, XAxis, YAxis } from 'recharts'
import { BrainCircuit, CheckCircle2, Copy, FileText, Gauge, RefreshCw, Timer, XCircle } from 'lucide-react'
import { toast } from 'sonner'

import { KV, PageHeader } from '@/components/page'
import { RiskBadge } from '@/components/status'
import { Badge } from '@/components/ui/badge'
import { Button } from '@/components/ui/button'
import { Card, CardAction, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card'
import { ChartContainer, ChartTooltip, ChartTooltipContent, type ChartConfig } from '@/components/ui/chart'
import { Skeleton } from '@/components/ui/skeleton'
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table'
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs'
import { api } from '@/lib/api'
import { useAuth } from '@/lib/auth'
import { LIVE_MS, useAction } from '@/lib/queries'
import type { AiFleetReport, AiOverview, Paginated, Prediction, RiskRecord } from '@/lib/types'
import { label, timeAgo } from '@/lib/utils'

const FACTORS: [string, string][] = [
  ['theft_risk', 'Theft'], ['crash_history', 'Crash'], ['geofence_breaches', 'Geofence'], ['sensor_tampering', 'Tampering'],
]
const RISK_COLORS: Record<string, string> = {
  critical: 'var(--chart-4)', high: 'var(--chart-3)', medium: 'var(--chart-2)', low: 'var(--chart-1)',
}
const distConfig = { count: { label: 'Vehicles' } } satisfies ChartConfig

export function AiPage() {
  const overview = useQuery({
    queryKey: ['/ai/overview/'],
    queryFn: () => api<AiOverview>('/ai/overview/'),
    refetchInterval: LIVE_MS,
  })
  const o = overview.data
  return (
    <>
      <PageHeader title="AI insights" description="Theft and crash predictions and the weighted vehicle risk score." />
      {overview.error && <p className="text-destructive">{(overview.error as Error).message}</p>}
      {!o ? (
        <div className="grid gap-4 md:grid-cols-4">{Array.from({ length: 4 }).map((_, i) => <Skeleton key={i} className="h-28" />)}</div>
      ) : (
        <>
          <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <Metric title="Active model" value={o.active_model} sub={o.active_provider} icon={BrainCircuit} />
            <Metric title="Predictions (24 h)" value={o.metrics.total_predictions_24h}
              sub={`${o.metrics.active_theft_incidents} theft · ${o.metrics.active_crash_alerts} crash open`} icon={Gauge} />
            <Metric title="Avg latency" value={`${Math.round(o.metrics.avg_inference_latency_ms)} ms`}
              sub={`Uptime ${o.metrics.ai_uptime_pct}%`} icon={Timer} />
            <Metric title="Cost today" value={`$${o.metrics.cost_today_usd.toFixed(4)}`} sub="Across providers" icon={Gauge} />
          </div>
          <div className="grid gap-4 xl:grid-cols-3">
            <Card>
              <CardHeader>
                <CardTitle>Risk distribution</CardTitle>
                <CardDescription>Theft 35% · crash 25% · geofence 20% · tampering 20%</CardDescription>
              </CardHeader>
              <CardContent>
                <ChartContainer config={distConfig} className="aspect-auto h-56 w-full">
                  <BarChart data={['critical', 'high', 'medium', 'low'].map((k) => ({ name: label(k), key: k, count: o.risk_distribution[k] ?? 0 }))}>
                    <XAxis dataKey="name" tickLine={false} axisLine={false} />
                    <YAxis allowDecimals={false} tickLine={false} axisLine={false} width={28} />
                    <ChartTooltip content={<ChartTooltipContent config={distConfig} />} />
                    <Bar dataKey="count" radius={4}>
                      {['critical', 'high', 'medium', 'low'].map((k) => <Cell key={k} fill={RISK_COLORS[k]} />)}
                    </Bar>
                  </BarChart>
                </ChartContainer>
              </CardContent>
            </Card>
            <Card className="xl:col-span-2">
              <CardHeader>
                <CardTitle>Highest-risk vehicles</CardTitle>
                <CardDescription>Factor scores out of 100</CardDescription>
              </CardHeader>
              <CardContent className="px-2">
                <RiskTable rows={o.top_risk_vehicles} />
              </CardContent>
            </Card>
          </div>
          <FleetReport />
          <Predictions />
        </>
      )}
    </>
  )
}

function FleetReport() {
  const report = useQuery({
    queryKey: ['/ai/report/'],
    queryFn: () => api<AiFleetReport>('/ai/report/'),
  })
  const r = report.data

  function copyReport() {
    if (!r) return
    const text = [
      `${r.title} (${new Date(r.generated_at).toLocaleString()})`,
      `Model: ${r.provider} / ${r.model_version}`,
      '',
      'Executive Summary:',
      r.executive_summary,
      '',
      'Key Findings:',
      ...r.key_findings.map((f) => `- ${f}`),
      '',
      'Recommended Actions:',
      ...r.recommendations.map((rec, idx) => `${idx + 1}. ${rec}`),
    ].join('\n')
    navigator.clipboard.writeText(text).then(
      () => toast.success('AI report copied to clipboard'),
      () => toast.error('Could not copy report'),
    )
  }

  return (
    <Card className="mt-4">
      <CardHeader className="flex flex-row flex-wrap items-start justify-between gap-3">
        <div>
          <CardTitle className="flex items-center gap-2">
            <FileText className="text-primary size-4" /> AI Fleet Report &amp; Summary
          </CardTitle>
          <CardDescription>
            {r ? `Generated ${timeAgo(r.generated_at)} · ${r.provider} (${r.model_version})` : 'Live fleet summary across vehicles, VSCU-100 devices, and SOS/incidents.'}
          </CardDescription>
        </div>
        <div className="flex items-center gap-2">
          {r && (
            <Button size="sm" variant="outline" onClick={copyReport}>
              <Copy className="mr-1.5 size-3.5" /> Copy Report
            </Button>
          )}
          <Button size="sm" onClick={() => report.refetch()} disabled={report.isFetching}>
            <RefreshCw className={`mr-1.5 size-3.5 ${report.isFetching ? 'animate-spin' : ''}`} />
            {report.isFetching ? 'Generating…' : 'Generate AI Report'}
          </Button>
        </div>
      </CardHeader>
      <CardContent className="space-y-4">
        {report.isLoading && <Skeleton className="h-32 w-full" />}
        {report.error && <p className="text-destructive text-sm">{(report.error as Error).message}</p>}
        {r && (
          <>
            <div className="bg-muted/40 rounded-lg border p-4 text-sm leading-relaxed">
              {r.executive_summary}
            </div>
            <div className="grid gap-4 md:grid-cols-2">
              <div>
                <h4 className="mb-2 text-xs font-semibold uppercase tracking-wide text-muted-foreground">Key Findings</h4>
                <ul className="space-y-1.5 text-sm">
                  {r.key_findings.map((f, i) => (
                    <li key={i} className="flex gap-2">
                      <span className="text-primary font-semibold">•</span>
                      <span>{f}</span>
                    </li>
                  ))}
                </ul>
              </div>
              <div>
                <h4 className="mb-2 text-xs font-semibold uppercase tracking-wide text-muted-foreground">Operator Recommendations</h4>
                <ol className="space-y-1.5 text-sm">
                  {r.recommendations.map((rec, i) => (
                    <li key={i} className="flex gap-2">
                      <span className="text-primary font-semibold tabular-nums">{i + 1}.</span>
                      <span>{rec}</span>
                    </li>
                  ))}
                </ol>
              </div>
            </div>
          </>
        )}
      </CardContent>
    </Card>
  )
}

function Metric({ title, value, sub, icon: Icon }: { title: string; value: string | number; sub: string; icon: typeof Gauge }) {
  return (
    <Card className="gap-2 py-5">
      <CardHeader className="px-5">
        <CardDescription>{title}</CardDescription>
        <CardAction><Icon className="text-primary size-4" /></CardAction>
        <CardTitle className="truncate text-2xl font-semibold">{value}</CardTitle>
      </CardHeader>
      <CardContent className="text-muted-foreground px-5 text-xs">{sub}</CardContent>
    </Card>
  )
}

function RiskTable({ rows }: { rows: RiskRecord[] }) {
  return (
    <Table>
      <TableHeader>
        <TableRow>
          <TableHead>Vehicle</TableHead>
          <TableHead>Score</TableHead>
          {FACTORS.map(([, l]) => <TableHead key={l}>{l}</TableHead>)}
          <TableHead>Main factor</TableHead>
        </TableRow>
      </TableHeader>
      <TableBody>
        {rows.map((r) => (
          <TableRow key={r.id}>
            <TableCell>
              <div className="font-medium">{r.vehicle_plate}</div>
              <div className="text-muted-foreground text-xs">{r.vehicle_make} {r.vehicle_model}</div>
            </TableCell>
            <TableCell><div className="flex items-center gap-2"><span className="font-semibold tabular-nums">{r.current_score}</span><RiskBadge value={r.category} /></div></TableCell>
            {FACTORS.map(([k]) => {
              const s = r.factor_breakdown?.[k]?.raw_score ?? 0
              return (
                <TableCell key={k}>
                  <div className="flex items-center gap-2">
                    <div className="bg-muted h-1.5 w-14 overflow-hidden rounded-full">
                      <div className="bg-primary h-full" style={{ width: `${s}%` }} />
                    </div>
                    <span className="text-muted-foreground text-xs tabular-nums">{s}</span>
                  </div>
                </TableCell>
              )
            })}
            <TableCell className="text-muted-foreground max-w-48 truncate">{r.primary_risk_factor}</TableCell>
          </TableRow>
        ))}
        {!rows.length && <TableRow><TableCell colSpan={7} className="text-muted-foreground py-6 text-center">No vehicles scored yet.</TableCell></TableRow>}
      </TableBody>
    </Table>
  )
}

function Predictions() {
  const { can } = useAuth()
  const [tab, setTab] = useState('theft')
  const q = useQuery({
    queryKey: ['/ai/predictions', tab],
    queryFn: () => api<Paginated<Prediction>>(tab === 'theft' ? '/ai/theft-detections/' : '/ai/crash-detections/'),
    refetchInterval: LIVE_MS,
  })
  const act = useAction(
    ({ id, action }: { id: string; action: string }) =>
      api(`/ai/predictions/${id}/${action}/`, {
        method: 'POST',
        body: action === 'mark-false-positive' ? { reason: 'Reviewed in the SMROD console: no threat found.' } : {},
      }),
    { success: 'Prediction updated', invalidate: ['/ai/predictions', '/ai/overview/'] },
  )
  return (
    <Card>
      <CardHeader>
        <CardTitle>Predictions</CardTitle>
        <CardDescription>Model detections waiting for an operator</CardDescription>
      </CardHeader>
      <CardContent>
        <Tabs value={tab} onValueChange={setTab}>
          <TabsList>
            <TabsTrigger value="theft">Theft</TabsTrigger>
            <TabsTrigger value="crash">Crash</TabsTrigger>
          </TabsList>
          <TabsContent value={tab} className="mt-3 grid gap-3 md:grid-cols-2">
            {q.data?.results.map((p) => (
              <div key={p.id} className="space-y-2 rounded-lg border p-4">
                <div className="flex items-start justify-between gap-2">
                  <div>
                    <div className="font-medium">{p.title}</div>
                    <div className="text-muted-foreground text-xs">{p.vehicle_plate} · {timeAgo(p.created_at)}</div>
                  </div>
                  <Badge variant={p.risk_score >= 70 ? 'danger' : 'warning'}>{p.risk_score}</Badge>
                </div>
                <p className="text-muted-foreground text-sm">{p.ai_explanation}</p>
                <KV k="Confidence" v={`${Math.round(p.confidence_score * 100)}%`} />
                <KV k="Status" v={label(p.status)} />
                {can('write') && !['false_positive', 'resolved'].includes(p.status) && (
                  <div className="flex flex-wrap gap-2 pt-1">
                    {p.status === 'pending' && (
                      <Button size="sm" variant="secondary" onClick={() => act.mutate({ id: p.id, action: 'acknowledge' })}>Acknowledge</Button>
                    )}
                    <Button size="sm" onClick={() => act.mutate({ id: p.id, action: 'resolve' })}><CheckCircle2 /> Resolve</Button>
                    <Button size="sm" variant="outline" onClick={() => act.mutate({ id: p.id, action: 'mark-false-positive' })}><XCircle /> False positive</Button>
                  </div>
                )}
              </div>
            ))}
            {q.data?.results.length === 0 && <p className="text-muted-foreground text-sm">No {tab} predictions.</p>}
          </TabsContent>
        </Tabs>
      </CardContent>
    </Card>
  )
}
