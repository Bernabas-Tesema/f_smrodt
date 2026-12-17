import { useState } from 'react'
import { KeyRound, MoreHorizontal, Pencil, Plus, Trash2 } from 'lucide-react'

import { CopyField } from '@/components/copy'
import { Field, FilterSelect, PageHeader, Pager, SearchInput, TableCard, TableState } from '@/components/page'
import { OnlineBadge } from '@/components/status'
import { Button } from '@/components/ui/button'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import {
  DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuSeparator, DropdownMenuTrigger,
} from '@/components/ui/dropdown-menu'
import { Input } from '@/components/ui/input'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table'
import { useDebounce } from '@/hooks/use-debounce'
import { API_BASE, api } from '@/lib/api'
import { useAuth } from '@/lib/auth'
import { useAction, useAll, useList } from '@/lib/queries'
import type { Device, Vehicle } from '@/lib/types'
import { timeAgo } from '@/lib/utils'

const ONLINE = [['true', 'Online'], ['false', 'Offline']] as const

function Signal({ rssi }: { rssi: number }) {
  const bars = rssi >= -65 ? 4 : rssi >= -75 ? 3 : rssi >= -85 ? 2 : 1
  return (
    <div className="flex items-end gap-0.5" title={`${rssi} dBm`}>
      {[1, 2, 3, 4].map((b) => (
        <span key={b} className={`w-1 rounded-sm ${b <= bars ? 'bg-primary' : 'bg-muted'}`} style={{ height: 4 + b * 3 }} />
      ))}
    </div>
  )
}

