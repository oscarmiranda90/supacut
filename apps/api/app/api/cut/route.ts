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

const OPENAI_MODEL = process.env.OPENAI_MODEL ?? 'gpt-4o';
const MINIMAX_MODEL = process.env.MINIMAX_MODEL ?? 'minimax/minimax-m2.5';
const OPENROUTER_BASE_URL = process.env.OPENROUTER_BASE_URL ?? 'https://openrouter.ai/api/v1';

const openai = new OpenAI({ apiKey: process.env.OPENAI_API_KEY });

const minimax = new OpenAI({
  apiKey: process.env.MINIMAX_API_KEY,
  baseURL: OPENROUTER_BASE_URL,
});

// MiniMax analyses the user's edit brief against source/target durations.
// Returns a clean editorial instruction AND an optional honest pushback
// when the goal is vague, unrealistic, or near-impossible.
interface IntentAnalysis {
  instruction: string;
  pushback: string | null;
}

async function analyzeIntent(
  userPrompt: string,
  sourceDurationSeconds: number,
  targetDurationSeconds: number,
): Promise<IntentAnalysis> {
  const sourceMins = (sourceDurationSeconds / 60).toFixed(1);
  const targetMins = (targetDurationSeconds / 60).toFixed(1);

  const res = await minimax.chat.completions.create({
    model: MINIMAX_MODEL,
    temperature: 0.3,
    max_tokens: 300,
    messages: [
      {
        role: 'system',
        content: `You are a senior video editor reviewing a client's edit brief before starting work.

You receive the client's description, the source video duration, and the target duration they requested.

Respond with ONLY a JSON object — no markdown, no prose outside the JSON:
{
  "instruction": "<one concise editorial direction sentence for the editor>",
  "pushback": "<brief friendly heads-up — or null if the brief is fine>"
}

Only set pushback to a non-null string in these specific cases:
- Target is longer than source: note this is impossible
- Target is less than 3% of source (e.g. 1 min from 60 min): gently note it will be very hard to keep narrative coherence, suggest a slightly longer target
- The brief gives zero editorial direction (e.g. literally just "make it good" or "best parts" with no topic or context)

In ALL other cases — including aggressive but plausible cuts like 5 min from 30 min — set pushback to null and trust the editor to make it work.
Do NOT push back on creative ambition. The AI will attempt the cut regardless.
Keep any pushback to one friendly sentence.`,
      },
      {
        role: 'user',
        content: `Client brief: "${userPrompt}"
Source duration: ${sourceMins} minutes (${sourceDurationSeconds.toFixed(0)}s)
Target duration: ${targetMins} minutes (${targetDurationSeconds.toFixed(0)}s)`,
      },
    ],
  });

  try {
    const raw = res.choices[0].message.content?.trim() ?? '{}';
    // Strip markdown code fences if model wraps response
    const cleaned = raw.replace(/^```(?:json)?\s*/i, '').replace(/\s*```$/, '');
    const parsed = JSON.parse(cleaned);
    return {
      instruction: (parsed.instruction as string) ?? userPrompt,
      pushback: (parsed.pushback as string | null) ?? null,
    };
  } catch {
    return { instruction: userPrompt, pushback: null };
  }
}

// JSON schema matching the plan spec
const cutListSchema = {
  type: 'object',
  required: ['cut_list', 'feasibility_assessment', 'actual_duration_seconds'],
  properties: {
    cut_list: {
      type: 'array',
      items: {
        type: 'object',
        required: ['clip_index', 'src_in', 'src_out', 'transcript_text', 'reason'],
        properties: {
          clip_index: { type: 'integer', minimum: 0 },
          src_in: { type: 'number', minimum: 0 },
          src_out: { type: 'number', minimum: 0 },
          transcript_text: { type: 'string' },
          reason: { type: 'string' },
        },
        additionalProperties: false,
      },
    },
    actual_duration_seconds: { type: 'number' },
    feasibility_assessment: {
      type: 'object',
      required: ['is_achievable', 'min_achievable_duration_seconds', 'explanation'],
      properties: {
        is_achievable: { type: 'boolean' },
        min_achievable_duration_seconds: { type: 'number' },
        explanation: { type: 'string' },
      },
      additionalProperties: false,
    },
  },
  additionalProperties: false,
};

