// Shows the logged-in user's photo (or first initial) at the top corner.
(function () {
  const lib = document.createElement('script');
  lib.src = 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/dist/umd/supabase.js';
  lib.onload = async () => {
    const db = window.supabase.createClient('https://mxqdzdofrfhvdrzqvqop.supabase.co',
      'sb_publishable_DyBVTzLh2zwwZ-NGr0_3sg_q2loh_pN');
    const { data: { session } } = await db.auth.getSession();
    const nav = document.querySelector('nav');
    if (!session || !nav) return;
    document.querySelectorAll('nav a[href^="login.html"], a[href^="signup.html"]').forEach(a => a.remove());

    const user = session.user;
    const name = user.user_metadata.full_name || user.email;
    const link = document.createElement('a');
    link.href = 'profile.html';
    link.title = 'My account: ' + name;
    link.textContent = name.charAt(0).toUpperCase();
    link.style.cssText = 'display:inline-flex;align-items:center;justify-content:center;width:40px;height:40px;' +
      'margin-left:24px;border-radius:50%;background:#ff7a00;color:#08142b;font-weight:bold;' +
      'overflow:hidden;vertical-align:middle;text-decoration:none';
    (nav.lastElementChild || nav).appendChild(link);

    const hero = document.querySelector('.hero-content');
    if (hero) {
      const role = user.user_metadata.role;
      hero.querySelector('h1').textContent = 'Welcome back, ' + name.split(' ')[0];
      hero.querySelector('p').textContent = role === 'athlete'
        ? 'Keep your profile fresh and show what you can do.' : 'Discover your next talent.';

      const cards = [
        ...(role === 'athlete' ? [] : [['\ud83d\udd0d', 'Find athletes', 'Search by sport, position and location', 'search.html']]),
        ...(role === 'athlete' ? [['\ud83c\udfac', 'My posts', 'Upload photos and videos', 'media.html']] : []),
        ['\u2709\ufe0f', 'Requests', 'Messages between scouts and athletes', 'requests.html'],
        ['\ud83d\udce3', 'Announcements', 'Trials and news from scouts', 'announcements.html'],
        ['\ud83d\udcac', 'Forums', 'Talk sports with others', 'forums.html'],
        ['\ud83d\udecd\ufe0f', 'Store', 'Browse sports equipment', 'store.html'],
        ['\ud83d\udc64', 'My account', 'Your profile, details and log out', 'profile.html']
      ];
      if ((await db.rpc('is_admin')).data === true)
        cards.push(['\ud83d\udee1\ufe0f', 'Admin', 'Review and approve accounts', 'admin.html'],
          ['\ud83c\udfac', 'Review posts', 'Approve photos and videos', 'media.html']);

      const section = document.createElement('section');
      section.style.cssText = 'display:flex;flex-wrap:wrap;gap:20px;justify-content:center';
      for (const [icon, title, text, href] of cards) {
        const card = document.createElement('a');
        card.href = href;
        card.style.cssText = 'flex:1 1 220px;max-width:280px;padding:24px;border-radius:14px;color:#fff;' +
          'text-decoration:none;background:linear-gradient(145deg,#1a376b,#12284f);border-top:4px solid #ff7a00';
        for (const [value, size] of [[icon, '36px'], [title, '20px'], [text, '14px']]) {
          const line = document.createElement('div');
          line.textContent = value;
          line.style.cssText = 'font-size:' + size + ';margin-bottom:8px';
          card.appendChild(line);
        }
        section.appendChild(card);
      }
      document.querySelector('.hero').after(section);

      // Reuse the banner photos from index.html behind the whole page.
      const pics = typeof photos !== 'undefined' ? photos : [];
      if (pics.length) {
        section.querySelectorAll('a').forEach((card, n) => {
          card.style.background = "linear-gradient(rgba(8,20,43,.65), rgba(8,20,43,.92)), url('" +
            pics[n % pics.length] + "') center/cover";
        });
        // A fixed layer behind the page; phones ignore "fixed" backgrounds on body.
        const layer = document.createElement('div');
        layer.style.cssText = 'position:fixed;top:0;left:0;width:100%;height:100lvh;z-index:-1;pointer-events:none';
        document.body.appendChild(layer);
        let n = 1;
        const paint = () => {
          layer.style.background = "linear-gradient(rgba(11,28,58,.65), rgba(11,28,58,.65)), url('" +
            pics[n++ % pics.length] + "') center/cover";
        };
        paint();
        setInterval(paint, 6000);
      }
    }

    const { data } = await db.storage.from('athlete-photos').createSignedUrl(user.id, 3600);
    if (data) {
      const img = new Image();
      img.alt = 'My account';
      img.style.cssText = 'width:100%;height:100%;object-fit:cover';
      img.onload = () => link.replaceChildren(img);
      img.src = data.signedUrl;
    }
  };
  document.head.appendChild(lib);
})();
