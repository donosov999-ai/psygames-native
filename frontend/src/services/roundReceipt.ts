// The receipt is tied to the exact object accepted and paid by session storage.
// It is not cached by game or profile: neither replays nor imports inherit it.
const credits = new WeakMap<object, number>();

export const rememberRoundCredit = (session: object, amount: number) => {
  credits.set(session, amount);
};
export const roundCreditOf = (session: object) => credits.get(session);
