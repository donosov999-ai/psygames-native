/* psygames-feedback-dialog · VER 1 · 28.08.2026 */
/**
 * ДИАЛОГ С РАЗРАБОТЧИКОМ — лента «мои сообщения ⇄ наши ответы», как в мессенджере.
 *
 * ЗАЧЕМ. Репорт NZT-48 26.08: «а где окно диалогов? я не вижу?» — расшифровка
 * Дениса 28.08: человек ждал ЧАТ с разработчиком, где видны его отзывы и наши
 * ответы. Блок «Починили по твоим отзывам» показывал только починенное и только
 * разово; вопрос без починки уходил в пустоту.
 *
 * УСТРОЙСТВО. Одна таблица app_feedback уже несёт обе стороны разговора:
 *   · моё сообщение — message (или транскрипт голосового);
 *   · ответ разработчика — dev_reply/dev_replied_at (ответ без починки)
 *     и fix_note/fixed_in_version/fixed_at (ответ-починка).
 * RPC psygames_bugfix_my_reports отдаёт ленту по приватному ключу установки
 * (bugfix_author_key): старые вызовы по
 * device/profile/person сняты с публичного доступа серверной миграцией.
 * Новый RPC не отдаёт transcript/has_audio: transcript остаётся null,
 * а голосовое сообщение узнаётся по существующему placeholder'у формы.
 */
import { getSupabase } from '@/src/services/supabase';
import { activeFeedbackCredential, feedbackAuthorBackendEnabled } from '@/src/services/feedbackProfile';

export interface DialogRow {
  id: string;
  created_at: string;
  message: string;
  transcript: string | null;
  game_id: string | null;
  has_audio: boolean;
  status: string;
  fixed_in_version: string | null;
  fix_note: string | null;
  fixed_at: string | null;
  dev_reply: string | null;
  dev_replied_at: string | null;
}

export interface DialogBubble {
  key: string;
  who: 'me' | 'dev';
  text: string;
  at: string;
  /** Версия починки — бейдж на ответе-починке; null у простого ответа. */
  fixedIn: string | null;
  gameId: string | null;
  /** Статус моего сообщения (app_feedback.status); у ответов — null. */
  status: string | null;
}

/**
 * ДОШЛО ЛИ И ЧТО С НИМ — подпись под моим сообщением (задача 3a7f4077, отзыв NZT-48 11.10:
 * «мои последние отчёты дошли или нет — я не вижу»). Статусы таблицы на 29.10: new — получено
 * (у всех уже заведена задача), in_progress — в работе, fixed/done — исправлено, wontfix —
 * рассмотрено (объяснение — в ответе разработчика). Неизвестный статус — без подписи.
 */
export function dialogStatusLabel(t: (key: string) => string, status: string | null): string | null {
  switch (status) {
    case 'new': return `✓ ${t('feedbackStatusReceived')}`;
    case 'in_progress': return `🔧 ${t('feedbackStatusInWork')}`;
    case 'fixed': case 'done': return `✅ ${t('feedbackStatusFixed')}`;
    case 'wontfix': return t('feedbackStatusReviewed');
    default: return null;
  }
}

/** Плейсхолдер голосовой заметки без текста — его пишет форма отправки. */
export const VOICE_ONLY_PLACEHOLDER = '[голосом, без текста]';

/** Строка psygames_bugfix_my_reports: без transcript/has_audio, зато с unread. */
export interface MyReportRow extends Omit<DialogRow, 'transcript' | 'has_audio'> {
  last_reply_at: string | null;
  unread: boolean;
}

/**
 * Строка нового RPC → DialogRow. transcript не выдумываем, а существующий
 * placeholder голосового сообщения распознаём как запись: иначе человек видел
 * бы пустой пузырь там, где экран умеет честно подписать 🎤 dialogVoiceNote.
 */
export function myReportRowToDialogRow(r: MyReportRow): DialogRow {
  const voiceOnly = (r.message || '').trim() === VOICE_ONLY_PLACEHOLDER;
  return { ...r, transcript: null, has_audio: voiceOnly };
}

