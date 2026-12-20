import { Suspense, useState } from 'react'
import { NavLink, Outlet, useLocation } from 'react-router-dom'
import {
  Activity, BrainCircuit, Building2, Cpu, FileSpreadsheet, KeyRound, LayoutDashboard, LogOut, Menu, Moon, Radar, ScrollText,
  ShieldAlert, Sun, Terminal, Users, CarFront,
} from 'lucide-react'
import type { LucideIcon } from 'lucide-react'

import { ChangePasswordDialog } from '@/components/change-password-dialog'
import { Avatar, AvatarFallback } from '@/components/ui/avatar'
import { Badge } from '@/components/ui/badge'
import { Button } from '@/components/ui/button'
import {
  DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuLabel, DropdownMenuSeparator,
  DropdownMenuTrigger,
} from '@/components/ui/dropdown-menu'
import { Sheet, SheetContent, SheetTitle } from '@/components/ui/sheet'
import { useTheme } from '@/hooks/use-theme'
import { useAuth } from '@/lib/auth'
import { cn, label } from '@/lib/utils'

type Item = { to: string; label: string; icon: LucideIcon; admin?: boolean }

const NAV: { group: string; items: Item[] }[] = [
  { group: 'Overview', items: [{ to: '/', label: 'Dashboard', icon: LayoutDashboard }] },
  {
    group: 'Fleet',
    items: [
      { to: '/vehicles', label: 'Vehicles', icon: CarFront },
      { to: '/devices', label: 'VSCU-100 devices', icon: Cpu },
      { to: '/geofences', label: 'Geofences', icon: Radar },
    ],
  },
  {
    group: 'Security',
    items: [
      { to: '/incidents', label: 'Incidents', icon: ShieldAlert },
      { to: '/post-crash-logs', label: 'Post-crash logs', icon: FileSpreadsheet },
      { to: '/hospitals', label: 'Hospitals & clinics', icon: Building2 },
      { to: '/commands', label: 'Remote commands', icon: Terminal },
      { to: '/ai', label: 'AI insights', icon: BrainCircuit },
    ],
  },
  {
    group: 'Administration',
    items: [
      { to: '/users', label: 'Users & roles', icon: Users, admin: true },
      { to: '/audit', label: 'Audit log', icon: ScrollText },
    ],
  },
]

function Brand() {
  return (
    <div className="flex items-center gap-3 px-4 py-5">
      <img src="/logo.png" alt="" className="size-9 rounded-full object-cover" />
      <div className="leading-tight">
        <div className="font-bold tracking-wide italic">VSCU100</div>
        <div className="text-sidebar-muted text-xs">Vehicle Security Console</div>
      </div>
    </div>
  )
}

function Nav({ onNavigate }: { onNavigate?: () => void }) {
  const { can } = useAuth()
  return (
    <nav className="flex flex-1 flex-col gap-5 overflow-y-auto px-3 pb-4">
      {NAV.map((g) => {
        const items = g.items.filter((i) => !i.admin || can('admin'))
        if (!items.length) return null
        return (
          <div key={g.group}>
            <div className="text-sidebar-muted px-3 pb-1.5 text-[11px] font-semibold tracking-wider uppercase">
              {g.group}
            </div>
            <div className="grid gap-0.5">
              {items.map((i) => (
                <NavLink
                  key={i.to}
                  to={i.to}
                  end={i.to === '/'}
                  onClick={onNavigate}
                  className={({ isActive }) =>
                    cn(
                      'flex items-center gap-3 rounded-md px-3 py-2 text-sm transition-colors',
                      isActive
                        ? 'bg-sidebar-accent text-white shadow-[inset_3px_0_0_var(--primary)]'
                        : 'text-sidebar-foreground/80 hover:bg-sidebar-accent/60 hover:text-white',
                    )
                  }
                >
                  <i.icon className="size-4" />
                  {i.label}
                </NavLink>
              ))}
            </div>
          </div>
        )
      })}
    </nav>
  )
}

