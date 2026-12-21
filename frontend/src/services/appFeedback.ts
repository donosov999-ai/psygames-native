/**
 * appFeedback — внутриигровой фидбек тестировщиков (кнопка в приложении).
 * Паттерн повторяет crashReport: пишем в Supabase, fire-and-forget, сбой
 * отправки не должен ломать игру.
 *
 * MVP (закрытый тест Google Play, 12 тестировщиков): текст + скриншот.
 * Аудио НЕ включаем осознанно — оно требует permission на микрофон в
 * манифесте и вопросов Google про приватность. Следующим шагом: аудио →
 * whisper на своём ИИ-узле → авто-расшифровка.
 *
 * Скриншот: html2canvas по DOM. Работает во ВСЕХ наших сборках, потому что
 * все они webview (Tauri desktop, Tauri Android, web). На чистом React Native
 * (если появится) — просто отвалится в null, фидбек уйдёт без скрина.
 *
 * Приватность: пишем только профиль-метку («Гость»/«NZT-48»), версию,
 * платформу и экран. Ни имени, ни почты, ни личных данных.
 */
import { Platform } from 'react-native';
import { readCrumbs, readConsoleErrors } from '@/src/services/crumbs';
import AsyncStorage from '@react-native-async-storage/async-storage';
import { getSupabase, supabaseNetInfo, altSupabase, altBaseName } from '@/src/services/supabase';
import { feedbackUploadId, uploadNativeFeedbackShot } from '@/src/services/nativeFeedbackShot';
import { activeFeedbackCredential } from '@/src/services/feedbackProfile';

function withoutFeedbackAuthorKey(context: Record<string, unknown> | undefined): Record<string, unknown> {
  const clean = { ...context };
  delete clean.bugfix_author_key;
  return clean;
}

function feedbackErrorText(error: unknown, key: string | undefined, limit: number): string {
  const text = String(error);
  return (key ? text.split(key).join('[redacted]') : text).slice(0, limit);
}

/** Каким адресом доехал этот репорт — см. пояснение в месте использования. */
function netTrace(): { net_base: string; net_how: string } {
  const n = supabaseNetInfo();
  return { net_base: n.base, net_how: n.how };
}

/**
 * ПОВТОРЯТЬ ЛИ ЗАЛИВКУ ФАЙЛА ВТОРЫМ АДРЕСОМ.
 *
 * 🔴 ЗАЧЕМ ВООБЩЕ ПОВТОР. 20.08.2026 у тестировщицы строка репорта прошла ЧЕРЕЗ
 * РЕЛЕЙ, а заливка голосовой заметки — 15 299 байт живой речи, у немых записей
 * поток 235 байт/с — упала с `Failed to fetch`; скриншот тем же. Попытка была
 * одна: сеть моргнула — рассказ о проблеме потерян навсегда, а человек увидел
 * «спасибо».
 *
 * Проверено вручную, прежде чем чинить: релей проносит заливку 15 КБ так же, как
 * прямой адрес (оба 200), предполётный запрос на обоих одинаков, ограничения
 * тела на релее нет. Значит виноват не адрес, а единственность попытки.
 *
 * ⚠️ ПОВТОРЯЕМ НЕ ВСЁ ПОДРЯД. Отказ по существу — файл с таким именем уже есть,
 * нет бакета, не хватает прав, файл больше потолка — вторым адресом не лечится:
 * повтор только съест время человека, который ждёт отправки. Повторяем ровно
 * сетевые исходы.
 */
export function shouldRetryUpload(outcome: string): boolean {
  if (outcome === 'ok' || outcome.startsWith('ok')) return false;
  /**
   * 🔴 `Load failed` — ТАК СЕТЕВОЙ ОТКАЗ НАЗЫВАЕТ WebKit, то есть iPhone. Chrome пишет
   * `Failed to fetch`, и список писался под него. На iPhone сетевой обрыв не
   * узнавался и второго адреса не получал вовсе: замер app_feedback 16.09.2026 —
   * 10 скриншотов с `err:Load failed` без единой повторной попытки, все tauri-ios;
   * это треть всех потерянных скриншотов за месяц. «appears to be offline» — там же,
   * текст WebKit для выключенной сети.
   */
  return /Failed to fetch|Load failed|appears to be offline|NetworkError|network|timeout|aborted|ECONN|TypeError/i.test(outcome);
}

/**
 * Заливка с одной повторной попыткой другим адресом. Исход второй попытки
 * уезжает в репорт вместе с именем адреса — иначе мы снова будем гадать,
 * помогла она или нет.
 */
export async function uploadWithRetry(
  attempt: (client: any, retry: boolean) => Promise<string>,
  first: any,
  alt: () => any,
  altName: string,
): Promise<string> {
  let out: string;
  try {
    out = await attempt(first, false);
  } catch (e: any) {
    out = `threw:${String(e?.message ?? e).slice(0, 120)}`;
  }
  if (!shouldRetryUpload(out)) return out;
  try {
    const second = await attempt(alt(), true);
    if (second === 'ok') return `ok-${altName}`;
    /**
     * 🔴 «УЖЕ ЕСТЬ» НА ВТОРОЙ ПОПЫТКЕ — ЭТО УСПЕХ ПЕРВОЙ, А НЕ ОТКАЗ.
     * Имя файла у каждого отзыва случайное, чужого файла под ним быть не может. Значит,
     * первая заливка оборвалась по тайм-ауту у нас, а на сервер долетела — и повтор
     * упёрся в её же файл. Раньше это читалось как неудача: отзыв уходил «без скриншота»,
     * файл лежал сиротой. Случай 16.09.2026, отзыв Дениса 28a9d55c: `timeout →
     * relay:err:The resource already exists`, файл 48 959 байт нашёлся в бакете отдельно.
     */
    if (second.startsWith('err:') && isExistingUpload(second.slice(4))) return `ok-${altName}-exists`;
    return `${out} → ${altName}:${second}`;
  } catch (e: any) {
    return `${out} → ${altName}:threw:${String(e?.message ?? e).slice(0, 60)}`;
  }
}

