/**
 * pet — питомец «Синапс» (портирован с промо-сайта psy-games.pro, NeuroPet.astro).
 *
 * Зачем отдельный сервис: стадию/шкалы считают ТРИ потребителя (экран /pet,
 * гуляющий оверлей WalkingPet, мини-аватар в шапке главной) — математика и
 * реплики живут в одном месте, чтобы стадия нигде не разъехалась.
 *
 * Метрика намеренно простая («сколько тренировок в домене»), без очков/весов:
 * питомец — мотиватор регулярности, а не вторая система скоринга (очки уже
 * есть — токены ⭐). Сессии берём ГЛОБАЛЬНО (без фильтра по профилю) — так же,
 * как экран статистики: Синапс один на устройство, «семейный» питомец.
 */
import AsyncStorage from '@react-native-async-storage/async-storage';
import { getSessions } from '@/src/services/api';
import { petLook, type PetLook } from '@/src/services/petLook';
import { GAMES, GameCategory } from '@/src/constants/games';

/** Тумблер «Питомец Синапс» в настройках (паттерн = getDevChatVisible в
 *  appFeedback.ts: '0' = скрыт, дефолт ВКЛ). Прячет только ГУЛЯЮЩЕГО питомца —
 *  экран /pet и мини-аватар в шапке остаются: они не «мешаются», это навигация. */
const PET_KEY = 'psygames_pet_on';
export async function getPetVisible(): Promise<boolean> {
  try { return (await AsyncStorage.getItem(PET_KEY)) !== '0'; } catch { return true; }
}
export async function setPetVisible(on: boolean): Promise<void> {
  try { await AsyncStorage.setItem(PET_KEY, on ? '1' : '0'); } catch {}
}

/**
 * ГУЛЯЕТ ЛИ ПИТОМЕЦ ПО ЭКРАНУ (решение Дениса 07.10.2026, задача ed85e191 — «питомец перекрывает
 * «Сегодня»»): по умолчанию НЕТ. Питомец при этом НЕ выключен: сидит у края над полосой, здоровается,
 * говорит, зевает и дремлет — нет только переходов по экрану. '1' — гуляет, как раньше.
 * ⚠️ Отдельный ключ, а не `psygames_pet_on`: первая правка (#251) прятала питомца целиком, и вместе
 * с прогулкой пропадали встреча и мелочи безделья — «сидит» ≠ «молчит».
 */
const WALK_KEY = 'psygames_pet_walk';
export async function getPetWalks(): Promise<boolean> {
  try { return (await AsyncStorage.getItem(WALK_KEY)) === '1'; } catch { return false; }
}
export async function setPetWalks(on: boolean): Promise<void> {
  try { await AsyncStorage.setItem(WALK_KEY, on ? '1' : '0'); } catch {}
}
/** Живое применение тумблера «Гуляет по экрану»: настройки шлют, питомец подхватывает сразу. */
export const PET_WALK_EVENT = 'psygames-pet-walk';

/** Масштаб гуляющего питомца (ползунок в настройках): 0.6×..1.8×, дефолт 1.
 *  Касается ТОЛЬКО прогулочного оверлея — аватар в шапке и экран /pet имеют
 *  свои фиксированные размеры (там масштаб решает раскладка, не вкус). */
const SCALE_KEY = 'psygames_pet_scale';
export const PET_SCALE_MIN = 0.6;
export const PET_SCALE_MAX = 1.8;
export const PET_SCALE_DEFAULT = 1;
const clampScale = (v: number) =>
  Math.min(PET_SCALE_MAX, Math.max(PET_SCALE_MIN, v));
export async function getPetScale(): Promise<number> {
  try {
    const v = parseFloat((await AsyncStorage.getItem(SCALE_KEY)) ?? '');
    return Number.isFinite(v) ? clampScale(v) : PET_SCALE_DEFAULT;
  } catch { return PET_SCALE_DEFAULT; }
}
export async function setPetScale(v: number): Promise<void> {
  try { await AsyncStorage.setItem(SCALE_KEY, String(clampScale(v))); } catch {}
}
/** Имя события DeviceEventEmitter для живого применения ползунка:
 *  настройки шлют новое значение, гуляющий питомец подхватывает без навигации. */
export const PET_SCALE_EVENT = 'psygames-pet-scale';
/** Живое применение тумблера «Питомец Синапс» (репорт Rulon: «переключатели
 *  не работают» — применялись только при смене экрана). */
