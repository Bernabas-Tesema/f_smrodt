import { useState } from 'react'
import { Link } from 'react-router-dom'
import {
  Activity,
  ArrowRight,
  BrainCircuit,
  Check,
  Cpu,
  LayoutGrid,
  ShieldAlert,
  Sparkles,
  Terminal,
} from 'lucide-react'

const PREVIEW_TABS = ['Fleet', 'Devices', 'Incidents', 'Commands', 'AI risk'] as const

const DEVICES = [
  { id: 'VSCU-0142', fw: 'fw 2.4.1', status: 'Online', color: '#3DDBB8' },
  { id: 'VSCU-0187', fw: 'fw 2.4.1', status: 'Online', color: '#3DDBB8' },
  { id: 'VSCU-0203', fw: 'fw 2.3.9', status: 'Degraded', color: '#F5B544' },
  { id: 'VSCU-0219', fw: 'fw 2.4.0', status: 'Offline', color: '#8C98B3' },
]

export function LandingPage() {
  const [activeTab, setActiveTab] = useState<(typeof PREVIEW_TABS)[number]>('Fleet')

  function handleCardMove(e: React.PointerEvent<HTMLDivElement>) {
    const r = e.currentTarget.getBoundingClientRect()
    e.currentTarget.style.setProperty('--mx', `${e.clientX - r.left}px`)
    e.currentTarget.style.setProperty('--my', `${e.clientY - r.top}px`)
  }

  return (
    <div className="min-h-screen bg-[#0A0F1C] text-[#E8ECF5] selection:bg-[#3DDBB8]/30">
      <style>{`
        .lp-grid {
          background-image: linear-gradient(rgba(255,255,255,.045) 1px, transparent 1px),
                            linear-gradient(90deg, rgba(255,255,255,.045) 1px, transparent 1px);
          background-size: 56px 56px;
          -webkit-mask-image: radial-gradient(ellipse 80% 70% at 50% 30%, #000 30%, transparent 100%);
          mask-image: radial-gradient(ellipse 80% 70% at 50% 30%, #000 30%, transparent 100%);
        }
        .lp-card {
          position: relative;
          border: 1px solid #243049;
          border-radius: 22px;
          background: #111829;
          overflow: hidden;
          transition: transform .25s ease, border-color .25s ease, box-shadow .25s ease;
        }
        .lp-card::after {
          content: "";
          position: absolute;
          inset: 0;
          background: radial-gradient(480px circle at var(--mx, 50%) var(--my, -10%), rgba(61,219,184,.14), transparent 62%);
          opacity: 0;
          transition: opacity .3s ease;
          pointer-events: none;
        }
        .lp-card:hover {
          transform: translateY(-4px);
          border-color: rgba(61,219,184,.45);
          box-shadow: 0 24px 56px rgba(0,0,0,.45);
        }
        .lp-card:hover::after { opacity: 1; }
      `}</style>

      {/* Sticky Glass Navbar */}
      <header className="sticky top-0 z-40 border-b border-[#243049]/70 bg-[#0A0F1C]/80 backdrop-blur-xl">
        <div className="mx-auto flex max-w-6xl items-center justify-between gap-6 px-6 py-4">
          <Link to="/" className="flex items-center gap-3">
            <div className="flex size-10 items-center justify-center rounded-xl bg-gradient-to-br from-[#3DDBB8] to-[#009E4B] text-[#05201A] shadow-lg shadow-[#3DDBB8]/20">
              <ShieldAlert className="size-5" />
            </div>
            <div className="text-base font-bold tracking-tight">
              VSCU100 <span className="font-medium text-[#9AA6C0]">Console</span>
            </div>
          </Link>

          <nav className="hidden items-center gap-8 text-sm font-medium text-[#9AA6C0] md:flex">
            <a href="#features" className="transition hover:text-white">Fleet</a>
            <a href="#features" className="transition hover:text-white">Devices</a>
            <a href="#features" className="transition hover:text-white">Incidents</a>
            <a href="#architecture" className="transition hover:text-white">Sync</a>
            <a href="#ai-risk" className="transition hover:text-white">AI risk</a>
          </nav>

          <div className="flex items-center gap-2.5">
            <Link
              to="/login"
              className="hidden min-h-10 items-center rounded-lg border border-[#243049] px-4 text-sm font-semibold text-[#E8ECF5] transition hover:border-[#3A4A6B] hover:bg-[#161F35] sm:inline-flex"
            >
              Sign in
            </Link>
            <Link
              to="/login"
              className="inline-flex min-h-10 items-center rounded-lg bg-[#3DDBB8] px-4 text-sm font-bold text-[#05201A] transition hover:brightness-110"
            >
              Open console
            </Link>
          </div>
        </div>
      </header>

      {/* Hero (no logo emblem below menu) */}
      <section className="relative overflow-hidden">
        <div className="lp-grid pointer-events-none absolute inset-x-0 top-0 h-[760px]" />
        <div className="pointer-events-none absolute -top-32 left-1/2 h-[420px] w-[820px] -translate-x-1/2 rounded-full bg-[#3DDBB8]/15 blur-[90px]" />

        <div className="relative mx-auto flex max-w-6xl flex-col items-center px-6 pt-20 text-center">
          <div className="inline-flex items-center gap-2.5 rounded-full border border-[#243049] bg-[#111829] px-4 py-1.5 text-xs font-medium text-[#C3CCE0]">
            <span className="size-2 animate-pulse rounded-full bg-[#3DDBB8]" />
            AI-Powered Vehicle Security &amp; Live SOS Dispatch
          </div>

          <h1 className="mt-7 max-w-4xl text-4xl font-bold tracking-tight sm:text-6xl lg:text-[72px] lg:leading-[1.04]">
            Every device. Every incident.{' '}
            <span className="bg-gradient-to-r from-[#3DDBB8] via-[#EFFFFB] to-[#3DDBB8] bg-clip-text text-transparent">
              One calm console.
            </span>
          </h1>

          <p className="mt-6 max-w-2xl text-lg leading-relaxed text-[#A9B4CC]">
            VSCU100 Console unifies live vehicle telemetry, AI diagnostics, biometric start authorization, and instant
            SOS hospital &amp; police dispatch in one real-time workspace.
          </p>

          <div className="mt-7 flex flex-wrap justify-center gap-2.5">
            {[
              ['Biometric Start Lock', '#3DDBB8'],
              ['5 km/h Immobilizer Gate', '#7FB0FF'],
              ['SOS Hospital & Police Map', '#FF8A8A'],
              ['AI Fleet Reports', '#F5B544'],
            ].map(([label, dot]) => (
              <span
                key={label}
                className="inline-flex items-center gap-2 rounded-full border border-[#243049] bg-[#111829]/85 px-3.5 py-1.5 text-xs font-medium text-[#C3CCE0]"
              >
                <span className="size-1.5 rounded-full" style={{ backgroundColor: dot }} />
                {label}
              </span>
            ))}
          </div>

          <div className="mt-8 flex flex-wrap justify-center gap-3.5">
            <Link
              to="/login"
              className="inline-flex min-h-13 items-center gap-2 rounded-xl bg-[#3DDBB8] px-6 text-base font-bold text-[#05201A] shadow-lg shadow-[#3DDBB8]/25 transition hover:-translate-y-0.5 hover:brightness-110"
            >
              Open the console <ArrowRight className="size-4" />
            </Link>
            <a
              href="#features"
              className="inline-flex min-h-13 items-center rounded-xl border border-[#2B3955] px-6 text-base font-semibold text-[#E8ECF5] transition hover:border-[#3A4A6B] hover:bg-[#161F35]"
            >
              Explore capabilities
            </a>
          </div>
        </div>

        {/* Interactive Console Preview */}
        <div className="relative mx-auto mt-16 max-w-6xl px-6">
          <div className="overflow-hidden rounded-2xl border border-[#2B3955] bg-[#0E1527] shadow-[0_40px_90px_rgba(0,0,0,0.55)]">
            <div className="flex items-center gap-2 border-b border-[#1E2942] bg-[#111829] px-4 py-3">
              <span className="size-2.5 rounded-full bg-[#2B3955]" />
              <span className="size-2.5 rounded-full bg-[#2B3955]" />
              <span className="size-2.5 rounded-full bg-[#2B3955]" />
              <span className="ml-3 font-mono text-xs text-[#8C98B3]">
                console / {activeTab.toLowerCase()} overview
              </span>
              <span className="ml-auto inline-flex items-center gap-2 text-xs text-[#8C98B3]">
                <span className="size-2 animate-pulse rounded-full bg-[#3DDBB8]" />
                Interactive preview
              </span>
            </div>

            <div className="flex flex-col md:flex-row">
              <aside className="flex gap-1 border-b border-[#1E2942] p-3 md:w-52 md:flex-col md:border-r md:border-b-0">
                {PREVIEW_TABS.map((tab) => (
                  <button
                    key={tab}
                    type="button"
                    onClick={() => setActiveTab(tab)}
                    className={`flex items-center gap-2.5 rounded-lg px-3 py-2.5 text-left text-sm font-medium transition ${
                      activeTab === tab
                        ? 'bg-[#17223B] text-white'
                        : 'text-[#9AA6C0] hover:bg-[#17223B]/50 hover:text-white'
                    }`}
                  >
                    <span
                      className="size-2 rounded-xs"
                      style={{ backgroundColor: activeTab === tab ? '#3DDBB8' : '#3A4A6B' }}
                    />
                    {tab}
                  </button>
                ))}
              </aside>

              <div className="flex-1 space-y-4 p-5">
                <div className="grid grid-cols-2 gap-3.5 sm:grid-cols-4">
                  <div className="rounded-xl border border-[#1E2942] bg-[#111829] p-4">
                    <div className="text-xs text-[#9AA6C0]">Online devices</div>
                    <div className="mt-1.5 text-2xl font-bold tabular-nums">842</div>
                  </div>
                  <div className="rounded-xl border border-[#1E2942] bg-[#111829] p-4">
                    <div className="text-xs text-[#9AA6C0]">Open incidents</div>
                    <div className="mt-1.5 text-2xl font-bold text-[#F5B544] tabular-nums">7</div>
                  </div>
                  <div className="rounded-xl border border-[#1E2942] bg-[#111829] p-4">
                    <div className="text-xs text-[#9AA6C0]">Queued commands</div>
                    <div className="mt-1.5 text-2xl font-bold tabular-nums">23</div>
                  </div>
                  <div className="rounded-xl border border-[#1E2942] bg-[#111829] p-4">
                    <div className="text-xs text-[#9AA6C0]">Fleet risk</div>
                    <div className="mt-1.5 text-2xl font-bold text-[#3DDBB8]">Low</div>
                  </div>
                </div>

                <div className="grid gap-4 lg:grid-cols-5">
                  <div className="rounded-xl border border-[#1E2942] bg-[#111829] overflow-hidden lg:col-span-3">
                    <div className="border-b border-[#1E2942] px-4 py-3 text-xs font-semibold">
                      Devices · {activeTab}
                    </div>
                    {DEVICES.map((d) => (
                      <div
                        key={d.id}
                        className="flex items-center justify-between border-b border-[#18223A] px-4 py-3 text-xs last:border-b-0"
                      >
                        <span className="font-mono font-medium">{d.id}</span>
                        <span className="text-[#8C98B3]">{d.fw}</span>
                        <span className="inline-flex items-center gap-1.5 font-semibold" style={{ color: d.color }}>
                          <span className="size-1.5 rounded-full" style={{ backgroundColor: d.color }} />
                          {d.status}
                        </span>
                      </div>
                    ))}
                  </div>

                  <div className="rounded-xl border border-[#1E2942] bg-[#111829] overflow-hidden lg:col-span-2">
                    <div className="border-b border-[#1E2942] px-4 py-3 text-xs font-semibold">
                      Active SOS &amp; Incidents
                    </div>
                    <div className="space-y-3 p-4 text-xs">
                      <div className="rounded-lg border border-red-500/30 bg-red-950/30 p-3">
                        <div className="font-bold text-[#FF8A8A]">▲ Critical · SOS Emergency</div>
                        <div className="mt-1 text-[#C3CCE0]">Nearest hospital &amp; police mapped (0.8 km)</div>
                      </div>
                      <div className="rounded-lg border border-amber-500/25 bg-amber-950/20 p-3">
                        <div className="font-bold text-[#F5B544]">■ Moderate · Battery Low</div>
                        <div className="mt-1 text-[#C3CCE0]">AI diagnostics flagged 11.7 V on VSCU-0203</div>
                      </div>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* Capabilities */}
      <section id="features" className="mx-auto max-w-6xl px-6 pt-28">
        <div className="max-w-2xl">
          <div className="text-xs font-semibold tracking-[0.14em] text-[#3DDBB8] uppercase">Capabilities</div>
          <h2 className="mt-3 text-3xl font-bold tracking-tight sm:text-4xl">
            Everything your operations team reaches for, in one place
          </h2>
          <p className="mt-4 text-base leading-relaxed text-[#A9B4CC]">
            Connected workspaces that share live telemetry, AI diagnostics, and emergency dispatch between the owner app
            and admin console.
          </p>
        </div>

        <div className="mt-10 grid gap-5 md:grid-cols-2">
          {[
            {
              icon: LayoutGrid,
              color: '#3DDBB8',
              title: 'Fleet & Live Map',
              desc: 'Track every vehicle in real time, monitor geofences, and pinpoint SOS alerts with nearby hospitals and police stations.',
              chips: ['Live GPS', 'Geofences', 'SOS Map'],
            },
            {
              icon: Cpu,
              color: '#7FB0FF',
              title: 'VSCU-100 Devices',
              desc: 'Inspect hardware health, LTE signal, GNSS satellites, battery voltage, and issue API keys from one timeline.',
              chips: ['Telemetry', 'Hardware Health', 'Keys'],
            },
            {
              icon: ShieldAlert,
              color: '#F5B544',
              title: 'SOS & Incident Response',
              desc: 'Respond directly to incoming SOS emergencies and sync operator updates straight to the vehicle owner’s mobile app.',
              chips: ['SOS Dispatch', 'Voice Alarm', 'History'],
            },
            {
              icon: Terminal,
              color: '#C39BFF',
              title: 'Remote Commands',
              desc: 'Lock doors, sound horn & lights, or immobilize safely below 5 km/h with full role-based audit logging.',
              chips: ['5 km/h Gate', 'Biometric Auth', 'Audit Trail'],
            },
          ].map((item) => {
            const Icon = item.icon
            return (
              <div key={item.title} onPointerMove={handleCardMove} className="lp-card flex flex-col p-6">
                <div className="flex items-center gap-3.5">
                  <div
                    className="flex size-11 items-center justify-center rounded-xl"
                    style={{ backgroundColor: `${item.color}1F`, color: item.color }}
                  >
                    <Icon className="size-5" />
                  </div>
                  <h3 className="text-xl font-bold tracking-tight">{item.title}</h3>
                </div>
                <p className="mt-3.5 text-sm leading-relaxed text-[#A9B4CC]">{item.desc}</p>
                <div className="mt-4 flex flex-wrap gap-2">
                  {item.chips.map((c) => (
                    <span
                      key={c}
                      className="rounded-full border border-[#2B3955] bg-[#0E1527] px-3 py-1 text-xs font-medium text-[#B9C3DA]"
                    >
                      {c}
                    </span>
                  ))}
                </div>
                <Link
                  to="/login"
                  className="mt-5 inline-flex items-center gap-2 text-sm font-semibold text-[#3DDBB8] hover:text-white"
                >
                  Open in console <ArrowRight className="size-4" />
                </Link>
              </div>
            )
          })}
        </div>
      </section>

      {/* Real-Time Architecture */}
      <section id="architecture" className="mx-auto max-w-6xl px-6 pt-24">
        <div className="rounded-3xl border border-[#243049] bg-gradient-to-br from-[#0E1527] to-[#111829] p-8 sm:p-10">
          <div className="flex flex-wrap items-center justify-between gap-4">
            <div>
              <div className="text-xs font-semibold tracking-[0.14em] text-[#3DDBB8] uppercase">
                Real-Time Architecture
              </div>
              <h2 className="mt-2 text-2xl font-bold tracking-tight sm:text-3xl">
                Live synchronization across vehicle, cloud, and operators
              </h2>
            </div>
            <span className="rounded-full border border-[#2B3955] bg-[#0E1527] px-3.5 py-1 text-xs font-medium text-[#B9C3DA]">
              End-to-End Encrypted JWT
            </span>
          </div>

          <div className="mt-8 grid gap-4 md:grid-cols-3">
            <div onPointerMove={handleCardMove} className="lp-card p-5">
              <div className="font-mono text-xs text-[#3DDBB8]">EDGE HARDWARE</div>
              <div className="mt-1.5 text-lg font-bold">VSCU-100 Unit</div>
              <p className="mt-1.5 text-sm text-[#9AA6C0]">
                GPS, IMU crash sensor, battery voltage, engine temp &amp; remote relay.
              </p>
            </div>
            <div onPointerMove={handleCardMove} className="lp-card p-5">
              <div className="font-mono text-xs text-[#7FB0FF]">CORE API &amp; AI</div>
              <div className="mt-1.5 text-lg font-bold">SMROD Engine</div>
              <p className="mt-1.5 text-sm text-[#9AA6C0]">
                AI vehicle diagnostics, risk scoring, fleet reports &amp; nearby hospital lookup.
              </p>
            </div>
            <div onPointerMove={handleCardMove} className="lp-card p-5">
              <div className="font-mono text-xs text-[#FF8A8A]">APPS &amp; CONSOLE</div>
              <div className="mt-1.5 text-lg font-bold">Owner + Admin</div>
              <p className="mt-1.5 text-sm text-[#9AA6C0]">
                Biometric unlock, SOS dispatch map, and instant operator response.
              </p>
            </div>
          </div>
        </div>
      </section>

      {/* AI Risk & Diagnostics */}
      <section id="ai-risk" className="mx-auto max-w-6xl px-6 pt-24">
        <div className="grid items-center gap-10 rounded-3xl border border-[#243049] bg-[#0E1527] p-8 sm:p-12 lg:grid-cols-2">
          <div>
            <div className="inline-flex items-center gap-2 text-xs font-semibold tracking-[0.14em] text-[#3DDBB8] uppercase">
              <Sparkles className="size-4" /> AI Risk &amp; Diagnostics
            </div>
            <h2 className="mt-3 text-3xl font-bold tracking-tight sm:text-4xl">
              Spot trouble before it becomes an incident
            </h2>
            <p className="mt-4 text-base leading-relaxed text-[#A9B4CC]">
              Generate executive fleet reports, diagnose mechanical or electrical vehicle faults, and guide owners by
              name with nearest hospital and police recommendations.
            </p>
            <ul className="mt-6 space-y-3 text-sm text-[#D5DCEC]">
              {[
                'Executive AI fleet summaries & one-click copyable reports',
                'Real-time battery, engine temp, fuel & VSCU-100 fault diagnosis',
                'Owner-addressed incident guidance with nearby emergency responders',
              ].map((line) => (
                <li key={line} className="flex items-start gap-2.5">
                  <Check className="mt-0.5 size-4 shrink-0 text-[#3DDBB8]" />
                  <span>{line}</span>
                </li>
              ))}
            </ul>
          </div>

          <div className="space-y-4 rounded-2xl border border-[#243049] bg-[#111829] p-6">
            <div className="flex items-center justify-between text-sm font-semibold">
              <span className="inline-flex items-center gap-2">
                <BrainCircuit className="size-4 text-[#3DDBB8]" /> AI Fleet Monitor
              </span>
              <span className="inline-flex items-center gap-1.5 text-xs text-[#8C98B3]">
                <Activity className="size-3.5 text-[#3DDBB8]" /> Live scoring
              </span>
            </div>
            {[
              ['VSCU-0203', 'High · 82', '82%', '#FF8A8A'],
              ['VSCU-0158', 'Medium · 57', '57%', '#F5B544'],
              ['VSCU-0142', 'Low · 18', '18%', '#3DDBB8'],
            ].map(([serial, label, width, color]) => (
              <div key={serial}>
                <div className="mb-1.5 flex justify-between text-xs">
                  <span className="font-mono">{serial}</span>
                  <span className="font-bold" style={{ color }}>{label}</span>
                </div>
                <div className="h-2 overflow-hidden rounded-full bg-[#1E2942]">
                  <div className="h-full rounded-full" style={{ width, backgroundColor: color }} />
                </div>
              </div>
            ))}
            <div className="rounded-xl bg-[#17223B] p-3.5 text-xs leading-relaxed text-[#C3CCE0]">
              AI Report: 1 critical battery discharge flagged on VSCU-0203. Nearest service &amp; responder routes ready.
            </div>
          </div>
        </div>
      </section>

      {/* CTA */}
      <section className="mx-auto max-w-6xl px-6 pt-24">
        <div className="rounded-3xl bg-[#3DDBB8] px-8 py-16 text-center text-[#05201A]">
          <h2 className="mx-auto max-w-2xl text-3xl font-bold tracking-tight sm:text-5xl">
            Ready to run your fleet with confidence?
          </h2>
          <p className="mx-auto mt-4 max-w-lg text-base text-[#0B3A30]">
            Sign in to the console and see your fleet, incidents, AI reports, and SOS dispatch in one place.
          </p>
          <div className="mt-8 flex flex-wrap justify-center gap-3.5">
            <Link
              to="/login"
              className="inline-flex min-h-12 items-center rounded-xl bg-[#0A0F1C] px-7 text-sm font-bold text-white transition hover:brightness-125"
            >
              Open console
            </Link>
            <Link
              to="/login"
              className="inline-flex min-h-12 items-center rounded-xl border-2 border-[#05201A] px-7 text-sm font-bold text-[#05201A] transition hover:bg-[#05201A]/10"
            >
              Sign in
            </Link>
          </div>
        </div>
      </section>

      {/* Footer */}
      <footer className="mx-auto max-w-6xl px-6 pt-16 pb-12">
        <div className="flex flex-wrap items-center justify-between gap-4 border-t border-[#1E2942] pt-7 text-sm text-[#8C98B3]">
          <div className="flex items-center gap-2.5 font-bold text-white">
            <ShieldAlert className="size-4 text-[#3DDBB8]" />
            VSCU100 Console
          </div>
          <div className="flex gap-6">
            <a href="#features" className="hover:text-white">Capabilities</a>
            <a href="#architecture" className="hover:text-white">Sync</a>
            <a href="#ai-risk" className="hover:text-white">AI risk</a>
          </div>
          <div>© 2026 VSCU100. All rights reserved.</div>
        </div>
      </footer>
    </div>
  )
}
