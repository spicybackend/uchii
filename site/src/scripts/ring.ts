// The docs index wears one focus ring, like the app's home screen: it starts on
// Install and moves to whichever card the mouse points at or the keyboard lands
// on. It only goes back to Install when the pointer leaves the cards altogether,
// so it never blinks off while crossing the gaps between them.
const bento = document.querySelector<HTMLElement>('[data-ring]');
if (bento) {
  const home = bento.querySelector<HTMLElement>('a.card.install');
  let here: HTMLElement | null = null;
  const move = (card: HTMLElement | null) => {
    if (!card || card === here) return;
    here?.classList.remove('here');
    card.classList.add('here');
    here = card;
  };
  bento.classList.add('ringed');
  move(home);
  for (const card of bento.querySelectorAll<HTMLElement>('a.card')) {
    // Touch has no hover: a tap just opens the page, so the ring stays put.
    card.addEventListener('pointerenter', (e) => e.pointerType !== 'touch' && move(card));
    card.addEventListener('focus', () => move(card));
  }
  bento.addEventListener('pointerleave', () => {
    if (!bento.contains(document.activeElement)) move(home);
  });
  bento.addEventListener('focusout', (e) => {
    if (!bento.contains(e.relatedTarget as Node | null)) move(home);
  });
}