function LiveIndicator() {
  return (
    <div className="text-sidebar-muted border-sidebar-border mx-3 mb-3 flex items-center gap-2 rounded-md border px-3 py-2 text-xs">
      <Activity className="text-primary size-3.5" />
      Live · refreshes every 10 s
    </div>
  )
}

export function AppShell() {
  const { user, logout } = useAuth()
  const { theme, setTheme } = useTheme()
  const [open, setOpen] = useState(false)
  const [pwOpen, setPwOpen] = useState(false)
  const loc = useLocation()
  const current = NAV.flatMap((g) => g.items).find((i) =>
    i.to === '/' ? loc.pathname === '/' : loc.pathname.startsWith(i.to),
  )
  const initials = (user?.full_name || user?.email || '?')
    .split(/\s+/)
    .map((s) => s[0])
    .slice(0, 2)
    .join('')
    .toUpperCase()

  return (
    <div className="flex min-h-svh">
      <aside className="bg-sidebar text-sidebar-foreground sticky top-0 hidden h-svh w-64 shrink-0 flex-col lg:flex">
        <Brand />
        <Nav />
        <LiveIndicator />
      </aside>

      <Sheet open={open} onOpenChange={setOpen}>
        <SheetContent side="left" className="bg-sidebar text-sidebar-foreground border-sidebar-border w-72 gap-0 p-0">
          <SheetTitle className="sr-only">Navigation</SheetTitle>
          <Brand />
          <Nav onNavigate={() => setOpen(false)} />
        </SheetContent>
      </Sheet>

      <div className="flex min-w-0 flex-1 flex-col">
        <header className="bg-background/80 sticky top-0 z-40 flex h-14 items-center gap-3 border-b px-4 backdrop-blur lg:px-6">
          <Button variant="ghost" size="icon" className="lg:hidden" onClick={() => setOpen(true)} aria-label="Open menu">
            <Menu />
          </Button>
          <div className="text-muted-foreground truncate text-sm">
            VSCU100 <span className="mx-1">/</span>
            <span className="text-foreground font-medium">{current?.label ?? 'Console'}</span>
          </div>
          <div className="ml-auto flex items-center gap-2">
            <Button
              variant="ghost"
              size="icon"
              aria-label="Toggle theme"
              onClick={() => setTheme(theme === 'dark' ? 'light' : 'dark')}
            >
              {theme === 'dark' ? <Sun /> : <Moon />}
            </Button>
            <DropdownMenu>
              <DropdownMenuTrigger asChild>
                <Button variant="ghost" className="h-9 gap-2 px-2">
                  <Avatar className="size-7">
                    <AvatarFallback className="bg-primary text-primary-foreground text-xs">{initials}</AvatarFallback>
                  </Avatar>
                  <span className="hidden text-sm sm:inline">{user?.full_name || user?.email}</span>
                </Button>
              </DropdownMenuTrigger>
              <DropdownMenuContent align="end" className="w-60">
                <DropdownMenuLabel>
                  <div className="truncate">{user?.email}</div>
                  <Badge variant="secondary" className="mt-1">{label(user?.role)}</Badge>
                </DropdownMenuLabel>
                <DropdownMenuSeparator />
                <DropdownMenuItem onSelect={() => setPwOpen(true)}>
                  <KeyRound /> Change password
                </DropdownMenuItem>
                <DropdownMenuItem variant="destructive" onSelect={() => logout()}>
                  <LogOut /> Log out
                </DropdownMenuItem>
              </DropdownMenuContent>
            </DropdownMenu>
          </div>
        </header>
        <main className="mx-auto w-full max-w-7xl flex-1 space-y-6 p-4 lg:p-6">
          <Suspense fallback={<div className="text-muted-foreground py-20 text-center text-sm">Loading…</div>}>
            <Outlet />
          </Suspense>
        </main>
      </div>
      <ChangePasswordDialog open={pwOpen} onOpenChange={setPwOpen} />
    </div>
  )
}