function isExistingUpload(reason: string): boolean {
  return /^(?:KeyAlreadyExists|ResourceAlreadyExists|Duplicate|(?:The resource|Asset) already exists\.?|Duplicate(?:d)? resource\.?)$/i.test(reason.trim());
}

export type FeedbackKind = 'bug' | 'idea' | 'confusion' | 'other';

/** Показывать плавающую кнопку фидбека.
 *  true — на период закрытого теста Google Play (12 тестировщиков).
 *  ⚠️ ПЕРЕД ПУБЛИЧНЫМ РЕЛИЗОМ поставить false (или гейтить тест-каналом),
 *  иначе кнопка будет висеть у всех и польётся мусор. */
export const FEEDBACK_ENABLED = true;

/** v1.160 (репорт Вали «писала отзыв — пауза не наступила, и теперь я не понимаю,
 *  что за игра»): пока открыто окно отзыва, игра встаёт на паузу — GameShell
 *  показывает оверлей и перехватывает тапы, чтобы не проиграть вслепую. */
/**
 * ⚠️ БОЛЬШЕ НЕ ИСПОЛЬЗУЕТСЯ. Пауза живёт в `src/services/gamePause.ts`: там
 * счётчик и ручка снятия вместо булева эвента из четырёх мест. Константа
 * оставлена, чтобы внешний код (если где-то остался) не падал на импорте.
 */
export const GAME_PAUSE_EVENT = 'psygames-game-pause';

/**
 * Открыть окно отзыва снаружи виджета.
 *
 * Нужно потому, что плавающая кнопка репорта — обычный слой, а окно правил это
 * Modal: пока правила открыты, кнопка накрыта и до неё не дотянуться (репорт
 * Rulon голосом, v1.171). Возиться с z-порядком двух модалок дороже и хрупче,
 * чем дать правилам собственную точку входа: событие, на которое виджет
 * открывается сам.
 */
export const FEEDBACK_OPEN_EVENT = 'psygames-feedback-open';

/** v1.125.0: пользовательская галочка «Чат с разработчиками» в настройках.
 *  Тестировщик может СКРЫТЬ плавающую кнопку, если она мешает (репорт
 *  «кнопка мешается в игре»). По умолчанию видна. Ключ '0' = скрыта. */
export const DEVCHAT_KEY = 'psygames_devchat_on';
export async function getDevChatVisible(): Promise<boolean> {
  try { return (await AsyncStorage.getItem(DEVCHAT_KEY)) !== '0'; } catch { return true; }
}
export async function setDevChatVisible(on: boolean): Promise<void> {
  try { await AsyncStorage.setItem(DEVCHAT_KEY, on ? '1' : '0'); } catch {}
}

/** v1.126.0: анонимный ID установки. `person` = метка профиля (все «Гость»
 *  сливаются), поэтому по нему нельзя отличить, СКОЛЬКО разных людей прислали
 *  репорты и не дубль ли это. device_id даёт «сколько установок споткнулось об
 *  одно место» → приоритезация. UUID генерится раз при первом обращении. */
const DEVICE_KEY = 'psygames_device_id';
export async function getDeviceId(): Promise<string> {
  try {
    const existing = await AsyncStorage.getItem(DEVICE_KEY);
    if (existing) return existing;
    const rnd = (globalThis as any).crypto?.randomUUID?.() as string | undefined;
    const id: string = rnd || `d-${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 10)}`;
    await AsyncStorage.setItem(DEVICE_KEY, id);
    return id;
  } catch {
    return 'unknown';
  }
}

const SHOT_BUCKET = 'feedback-shots';
// v1.166: голосовая заметка рядом с текстом — см. src/services/voiceNote.ts.
const AUDIO_BUCKET = 'feedback-audio';

/**
 * Реальная площадка, а не Platform.OS. Все наши сборки — webview, поэтому
 * Platform.OS для Tauri-APK из Google Play возвращает 'web' ровно так же, как
 * для вкладки Chrome на десктопе. Из-за этого репорт «лого поверх системных
 * иконок» (чисто телефонный баг) пришёл с меткой platform=web и потребовал
 * отдельного расследования. Различаем по Tauri-шеллу и user-agent.
 */
function detectPlatform(): string {
  if (Platform.OS !== 'web') return Platform.OS; // нативная сборка, если появится
  if (typeof window === 'undefined') return 'web';
  const w = window as any;
  const tauri = !!(w.__TAURI__ || w.__TAURI_INTERNALS__);
  const ua = typeof navigator !== 'undefined' ? navigator.userAgent : '';
  const mobile = /Android/i.test(ua) ? 'android' : /iPhone|iPad|iPod/i.test(ua) ? 'ios' : null;
  if (tauri) return mobile ? `tauri-${mobile}` : 'tauri-desktop';
  return mobile ? `web-${mobile}` : 'web';
}

/**
 * Условия отображения: ширина экрана и масштаб текста. Три бага вёрстки
 * («текст в столбик», «кнопка в 3 строки», «прокрутка на пол-экрана») оказались
 * одним дефектом, видимым только на узком экране с крупным системным шрифтом —
 * тестировщику пришлось это объяснять словами. Теперь приезжает само.
 */