export const PET_VISIBLE_EVENT = 'psygames-pet-visible';
/** Живое применение тумблера «Чат с разработчиками» (там же). */
export const DEVCHAT_VISIBLE_EVENT = 'psygames-devchat-visible';

/** Скин питомца: «cat» (канон, дефолт) · «robot» (прежний Синапс hi-res) ·
 *  «constellation» (semi-realistic, в UI подписан «Нейрон») · «auto» —
 *  эволюция по стадии (Искра=кот → Импульс=робот → Созвездие=Нейрон).
 *  Выбор на /pet, хранение глобальное (питомец один на устройство). */
const SKIN_KEY = 'psygames_pet_skin';
export type { PetSkin } from '@/src/components/pet/PetSprite';
export type PetSkinChoice = 'cat' | 'robot' | 'constellation' | 'auto';
export async function getPetSkinChoice(): Promise<PetSkinChoice> {
  try {
    const v = await AsyncStorage.getItem(SKIN_KEY);
    return v === 'robot' || v === 'constellation' || v === 'auto' ? v : 'cat';
  } catch { return 'cat'; }
}
/**
 * 🔴 РОСТ — ЭТО ВЗРОСЛЕЮЩИЙ КОТ, А НЕ ПОДМЕНА ПЕРСОНАЖА.
 *
 * Здесь стояло `stage >= 3 ? 'constellation' : stage === 2 ? 'robot' : 'cat'`:
 * питомец, за которым ухаживали, на десятой тренировке ПРЕВРАЩАЛСЯ в робота, а
 * на тридцатой — в созвездие. Денис 05.09.2026: «да надо взрослеющего кота».
 * Он прав и по сути: смена вида должна читаться как «мой кот вырос», а не как
 * «моего кота забрали и дали другого».
 *
 * Возраст теперь показывает ряд `care_age` — семь ступеней от котёнка до
 * взрослого кота (`services/petLook.ts`). Это ТОТ ЖЕ зверь, просто старше.
 *
 * ⚠️ ВТОРАЯ ПРИЧИНА, ЧИСТО ТЕХНИЧЕСКАЯ, И ОНА РЕШАЮЩАЯ. Шкалы внешности
 * нарисованы только коту. Пока `auto` на второй стадии отдавал робота, вся
 * забота переставала быть видимой у любого, кто прошёл десять тренировок, —
 * то есть у всех, кроме новичков. Ради кого тогда рисовались 56 кадров.
 *
 * Робот и Созвездие никуда не делись: их по-прежнему можно выбрать РУКАМИ на
 * экране /pet. Убран только автоматический подмен за спиной.
 */
export function resolvePetSkin(choice: PetSkinChoice, stage: PetStage): 'cat' | 'robot' | 'constellation' {
  if (choice !== 'auto') return choice;
  void stage;
  return 'cat';
}
/** Разрешённый скин (для точек показа, которым не нужен сам выбор). */
export async function getPetSkin(): Promise<'cat' | 'robot' | 'constellation'> {
  const choice = await getPetSkinChoice();
  if (choice !== 'auto') return choice;
  return resolvePetSkin(choice, (await getPetStats()).stage);
}
export async function setPetSkin(skin: PetSkinChoice): Promise<void> {
  try { await AsyncStorage.setItem(SKIN_KEY, skin); } catch {}
}

/** Надетый аксессуар (магазин, type 'pet'). Покупка — токенами профиля,
 *  надевание глобальное: питомец один на устройство, как и скин. */
const ACC_KEY = 'psygames_pet_acc';
export type { PetAccessory } from '@/src/components/pet/PetSprite';
export async function getPetAccessory(): Promise<'party_hat' | 'bow' | 'glasses' | 'bow_tie' | null> {
  try {
    const v = await AsyncStorage.getItem(ACC_KEY);
    return v === 'party_hat' || v === 'bow' || v === 'glasses' || v === 'bow_tie' ? v : null;
  } catch { return null; }
}
export async function setPetAccessory(acc: 'party_hat' | 'bow' | 'glasses' | 'bow_tie' | null): Promise<void> {
  try {
    if (acc) await AsyncStorage.setItem(ACC_KEY, acc);
    else await AsyncStorage.removeItem(ACC_KEY);
  } catch {}
}

