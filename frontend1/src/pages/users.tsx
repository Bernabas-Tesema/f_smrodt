import { useState } from 'react'
import { MoreHorizontal, Pencil, Plus, Trash2 } from 'lucide-react'

import { Field, FilterSelect, PageHeader, Pager, SearchInput, TableCard, TableState } from '@/components/page'
import { Badge } from '@/components/ui/badge'
import { Button } from '@/components/ui/button'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import {
  DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuSeparator, DropdownMenuTrigger,
} from '@/components/ui/dropdown-menu'
import { Input } from '@/components/ui/input'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { Switch } from '@/components/ui/switch'
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table'
import { useDebounce } from '@/hooks/use-debounce'
import { api } from '@/lib/api'
import { useAuth } from '@/lib/auth'
import { useAction, useList } from '@/lib/queries'
import { ROLES, type AdminUser, type Role } from '@/lib/types'
import { timeAgo } from '@/lib/utils'

const ROLE_FILTER = [['staff', 'All staff'], ...ROLES] as const
const ROLE_HELP: Record<Role, string> = {
  super_admin: 'Everything, including users and device keys',
  admin: 'Everything, including users and device keys',
  operations: 'Change data and send commands',
  support: 'Read-only console access',
  viewer: 'Read-only console access',
  owner: 'Mobile app only; sees their own vehicle',
}