function detectViewport(): Record<string, unknown> | null {
  try {
    if (typeof window === 'undefined') return null;
    const probe = document.createElement('div');
    probe.style.cssText = 'position:absolute;visibility:hidden;font-size:16px;';
    probe.textContent = 'M';
    document.body.appendChild(probe);
    const px = parseFloat(getComputedStyle(probe).fontSize) || 16;
    probe.remove();
    return {
      w: window.innerWidth,
      h: window.innerHeight,
      dpr: window.devicePixelRatio,
      // >1 — система/браузер увеличивает текст (Android «Размер шрифта», zoom, min font size)
      fontScale: Math.round((px / 16) * 100) / 100,
      ua: (typeof navigator !== 'undefined' ? navigator.userAgent : '').slice(0, 300),
    };
  } catch {
    return null;
  }
}

/** Снять скриншот текущего экрана. null — если не webview или что-то пошло не так. */
export async function captureScreenshot(): Promise<Blob | null> {
  try {
    if (typeof document === 'undefined' || !document.body) return null;
    const html2canvas = (await import('html2canvas')).default;
    /**
     * 🔴 ГОНКА С ТАЙМАУТОМ 7 с — грабля соседнего конвейера (багфикс, 29.08):
     * html2canvas на Safari/некоторых WebView зависает НАВСЕГДА, try/catch
     * зависание не ловит, и отправка отзыва встаёт колом. Проиграл гонку —
     * репорт уходит без скрина, что лучше, чем не уходит вовсе.
     */
    const canvas = await Promise.race([
      html2canvas(document.body, {
      logging: false,
      useCORS: true,
      // scale 1 — скрин лёгкий (не ретина): для «где непонятно» хватает,
      // а 12 тестировщиков не зальют лишние мегабайты.
      scale: 1,
      backgroundColor: null,
      }),
      new Promise<null>((resolve) => setTimeout(() => resolve(null), 7000)),
    ]);
    if (!canvas) return null;   // зависший захват — уходим без скрина
    return await new Promise<Blob | null>((resolve) =>
      canvas.toBlob((b) => resolve(b), 'image/jpeg', 0.75)
    );
  } catch {
    return null;   // скрин — бонус, не блокер отправки
  }
}

/**
 * 🔴 СНИМОК НАТИВНОГО ЭКРАНА — ОТ ОБОЛОЧКИ, А НЕ ОТ СТРАНИЦЫ (задача c092cd47, 07.10.2026).
 *
 * Нативный экран (вкладка, игра на Flutter) лежит ПОВЕРХ страницы, и `captureScreenshot` снял бы то,
 * что под ним, — устаревшую страницу, а не экран, на который жалуются. Поэтому кадр снимает оболочка
 * (`RepaintBoundary` у корня приложения) и отдаёт его своим же раздающим сервером по адресу; здесь
 * он перекодируется в тот же JPEG 0,75, что и снимок страницы: бакет и выгрузка ждут `image/jpeg`.
 * Не вышло — отзыв уходит без снимка: снимок бонус, не блокер отправки.
 */
export async function shotFromHost(url: string): Promise<Blob | null> {
  try {
    const res = await fetch(url);
    if (!res.ok) return null;
    const png = await res.blob();
    if (!png.size) return null;
    if (typeof createImageBitmap !== 'function' || typeof document === 'undefined') return png;
    const bmp = await createImageBitmap(png);
    const canvas = document.createElement('canvas');
    canvas.width = bmp.width;
    canvas.height = bmp.height;
    const ctx = canvas.getContext('2d');
    if (!ctx) return png;
    ctx.drawImage(bmp, 0, 0);
    const jpg = await new Promise<Blob | null>((resolve) => canvas.toBlob((b) => resolve(b), 'image/jpeg', 0.75));
    return jpg ?? png;
  } catch {
    return null;
  }
}

interface SendArgs {
  kind: FeedbackKind;
  message: string;
  screen?: string;
  gameId?: string;
  shot?: Blob | null;
  /** Голосовая заметка: оригинал речи, а не то, что расслышал телефон. */
  audio?: {
    blob: Blob; seconds: number; mime: string; peak?: number; measured?: boolean;
    /** Пик по САМОМУ файлу — см. `filePeak` в voiceNote. `null` = декодировать не вышло. */
    filePeak?: number | null;
    /** Человека предупредили о немой записи, и он выбрал отправить как есть. */
    silentAck?: boolean;
    /** Что сказала о себе звуковая дорожка — см. `TrackState` в voiceNote. */
    track?: { muted: boolean; readyState: string; label: string; everMuted: boolean } | null;
    /** Каким путём открыт микрофон — см. `MicSource` в voiceNote. */
    source?: string;
    /** Чем кончился запрос разрешения у системы — см. `micGate` в voiceNote. */
    micGate?: string;
    /** Что система думает о доступе к микрофону — см. `MicAccess` в voiceNote. */
    access?: { permission: string; inputs: number; named: number } | null;
  } | null;
  context?: Record<string, unknown>;
}

/**
 * Исход отправки. Раньше возвращался просто boolean, и три разных исхода
 * схлопывались в два: «репорт ушёл, но запись не загрузилась» выглядело ровно
 * как полный успех. Человек видел «спасибо», был уверен, что рассказал голосом,
 * и повторял попытку вслепую (репорт Rulon: «непонятно, ушло или нет»).
 */