/** Текст моего сообщения: голос без текста показываем честной заглушкой. */
function myText(r: DialogRow): string {
  const t = (r.message || '').trim();
  if (t && t !== VOICE_ONLY_PLACEHOLDER) return t;
  const tr = (r.transcript || '').trim();
  if (tr && !tr.startsWith('[')) return tr;
  return '';   // подпись «голосовое» добавит экран по has_audio
}

/** Развернуть строки таблицы в хронологическую ленту пузырей. */
export function toBubbles(rows: DialogRow[]): DialogBubble[] {
  const out: DialogBubble[] = [];
  for (const r of rows) {
    out.push({ key: `${r.id}-me`, who: 'me', text: myText(r), at: r.created_at, fixedIn: null, gameId: r.game_id, status: r.status ?? null });
    if (r.dev_reply) {
      out.push({ key: `${r.id}-reply`, who: 'dev', text: r.dev_reply, at: r.dev_replied_at || r.created_at, fixedIn: null, gameId: r.game_id, status: null });
    }
    if (r.fixed_in_version && r.fix_note) {
      out.push({ key: `${r.id}-fix`, who: 'dev', text: r.fix_note, at: r.fixed_at || r.created_at, fixedIn: r.fixed_in_version, gameId: r.game_id, status: null });
    }
  }
  // Лента по времени СОБЫТИЙ: ответ-починка встаёт туда, когда случился, а не под репортом.
  return out.sort((a, b) => (a.at < b.at ? -1 : a.at > b.at ? 1 : 0));
}

type SeenReply = { id: string; at: string; bubble: string };
export type DialogSnapshot =
  | { kind: 'unavailable' | 'offline' }
  | { kind: 'ready'; bubbles: DialogBubble[]; unread: SeenReply[]; seen: (bubble: string) => Promise<boolean> };

/** Unavailable is not an empty inbox. Keep the author key in this closure, not in the host model. */
export async function readMyDialog(): Promise<DialogSnapshot> {
  if (!feedbackAuthorBackendEnabled()) return { kind: 'unavailable' };
  try {
    const supabase = getSupabase();
    if (!supabase) return { kind: 'offline' };
    const author = await activeFeedbackCredential();
    if (!author) return { kind: 'unavailable' };
    const { data, error } = await supabase.rpc('psygames_bugfix_my_reports', {
      p_author_key: author.key,
      p_limit: 60,
    });
    if ((await activeFeedbackCredential())?.scope !== author.scope) return { kind: 'unavailable' };
    if (error || !Array.isArray(data)) return { kind: 'offline' };
    const rows = data as MyReportRow[];
    const bubbles = toBubbles(rows.map(myReportRowToDialogRow));
    const unread: SeenReply[] = [];
    for (const row of rows) {
      if (row.unread !== true || !row.last_reply_at) continue;
      const last = Date.parse(row.last_reply_at);
      if (!Number.isFinite(last)) continue;
      const bubble = bubbles.find((b) =>
        (b.key === `${row.id}-reply` || b.key === `${row.id}-fix`) && b.at === row.last_reply_at);
      if (bubble) unread.push({ id: row.id, at: row.last_reply_at, bubble: bubble.key });
    }
    unread.sort((a, b) => Date.parse(b.at) - Date.parse(a.at));
    return {
      kind: 'ready', bubbles, unread,
      seen: async (bubble) => {
        const reply = unread.find((r) => r.bubble === bubble);
        if (!reply || (await activeFeedbackCredential())?.scope !== author.scope) return false;
        try {
          const result = await supabase.rpc('psygames_bugfix_mark_seen', {
            p_author_key: author.key, p_report_id: reply.id, p_reply_at: reply.at,
          });
          return !result.error;
        } catch { return false; }
      },
    };
  } catch {
    return { kind: 'offline' };
  }
}

export async function getMyDialog(): Promise<DialogBubble[]> {
  const result = await readMyDialog();
  return result.kind === 'ready' ? result.bubbles : [];
}
