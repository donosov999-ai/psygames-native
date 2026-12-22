/**
 * /whats-new — история версий + кнопка «Проверить обновления»
 * (запрос Дениса 23.07: «после обновления список что нового + история версий»).
 */
import React from 'react';
import { Linking, ScrollView, StyleSheet, Text, TouchableOpacity, View } from 'react-native';
// ⚠️ Alert — НЕ из react-native: в вебе (а Android у нас WebView) он пустой метод.
import { Alert } from '@/src/services/alert';
import { FAB_CLEARANCE } from '@/src/services/fabPosition';
import { SafeAreaView } from 'react-native-safe-area-context';
import { Ionicons } from '@expo/vector-icons';
import { goBackOrHome } from '@/src/utils/nav';
import { useTheme } from '@/src/contexts/ThemeContext';
import { useLanguage } from '@/src/contexts/LanguageContext';
import { isRTLLang } from '@/src/services/rtl';
import { WHATS_NEW } from '@/src/constants/whatsNew';
import { checkForUpdate, currentVersion, updateUrl } from '@/src/services/appUpdates';
import { recentReleaseNotes } from '@/src/services/releaseNotes';
import { postScreenModel, registerScreenActions } from '@/src/services/hostScreens';
import appConfig from '../app.json';

/**
 * Пункты версии на языке человека. Записи «что нового» лежат на двух языках (`e.ru`/`e.en`) —
 * долг двуязычных строк (`screen-language-fallback.test.ts`); одна развилка на разметку и модель.
 */
function entryItems(e: (typeof WHATS_NEW)[number], language: string): string[] {
  return language === 'ru' ? e.ru : e.en;
}

