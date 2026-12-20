"""Pure-Python PDF generator for Post-Crash Logs (zero external dependencies)."""
from __future__ import annotations

import textwrap
from typing import Iterable


def _pdf_escape(text: str) -> str:
    safe = text.encode('latin-1', 'replace').decode('latin-1')
    return safe.replace('\\', '\\\\').replace('(', '\\(').replace(')', '\\)')


def _build_pdf_bytes(pages_lines: list[list[tuple[str, int, bool]]]) -> bytes:
    """Renders structured text lines into a valid multi-page PDF 1.4 document."""
    objects: list[bytes] = []

    def add_obj(body: bytes) -> int:
        objects.append(body)
        return len(objects)

    font_regular_id = add_obj(b'<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>')
    font_bold_id = add_obj(b'<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>')

    page_ids: list[int] = []
    pages_placeholder_id = add_obj(b'')  # filled after pages are created

    for lines in pages_lines:
        stream_parts = [b'BT']
        y = 760
        for text, size, bold in lines:
            if y < 50:
                break
            font_ref = b'/F2' if bold else b'/F1'
            escaped = _pdf_escape(text).encode('latin-1')
            stream_parts.append(
                font_ref + f' {size} Tf 1 0 0 1 48 {y} Tm ('.encode('ascii') + escaped + b') Tj'
            )
            y -= max(14, size + 6)
        stream_parts.append(b'ET')
        content = b'\n'.join(stream_parts)
        content_id = add_obj(
            f'<< /Length {len(content)} >>\nstream\n'.encode('ascii') + content + b'\nendstream'
        )
        page_id = add_obj(
            f'<< /Type /Page /Parent {pages_placeholder_id} 0 R '
            f'/MediaBox [0 0 612 792] '
            f'/Resources << /Font << /F1 {font_regular_id} 0 R /F2 {font_bold_id} 0 R >> >> '
            f'/Contents {content_id} 0 R >>'.encode('ascii')
        )
        page_ids.append(page_id)

    kids = ' '.join(f'{pid} 0 R' for pid in page_ids)
    objects[pages_placeholder_id - 1] = (
        f'<< /Type /Pages /Kids [{kids}] /Count {len(page_ids)} >>'.encode('ascii')
    )
    catalog_id = add_obj(f'<< /Type /Catalog /Pages {pages_placeholder_id} 0 R >>'.encode('ascii'))

    out = bytearray(b'%PDF-1.4\n')
    offsets = [0]
    for idx, obj in enumerate(objects, start=1):
        offsets.append(len(out))
        out.extend(f'{idx} 0 obj\n'.encode('ascii'))
        out.extend(obj)
        out.extend(b'\nendobj\n')

    xref_pos = len(out)
    out.extend(f'xref\n0 {len(objects) + 1}\n'.encode('ascii'))
    out.extend(b'0000000000 65535 f \n')
    for off in offsets[1:]:
        out.extend(f'{off:010d} 00000 n \n'.encode('ascii'))
    out.extend(
        f'trailer\n<< /Size {len(objects) + 1} /Root {catalog_id} 0 R >>\n'
        f'startxref\n{xref_pos}\n%%EOF\n'.encode('ascii')
    )
    return bytes(out)


def render_post_crash_pdf(logs: Iterable, title: str = 'SMROD VSCU-100 Post-Crash Report') -> bytes:
    pages: list[list[tuple[str, int, bool]]] = []
    current: list[tuple[str, int, bool]] = [
        (title, 16, True),
        ('Official Vehicle Crash & Emergency Dispatch Registry', 10, False),
        ('-' * 88, 9, False),
    ]

    for idx, log in enumerate(logs, start=1):
        if len(current) > 34:
            pages.append(current)
            current = [(f'{title} (cont.)', 13, True), ('-' * 88, 9, False)]

        coords = (
            f'{log.latitude:.5f}, {log.longitude:.5f}'
            if log.latitude is not None and log.longitude is not None
            else 'N/A'
        )
        hosp = log.nearest_hospital_name or 'None matched'
        if log.nearest_hospital_phone:
            hosp += f' (Tel: {log.nearest_hospital_phone})'
        if log.hospital_distance_km is not None:
            hosp += f' - {log.hospital_distance_km} km'

        block = [
            (f'#{idx}  Vehicle: {log.vehicle_plate}  |  Type: {log.event_type}  |  Severity: {log.severity.upper()}', 11, True),
            (f'Occurred: {log.occurred_at:%Y-%m-%d %H:%M:%S UTC}   |   Device: {log.device_serial or "N/A"}', 9, False),
            (f'Owner: {log.owner_name or "N/A"}   |   Owner Phone: {log.owner_phone or "N/A"}', 9, False),
            (f'Location: {log.location_name or coords}   (GPS: {coords})', 9, False),
            (f'Nearest Hospital/Clinic: {hosp}', 9, False),
            (f'Dispatch Status: Call={log.call_status}   |   SMS={log.sms_status}', 9, False),
        ]
        if log.sms_message:
            for line in textwrap.wrap(f'SMS Sent: {log.sms_message}', width=86)[:3]:
                block.append((line, 9, False))
        if log.notes:
            for line in textwrap.wrap(f'Notes: {log.notes}', width=86)[:3]:
                block.append((line, 9, False))
        block.append(('-' * 88, 9, False))
        current.extend(block)

    if len(current) == 3:
        current.append(('No post-crash logs recorded yet.', 11, False))
    pages.append(current)
    return _build_pdf_bytes(pages)