export interface SendResult {
  /** Строка в БД создана — репорт у нас. */
  ok: boolean;
  /** Не ушло сейчас, но сохранено и уйдёт при связи. Написанное не пропало. */
  queued: boolean;
  /** Запись была и долетела до хранилища. */
  audioSent: boolean;
  /** Запись была, но НЕ долетела — сказать об этом прямо. */
  audioLost: boolean;
  reportId?: string;
  shotSent?: boolean;
  shotLost?: boolean;
}

function newFeedbackReportId(): string {
  const uuid = (globalThis as any).crypto?.randomUUID?.() as string | undefined;
  if (uuid) return uuid;
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (c) => {
    const r = Math.floor(Math.random() * 16);
    return (c === 'x' ? r : (r & 3) | 8).toString(16);
  });
}

/**
 * Ограничить ожидание. Ни у одной загрузки тайм-аута не было, а вложения весят
 * мегабайты: на слабой связи спиннер «Отправка…» висел бесконечно и человек не
 * знал, что делать («подвисает на стадии отправки» — репорт тестировщика,
 * v1.170). Лучше отдать репорт без вложения и честно сказать об этом, чем
 * держать человека у неподвижного экрана.
 */
function withTimeout<T>(p: PromiseLike<T>, ms: number, onTimeout: T): Promise<T> {
  return new Promise<T>((resolve) => {
    let done = false;
    const settle = (v: T) => { if (!done) { done = true; clearTimeout(t); resolve(v); } };
    const t = setTimeout(() => settle(onTimeout), ms);
    // PromiseLike, а не Promise: билдер запроса Supabase — thenable без .catch,
    // поэтому обработчик отказа передаём вторым аргументом then.
    p.then((v) => settle(v), () => settle(onTimeout));
  });
}

import { gameVersionLabel } from '@/src/constants/gameVersions';
import { readFeedbackGameState } from '@/src/services/feedbackGameState';

const INSERT_MS = 12000;

/**
 * 🔴 ДУБЛЬ ПО ПЕРВИЧНОМУ КЛЮЧУ — ПОДТВЕРЖДЁННАЯ ДОСТАВКА, А НЕ ОТКАЗ.
 *
 * id строки генерит клиент один раз (`reportId`), поэтому когда insert на самом
 * деле успел, а подтверждение потерялось по тайм-ауту, повторная вставка той же
 * строки упирается в Postgres 23505 по `app_feedback_pkey` — в живой схеме
 * это единственный constraint (PRIMARY KEY(id)). Раньше такой ответ читался как
 * неудача: строка лежала в очереди бесконечно, а репорт был в базе.
 * Чужой 23505 (любой другой constraint) успехом НЕ считается: имя
 * `app_feedback_pkey` обязано быть в error.constraint либо в тексте
 * message/details.
 */
function isDeliveredDuplicate(error: any): boolean {
  if (!error || String(error.code) !== '23505') return false;
  if (typeof error.constraint === 'string') return error.constraint === 'app_feedback_pkey';
  const text = `${error.message ?? ''} ${error.details ?? ''}`;
  return text.includes('app_feedback_pkey');
}

const INSERT_TIMEOUT = 'insert-timeout';

/**
 * 🔴 СКОЛЬКО ЖДАТЬ ЗАЛИВКУ ВЛОЖЕНИЯ — ОТ РАЗМЕРА, А НЕ ПЛОСКОЙ КОНСТАНТОЙ.
 *
 * Стояло 12 000 на скриншот и 25 000 на запись, независимо от веса файла, и это не
 * сходится с арифметикой: 500 КБ на слабой мобильной связи в 50 кбит/с — это 80 секунд,
 * то есть тайм-аут срабатывал бы на ИСПРАВНОЙ сети.
 *
 * Что так и было, видно по хранилищу: замер 20.08.2026 нашёл в бакете скриншотов ЧЕТЫРЕ
 * осиротевших файла — они долиты, но ни в одной строке репорта на них нет ссылки. Это и
 * есть брошенная по тайм-ауту заливка, которая потом всё-таки дошла: файл лежит, а
 * человеку сказано «не загрузилось».
 *
 * Базовые 10 с плюс 60 мс на килобайт, дальше потолок: спиннер сверх него человек всё
 * равно читает как «зависло», и лучше отдать репорт без вложения, чем держать его у
 * неподвижного экрана.
 */
function uploadMs(bytes: number, cap: number): number {
  return Math.min(cap, 10000 + Math.round((bytes / 1024) * 60));
}
const SHOT_CAP_MS = 30000;
const AUDIO_CAP_MS = 45000;   // запись — это сам репорт, ей ждём дольше скриншота