export default function WhatsNewScreen() {
  const { colors } = useTheme();
  const { t, language } = useLanguage();
  const [checking, setChecking] = React.useState(false);
  const [archiveOpen, setArchiveOpen] = React.useState(false);
  const version = currentVersion();
  const recent = recentReleaseNotes(version === '0.0.0' ? appConfig.expo.version : version);
  const recentVersions = recent.map(e => `v${e.version}`);
  const archive = WHATS_NEW.filter(e => !recentVersions.includes(`v${e.version}`));

  /**
   * 🔴 ПОД ОБОЛОЧКОЙ «ЧТО НОВОГО» РИСУЕТ FLUTTER (задача 84df0687, `services/hostScreens.ts`).
   * Список версий — те же записи `WHATS_NEW`. «Проверить обновления» оболочка делает сама
   * (`AppUpdate`, запрос из Dart): у сайта нет CORS для WebView, и `checkForUpdate` страницы
   * в гибриде всегда отвечал бы «не удалось проверить».
   */
  const whatsNewKey = JSON.stringify({
    v: 1,
    title: t('whatsNewTitle'), archiveLabel: t('versionHistory'), done: t('setGotIt'),
    back: t('a11yBack'), backIcon: isRTLLang(language) ? 'arrow-forward' : 'arrow-back',
    primary: colors.primary,
    check: t('updCheckBtn'),
    recentVersions,
    entries: WHATS_NEW.map((e) => ({ version: `v${e.version}`, date: e.date, items: entryItems(e, language) })),
  });
  React.useEffect(() => { postScreenModel('/whats-new', JSON.parse(whatsNewKey)); }, [whatsNewKey]);
  React.useEffect(() => registerScreenActions('/whats-new', { back: () => goBackOrHome() }), []);

  const doCheck = async () => {
    setChecking(true);
    const info = await checkForUpdate();
    setChecking(false);
    if (!info) { Alert.alert(t('updCheckFailed')); return; }
    if (info.hasUpdate) {
      Alert.alert(
        `${t('updAvailable')} v${info.latest}`,
        t('updAvailableBody'),
        [
          { text: t('updLater'), style: 'cancel' },
          { text: t('updDownload'), onPress: () => Linking.openURL(updateUrl()).catch(() => {}) },
        ],
      );
    } else {
      Alert.alert(`✓ ${t('updLatest')}`, `v${currentVersion()}`);
    }
  };

  const card = (e: (typeof WHATS_NEW)[number]) => (
    <View key={e.version} testID={`whats-new-v${e.version}`} style={styles.card}>
      <Text accessibilityRole="header" style={[styles.ver, { color: colors.text }]}>{e.version}</Text>
      <Text style={[styles.date, { color: colors.textSecondary }]}>{e.date}</Text>
      {entryItems(e, language).map((it, i) => (
        <View key={i} style={styles.row}>
          <Text style={[styles.dot, { color: colors.primary }]}>•</Text>
          <Text style={[styles.item, { color: colors.text }]}>{it}</Text>
        </View>
      ))}
    </View>
  );

  return (
    <SafeAreaView style={[styles.container, { backgroundColor: colors.background }]}>
      <View style={styles.header}>
        <TouchableOpacity accessibilityRole="button" accessibilityLabel={t('a11yBack')}
          style={[styles.backBtn, { backgroundColor: colors.surface }]} onPress={() => goBackOrHome()}>
          <Ionicons name={isRTLLang(language) ? 'arrow-forward' : 'arrow-back'} size={24} color={colors.text} />
        </TouchableOpacity>
        <Text accessibilityRole="header" style={[styles.title, { color: colors.text }]}>{t('whatsNewTitle')}</Text>
        <View style={{ width: 44 }} />
      </View>

      <ScrollView contentContainerStyle={styles.scroll} showsVerticalScrollIndicator={false}>
        {recent.map(card)}
        <TouchableOpacity testID="whats-new-archive" accessibilityRole="button"
          accessibilityState={{ expanded: archiveOpen }} style={styles.secondary}
          onPress={() => setArchiveOpen(open => !open)}>
          <Ionicons name={archiveOpen ? 'chevron-up' : 'chevron-down'} size={17} color={colors.text} />
          <Text style={[styles.secondaryText, { color: colors.text }]}>{t('versionHistory')}</Text>
        </TouchableOpacity>
        <TouchableOpacity
          accessibilityRole="button" onPress={doCheck} disabled={checking}
          style={[styles.secondary, { opacity: checking ? 0.6 : 1 }]}>
          <Ionicons name="refresh" size={17} color={colors.text} />
          <Text style={[styles.secondaryText, { color: colors.text }]}>
            {checking ? '…' : t('updCheckBtn')}
          </Text>
        </TouchableOpacity>
        {archiveOpen && archive.map(card)}
      </ScrollView>
      <TouchableOpacity testID="whats-new-done" accessibilityRole="button" onPress={() => goBackOrHome()}
        style={[styles.done, { backgroundColor: colors.primary }]}>
        <Text style={styles.doneText}>{t('setGotIt')}</Text>
      </TouchableOpacity>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1 },
  header: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', paddingHorizontal: 20, paddingVertical: 16 },
  backBtn: { width: 48, height: 48, borderRadius: 24, justifyContent: 'center', alignItems: 'center' },
  title: { flex: 1, textAlign: 'center', fontSize: 23, fontWeight: '800' },
  scroll: { padding: 18, gap: 14, maxWidth: 560, alignSelf: 'center', width: '100%', paddingBottom: FAB_CLEARANCE },
  secondary: { minHeight: 48, flexDirection: 'row', gap: 8, alignItems: 'center', paddingVertical: 8 },
  secondaryText: { flex: 1, fontSize: 15, fontWeight: '600' },
  done: { alignSelf: 'center', minHeight: 48, paddingVertical: 12, paddingHorizontal: 24, margin: 12, borderRadius: 24, justifyContent: 'center' },
  doneText: { color: '#fff', textAlign: 'center', fontSize: 15, fontWeight: '800' },
  card: { paddingBottom: 10, gap: 8 },
  ver: { fontSize: 25, fontWeight: '800' },
  date: { fontSize: 13, marginBottom: 4 },
  row: { flexDirection: 'row', gap: 8, alignItems: 'flex-start' },
  dot: { fontSize: 13, fontWeight: '900', lineHeight: 18 },
  item: { fontSize: 16, lineHeight: 23, flex: 1 },
});
