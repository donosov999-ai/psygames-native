// Resolve the registration shapes in the native route map. Unrecognized or
// ambiguous registrations stay unresolved, so the outcome audit still fails.
export function nativeOutcomeRegistrations(maps, dartSources) {
  const constants = new Map();
  const enums = new Map();
  function add(index, name, value) {
    if (!index.has(name)) index.set(name, new Set());
    index.get(name).add(value);
  }
  for (const source of dartSources) {
    for (const [, name, route] of source.matchAll(
      /^[ \t]*const\s+(?:String\s+)?(\w+)\s*=\s*'([^'\r\n]+)'\s*;/gm,
    )) {
      add(constants, name, route);
    }
    for (const [, name, values, body] of source.matchAll(
      /^enum\s+(\w+)\s*\{([^;]+);([\s\S]*?)^\}/gm,
    )) {
      const getter = body.match(/^\s*String get route => '([^']*\$name[^']*)';/m);
      const firstArgumentIsRoute = new RegExp(
        `\\bconst ${name}\\(\\s*this\\.route\\b`,
      ).test(body);
      const routes = getter && /^\s*\w+(?:\s*,\s*\w+)*\s*,?\s*$/.test(values)
        ? values.split(',').map(part => part.trim()).filter(Boolean)
            .map(value => getter[1].replaceAll('$name', value))
        : firstArgumentIsRoute
          ? [...values.matchAll(/^\s*\w+\s*\(\s*'(\/[^']+)'/gm)].map(match => match[1])
          : [];
      if (routes.length > 0 && routes.every(route => route.startsWith('/') && !route.includes('$'))) {
        add(enums, name, JSON.stringify(routes));
      }
    }
  }
  const screens = new Map();
  const alternateScreens = new Map();
  for (const source of maps) {
    const matches = [...source.matchAll(
      /^[ \t]*('(?:\/[^']+)'|\w+):\s*\([^\n]*?\)\s*=>\s*(?:const\s+)?(\w+)\s*\(/gm,
    )];
    for (const [index, match] of matches.entries()) {
      const [, key, type] = match;
      const values = constants.get(key);
      const route = key.startsWith("'") ? key.slice(1, -1)
        : values?.size === 1 ? [...values][0] : null;
      if (!route?.startsWith('/')) continue;
      if (type !== 'SoftEntryRoute' && type !== 'switch') {
        screens.set(route, type);
        continue;
      }
      const body = source.slice(match.index + match[0].length, matches[index + 1]?.index);
      if (type === 'SoftEntryRoute') {
        const intro = body.match(/^\s*intro:\s*\([^)]*\)\s*=>\s*(?:const\s+)?(\w+)\(/m)?.[1];
        const regular = body.match(/^\s*regular:\s*\([^)]*\)\s*=>\s*(?:const\s+)?(\w+)\(/m)?.[1];
        if (intro && intro === regular) screens.set(route, intro);
        continue;
      }
      const block = body.match(/^[^\n]*\{\s*\n([\s\S]*?)^\s*\},/m)?.[1];
      const arms = block?.split('\n').filter(line => line.trim()).map(line =>
        line.match(/^\s*(.+?)\s*=>\s*(?:const\s+)?(\w+)\([^\n]*\),\s*$/));
      if (!arms?.length || arms.some(arm => !arm)) continue;
      const defaults = arms.filter(arm => arm[1] === 'null' || arm[1] === '_');
      if (defaults.length !== 1) continue;
      screens.set(route, defaults[0][2]);
      alternateScreens.set(route, [...new Set(arms.map(arm => arm[2]))]
        .filter(screen => screen !== defaults[0][2]));
    }
    for (const [, , name, type] of source.matchAll(
      /^\s*for\s*\(final\s+(\w+)\s+in\s+(\w+)\.values\)\s*\n\s*\1\.route:\s*\([^\n]*?\)\s*=>\s*(?:const\s+)?(\w+)\(/gm,
    )) {
      const choices = enums.get(name);
      if (choices?.size !== 1) continue;
      for (const route of JSON.parse([...choices][0])) {
        if (!screens.has(route)) screens.set(route, type);
      }
    }
  }
  return { screens, alternateScreens };
}