/** Имя питомца (пустая строка = дефолтное «Синапс» из словаря). Глобальное. */
const NAME_KEY = 'psygames_pet_name';
export async function getPetName(): Promise<string> {
  try { return ((await AsyncStorage.getItem(NAME_KEY)) || '').trim().slice(0, 20); } catch { return ''; }
}
export async function setPetName(name: string): Promise<void> {
  try { await AsyncStorage.setItem(NAME_KEY, name.trim().slice(0, 20)); } catch {}
}

/** Кормление: стоит токенов, без дневного лимита (Денис 30.12.2026). Питомец «семейный», сытость общая,
 *  но платит активный профиль — его токены, его решение. */
export const PET_FEED_COST = 40;
const FED_KEY = 'psygames_pet_fed';
const dayStamp = (d: Date = new Date()) => { return `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`; };
export async function getFedToday(): Promise<boolean> {
  try { return (await AsyncStorage.getItem(FED_KEY)) === dayStamp(); } catch { return false; }
}
export async function markFedToday(): Promise<void> {
  try {
    await AsyncStorage.setItem(FED_KEY, dayStamp());
    await запомнитьКормление();
    await запомнитьВремяКормления();
  } catch {}
}

/**
 * ИСТОРИЯ ЗАБОТЫ — чтобы вид питомца было из чего считать (см. `petLook.ts`).
 *
 * До 05.09.2026 о кормлении хранился ОДИН факт: «кормили ли сегодня». По нему
 * нельзя отличить того, кого кормят каждый день, от того, кого вспомнили впервые
 * за месяц, — а Денис просил ровно это различие: «если жрёт много... или не
 * кормят». Поэтому рядом с флагом дня лежит список дней кормления за две недели.
 *
 * Список, а не счётчик: счётчик пришлось бы уменьшать по таймеру, а таймера в
 * приложении нет — оно живёт короткими заходами. Список сам стареет при чтении.
 */
const FED_LOG_KEY = 'psygames_pet_fed_log';
/** Сколько дней кормлений помнит облик (`getFedDays`); его же выгружает проба натива. */
export const PET_FED_WINDOW_DAYS = 14;
const ОКНО_ДНЕЙ = PET_FED_WINDOW_DAYS;

/** Метка дня → номер дня (целые сутки), чтобы считать разницу. */
function деньЧислом(stamp: string): number {
  const [y, m, d] = stamp.split('-').map(Number);
  return Math.floor(Date.UTC(y, (m || 1) - 1, d || 1) / 86400000);
}

async function запомнитьКормление(): Promise<void> {
  const дни = await прочитатьКормления();
  const сегодня = dayStamp();
  if (дни.includes(сегодня)) return;
  const свежие = [...дни, сегодня].slice(-ОКНО_ДНЕЙ * 2);
  try { await AsyncStorage.setItem(FED_LOG_KEY, JSON.stringify(свежие)); } catch {}
}

/**
 * ВРЕМЯ КАЖДОЙ КОРМЁЖКИ — по нему нативный векторный Синапс худеет и толстеет
 * (`flutter/lib/shell/pet_cat.dart`): две кормёжки в день — норма, с третьей вес растёт.
 * До шарика — три недели, поэтому журнал длинный; больше пяти раз в день вес не меняет —
 * шестая кормёжка дня заменяет пятую, иначе один вечер вытеснил бы память о неделях.
 */
export const PET_MEALS_KEY = 'psygames_pet_meals';
export const PET_MEALS_KEPT = 300;
async function запомнитьВремяКормления(): Promise<void> {
  let было: unknown = [];
  try { было = JSON.parse((await AsyncStorage.getItem(PET_MEALS_KEY)) ?? '[]'); } catch { /* испорчено — начинаем заново */ }
  const список = Array.isArray(было) ? было.filter((x) => typeof x === 'number' && Number.isFinite(x)) : [];
  const теперь = Date.now();
  if (список.filter((x) => dayStamp(new Date(x)) === dayStamp(new Date(теперь))).length >= 5) список.pop();
  await AsyncStorage.setItem(PET_MEALS_KEY, JSON.stringify([...список, теперь].slice(-PET_MEALS_KEPT)));
}

