// Shared upgrades: show password, bottom menu, new-message badge, Enter to send.
(function () {
  const page = location.pathname.split('/').pop() || 'index.html';

  document.querySelectorAll('input[type=password]').forEach(input => {
    const toggle = document.createElement('button');
    toggle.type = 'button';
    toggle.textContent = 'Show password';
    toggle.style.cssText = 'width:auto;background:none;color:#ff6a13;padding:6px 0;margin:0 0 8px';
    toggle.onclick = () => {
      const hidden = input.type === 'password';
      input.type = hidden ? 'text' : 'password';
      toggle.textContent = hidden ? 'Hide password' : 'Show password';
    };
    input.closest('label').after(toggle);
  });

  if (page === 'login.html' && document.getElementById('login')) {
    document.getElementById('login').insertAdjacentHTML('afterend',
      '<p style="margin-top:16px">New here? <a href="signup.html" style="color:#ff6a13">Create an account</a></p>');
  }

  const box = document.querySelector('#send textarea');
  if (box) box.addEventListener('keydown', e => {
    if (e.key === 'Enter' && !e.shiftKey && matchMedia('(pointer: fine)').matches) {
      e.preventDefault();
      box.form.requestSubmit();
    }
  });

  async function start() {
    const db = window.supabase.createClient('https://mxqdzdofrfhvdrzqvqop.supabase.co',
      'sb_publishable_DyBVTzLh2zwwZ-NGr0_3sg_q2loh_pN');
    const { data: { session } } = await db.auth.getSession();
    if (!session) return;

    const bar = document.createElement('div');
    bar.className = 'tabbar';
    const tabs = [['🏠', 'Home', 'index.html'], ['✉️', 'Messages', 'requests.html'], ['💬', 'Forums', 'forums.html'],
      ['🛍️', 'Store', 'store.html'], ['👤', 'Account', 'profile.html']];
    for (const [icon, label, href] of tabs) {
      const a = document.createElement('a');
      a.href = href;
      a.textContent = icon + ' ';
      a.appendChild(document.createElement('span')).textContent = label;
      if (page === href || (page === 'chat.html' && href === 'requests.html')) a.className = 'here';
      bar.appendChild(a);
    }
    document.body.appendChild(bar);
    document.body.classList.add('has-tabs');

    const chat = page === 'chat.html' && new URLSearchParams(location.search).get('c');
    const read = key => { try { return localStorage.getItem(key) || ''; } catch (e) { return ''; } };
    async function check() {
      if (chat) try { localStorage.setItem('seen:' + chat, new Date().toISOString()); } catch (e) {}
      const [requests, messages] = await Promise.all([db.rpc('my_requests'),
        db.from('messages').select('request_id, created_at').neq('sender_id', session.user.id)
          .order('created_at', { ascending: false }).limit(50)]);
      const waiting = (requests.data || []).filter(r => r.mine_to_answer && r.status === 'pending').length;
      const unread = new Set((messages.data || []).filter(m => m.request_id !== chat &&
        (!read('seen:' + m.request_id) || new Date(m.created_at) > new Date(read('seen:' + m.request_id))))
        .map(m => m.request_id)).size;
      const link = bar.children[1];
      link.dataset.count = waiting + unread || '';
    }
    check();
    setInterval(check, 20000);
  }

  if (window.supabase) start();
  else {
    const lib = document.createElement('script');
    lib.src = 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/dist/umd/supabase.js';
    lib.onload = start;
    document.head.appendChild(lib);
  }
})();
