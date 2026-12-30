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
    link.href = 'login.html';
    link.title = 'My account: ' + name;
    link.textContent = name.charAt(0).toUpperCase();
    link.style.cssText = 'display:inline-flex;align-items:center;justify-content:center;width:40px;height:40px;' +
      'margin-left:24px;border-radius:50%;background:#ff7a00;color:#08142b;font-weight:bold;' +
      'overflow:hidden;vertical-align:middle;text-decoration:none';
    (nav.lastElementChild || nav).appendChild(link);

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