export async function sendFeedback(args: SendArgs): Promise<SendResult> {
  const reportId = newFeedbackReportId();
  const hadAudio = !!args.audio?.blob;
  const hadShot = !!args.shot;
  let shotSent = false;
  /**
   * ⏱ СКОЛЬКО ЖДАЛ ЧЕЛОВЕК — ПО ЭТАПАМ, В САМ РЕПОРТ (задача 3a7f4077). Денис: «отправка иногда ждёт
   * 10–20 с». Замер 29.10: в контексте 7 отзывов за 14 дней нет ни одного времени — чинить было не по чему.
   * `send_ms`: shot и audio — загрузка вложений, pre — всё до записи строки. Саму запись строка о себе
   * не знает: её время — разница между pre и тем, что человек видел (снаружи).
   */
  const t0 = Date.now();
  let shotMs: number | null = null;
  let audioMs: number | null = null;
  try {
    const supabase = getSupabase();
    const person = (globalThis as any).__psygames_active_person as string | undefined;
    /**
     * Приватный ключ установки (контракт bugfix README §PsyGames). Сервер
     * удаляет его из context и хранит только хэш — по нему человек читает ответы
     * команды на свои репорты. Без secure random ключа нет, репорт уходит как раньше.
     */
    const author = await activeFeedbackCredential();

    let app_version: string | null = null;
    try {
      const Constants = (await import('expo-constants')).default;
      app_version = (Constants.expoConfig?.version || '').slice(0, 32) || null;
    } catch {}
    const hostVersion = args.context?.app_version;
    if (typeof hostVersion === 'string' && hostVersion.trim()) {
      app_version = hostVersion.trim().slice(0, 32);
    }

    const putFile = (
      bucket: string, name: string, blob: Blob, contentType: string, capMs: number,
    ): Promise<string> => {
      const alternate = altBaseName();
      const primary = alternate === 'direct' ? 'relay' : 'direct';
      const timeoutMs = uploadMs(blob.size, capMs);
      return uploadWithRetry(async (client, retry) => {
        // On iOS bypass WKWebView for this one upload. The bucket only grants
        // INSERT; a client HEAD would not distinguish missing from forbidden.
        if (bucket === SHOT_BUCKET) {
          const result = await uploadNativeFeedbackShot(retry ? alternate : primary, name, blob, timeoutMs);
          if (result !== null) {
            shotTransport = 'native';
            return result;
          }
          shotTransport = 'web';
        }
        return withTimeout<string>(
          client.storage.from(bucket).upload(name, blob, { contentType, upsert: false })
            .then(({ error }: any) => {
              if (!error) return 'ok';
              if ([error.code, error.error, error.statusCode, error.message].some(
                (code) => typeof code === 'string' && isExistingUpload(code),
              )) return 'err:KeyAlreadyExists';
              return `err:${String(error?.message ?? error).slice(0, 120)}`;
            }),
          timeoutMs, 'timeout',
        );
      }, supabase, altSupabase, alternate);
    };

    // 1) Скриншот в приватный бакет (если снялся). Ошибка загрузки не отменяет фидбек.
    let shot_path: string | null = null;
    let shot_up: string | null = null;
    let shotTransport: 'native' | 'web' | null = null;
    const shot_bytes = args.shot ? args.shot.size : null;
    if (args.shot) {
      const name = `${new Date().toISOString().slice(0, 10)}/${feedbackUploadId()}.jpg`;
      const ts = Date.now();
      shot_up = await putFile(SHOT_BUCKET, name, args.shot, 'image/jpeg', SHOT_CAP_MS);
      shotMs = Date.now() - ts;
      if (shot_up.startsWith('ok')) {
        shot_path = name;
        shotSent = true;
      }
    }

    // 1b) Голосовая заметка — тем же правилом: не загрузилась, репорт всё равно
    // уходит. Но исход ОБЯЗАН вернуться наверх: если запись не долетела, а мы
    // показали «спасибо», человек уверен, что рассказал о проблеме голосом, —
    // и никто никогда не узнает, что до нас доехал только текст.
    let audio_path: string | null = null;
    /**
     * 🔴 ПОЧЕМУ ЗАПИСЬ НЕ ДОЕХАЛА — В САМ РЕПОРТ.
     *
     * Замер 20.08.2026: три заметки (495, 540 и 648 секунд) приехали с пустым
     * `audio_path`, и разбирать было НЕЧЕМ. Сироты в бакете отсутствуют — значит
     * заливка не доходила вовсе; размер тоже ни при чём (самый крупный файл за всё
     * время — 502 КБ при потолке бакета в 8 МБ). Дальше начинались догадки, потому
     * что ни размера блоба, ни причины отказа мы не сохраняли НИ РАЗУ.
     *
     * Теперь сохраняем: размер, исход и текст ошибки хранилища. Следующий такой
     * случай — один запрос к базе, а не второй заход археологии.
     */
    let audio_up: string | null = null;
    const audio_bytes = args.audio?.blob ? args.audio.blob.size : null;
    if (args.audio?.blob) {
      try {
        const { extFor, AUDIO_MAX_BYTES } = await import('@/src/services/voiceNote');
        if (args.audio.blob.size > AUDIO_MAX_BYTES) {
          // Потолок бакета известен заранее — незачем ждать отказ хранилища молча.
          audio_up = 'too_big';
        } else {
          const name = `${new Date().toISOString().slice(0, 10)}/${Math.random().toString(36).slice(2)}.${extFor(args.audio.mime)}`;
          const ta = Date.now();
          audio_up = await putFile(AUDIO_BUCKET, name, args.audio.blob, args.audio.mime, AUDIO_CAP_MS);
          audioMs = Date.now() - ta;
          if (audio_up.startsWith('ok')) audio_path = name;
        }
      } catch (e: any) {
        audio_up = `threw:${String(e?.message ?? e).slice(0, 120)}`;
      }
    }

    // 2) Сам фидбек
    const row = {
      id: reportId,
      person: person || null,
      kind: args.kind,
      message: args.message.slice(0, 4000),
      screen: (args.screen || '').slice(0, 200) || null,
      game_id: (args.gameId || '').slice(0, 64) || null,
      /**
       * 🔴 РЕДАКЦИЯ ЭКРАНА, А НЕ ТОЛЬКО ВЕРСИЯ СБОРКИ. Версия приложения
       * отвечает на «когда», но не на «что тогда было в этом упражнении».
       * Репорт Вали 19.08.2026 «всё поплыло» пришёл на сборке 1.204.0 — и по
       * нему нельзя было сказать, какая тогда была сортировка товаров, потому
       * что за одну сборку экраны переписывались по несколько раз.
       *
       * Берётся из сгенерированного реестра (`scripts/gen-game-versions.mjs`),
       * то есть из тех же штампов, что стоят первой строкой экранов.
       */
      game_ver: gameVersionLabel(args.gameId),
      app_version,
      platform: typeof args.context?.platform === 'string' && args.context.platform.trim()
        ? args.context.platform.trim().slice(0, 64)
        : detectPlatform(),
      device_id: await getDeviceId(),
      shot_path,
      audio_path,
      context: {
        ...withoutFeedbackAuthorKey(args.context),
        /**
         * Живое состояние экрана (режим/уровень партии/размер/вариант) — публикует
         * сама игра (feedbackGameState). Бага «Ур.45/8» разбиралась по скрину,
         * потому что режим в репорте отсутствовал вовсе.
         */
        ...(readFeedbackGameState() ? { game_state: readFeedbackGameState() } : {}),
        /**
         * Траектория и консоль (контракт §3.1, приём багфикс-чата): 20 последних
         * шагов (экраны + game_state-ярлыки) и 10 последних console.error. «Ур.45/8»
         * разбирался час без пути до бага — крошки дают путь, ошибки — то, что
         * в живом WebView никто никогда не увидит.
         */
        steps: readCrumbs(),
        console_errors: readConsoleErrors(),
        viewport: detectViewport(),
        /**
         * 🔴 ЗАЩИЩЁННЫЙ ЛИ КОНТЕКСТ. Без этого поля целый класс дефектов
         * неразличим в базе.
         *
         * 📍 ЗАМЕР 06.09.2026 по 105 голосовым заметкам: 86 из них (82 %) —
         * цифровая тишина, и делится это не по версии, а по УСТРОЙСТВУ.
         * У устройств со старым идентификатором тишины 0 из 15, у устройств с
         * идентификатором вида `d-…` — 86 из 90 (96 %).
         *
         * `d-` — это ЗАПАСНОЙ идентификатор, который берётся, когда нет
         * `crypto.randomUUID` (см. `getDeviceId`). А `randomUUID` недоступен
         * ровно там, где страница не является защищённым контекстом — и там же
         * браузер калечит `getUserMedia`. То есть немой микрофон и странный
         * идентификатор — не два дефекта, а ОДИН: контекст незащищён.
         *
         * Идентификатор оказался случайным индикатором. Теперь мерим прямо.
         */
        secure_ctx: typeof globalThis.isSecureContext === 'boolean' ? globalThis.isSecureContext : null,
        has_random_uuid: typeof (globalThis as { crypto?: { randomUUID?: unknown } }).crypto?.randomUUID === 'function',
        has_media_devices: typeof (globalThis as { navigator?: { mediaDevices?: unknown } }).navigator?.mediaDevices === 'object',
        /**
         * 🔴 СЕТЕВОЙ СЛЕД. Жалоба «работает только с впн» пришла ТРИ РАЗА —
         * 01.08 (v1.165), 05.08 (v1.183), 18.08 (v1.203). После первой сделан
         * релей sb.asibots.pro, и он не помог, но понять почему было нечем: ни
         * один репорт не нёс, каким адресом доехал. Три жалобы, ноль данных.
         *
         * net_base — direct или relay. net_how — почему именно он: проба,
         * запомненный выбор или сбой чтения. net_queued — сколько отзывов
         * лежало в офлайн-очереди ДО этого: больше нуля значит, что прошлые
         * отправки не доходили, даже если этот доехал.
         */
        ...netTrace(),
        net_queued: await queuedCount(),
        send_ms: { shot: shotMs, audio: audioMs, pre: Date.now() - t0 },
        // Судьба скриншота — по тем же причинам, что и записи: в бакете нашлись ЧЕТЫРЕ
        // осиротевших файла (долиты, но ни в одной строке на них нет ссылки), а понять
        // по репорту, что там случилось, было нельзя.
        ...(args.shot ? { shot_bytes, shot_up, shot_transport: shotTransport } : null),
        // audio_peak — пиковый уровень записи, 0..1. Нужен, чтобы немая заметка была
        // видна В БАЗЕ, а не только человеку: две Валины записи приехали на −91 дБ
        // (цифровая тишина), и по метаданным это было не отличить от нормальной.
        // audio_measured — отработал ли анализатор вообще. Без него `audio_peak: 0`
        // читается и как «тишина», и как «замерить не вышло», а это разные диагнозы.
        // audio_bytes/audio_up — размер и исход заливки, см. пояснение выше.
        ...(args.audio ? {
          audio_seconds: args.audio.seconds,
          // audio_mime — в каком контейнере пришла запись. Доезжать до базы он
          // перестал незаметно (нашёл гейт на полноту полей): по строке нельзя
          // было отличить webm/opus от mp4, а расшифровка спотыкается именно об это.
          audio_mime: args.audio.mime ?? null,
          audio_peak: args.audio.peak ?? null,
          // 🔴 audio_file_peak — пик по САМОМУ ФАЙЛУ, а не по потоку рядом с ним.
          // Замер 05.09.2026: 34 отзыва `.m4a`, у ВСЕХ `audio_peak: 0` и у 32 из них
          // `audio_measured: false` — то есть по базе нельзя было отличить «тишина»
          // от «мерить было нечем», и заслон молчал. Скачанные файлы оказались
          // цифровой тишиной (ffmpeg volumedetect: −91,0 дБ). Это поле снимает
          // вопрос на стороне телефона, до заливки. `null` — декодера не нашлось.
          audio_filePeak: args.audio.filePeak ?? null,
          // 🔴 audio_silent_ack — предупредили ли человека. Без него «отправил, зная
          // что тихо» и «мы промолчали» выглядят в базе одинаково, а это ровно тот
          // вопрос, ради которого заслон и ставился.
          audio_silent_ack: args.audio.silentAck ?? null,
          audio_measured: args.audio.measured ?? null,
          // audio_track — прямой ответ устройства о микрофоне: `muted` значит
          // «система звук не отдаёт», `ended` — дорожку отобрали на ходу. Пик
          // это НАШ вывод из сэмплов, а здесь говорит само устройство, и на
          // OnePlus 8 Pro (13 немых записей из 16) отличить одно от другого
          // можно только так.
          audio_track: args.audio.track ?? null,
          // audio_source — каким путём открыт микрофон: сырым (обработка выключена)
          // или обычным. Замер 20.08.2026: из 16 устройств слышимую речь дало одно,
          // остальные — цифровую тишину на обычном пути. Сырой путь — гипотеза
          // починки, и без этого поля мы снова 13 дней не сможем сказать,
          // сработала она или нет. Вместе с audio_peak отвечает прямо.
          audio_source: args.audio.source ?? null,
          // audio_micGate — какой веткой пошёл запрос разрешения: моста нет,
          // выдано или отказано. Без него первый же неудачный отчёт не даёт
          // отличить «мост не встал» от «человек отказал», а это разные починки.
          audio_micGate: args.audio.micGate ?? null,
          // audio_access — прямой ответ системы: выдан ли доступ к микрофону и
          // видит ли браузер ИМЕНА устройств (имена появляются ровно при выданном
          // доступе). 21.08.2026 первый отчёт на 1.210.0 показал, что сырой
          // микрофон дал ту же тишину, а дорожка пришла с ПУСТЫМ label — то есть
          // спрашивать надо не про обработку звука, а про сам доступ.
          audio_access: args.audio.access ?? null,
          audio_bytes, audio_up,
        } : null),
        /**
         * Ключ автора — последним: входящий context не должен перезаписать его
         * чужим значением. Только сюда: ни в game_state, ни в ошибки, ни в URL.
         */
        ...(author ? { bugfix_author_key: author.key } : null),
      },
    };
    const insertError = await withTimeout<any>(
      supabase.from('app_feedback').insert(row).then(({ error }: any) => error ?? null),
      INSERT_MS, INSERT_TIMEOUT,   // не ответили вовремя — считаем недоставленным и кладём в очередь
    );
    // См. isDeliveredDuplicate: дубль первичного ключа — доехавшая первая попытка.
    if (isDeliveredDuplicate(insertError)) {
      flushFeedbackQueue();   // связь есть — дошлём то, что копилось
      return { ok: true, queued: false, audioSent: !!audio_path, audioLost: hadAudio && !audio_path, reportId, shotSent, shotLost: hadShot && !shotSent };
    }
    if (insertError) {
      await queueFeedback(row, insertError === INSERT_TIMEOUT ? 'insert-failed-or-timeout'
        : feedbackErrorText(insertError.message ?? insertError, author?.key, 120), author?.scope);
      // Запись уже в хранилище и путь уехал в очередь вместе со строкой —
      // с точки зрения человека голос не потерян, просто ждёт связи.
      return { ok: false, queued: true, audioSent: !!audio_path, audioLost: hadAudio && !audio_path, reportId, shotSent, shotLost: hadShot && !shotSent };
    }
    flushFeedbackQueue();   // связь есть — дошлём то, что копилось
    return { ok: true, queued: false, audioSent: !!audio_path, audioLost: hadAudio && !audio_path, reportId, shotSent, shotLost: hadShot && !shotSent };
  } catch {
    return { ok: false, queued: false, audioSent: false, audioLost: hadAudio, reportId, shotSent, shotLost: hadShot && !shotSent };
  }
}

