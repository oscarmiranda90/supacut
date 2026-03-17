import { NextRequest, NextResponse } from 'next/server';
import OpenAI from 'openai';
import { assertEnv } from '@/lib/env';

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type',
};

export async function OPTIONS() {
  return new Response(null, { status: 204, headers: cors });
}

const WHISPER_MODEL = process.env.WHISPER_MODEL ?? 'whisper-1';

const openai = new OpenAI({ apiKey: process.env.OPENAI_API_KEY });

export async function POST(req: NextRequest) {
  try {
    assertEnv();
    const formData = await req.formData();
    const file = formData.get('file') as File | null;
    const frameRate = parseFloat(formData.get('frameRate') as string ?? '25');

    if (!file) {
      return NextResponse.json({ error: 'No file provided' }, { status: 400, headers: cors });
    }

    const raw = await openai.audio.transcriptions.create({
      file,
      model: WHISPER_MODEL,
      response_format: 'verbose_json',
      timestamp_granularities: ['word', 'segment'],
    });

    // Validate timestamps are monotonically increasing (Spike 2 gate)
    const words = (raw.words ?? []) as { word: string; start: number; end: number }[];
    let lastEnd = -1;
    let monotonic = true;
    for (const w of words) {
      if (w.start < lastEnd) { monotonic = false; break; }
      lastEnd = w.end;
    }

    // Build structured response matching our Transcript data model
    const transcript = {
      text: raw.text,
      language: raw.language,
      durationSeconds: raw.duration ?? 0,
      monotonic,                          // Spike 2 gate check
      segments: (raw.segments ?? []).map((seg, i) => ({
        segmentIndex: i,
        text: seg.text,
        startTime: seg.start,
        endTime: seg.end,
        words: words
          .filter(w => w.start >= seg.start && w.end <= seg.end + 0.01)
          .map(w => ({
            word: w.word,
            startTime: w.start,
            endTime: w.end,
            // frame position at given fps — useful for FCPXML later
            startFrame: Math.round(w.start * frameRate),
            endFrame: Math.round(w.end * frameRate),
          })),
      })),
    };

    return NextResponse.json(transcript, { headers: cors });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : String(err);
    return NextResponse.json({ error: message }, { status: 500, headers: cors });
  }
}
