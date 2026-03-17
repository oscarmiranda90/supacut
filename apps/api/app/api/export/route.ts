import { NextRequest, NextResponse } from 'next/server';

const cors = {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type',
};

export async function OPTIONS() {
    return new Response(null, { status: 204, headers: cors });
}

// ─────────────────────────────────────────────────────────────────────────────
// Types
// ─────────────────────────────────────────────────────────────────────────────

interface Clip {
    clip_index: number;
    src_in: number;      // seconds (float)
    src_out: number;     // seconds (float)
    transcript_text: string;
    reason: string;
}

interface ExportRequest {
    clips: Clip[];
    source_file: string;         // e.g. "interview.mp4"
    source_duration_seconds: number;
    frame_rate?: number;         // default 25
}

// ─────────────────────────────────────────────────────────────────────────────
// FCPXML helpers
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Convert seconds to FCPXML rational time notation: `{frames}/{fps}s`
 * We round half-up to the nearest frame — this is what DaVinci and Premiere
 * both expect when importing FCPXML.
 */
function toFcpTime(seconds: number, fps: number): string {
    const totalFrames = Math.round(seconds * fps);
    return `${totalFrames}/${fps}s`;
}

/**
 * Build a minimal FCPXML 1.9 document with:
 *  - One <asset> pointing at the source file
 *  - One sequence in the primary storyline
 *  - One <asset-clip> per cut
 *
 * DaVinci Resolve reads this via File → Import → Timeline.
 * Final Cut Pro X opens it natively.
 */
function buildFcpxml(
    clips: Clip[],
    sourceFile: string,
    sourceDurationSeconds: number,
    fps: number,
): string {
    const srcDurTime = toFcpTime(sourceDurationSeconds, fps);
    const assetId = 'r1';
    const formatId = 'r2';
    const assetName = sourceFile.replace(/\.[^.]+$/, ''); // strip extension

    // Build timeline (offset = running total into the sequence)
    let sequenceDuration = 0;
    const clipElements: string[] = clips.map((clip) => {
        const clipDuration = clip.src_out - clip.src_in;
        const offset = toFcpTime(sequenceDuration, fps);
        const start = toFcpTime(clip.src_in, fps);
        const dur = toFcpTime(clipDuration, fps);
        sequenceDuration += clipDuration;

        return [
            `        <asset-clip`,
            `          name="${escapeXml(assetName)} clip ${clip.clip_index + 1}"`,
            `          ref="${assetId}"`,
            `          offset="${offset}"`,
            `          duration="${dur}"`,
            `          start="${start}"`,
            `          tcFormat="NDF">`,
            `          <!-- ${escapeXml(clip.reason)} -->`,
            `        </asset-clip>`,
        ].join('\n');
    });

    const seqDurTime = toFcpTime(sequenceDuration, fps);

    return `<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE fcpxml>
<fcpxml version="1.9">
  <resources>
    <format id="${formatId}" name="FFVideoFormat${fps}p" frameDuration="1/${fps}s" />
    <asset id="${assetId}"
           name="${escapeXml(assetName)}"
           start="0s"
           duration="${srcDurTime}"
           hasVideo="1"
           hasAudio="1"
           audioSources="1"
           audioChannels="2"
           audioRate="48000">
      <media-rep kind="original-media" src="file://localhost/${encodeURI(sourceFile)}" />
    </asset>
  </resources>
  <library>
    <event name="SupaCut Export">
      <project name="${escapeXml(assetName)} — rough cut">
        <sequence duration="${seqDurTime}" format="${formatId}" tcStart="0s" tcFormat="NDF">
          <spine>
${clipElements.join('\n')}
          </spine>
        </sequence>
      </project>
    </event>
  </library>
</fcpxml>`;
}

function escapeXml(s: string): string {
    return s
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;')
        .replace(/'/g, '&apos;');
}

// ─────────────────────────────────────────────────────────────────────────────
// Route handler
// ─────────────────────────────────────────────────────────────────────────────

export async function POST(req: NextRequest) {
    try {
        const body = (await req.json()) as ExportRequest;
        const { clips, source_file, source_duration_seconds, frame_rate = 25 } = body;

        if (!clips?.length || !source_file || !source_duration_seconds) {
            return NextResponse.json(
                { error: 'Missing clips, source_file, or source_duration_seconds' },
                { status: 400, headers: cors },
            );
        }

        // Reject suspiciously large clip arrays to prevent abuse.
        if (clips.length > 10_000) {
            return NextResponse.json(
                { error: 'Too many clips (max 10 000)' },
                { status: 413, headers: cors },
            );
        }

        // source_duration_seconds must be a positive finite number.
        if (!Number.isFinite(source_duration_seconds) || source_duration_seconds <= 0) {
            return NextResponse.json(
                { error: 'source_duration_seconds must be a positive number' },
                { status: 400, headers: cors },
            );
        }

        // Validate frame rate is a positive integer (security: prevent downstream XML injection)
        const fps = Math.max(1, Math.min(120, Math.round(frame_rate)));

        const xml = buildFcpxml(clips, source_file, source_duration_seconds, fps);

        const safeName = source_file
            .replace(/\.[^.]+$/, '')
            .replace(/[^a-zA-Z0-9_\-]/g, '_');

        return new Response(xml, {
            status: 200,
            headers: {
                ...cors,
                'Content-Type': 'application/xml; charset=utf-8',
                'Content-Disposition': `attachment; filename="${safeName}_supacut.fcpxml"`,
            },
        });
    } catch (e) {
        console.error('[export] error:', e);
        return NextResponse.json(
            { error: 'Export failed', detail: String(e) },
            { status: 500, headers: cors },
        );
    }
}
