type ComparableSession = {
  game_type: string;
  details?: Readonly<Record<string, unknown>> | null;
};

/// This is only a comparison/display bucket, never the persisted game type.
/// The grid still earns skill/progression under the normal `corsi` category.
export function sessionStatsType(session: ComparableSession): string {
  return session.game_type === 'corsi' && session.details?.layout === 'grid'
    ? 'corsi_grid'
    : session.game_type;
}

export function statsCatalogType(type: string): string {
  return type === 'corsi_grid' ? 'corsi' : type;
}