async function прочитатьКормления(): Promise<string[]> {
  try {
    const raw = await AsyncStorage.getItem(FED_LOG_KEY);
    const v = raw ? JSON.parse(raw) : [];
    return Array.isArray(v) ? v.filter((x) => typeof x === 'string') : [];
  } catch { return []; }
}

/**
 * Сколько дней из последних 14 питомца кормили.
 *
 * ⚠️ Старые устройства историю не вели. Там, где флаг «кормили сегодня» стоит, а
 * списка нет, засчитываем один день — иначе давний хозяин, кормивший кота вчера,
 * при обновлении разом увидел бы его отощавшим. Пустая история у нового
 * пользователя честно даёт ноль: его кот и правда ещё не кормлен.
 */
export async function getFedDays(): Promise<number> {
  const дни = await прочитатьКормления();
  const сегодня = деньЧислом(dayStamp());
  const свежих = new Set(
    дни.map(деньЧислом).filter((d) => сегодня - d < ОКНО_ДНЕЙ && сегодня - d >= 0),
  ).size;
  if (свежих === 0 && (await getFedToday())) return 1;
  return свежих;
}

/**
 * МЫТЬЁ. Денис назвал его в списке заботы («или не моют»), а действия такого в
 * приложении не было вовсе. Бесплатное и раз в сутки: это уход, а не покупка,
 * и брать за него токены значило бы штрафовать за заботу.
 */
const WASH_KEY = 'psygames_pet_washed_at';
export async function markWashed(): Promise<void> {
  try { await AsyncStorage.setItem(WASH_KEY, String(Date.now())); } catch {}
}

/** Дней с последнего мытья. Ни разу не мыли — 999 (кот грязный по умолчанию). */
export async function getDaysSinceWash(): Promise<number> {
  try {
    const raw = await AsyncStorage.getItem(WASH_KEY);
    const t = raw ? Number(raw) : NaN;
    if (!Number.isFinite(t)) return 999;
    return Math.max(0, (Date.now() - t) / 86400000);
  } catch { return 999; }
}

/** Маркер свежего рекорда: пишет api.saveSession, читает WalkingPet, чтобы
 *  питомец отпраздновал немедленно (не дожидаясь таймера болтовни). */
const RECORD_KEY = 'psygames_pet_record_at';
export async function markRecord(): Promise<void> {
  try { await AsyncStorage.setItem(RECORD_KEY, String(Date.now())); } catch {}
}
export async function consumeRecentRecord(maxAgeMs = 120000): Promise<boolean> {
  try {
    const raw = await AsyncStorage.getItem(RECORD_KEY);
    if (!raw) return false;
    const fresh = Date.now() - Number(raw) < maxAgeMs;
    await AsyncStorage.removeItem(RECORD_KEY);
    return fresh;
  } catch { return false; }
}

export type PetStage = 1 | 2 | 3;

// Имена стадий («Искра/Импульс/Созвездие», 1:1 с сайта COPY.stages в NeuroPet.astro)
// живут в словаре LanguageContext (ключи petStage1..petStage3) — рендер через t(`petStage${stage}`).

/**
 * Реплики питомца живут в petLines.ts (27 фраз × 12 языков, контекстные:
 * время суток / стадия / «вернулся» / «только что сыграл» + диалоги-цепочки).
 * Было 3 фразы с промо-сайта — примелькались за день.
 */
export { pickPetLine, pickPettedLine, pickRecordLine, pickSimpleLine } from '@/src/services/petLines';
export type { PetLine, PetLineCtx, PetSkill } from '@/src/services/petLines';

/** Обратная совместимость (экран /pet): случайная фраза без контекста. */
export function pickReaction(language: string): string {
  return pickSimpleLineImpl(language);
}
// Отдельное имя, чтобы не конфликтовать с re-export'ом выше (petLines
// импортирует из pet.ts только type PetStage — цикла значений нет).
import { pickSimpleLine as pickSimpleLineImpl } from '@/src/services/petLines';

export interface PetStats {
  /** Всего завершённых тренировок (сессий) на устройстве. */
  total: number;
  /** 4 шкалы 0..100 — как на сайте (память/внимание/логика/скорость). */
  skills: { memory: number; attention: number; logic: number; speed: number };
  level: number;
  stage: PetStage;
}