export function DevicesPage() {
  const { can } = useAuth()
  const [search, setSearch] = useState('')
  const [online, setOnline] = useState('all')
  const [page, setPage] = useState(1)
  const q = useDebounce(search)
  const list = useList<Device>('/admin/devices/', { search: q, online, page })
  const [edit, setEdit] = useState<Device | 'new' | null>(null)
  const [key, setKey] = useState<{ serial: string; key: string } | null>(null)

  const rotate = useAction((d: Device) => api<{ api_key: string }>(`/admin/devices/${d.id}/regenerate-key/`, { method: 'POST' }), {
    success: 'New device key issued. The old key no longer works.',
  })
  const remove = useAction((d: Device) => api(`/admin/devices/${d.id}/`, { method: 'DELETE' }), {
    success: 'Device removed', invalidate: ['/admin/devices/', '/admin/vehicles/', '/admin/dashboard/'],
  })

  const rows = list.data?.results ?? []
  return (
    <>
      <PageHeader
        title="VSCU-100 devices"
        description="Provision hardware, pair it to vehicles and manage device keys."
        actions={can('write') && <Button onClick={() => setEdit('new')}><Plus /> Provision device</Button>}
      />
      <TableCard
        toolbar={
          <>
            <SearchInput value={search} onChange={(v) => { setSearch(v); setPage(1) }} placeholder="Serial, IMEI, plate…" />
            <FilterSelect value={online} onChange={(v) => { setOnline(v); setPage(1) }} options={ONLINE} placeholder="Any status" />
          </>
        }
      >
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead className="pl-4">Serial</TableHead>
              <TableHead>Vehicle</TableHead>
              <TableHead>Status</TableHead>
              <TableHead>Battery</TableHead>
              <TableHead>LTE</TableHead>
              <TableHead>GNSS</TableHead>
              <TableHead>Firmware</TableHead>
              <TableHead>Last ping</TableHead>
              <TableHead className="w-10" />
            </TableRow>
          </TableHeader>
          <TableBody>
            <TableState cols={9} loading={list.isLoading} error={list.error} empty={!rows.length} onRetry={() => list.refetch()} />
            {rows.map((d) => (
              <TableRow key={d.id}>
                <TableCell className="pl-4">
                  <div className="font-mono text-sm font-medium">{d.serial_number}</div>
                  <div className="text-muted-foreground font-mono text-xs">IMEI {d.imei}</div>
                </TableCell>
                <TableCell>{d.vehicle_plate ?? <span className="text-muted-foreground">Unpaired</span>}</TableCell>
                <TableCell><OnlineBadge online={d.online} /></TableCell>
                <TableCell className="tabular-nums">{d.battery_level}%</TableCell>
                <TableCell><Signal rssi={d.lte_signal_rssi} /></TableCell>
                <TableCell className="tabular-nums">{d.gnss_satellites} sats</TableCell>
                <TableCell className="text-muted-foreground font-mono text-xs">{d.firmware_version}</TableCell>
                <TableCell className="text-muted-foreground">{timeAgo(d.last_ping_at)}</TableCell>
                <TableCell>
                  {can('write') && (
                    <DropdownMenu>
                      <DropdownMenuTrigger asChild>
                        <Button variant="ghost" size="icon" aria-label="Actions"><MoreHorizontal /></Button>
                      </DropdownMenuTrigger>
                      <DropdownMenuContent align="end">
                        <DropdownMenuItem onSelect={() => setEdit(d)}><Pencil /> Edit / pair</DropdownMenuItem>
                        {can('admin') && (
                          <DropdownMenuItem
                            onSelect={() =>
                              confirm(`Issue a new key for ${d.serial_number}? The device stops reporting until it is flashed with the new key.`) &&
                              rotate.mutate(d, { onSuccess: (r) => setKey({ serial: d.serial_number, key: r.api_key }) })
                            }
                          >
                            <KeyRound /> Rotate device key
                          </DropdownMenuItem>
                        )}
                        <DropdownMenuSeparator />
                        <DropdownMenuItem variant="destructive"
                          onSelect={() => confirm(`Remove ${d.serial_number}?`) && remove.mutate(d)}>
                          <Trash2 /> Remove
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

      <DeviceDialog device={edit} onClose={() => setEdit(null)} onCreated={(d) => setKey({ serial: d.serial_number, key: d.api_key! })} />
      <Dialog open={!!key} onOpenChange={(o) => !o && setKey(null)}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Device key for {key?.serial}</DialogTitle>
            <DialogDescription>
              Flash this key into the VSCU-100 firmware. It is shown only now; rotate it if it is lost.
            </DialogDescription>
          </DialogHeader>
          {key && <CopyField value={key.key} />}
          <div className="text-muted-foreground space-y-1 text-xs">
            <p>The device sends it as the <code>X-Device-Key</code> header to:</p>
            <ul className="list-disc pl-5 font-mono">
              <li>POST {API_BASE}/device/telemetry/</li>
              <li>POST {API_BASE}/device/events/</li>
              <li>GET {API_BASE}/device/commands/</li>
              <li>POST {API_BASE}/device/commands/&lt;id&gt;/ack/</li>
            </ul>
          </div>
          <DialogFooter><Button onClick={() => setKey(null)}>Done</Button></DialogFooter>
        </DialogContent>
      </Dialog>
    </>
  )
}

const EMPTY = { serial_number: '', imei: '', hardware_uid: '', mac_address: '', firmware_version: 'v2.4.1-smrod-prod', lte_operator: 'Ethio telecom 4G', vehicle: 'none' }

function DeviceDialog({ device, onClose, onCreated }: {
  device: Device | 'new' | null
  onClose: () => void
  onCreated: (d: Device) => void
}) {
  const isNew = device === 'new'
  const vehicles = useAll<Vehicle>('/admin/vehicles/')
  const [form, setForm] = useState(EMPTY)
  const [loadedFor, setLoadedFor] = useState<Device | 'new' | null>(null)
  if (device !== loadedFor) {
    setLoadedFor(device)
    setForm(device && device !== 'new'
      ? { serial_number: device.serial_number, imei: device.imei, hardware_uid: device.hardware_uid,
          mac_address: device.mac_address, firmware_version: device.firmware_version,
          lte_operator: device.lte_operator, vehicle: device.vehicle ?? 'none' }
      : EMPTY)
  }
  const set = (k: keyof typeof EMPTY) => (e: React.ChangeEvent<HTMLInputElement>) => setForm({ ...form, [k]: e.target.value })
  const save = useAction(
    () => {
      const body = { ...form, vehicle: form.vehicle === 'none' ? null : form.vehicle }
      return isNew
        ? api<Device>('/admin/devices/', { body })
        : api<Device>(`/admin/devices/${(device as Device).id}/`, { method: 'PATCH', body })
    },
    {
      success: isNew ? 'Device provisioned' : 'Device updated',
      invalidate: ['/admin/devices/', '/admin/vehicles/', '/admin/dashboard/'],
      onSuccess: (d) => {
        onClose()
        if (isNew) onCreated(d)
      },
    },
  )
  return (
    <Dialog open={!!device} onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="sm:max-w-xl">
        <form onSubmit={(e) => { e.preventDefault(); save.mutate(undefined) }} className="grid gap-4">
          <DialogHeader>
            <DialogTitle>{isNew ? 'Provision VSCU-100' : `Edit ${(device as Device | null)?.serial_number ?? ''}`}</DialogTitle>
            <DialogDescription>
              Owners can pair a provisioned device from the mobile app with the serial on its label.
            </DialogDescription>
          </DialogHeader>
          <div className="grid gap-3 sm:grid-cols-2">
            <Field label="Serial number"><Input value={form.serial_number} onChange={set('serial_number')} required placeholder="VSCU-100-0007" /></Field>
            <Field label="IMEI"><Input value={form.imei} onChange={set('imei')} required maxLength={15} /></Field>
            <Field label="Hardware UID"><Input value={form.hardware_uid} onChange={set('hardware_uid')} required /></Field>
            <Field label="MAC address"><Input value={form.mac_address} onChange={set('mac_address')} required /></Field>
            <Field label="Firmware"><Input value={form.firmware_version} onChange={set('firmware_version')} /></Field>
            <Field label="LTE operator"><Input value={form.lte_operator} onChange={set('lte_operator')} /></Field>
            <div className="sm:col-span-2">
              <Field label="Paired vehicle">
                <Select value={form.vehicle} onValueChange={(vehicle) => setForm({ ...form, vehicle })}>
                  <SelectTrigger className="w-full"><SelectValue /></SelectTrigger>
                  <SelectContent>
                    <SelectItem value="none">Not paired</SelectItem>
                    {vehicles.data?.map((v) => (
                      <SelectItem key={v.id} value={v.id}>{v.plate_number} · {v.make} {v.model}</SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </Field>
            </div>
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