/**
 * v1.170: очередь недоставленных отзывов.
 *
 * ЗАЧЕМ. Репорт тестировщицы: «не отправляется обратная связь без включенного
 * vpn». Раньше неудачная отправка означала, что написанное ПРОПАЛО — человек
 * набрал текст, нажал отправить, получил отказ и потерял сообщение. Для канала,
 * по которому мы единственным способом узнаём о проблемах, это недопустимо.
 * Запасной адрес (см. supabase.ts) закрывает блокировку, очередь закрывает
 * всё остальное: нет сети в метро, самолётный режим, упал сервер.
 *
 * В очередь кладём строку целиком, ВМЕСТЕ с shot_path/audio_path. В v1.170 эти
 * два поля здесь отбрасывались «чтобы не хранить вложения» — ошибка: сами файлы
 * в эту структуру никогда не попадали, тут лежат только пути, а файлы к этому
 * моменту УЖЕ загружены в хранилище. Отбрасывая путь, мы выкидывали
 * единственную ссылку на существующую запись: голос оставался в бакете
 * сиротой, а до нас доезжал текст без него.
 */
const FEEDBACK_QUEUE_KEY = 'psygames_feedback_queue';
const REPLY_SCOPE = '__bugfix_reply_scope';
/**
 * 🔴 СЧЁТЧИК ПОТЕРЯННЫХ НАВСЕГДА. Очередь обрезается по `QUEUE_MAX`, и до сих пор
 * лишнее просто исчезало: `slice(-QUEUE_MAX)` молча выбрасывал самые старые.
 * Человек при этом видел «сохранено, дошлём», а сообщение переставало
 * существовать. Теперь выброшенное считается и уезжает с первым же дошедшим
 * отзывом — иначе «до нас не дошло» и «мы это выкинули» неразличимы.
 */