export function UsersPage() {
  const { user: me } = useAuth()
  const [search, setSearch] = useState('')
  const [role, setRole] = useState('all')
  const [page, setPage] = useState(1)
  const q = useDebounce(search)
  const list = useList<AdminUser>('/admin/users/', { search: q, role, page }, false)
  const [edit, setEdit] = useState<AdminUser | 'new' | null>(null)
  const remove = useAction((u: AdminUser) => api(`/admin/users/${u.id}/`, { method: 'DELETE' }), {
    success: 'User deleted', invalidate: ['/admin/users/'],
  })
  const rows = list.data?.results ?? []
  const roleName = (r: Role) => ROLES.find(([v]) => v === r)?.[1] ?? r

  return (
    <>
      <PageHeader
        title="Users & roles"
        description="Console staff and the vehicle owners using the mobile app."
        actions={<Button onClick={() => setEdit('new')}><Plus /> Add user</Button>}
      />
      <TableCard
        toolbar={
          <>
            <SearchInput value={search} onChange={(v) => { setSearch(v); setPage(1) }} placeholder="Name, email, phone…" />
            <FilterSelect value={role} onChange={(v) => { setRole(v); setPage(1) }} options={ROLE_FILTER} placeholder="Everyone" />
          </>
        }
      >
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead className="pl-4">User</TableHead>
              <TableHead>Role</TableHead>
              <TableHead>Phone</TableHead>
              <TableHead>Vehicles</TableHead>
              <TableHead>Last login</TableHead>
              <TableHead>Status</TableHead>
              <TableHead className="w-10" />
            </TableRow>
          </TableHeader>
          <TableBody>
            <TableState cols={7} loading={list.isLoading} error={list.error} empty={!rows.length} onRetry={() => list.refetch()} />
            {rows.map((u) => (
              <TableRow key={u.id}>
                <TableCell className="pl-4">
                  <div className="font-medium">{u.full_name || '—'}</div>
                  <div className="text-muted-foreground text-xs">{u.email}</div>
                </TableCell>
                <TableCell><Badge variant={u.role === 'owner' ? 'secondary' : 'outline'}>{roleName(u.role)}</Badge></TableCell>
                <TableCell>{u.phone || '—'}</TableCell>
                <TableCell className="tabular-nums">{u.vehicle_count}</TableCell>
                <TableCell className="text-muted-foreground">{timeAgo(u.last_login)}</TableCell>
                <TableCell><Badge variant={u.is_active ? 'success' : 'muted'}>{u.is_active ? 'Active' : 'Disabled'}</Badge></TableCell>
                <TableCell>
                  <DropdownMenu>
                    <DropdownMenuTrigger asChild>
                      <Button variant="ghost" size="icon" aria-label="Actions"><MoreHorizontal /></Button>
                    </DropdownMenuTrigger>
                    <DropdownMenuContent align="end">
                      <DropdownMenuItem onSelect={() => setEdit(u)}><Pencil /> Edit</DropdownMenuItem>
                      {u.id !== me?.id && (
                        <>
                          <DropdownMenuSeparator />
                          <DropdownMenuItem variant="destructive" onSelect={() => confirm(`Delete ${u.email}?`) && remove.mutate(u)}>
                            <Trash2 /> Delete
                          </DropdownMenuItem>
                        </>
                      )}
                    </DropdownMenuContent>
                  </DropdownMenu>
                </TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
        <Pager page={page} count={list.data?.count ?? 0} onPage={setPage} />
      </TableCard>
      <UserDialog user={edit} onClose={() => setEdit(null)} />
    </>
  )
}

const EMPTY = { email: '', full_name: '', phone: '', role: 'viewer' as Role, department: '', password: '', is_active: true }

function UserDialog({ user, onClose }: { user: AdminUser | 'new' | null; onClose: () => void }) {
  const isNew = user === 'new'
  const [form, setForm] = useState(EMPTY)
  const [loadedFor, setLoadedFor] = useState<AdminUser | 'new' | null>(null)
  if (user !== loadedFor) {
    setLoadedFor(user)
    setForm(user && user !== 'new'
      ? { email: user.email, full_name: user.full_name, phone: user.phone, role: user.role,
          department: user.department, password: '', is_active: user.is_active }
      : EMPTY)
  }
  const set = (k: 'email' | 'full_name' | 'phone' | 'department' | 'password') =>
    (e: React.ChangeEvent<HTMLInputElement>) => setForm({ ...form, [k]: e.target.value })
  const save = useAction(
    () => {
      const body: Record<string, unknown> = { ...form }
      if (!form.password) delete body.password
      return isNew
        ? api('/admin/users/', { body })
        : api(`/admin/users/${(user as AdminUser).id}/`, { method: 'PATCH', body })
    },
    { success: isNew ? 'User created' : 'User updated', invalidate: ['/admin/users/'], onSuccess: onClose },
  )
  return (
    <Dialog open={!!user} onOpenChange={(o) => !o && onClose()}>
      <DialogContent>
        <form onSubmit={(e) => { e.preventDefault(); save.mutate(undefined) }} className="grid gap-4">
          <DialogHeader>
            <DialogTitle>{isNew ? 'Add user' : 'Edit user'}</DialogTitle>
            <DialogDescription>{ROLE_HELP[form.role]}</DialogDescription>
          </DialogHeader>
          <div className="grid gap-3 sm:grid-cols-2">
            <Field label="Full name"><Input value={form.full_name} onChange={set('full_name')} required /></Field>
            <Field label="Email"><Input type="email" value={form.email} onChange={set('email')} required /></Field>
            <Field label="Phone"><Input value={form.phone} onChange={set('phone')} /></Field>
            <Field label="Department"><Input value={form.department} onChange={set('department')} /></Field>
            <Field label="Role">
              <Select value={form.role} onValueChange={(r) => setForm({ ...form, role: r as Role })}>
                <SelectTrigger className="w-full"><SelectValue /></SelectTrigger>
                <SelectContent>{ROLES.map(([v, l]) => <SelectItem key={v} value={v}>{l}</SelectItem>)}</SelectContent>
              </Select>
            </Field>
            <Field label={isNew ? 'Password' : 'New password'} hint={isNew ? '8+ characters' : 'Leave empty to keep'}>
              <Input type="password" value={form.password} onChange={set('password')} required={isNew} minLength={8} autoComplete="new-password" />
            </Field>
          </div>
          <label className="flex items-center gap-2 text-sm">
            <Switch checked={form.is_active} onCheckedChange={(is_active) => setForm({ ...form, is_active })} /> Account active
          </label>
          <DialogFooter>
            <Button type="button" variant="outline" onClick={onClose}>Cancel</Button>
            <Button type="submit" disabled={save.isPending}>{save.isPending ? 'Saving…' : 'Save'}</Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  )
}