function buildTranscriptXML(transcript: {
  durationSeconds: number;
  language: string;
  segments: {
    segmentIndex: number;
    text: string;
    startTime: number;
    endTime: number;
    words: { word: string; startTime: number; endTime: number }[];
  }[];
}): string {
  const segs = transcript.segments.map(seg => {
    const words = seg.words
      .map(w => `<w s="${w.startTime.toFixed(3)}" e="${w.endTime.toFixed(3)}">${w.word}</w>`)
      .join('');
    return `  <segment index="${seg.segmentIndex}" start="${seg.startTime.toFixed(3)}" end="${seg.endTime.toFixed(3)}"><words>${words}</words></segment>`;
  });

  return `<transcript language="${transcript.language}" total_duration_seconds="${transcript.durationSeconds.toFixed(3)}">\n${segs.join('\n')}\n</transcript>`;
}

export async function POST(req: NextRequest) {
  try {
    assertEnv();
    const body = await req.json();
    const { transcript, targetDurationSeconds, userIntent } = body as {
      transcript: Parameters<typeof buildTranscriptXML>[0];
      targetDurationSeconds?: number;
      userIntent?: string;
    };

    if (!transcript) {
      return NextResponse.json(
        { error: 'Missing transcript' },
        { status: 400, headers: cors },
      );
    }

    // Reject payloads that would exceed GPT-4o's context window or indicate abuse.
    const transcriptBytes = Buffer.byteLength(JSON.stringify(transcript));
    if (transcriptBytes > 10_000_000) {
      return NextResponse.json(
        { error: 'Transcript too large (max 10 MB)' },
        { status: 413, headers: cors },
      );
    }

    // MiniMax: analyse intent — skip duration feasibility when no target given
    const intentAnalysis = userIntent?.trim()
      ? await analyzeIntent(
        userIntent,
        transcript.durationSeconds,
        targetDurationSeconds ?? transcript.durationSeconds,
      )
      : null;
    const editorialInstruction = intentAnalysis?.instruction ?? null;
    // Only surface pushback when the user actually specified a target duration;
    // if they didn't, duration is the AI's call so any length warning is irrelevant.
    const pushback = targetDurationSeconds != null
      ? (intentAnalysis?.pushback ?? null)
      : null;

    const transcriptXML = buildTranscriptXML(transcript);
    const targetLine = targetDurationSeconds != null
      ? `Target duration: ${targetDurationSeconds} seconds (${(targetDurationSeconds / 60).toFixed(1)} minutes).\n`
      : 'Target duration: use your editorial judgment based on the intent — keep everything worth keeping, cut everything that isn\'t.\n';

    const intentLine = editorialInstruction
      ? `\nEditorial intent: ${editorialInstruction}`
      : '';

    const response = await openai.chat.completions.create({
      model: OPENAI_MODEL,
      temperature: 0.2,
      response_format: {
        type: 'json_schema',
        json_schema: {
          name: 'cut_list',
          strict: true,
          schema: cutListSchema,
        },
      },
      messages: [
        {
          role: 'system',
          content: `You are an expert video editor experienced in documentary, interview, corporate, and podcast editing.

Given a timestamped transcript and a target duration, select segments to keep that preserve narrative coherence and natural speech flow.

Hard constraints:
- Never invent content; only select from existing transcript
- Preserve chronological order (no reordering)
- All src_in/src_out must fall within total source duration
- Minimum clip duration: 1.0 second
- Trim clips past filler words (um, uh, repeated phrases)
- Prefer fewer longer clips over many short clips

Respond exclusively with the JSON object matching the schema — no prose outside the JSON.`,
        },
        {
          role: 'user',
          content: `<task>
Generate a rough cut list for the following transcript.
${targetLine}Total source duration: ${transcript.durationSeconds.toFixed(1)} seconds.${intentLine}
</task>

${transcriptXML}`,
        },
      ],
    });

    const content = response.choices[0].message.content ?? '{}';
    const cutList = JSON.parse(content);

    // Spike 3 gate: validate all src_in/src_out are within range
    const total = transcript.durationSeconds;
    const valid = cutList.cut_list.every(
      (c: { src_in: number; src_out: number }) =>
        c.src_in >= 0 && c.src_out <= total + 0.1 && c.src_out > c.src_in,
    );

    return NextResponse.json(
      {
        ...cutList,
        valid,
        editorialInstruction,
        pushback,               // MiniMax pushback — shown as warning in UI
        usage: response.usage,
      },
      { headers: cors },
    );
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : String(err);
    return NextResponse.json({ error: message }, { status: 500, headers: cors });
  }
}
