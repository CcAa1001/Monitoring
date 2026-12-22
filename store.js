const get = id => document.getElementById(id);
const qrPanel = get('qrPanel');
const gallery = get('gallery');
const pageUrl = qrPanel.querySelector('a').href;
const previews = [...document.querySelectorAll('.previews a')];
let current = 0;
let messageTimeout;

get('showqr').onclick = () => qrPanel.showModal();
get('shareBtn').onclick = async () => {
  if (navigator.share) {
    try {
      await navigator.share({title: document.title, url: pageUrl});
      return;
    } catch (error) {
      if (error.name === 'AbortError') return;
    }
  }
  try {
    await navigator.clipboard.writeText(pageUrl);
    get('notice').textContent = 'Tautan disalin';
    clearTimeout(messageTimeout);
    messageTimeout = setTimeout(() => get('notice').textContent = '', 2300);
  } catch {
    window.prompt('Salin tautan ini', pageUrl);
  }
};

function showPreview(index) {
  current = (index + previews.length) % previews.length;
  const link = previews[current];
  const image = gallery.querySelector('img');
  image.src = link.href;
  image.alt = link.querySelector('img').alt;
  gallery.querySelector('figcaption').textContent = link.textContent + ' · ' + (current + 1) + ' / ' + previews.length;
  if (!gallery.open) gallery.showModal();
}
previews.forEach((link, index) => link.onclick = event => {
  if (event.ctrlKey || event.metaKey || event.shiftKey) return;
  event.preventDefault();
  showPreview(index);
});
get('prev').onclick = () => showPreview(current - 1);
get('nextBtn').onclick = () => showPreview(current + 1);
gallery.onkeydown = event => {
  if (event.key === 'ArrowRight') showPreview(current + 1);
  if (event.key === 'ArrowLeft') showPreview(current - 1);
};
let startX;
gallery.ontouchstart = event => startX = event.touches[0].clientX;
gallery.ontouchend = event => {
  const distance = event.changedTouches[0].clientX - startX;
  if (Math.abs(distance) > 50) showPreview(current - Math.sign(distance));
};
for (const panel of [qrPanel, gallery]) {
  panel.querySelector('.close').onclick = () => panel.close();
  panel.onclick = event => {
    if (event.target === panel && !panel.matches(':hover')) panel.close();
  };
}