const FEEDBACK_DROPPED_KEY = 'psygames_feedback_dropped';

/** Длина офлайн-очереди отзывов — сколько прошлых отправок не дошло. */
async function queuedCount(): Promise<number> {
  try {
    const raw = await AsyncStorage.getItem(FEEDBACK_QUEUE_KEY);
    return raw ? (JSON.parse(raw) as unknown[]).length : 0;
  } catch { return 0; }
}
const QUEUE_MAX = 20;

async function queueFeedback(row: Record<string, unknown>, why?: string, scope?: string): Promise<void> {
  try {
    const raw = await AsyncStorage.getItem(FEEDBACK_QUEUE_KEY);
    const list: Record<string, unknown>[] = raw ? JSON.parse(raw) : [];
    /**
     * 🔴 ШТАМП ЗАДЕРЖКИ. Раньше строка ложилась в очередь как есть, и когда она
     * наконец доезжала, у неё стояло время ВСТАВКИ, а не время, когда человек
     * нажал «отправить». Отзыв, пролежавший трое суток, выглядел свежим, и по
     * данным нельзя было понять ни что связь рвалась, ни насколько надолго.
     * `queued_at` кладём в `context` — это единственное поле, которое доезжает
     * до базы целиком и не требует миграции.
     */
    const ctx = (row.context && typeof row.context === 'object' ? row.context : {}) as Record<string, unknown>;
    // The offline queue carries a local installation marker, never the key.
    // Old entries had no marker and must never acquire a new identity on retry.
    const queued = { ...row, context: {
      ...withoutFeedbackAuthorKey(ctx), queued_at: new Date().toISOString(), queue_attempts: 0, queue_why: why ?? null,
    }, ...(scope ? { [REPLY_SCOPE]: scope } : null) };
    list.push(queued);
    const kept = list.slice(-QUEUE_MAX);
    const dropped = list.length - kept.length;
    if (dropped > 0) {
      const was = Number((await AsyncStorage.getItem(FEEDBACK_DROPPED_KEY)) || 0);
      await AsyncStorage.setItem(FEEDBACK_DROPPED_KEY, String(was + dropped));
    }
    await AsyncStorage.setItem(FEEDBACK_QUEUE_KEY, JSON.stringify(kept));
  } catch { /* не смогли сохранить — хуже уже не сделаем */ }
}

