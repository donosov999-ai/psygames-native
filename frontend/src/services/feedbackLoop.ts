/**
 * feedbackLoop — обратный контур фидбека, v1.165.0.
 *
 * ЗАЧЕМ. Тестировщик пишет репорт и больше никогда о нём не слышит. У Вали
 * накопилось 30+ репортов; четыре релиза правок ПО НИМ уехали в Play, а она об
 * этом не знает — для неё это выглядит как «пишу в пустоту». Отсюда простое
 * следствие: следующий репорт писать не хочется, а нам он нужен больше всего.
 *
 * КАК РАБОТАЕТ. При починке репорт помечается в базе версией (`fixed_in_version`)
 * и одной фразой «что изменилось» (`fix_note`) — это делается заодно с записью
 * changelog. Приложение спрашивает по приватному ключу автора активного профиля,
 * что починили по его репортам и уже доехало до его версии, и показывает это в
 * «Что нового». Показанный ответ подтверждается серверу точным last_reply_at
 * (psygames_bugfix_mark_seen) — локальная отметка остаётся для совместимости.
 *
 * ГРАНИЦЫ. Чтение гейтится ключом автора (bugfix_author_key, 21.12.2026); старые
 * вызовы по device/profile/person сняты с публичного доступа. Версия сравнивается
 * как semver-число, поэтому 1.9.0 не оказывается «новее» 1.10.0. Ошибка сети или
 * отсутствие ключа — тихо пусто: блок просто не рисуется, «Что нового» работает
 * как работало.
 */
import AsyncStorage from '@react-native-async-storage/async-storage';
import { getSupabase } from '@/src/services/supabase';
import { currentVersion, isNewer } from '@/src/services/appUpdates';
import { activeFeedbackAuthorKey } from '@/src/services/feedbackProfile';

/** Локальная отметка «эти уже показали» — чтобы не долбить одним и тем же. */
const SHOWN_KEY = 'psygames_fixed_feedback_shown';

export interface FixedReport {
  id: string;
  created_at: string;
  message: string;
  game_id: string | null;
  fixed_in_version: string;
  fix_note: string;
  /** Точный штамп последнего ответа — им подтверждаем показ серверу. */
  last_reply_at: string | null;
}

/** Строка psygames_bugfix_my_reports — общая с диалогом (feedbackDialog). */
interface MyReportRow {
  id: string;
  created_at: string;
  message: string;
  game_id: string | null;
  fixed_in_version: string | null;
  fix_note: string | null;
  last_reply_at: string | null;
}

/**
 * Что починили по репортам этого профиля и ещё не показывали.
 * Пустой массив — нормальный результат (нет репортов / нет сети / нет ключа).
 */
export async function getMyFixedReports(): Promise<FixedReport[]> {
  try {
    const supabase = getSupabase();
    if (!supabase) return [];
    const authorKey = await activeFeedbackAuthorKey();
    if (!authorKey) return [];

    const { data, error } = await supabase.rpc('psygames_bugfix_my_reports', {
      p_author_key: authorKey,
      p_limit: 60,
    });
    if (error || !Array.isArray(data)) return [];

    const cur = currentVersion();
    const shown = await readShown();
    return (data as MyReportRow[]).filter((r): r is MyReportRow & { fixed_in_version: string; fix_note: string } =>
      !!r && !!r.id &&
      typeof r.fixed_in_version === 'string' && !!r.fixed_in_version &&
      typeof r.fix_note === 'string' && !!r.fix_note.trim() &&
      !isNewer(r.fixed_in_version, cur) &&
      !shown.includes(r.id),
    ).map((r) => ({
      id: r.id,
      created_at: r.created_at,
      message: r.message,
      game_id: r.game_id ?? null,
      fixed_in_version: r.fixed_in_version,
      fix_note: r.fix_note,
      last_reply_at: r.last_reply_at ?? null,
    }));
  } catch {
    return [];
  }
}

/**
 * Серверное подтверждение показа — точным last_reply_at фактически показанного
 * ответа (psygames_bugfix_mark_seen). Ошибка сети не мешает закрытию окна.
 */
export async function markFixedSeen(reports: FixedReport[]): Promise<void> {
  try {
    const supabase = getSupabase();
    if (!supabase) return;
    const authorKey = await activeFeedbackAuthorKey();
    if (!authorKey) return;
    await Promise.all(
      reports
        .filter((r) => r.last_reply_at)
        .map((r) =>
          Promise.resolve(
            supabase.rpc('psygames_bugfix_mark_seen', {
              p_author_key: authorKey,
              p_report_id: r.id,
              p_reply_at: r.last_reply_at,
            }),
          ).catch(() => {}),
        ),
    );
  } catch {
    /* не подтвердили — сервер покажет непрочитанным ещё раз, не беда */
  }
}

/** Пометить показанными — вызывать при закрытии окна, а не при открытии. */
export async function markShown(ids: string[]): Promise<void> {
  if (!ids.length) return;
  try {
    const shown = await readShown();
    // держим последние 200 — список не должен расти бесконечно
    const next = [...new Set([...shown, ...ids])].slice(-200);
    await AsyncStorage.setItem(SHOWN_KEY, JSON.stringify(next));
  } catch {
    /* не показать второй раз — не беда, а вот падать тут незачем */
  }
}

async function readShown(): Promise<string[]> {
  try {
    const raw = await AsyncStorage.getItem(SHOWN_KEY);
    const v = raw ? JSON.parse(raw) : [];
    return Array.isArray(v) ? v : [];
  } catch {
    return [];
  }
}
