import { useState } from 'react'
import { MoreHorizontal, Pencil, Plus, Trash2, Users } from 'lucide-react'

import { FleetMap } from '@/components/fleet-map'
import { Field, PageHeader, Pager, SearchInput, TableCard, TableState } from '@/components/page'
import { Badge } from '@/components/ui/badge'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import {
  DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuSeparator, DropdownMenuTrigger,
} from '@/components/ui/dropdown-menu'
import { Input } from '@/components/ui/input'
import { Switch } from '@/components/ui/switch'
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table'
import { useDebounce } from '@/hooks/use-debounce'
import { api } from '@/lib/api'
import { useAuth } from '@/lib/auth'
import { useAction, useAll, useList } from '@/lib/queries'
import type { Geofence, Vehicle } from '@/lib/types'

export function GeofencesPage() {
  const { can } = useAuth()
  const [search, setSearch] = useState('')
  const [page, setPage] = useState(1)
  const q = useDebounce(search)
  const list = useList<Geofence>('/admin/geofences/', { search: q, page })
  const vehicles = useAll<Vehicle>('/admin/vehicles/')
  const [edit, setEdit] = useState<Geofence | 'new' | null>(null)
  const [assign, setAssign] = useState<Geofence | null>(null)

  const toggle = useAction(
    (g: Geofence) => api(`/admin/geofences/${g.id}/`, { method: 'PATCH', body: { status: g.status === 'active' ? 'inactive' : 'active' } }),
    { invalidate: ['/admin/geofences/'] },
  )
  const remove = useAction((g: Geofence) => api(`/admin/geofences/${g.id}/`, { method: 'DELETE' }), {
    success: 'Geofence deleted', invalidate: ['/admin/geofences/'],
  })
  const rows = list.data?.results ?? []

  return (
    <>
      <PageHeader
        title="Geofences"
        description="Zones that raise an incident when an assigned vehicle leaves them."
        actions={can('write') && <Button onClick={() => setEdit('new')}><Plus /> New geofence</Button>}
      />
      <Card className="gap-3">
        <CardHeader><CardTitle>Zones and vehicles</CardTitle></CardHeader>
        <CardContent>
          <FleetMap
            className="h-72"
            circles={rows.filter((g) => g.radius_meters).map((g) => ({
              id: g.id, lat: g.center_lat, lng: g.center_lng, radius: g.radius_meters!, title: g.name, active: g.status === 'active',
            }))}
            points={(vehicles.data ?? []).filter((v) => v.latitude != null && v.longitude != null).map((v) => ({
              id: v.id, lat: v.latitude!, lng: v.longitude!, title: v.plate_number,
              tone: v.security_status as 'normal',
            }))}
          />
        </CardContent>
      </Card>
      <TableCard toolbar={<SearchInput value={search} onChange={(v) => { setSearch(v); setPage(1) }} placeholder="Zone name…" />}>
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead className="pl-4">Name</TableHead>
              <TableHead>Radius</TableHead>
              <TableHead>Speed limit</TableHead>
              <TableHead>Vehicles</TableHead>
              <TableHead>Exits (24 h)</TableHead>
              <TableHead>Active</TableHead>
              <TableHead className="w-10" />
            </TableRow>
          </TableHeader>
          <TableBody>
            <TableState cols={7} loading={list.isLoading} error={list.error} empty={!rows.length} onRetry={() => list.refetch()} />
            {rows.map((g) => (
              <TableRow key={g.id}>
                <TableCell className="pl-4">
                  <div className="font-medium">{g.name}</div>
                  <div className="text-muted-foreground font-mono text-xs">{g.center_lat.toFixed(4)}, {g.center_lng.toFixed(4)}</div>
                </TableCell>
                <TableCell className="tabular-nums">{g.radius_meters ? `${Math.round(g.radius_meters)} m` : '—'}</TableCell>
                <TableCell className="tabular-nums">{g.speed_limit_kmh ? `${g.speed_limit_kmh} km/h` : '—'}</TableCell>
                <TableCell>
                  <div className="flex flex-wrap gap-1">
                    {g.vehicles.slice(0, 3).map((id) => (
                      <Badge key={id} variant="secondary">{vehicles.data?.find((v) => v.id === id)?.plate_number ?? '…'}</Badge>
                    ))}
                    {g.vehicles.length > 3 && <Badge variant="outline">+{g.vehicles.length - 3}</Badge>}
                    {!g.vehicles.length && <span className="text-muted-foreground">None</span>}
                  </div>
                </TableCell>
                <TableCell className="tabular-nums">{g.breach_count_24h}</TableCell>
                <TableCell>
                  <Switch checked={g.status === 'active'} disabled={!can('write')} onCheckedChange={() => toggle.mutate(g)} />
                </TableCell>
                <TableCell>
                  {can('write') && (
                    <DropdownMenu>
                      <DropdownMenuTrigger asChild>
                        <Button variant="ghost" size="icon" aria-label="Actions"><MoreHorizontal /></Button>
                      </DropdownMenuTrigger>
                      <DropdownMenuContent align="end">
                        <DropdownMenuItem onSelect={() => setAssign(g)}><Users /> Assign vehicles</DropdownMenuItem>
                        <DropdownMenuItem onSelect={() => setEdit(g)}><Pencil /> Edit</DropdownMenuItem>
                        <DropdownMenuSeparator />
                        <DropdownMenuItem variant="destructive" onSelect={() => confirm(`Delete "${g.name}"?`) && remove.mutate(g)}>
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
      <GeofenceDialog fence={edit} onClose={() => setEdit(null)} />
      <AssignDialog fence={assign} vehicles={vehicles.data ?? []} onClose={() => setAssign(null)} />
    </>
  )
}

const EMPTY = { name: '', center_lat: '9.0108', center_lng: '38.7613', radius_meters: '500', speed_limit_kmh: '' }

function GeofenceDialog({ fence, onClose }: { fence: Geofence | 'new' | null; onClose: () => void }) {
  const isNew = fence === 'new'
  const [form, setForm] = useState(EMPTY)
  const [loadedFor, setLoadedFor] = useState<Geofence | 'new' | null>(null)
  if (fence !== loadedFor) {
    setLoadedFor(fence)
    setForm(fence && fence !== 'new'
      ? { name: fence.name, center_lat: String(fence.center_lat), center_lng: String(fence.center_lng),
          radius_meters: String(fence.radius_meters ?? ''), speed_limit_kmh: fence.speed_limit_kmh ? String(fence.speed_limit_kmh) : '' }
      : EMPTY)
  }
  const set = (k: keyof typeof EMPTY) => (e: React.ChangeEvent<HTMLInputElement>) => setForm({ ...form, [k]: e.target.value })
  const lat = Number(form.center_lat)
  const lng = Number(form.center_lng)
  const radius = Number(form.radius_meters)
  const valid = Number.isFinite(lat) && Number.isFinite(lng) && radius > 0
  const save = useAction(
    () => {
      const body = {
        name: form.name, fence_type: 'circle', center_lat: lat, center_lng: lng, radius_meters: radius,
        speed_limit_kmh: form.speed_limit_kmh ? Number(form.speed_limit_kmh) : null,
      }
      return isNew
        ? api('/admin/geofences/', { body })
        : api(`/admin/geofences/${(fence as Geofence).id}/`, { method: 'PATCH', body })
    },
    { success: isNew ? 'Geofence created' : 'Geofence updated', invalidate: ['/admin/geofences/'], onSuccess: onClose },
  )
  return (
    <Dialog open={!!fence} onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="sm:max-w-xl">
        <form onSubmit={(e) => { e.preventDefault(); save.mutate(undefined) }} className="grid gap-4">
          <DialogHeader>
            <DialogTitle>{isNew ? 'New geofence' : 'Edit geofence'}</DialogTitle>
            <DialogDescription>A circle around a point. Assign vehicles after saving.</DialogDescription>
          </DialogHeader>
          <Field label="Name"><Input value={form.name} onChange={set('name')} required placeholder="Depot – Bole" /></Field>
          <div className="grid gap-3 sm:grid-cols-2">
            <Field label="Center latitude"><Input value={form.center_lat} onChange={set('center_lat')} required inputMode="decimal" /></Field>
            <Field label="Center longitude"><Input value={form.center_lng} onChange={set('center_lng')} required inputMode="decimal" /></Field>
            <Field label="Radius (m)"><Input type="number" min={50} value={form.radius_meters} onChange={set('radius_meters')} required /></Field>
            <Field label="Speed limit (km/h)" hint="Optional"><Input type="number" min={5} value={form.speed_limit_kmh} onChange={set('speed_limit_kmh')} /></Field>
          </div>
          {valid && <FleetMap className="h-48" circles={[{ id: 'preview', lat, lng, radius, title: form.name || 'Preview' }]} />}
          <DialogFooter>
            <Button type="button" variant="outline" onClick={onClose}>Cancel</Button>
            <Button type="submit" disabled={!valid || save.isPending}>{save.isPending ? 'Saving…' : 'Save'}</Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  )
}

function AssignDialog({ fence, vehicles, onClose }: { fence: Geofence | null; vehicles: Vehicle[]; onClose: () => void }) {
  const [picked, setPicked] = useState<string[]>([])
  const [loadedFor, setLoadedFor] = useState<Geofence | null>(null)
  if (fence !== loadedFor) {
    setLoadedFor(fence)
    setPicked(fence?.vehicles ?? [])
  }
  const save = useAction(() => api(`/admin/geofences/${fence!.id}/assign/`, { body: { vehicles: picked } }), {
    success: 'Vehicles assigned', invalidate: ['/admin/geofences/'], onSuccess: onClose,
  })
  return (
    <Dialog open={!!fence} onOpenChange={(o) => !o && onClose()}>
      <DialogContent>
        <DialogHeader>
          <DialogTitle>Assign vehicles to {fence?.name}</DialogTitle>
          <DialogDescription>Leaving the zone raises a geofence breach incident.</DialogDescription>
        </DialogHeader>
        <div className="max-h-72 space-y-1 overflow-y-auto">
          {vehicles.map((v) => (
            <label key={v.id} className="hover:bg-muted flex cursor-pointer items-center justify-between rounded-md px-2 py-2 text-sm">
              <span>{v.plate_number} <span className="text-muted-foreground">· {v.make} {v.model}</span></span>
              <Switch
                checked={picked.includes(v.id)}
                onCheckedChange={(c) => setPicked(c ? [...picked, v.id] : picked.filter((x) => x !== v.id))}
              />
            </label>
          ))}
        </div>
        <DialogFooter>
          <Button variant="outline" onClick={onClose}>Cancel</Button>
          <Button onClick={() => save.mutate(undefined)} disabled={save.isPending}>Save</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  )
}