/** Дослать накопившееся. Тихо: человек про очередь ничего не знает. */
export async function flushFeedbackQueue(): Promise<number> {
  try {
    const raw = await AsyncStorage.getItem(FEEDBACK_QUEUE_KEY);
    const list: Record<string, unknown>[] = raw ? JSON.parse(raw) : [];
    if (!list.length) return 0;
    const supabase = getSupabase();
    const author = list.some((row) => typeof row[REPLY_SCOPE] === 'string')
      ? await activeFeedbackCredential() : null;
    const left: Record<string, unknown>[] = [];
    let sent = 0;
    /**
     * 🔴 СКОЛЬКО МЫ ВЫБРОСИЛИ — ДОЕЗЖАЕТ С ПЕРВЫМ ЖЕ ДОШЕДШИМ. Иначе о потерях
     * знает только телефон, а он нам ничего не рассказывает. Счётчик обнуляется
     * ТОЛЬКО после подтверждённой доставки: не дошло — цифра не потеряна.
     */
    const dropped = Number((await AsyncStorage.getItem(FEEDBACK_DROPPED_KEY)) || 0);
    let droppedReported = false;

    for (const row of list) {
      const ctx = (row.context && typeof row.context === 'object' ? row.context : {}) as Record<string, unknown>;
      const queuedAt = typeof ctx.queued_at === 'string' ? Date.parse(ctx.queued_at) : NaN;
      row.context = {
        ...withoutFeedbackAuthorKey(ctx),
        queue_attempts: Number(ctx.queue_attempts ?? 0) + 1,
        // Задержка доставки в секундах: по ней видно, что связь рвалась, и насколько.
        queued_seconds: Number.isNaN(queuedAt) ? null : Math.round((Date.now() - queuedAt) / 1000),
        ...(dropped > 0 && !droppedReported ? { queue_dropped_total: dropped } : {}),
      };
      const { [REPLY_SCOPE]: scope, ...wireRow } = row;
      if (author && scope === author.scope) {
        wireRow.context = { ...(row.context as Record<string, unknown>), bugfix_author_key: author.key };
      }
      const { error } = await supabase.from('app_feedback').insert(wireRow);
      if (error && !isDeliveredDuplicate(error)) {
        // Причину последнего отказа держим при строке: без неё повторные
        // неудачи неразличимы, и чинить нечего.
        row.context = { ...(row.context as Record<string, unknown>),
          queue_last_error: feedbackErrorText(error.message ?? error, author?.key, 200) };
        left.push(row);
      } else {
        // Дубль первичного ключа — строка уже в базе (первая попытка доехала,
        // подтверждение потерялось): считаем доставленной, в очередь не вернём.
        sent++;
        if (dropped > 0) droppedReported = true;
      }
    }
    await AsyncStorage.setItem(FEEDBACK_QUEUE_KEY, JSON.stringify(left));
    if (droppedReported) await AsyncStorage.setItem(FEEDBACK_DROPPED_KEY, '0');
    return sent;
  } catch {
    return 0;
  }
}
