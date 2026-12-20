import { lazy, Suspense } from 'react'
import { Navigate, Route, Routes } from 'react-router-dom'
import { Loader2 } from 'lucide-react'

import { AppShell } from '@/components/layout/app-shell'
import { useAuth } from '@/lib/auth'
import { LandingPage } from '@/pages/landing'
import { LoginPage } from '@/pages/login'
import { ResetPasswordPage } from '@/pages/reset-password'

const page = <K extends string>(load: () => Promise<Record<K, React.ComponentType>>, name: K) =>
  lazy(() => load().then((m) => ({ default: m[name] })))

const DashboardPage = page(() => import('@/pages/dashboard'), 'DashboardPage')
const VehiclesPage = page(() => import('@/pages/vehicles'), 'VehiclesPage')
const DevicesPage = page(() => import('@/pages/devices'), 'DevicesPage')
const GeofencesPage = page(() => import('@/pages/geofences'), 'GeofencesPage')
const IncidentsPage = page(() => import('@/pages/incidents'), 'IncidentsPage')
const PostCrashLogsPage = page(() => import('@/pages/post-crash-logs'), 'PostCrashLogsPage')
const HospitalsPage = page(() => import('@/pages/hospitals'), 'HospitalsPage')
const CommandsPage = page(() => import('@/pages/commands'), 'CommandsPage')
const AiPage = page(() => import('@/pages/ai'), 'AiPage')
const UsersPage = page(() => import('@/pages/users'), 'UsersPage')
const AuditPage = page(() => import('@/pages/audit'), 'AuditPage')

function Spinner({ text }: { text: string }) {
  return (
    <div className="text-muted-foreground flex min-h-[50svh] items-center justify-center gap-2">
      <Loader2 className="size-5 animate-spin" /> {text}
    </div>
  )
}

export function App() {
  const { user, loading, can } = useAuth()

  if (loading) return <Spinner text="Loading console…" />

  if (!user)
    return (
      <Routes>
        <Route path="/" element={<LandingPage />} />
        <Route path="/login" element={<LoginPage />} />
        <Route path="/reset-password" element={<ResetPasswordPage />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    )

  return (
    <Suspense fallback={<Spinner text="Loading…" />}>
      <Routes>
        <Route element={<AppShell />}>
          <Route index element={<DashboardPage />} />
          <Route path="vehicles" element={<VehiclesPage />} />
          <Route path="devices" element={<DevicesPage />} />
          <Route path="geofences" element={<GeofencesPage />} />
          <Route path="incidents" element={<IncidentsPage />} />
          <Route path="post-crash-logs" element={<PostCrashLogsPage />} />
          <Route path="hospitals" element={<HospitalsPage />} />
          <Route path="commands" element={<CommandsPage />} />
          <Route path="ai" element={<AiPage />} />
          {can('admin') && <Route path="users" element={<UsersPage />} />}
          <Route path="audit" element={<AuditPage />} />
          <Route path="*" element={<Navigate to="/" replace />} />
        </Route>
      </Routes>
    </Suspense>
  )
}
