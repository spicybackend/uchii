// Copy buttons on code wells. They are hidden in the page and shown here, so
// without JavaScript, or without a clipboard to write to, nobody meets a button
// that does nothing.

const copied = 'Copied';

// One quiet announcement for screen readers, shared by every button.
const announcer = document.createElement('p');
announcer.className = 'visually-hidden';
announcer.setAttribute('role', 'status');
document.body.append(announcer);

/** Selects the lines, so they can still be copied by hand if the clipboard says no. */
function select(el: Element) {
  const range = document.createRange();
  range.selectNodeContents(el);
  const selection = getSelection();
  selection?.removeAllRanges();
  selection?.addRange(range);
}

if (navigator.clipboard) {
  for (const button of document.querySelectorAll<HTMLButtonElement>('button[data-copy]')) {
    button.hidden = false;
    const label = button.querySelector<HTMLElement>('[data-copy-label]');
    const idle = label?.textContent ?? '';
    let timer = 0;
    button.addEventListener('click', async () => {
      const source = button.dataset.copy
        ? document.getElementById(button.dataset.copy)
        : button.closest('[data-code]')?.querySelector('code');
      if (!source) return;
      try {
        await navigator.clipboard.writeText(source.textContent ?? '');
      } catch {
        select(source);
        return;
      }
      button.dataset.state = 'done';
      if (label) label.textContent = copied;
      announcer.textContent = copied;
      clearTimeout(timer);
      timer = window.setTimeout(() => {
        delete button.dataset.state;
        if (label) label.textContent = idle;
        announcer.textContent = '';
      }, 2000);
    });
  }
}

export {};