/**
 * Категория каталога → шкала питомца. Сайт показывает 4 шкалы
 * (memory/attention/logic/speed), каталог приложения живёт в 6 категориях
 * (v1.2.0), поэтому маппим:
 *  - memory/attention   → одноимённые шкалы;
 *  - intuition          → logic (риск/суждения — «обдумать», ближе к логике);
 *  - action             → speed (категория и подписана «Скорость и самоконтроль»);
 *  - recovery           → ни в одну шкалу (дыхание/отдых — не когнитивный домен),
 *                         но в общий счётчик тренировок входит.
 */
export const CATEGORY_TO_SKILL: Partial<Record<GameCategory, keyof PetStats['skills']>> = {
  memory: 'memory',
  attention: 'attention',
  logic: 'logic',
  intuition: 'logic',
  action: 'speed',
};

// game_type сессии → шкала. Строится один раз из каталога GAMES.
const GAME_TO_SKILL: Record<string, keyof PetStats['skills'] | undefined> = {};
for (const g of GAMES) GAME_TO_SKILL[g.id] = CATEGORY_TO_SKILL[g.category];

/** Стадия по числу тренировок: <10 Искра, <30 Импульс, дальше Созвездие.
 *  Сайт считает стадию иначе (среднее ОЧКОВ навыков ≥30/≥60 — у нас очков нет,
 *  только счётчик сессий), поэтому пороги переведены в тренировки: при нашей
 *  шкале min(100, n*4) средняя ≈30 достигается как раз к ~30 тренировкам;
 *  порог 10 для второй стадии ниже сознательно — ранний видимый рост цепляет. */
export function stageForTrainings(total: number): PetStage {
  return total >= 30 ? 3 : total >= 10 ? 2 : 1;
}

/** Считает шкалы/уровень/стадию из списка сессий (чистая функция — тестируемо). */
export function computePetStats(sessions: { game_type: string }[]): PetStats {
  const counts = { memory: 0, attention: 0, logic: 0, speed: 0 };
  for (const s of sessions) {
    const skill = GAME_TO_SKILL[s.game_type];
    if (skill) counts[skill] += 1;
  }
  const total = sessions.length;
  return {
    total,
    // Шкала = «наигранность домена»: 4 очка за тренировку, потолок 100 (25 сессий).
    skills: {
      memory: Math.min(100, counts.memory * 4),
      attention: Math.min(100, counts.attention * 4),
      logic: Math.min(100, counts.logic * 4),
      speed: Math.min(100, counts.speed * 4),
    },
    // Уровень растёт всегда (без потолка): 5 тренировок = +1 — длинная морковка
    // после того, как стадии закончились. Сайт делит на 3; у нас /5, чтобы
    // уровень питомца не обгонял уровень профиля от токенов.
    level: Math.floor(total / 5) + 1,
    stage: stageForTrainings(total),
  };
}

/** Свежие статы из реального лога сессий (AsyncStorage). Ошибка чтения = нулевой питомец. */
export async function getPetStats(): Promise<PetStats> {
  try {
    return computePetStats(await getSessions());
  } catch {
    return computePetStats([]);
  }
}

/**
 * ВИД ПИТОМЦА СЕЙЧАС — одним вызовом, для экрана питомца и ходящего кота.
 *
 * 🔴 ЗАЧЕМ ОБЩИЙ. Расчёт жил только в WalkingPet, а экран питомца писал «Сыт и
 * доволен» по одному флагу кормления. Отчёты тестировщика 08.09.2026 (622e217d,
 * d1264bfd): «кормлю каждый день, а он грустный» — грусть приходила с ДРУГОЙ
 * шкалы (неделя без мытья, перекорм), и ни одна подпись этого не говорила.
 * Теперь причина одна на оба места и показывается человеку словами.
 */
export async function currentPetLook(): Promise<PetLook> {
  const [fedDays, daysSinceWash, stats, ss] = await Promise.all([
    getFedDays(), getDaysSinceWash(), getPetStats(), getSessions(),
  ]);
  const last = ss.length ? ss[ss.length - 1]?.timestamp : null;
  const t = last ? Date.parse(last) : NaN;
  const daysSincePlay = Number.isFinite(t) ? (Date.now() - t) / 86400000 : 999;
  const шкалы = Object.values(stats.skills);
  return petLook({
    fedDays,
    daysSinceWash,
    daysSincePlay,
    stage: stats.stage,
    skillAvg: шкалы.reduce((a, b) => a + b, 0) / Math.max(1, шкалы.length),
  });
}
