import { useEffect } from 'react'
import { Circle, CircleMarker, MapContainer, Popup, TileLayer, useMap } from 'react-leaflet'
import type { LatLngBoundsExpression, LatLngExpression } from 'leaflet'

export interface MapPoint {
  id: string
  lat: number
  lng: number
  title: string
  subtitle?: string
  tone?: 'normal' | 'warning' | 'critical' | 'hospital' | 'police'
}

export interface MapCircle {
  id: string
  lat: number
  lng: number
  radius: number
  title: string
  active?: boolean
}

const TONE = {
  normal: '#16a34a',
  warning: '#d97706',
  critical: '#dc2626',
  hospital: '#e11d48',
  police: '#2563eb',
}

function Fit({ points, circles }: { points: MapPoint[]; circles: MapCircle[] }) {
  const map = useMap()
  const key = [...points.map((p) => p.id), ...circles.map((c) => c.id)].join(',')
  useEffect(() => {
    const all: [number, number][] = [
      ...points.map((p) => [p.lat, p.lng] as [number, number]),
      ...circles.map((c) => [c.lat, c.lng] as [number, number]),
    ]
    if (all.length === 1) map.setView(all[0], 14)
    else if (all.length > 1) map.fitBounds(all as LatLngBoundsExpression, { padding: [40, 40], maxZoom: 15 })
    // Refit only when the set of things on the map changes, not on every move.
  }, [key, map])
  return null
}

export function FleetMap({ points = [], circles = [], className = 'h-80' }: {
  points?: MapPoint[]
  circles?: MapCircle[]
  className?: string
}) {
  const center: LatLngExpression = points[0] ? [points[0].lat, points[0].lng] : [9.03, 38.74]
  return (
    <div className={`overflow-hidden rounded-lg border ${className}`}>
      <MapContainer center={center} zoom={12} scrollWheelZoom className="size-full">
        <TileLayer
          attribution='&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors'
          url="https://tile.openstreetmap.org/{z}/{x}/{y}.png"
        />
        {circles.map((c) => (
          <Circle
            key={c.id}
            center={[c.lat, c.lng]}
            radius={c.radius}
            pathOptions={{ color: c.active === false ? '#71717a' : '#0d9488', weight: 1.5, fillOpacity: 0.08 }}
          >
            <Popup>{c.title}</Popup>
          </Circle>
        ))}
        {points.map((p) => (
          <CircleMarker
            key={p.id}
            center={[p.lat, p.lng]}
            radius={8}
            pathOptions={{ color: '#fff', weight: 2, fillColor: TONE[p.tone ?? 'normal'], fillOpacity: 1 }}
          >
            <Popup>
              <div className="font-medium">{p.title}</div>
              {p.subtitle && <div className="text-xs">{p.subtitle}</div>}
            </Popup>
          </CircleMarker>
        ))}
        <Fit points={points} circles={circles} />
      </MapContainer>
    </div>
  )
}
