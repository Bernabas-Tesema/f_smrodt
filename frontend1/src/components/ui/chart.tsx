import * as React from 'react'
import * as RechartsPrimitive from 'recharts'

import { cn } from '@/lib/utils'

/** shadcn/ui chart container: sets `--color-<key>` vars from the config. */
export type ChartConfig = Record<string, { label?: React.ReactNode; color?: string }>

function ChartContainer({
  config,
  className,
  children,
  ...props
}: React.ComponentProps<'div'> & {
  config: ChartConfig
  children: React.ComponentProps<typeof RechartsPrimitive.ResponsiveContainer>['children']
}) {
  const style = Object.fromEntries(
    Object.entries(config)
      .filter(([, v]) => v.color)
      .map(([k, v]) => [`--color-${k}`, v.color]),
  ) as React.CSSProperties
  return (
    <div
      data-slot="chart"
      style={style}
      className={cn(
        "[&_.recharts-cartesian-axis-tick_text]:fill-muted-foreground [&_.recharts-cartesian-grid_line[stroke='#ccc']]:stroke-border/50 [&_.recharts-curve.recharts-tooltip-cursor]:stroke-border [&_.recharts-rectangle.recharts-tooltip-cursor]:fill-muted flex aspect-video justify-center text-xs [&_.recharts-layer]:outline-hidden [&_.recharts-surface]:outline-hidden",
        className,
      )}
      {...props}
    >
      <RechartsPrimitive.ResponsiveContainer>{children}</RechartsPrimitive.ResponsiveContainer>
    </div>
  )
}

const ChartTooltip = RechartsPrimitive.Tooltip

type TooltipPayload = { name?: string; value?: number | string; color?: string; dataKey?: string | number }

function ChartTooltipContent({
  active,
  payload,
  label,
  config,
}: {
  active?: boolean
  payload?: TooltipPayload[]
  label?: React.ReactNode
  config?: ChartConfig
}) {
  if (!active || !payload?.length) return null
  return (
    <div className="border-border/50 bg-background grid min-w-[8rem] gap-1.5 rounded-lg border px-2.5 py-1.5 text-xs shadow-xl">
      {label != null && <div className="font-medium">{label}</div>}
      {payload.map((p, i) => (
        <div key={i} className="flex items-center gap-2">
          <span className="size-2.5 shrink-0 rounded-[2px]" style={{ background: p.color }} />
          <span className="text-muted-foreground">{config?.[String(p.dataKey)]?.label ?? p.name}</span>
          <span className="ml-auto font-mono font-medium tabular-nums">{p.value}</span>
        </div>
      ))}
    </div>
  )
}

export { ChartContainer, ChartTooltip, ChartTooltipContent }
