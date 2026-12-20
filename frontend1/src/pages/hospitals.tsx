import { useState } from 'react'
import { MoreHorizontal, Pencil, Phone, Plus, Trash2 } from 'lucide-react'

import { Field, FilterSelect, PageHeader, Pager, SearchInput, TableCard, TableState } from '@/components/page'
import { Badge } from '@/components/ui/badge'
import { Button } from '@/components/ui/button'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import {
  DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuTrigger,
} from '@/components/ui/dropdown-menu'
import { Input } from '@/components/ui/input'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table'
import { useDebounce } from '@/hooks/use-debounce'
import { api } from '@/lib/api'
import { useAuth } from '@/lib/auth'
import { useAction, useList } from '@/lib/queries'
import type { EmergencyHospital } from '@/lib/types'

const TYPES = [
  ['hospital', 'Hospital'],
  ['clinic', 'Clinic'],
  ['police', 'Police Station'],
] as const

export function HospitalsPage() {
  const { can } = useAuth()
  const [search, setSearch] = useState('')
  const [ftype, setFtype] = useState('all')
  const [page, setPage] = useState(1)
  const [edit, setEdit] = useState<EmergencyHospital | 'new' | null>(null)
  const q = useDebounce(search)
  const list = useList<EmergencyHospital>('/admin/hospitals/', { search: q, facility_type: ftype, page })
  const rows = list.data?.results ?? []

  const remove = useAction((h: EmergencyHospital) => api(`/admin/hospitals/${h.id}/`, { method: 'DELETE' }), {
    success: 'Facility removed',
    invalidate: ['/admin/hospitals/'],
  })

  return (
    <>
      <PageHeader
        title="Hospitals & Clinics"
        description="Emergency facilities and phone numbers used for automatic crash & SOS calls and SMS."
        actions={can('write') && <Button onClick={() => setEdit('new')}><Plus /> Add hospital / clinic</Button>}
      />
      <TableCard
        toolbar={
          <>
            <SearchInput value={search} onChange={(v) => { setSearch(v); setPage(1) }} placeholder="Name, phone, address…" />
            <FilterSelect value={ftype} onChange={(v) => { setFtype(v); setPage(1) }} options={TYPES} placeholder="All types" />
          </>
        }
      >
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead className="pl-4">Name</TableHead>
              <TableHead>Type</TableHead>
              <TableHead>Phone</TableHead>
              <TableHead>Coordinates</TableHead>
              <TableHead>Address</TableHead>
              <TableHead className="w-10" />
            </TableRow>
          </TableHeader>
          <TableBody>
            <TableState cols={6} loading={list.isLoading} error={list.error} empty={!rows.length} onRetry={() => list.refetch()} />
            {rows.map((h) => (
              <TableRow key={h.id}>
                <TableCell className="pl-4 font-medium">{h.name}</TableCell>
                <TableCell>
                  <Badge variant="outline" className="capitalize">{h.facility_type}</Badge>
                </TableCell>
                <TableCell>
                  <span className="inline-flex items-center gap-1.5 font-mono text-xs">
                    <Phone className="size-3 text-emerald-400" /> {h.phone}
                  </span>
                </TableCell>
                <TableCell className="font-mono text-xs text-muted-foreground">
                  {h.latitude.toFixed(4)}, {h.longitude.toFixed(4)}
                </TableCell>
                <TableCell className="text-muted-foreground text-xs">{h.address || '—'}</TableCell>
                <TableCell>
                  {can('write') && (
                    <DropdownMenu>
                      <DropdownMenuTrigger asChild>
                        <Button size="icon" variant="ghost"><MoreHorizontal /></Button>
                      </DropdownMenuTrigger>
                      <DropdownMenuContent align="end">
                        <DropdownMenuItem onClick={() => setEdit(h)}><Pencil /> Edit</DropdownMenuItem>
                        <DropdownMenuItem className="text-destructive" onClick={() => remove.mutate(h)}>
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

      <HospitalDialog hospital={edit} onClose={() => setEdit(null)} />
    </>
  )
}

function HospitalDialog({ hospital, onClose }: { hospital: EmergencyHospital | 'new' | null; onClose: () => void }) {
  const isNew = hospital === 'new'
  const [name, setName] = useState('')
  const [ftype, setFtype] = useState<'hospital' | 'clinic' | 'police'>('hospital')
  const [phone, setPhone] = useState('')
  const [lat, setLat] = useState('9.0209')
  const [lng, setLng] = useState('38.7495')
  const [address, setAddress] = useState('')
  const [loaded, setLoaded] = useState<EmergencyHospital | 'new' | null>(null)

  if (hospital !== loaded) {
    setLoaded(hospital)
    if (hospital && hospital !== 'new') {
      setName(hospital.name)
      setFtype(hospital.facility_type)
      setPhone(hospital.phone)
      setLat(String(hospital.latitude))
      setLng(String(hospital.longitude))
      setAddress(hospital.address)
    } else if (hospital === 'new') {
      setName('')
      setFtype('hospital')
      setPhone('')
      setLat('9.0209')
      setLng('38.7495')
      setAddress('')
    }
  }

  const save = useAction(
    () => {
      const body = {
        name,
        facility_type: ftype,
        phone,
        latitude: Number(lat),
        longitude: Number(lng),
        address,
        is_active: true,
      }
      return isNew
        ? api('/admin/hospitals/', { body })
        : api(`/admin/hospitals/${(hospital as EmergencyHospital).id}/`, { method: 'PATCH', body })
    },
    {
      success: isNew ? 'Facility added' : 'Facility updated',
      invalidate: ['/admin/hospitals/'],
      onSuccess: onClose,
    },
  )

  return (
    <Dialog open={!!hospital} onOpenChange={(o) => !o && onClose()}>
      <DialogContent>
        <form
          className="grid gap-4"
          onSubmit={(e) => { e.preventDefault(); save.mutate(undefined) }}
        >
          <DialogHeader>
            <DialogTitle>{isNew ? 'Add Hospital / Clinic' : 'Edit Facility'}</DialogTitle>
            <DialogDescription>Registered facilities are used for automatic crash &amp; SOS calls and SMS.</DialogDescription>
          </DialogHeader>
          <Field label="Facility Name">
            <Input value={name} onChange={(e) => setName(e.target.value)} required placeholder="Tikur Anbessa Hospital" />
          </Field>
          <div className="grid grid-cols-2 gap-3">
            <Field label="Type">
              <Select value={ftype} onValueChange={(v) => setFtype(v as 'hospital' | 'clinic' | 'police')}>
                <SelectTrigger className="w-full"><SelectValue /></SelectTrigger>
                <SelectContent>
                  {TYPES.map(([k, l]) => <SelectItem key={k} value={k}>{l}</SelectItem>)}
                </SelectContent>
              </Select>
            </Field>
            <Field label="Phone Number">
              <Input value={phone} onChange={(e) => setPhone(e.target.value)} required placeholder="+251115511211" />
            </Field>
          </div>
          <div className="grid grid-cols-2 gap-3">
            <Field label="Latitude">
              <Input value={lat} onChange={(e) => setLat(e.target.value)} required type="number" step="any" />
            </Field>
            <Field label="Longitude">
              <Input value={lng} onChange={(e) => setLng(e.target.value)} required type="number" step="any" />
            </Field>
          </div>
          <Field label="Address">
            <Input value={address} onChange={(e) => setAddress(e.target.value)} placeholder="Addis Ababa" />
          </Field>
          <DialogFooter>
            <Button type="button" variant="outline" onClick={onClose}>Cancel</Button>
            <Button type="submit" disabled={save.isPending}>{save.isPending ? 'Saving…' : 'Save'}</Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  )
}
