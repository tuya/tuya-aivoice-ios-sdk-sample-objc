(function () {
  function initSidebarToggle() {
    var btn = document.getElementById('menu-btn');
    var sidebar = document.getElementById('sidebar');
    var backdrop = document.getElementById('nav-backdrop');
    if (!btn || !sidebar) return;

    function close() {
      sidebar.classList.remove('open');
      if (backdrop) backdrop.classList.remove('open');
    }

    btn.addEventListener('click', function () {
      var open = sidebar.classList.toggle('open');
      if (backdrop) backdrop.classList.toggle('open', open);
    });

    if (backdrop) {
      backdrop.addEventListener('click', close);
    }

    sidebar.querySelectorAll('a').forEach(function (a) {
      a.addEventListener('click', function () {
        if (window.innerWidth <= 860) close();
      });
    });
  }

  function initSearchFilter() {
    var input = document.getElementById('nav-search');
    if (!input) return;

    var links = Array.prototype.slice.call(document.querySelectorAll('.sidebar .nav-link'));
    var sections = Array.prototype.slice.call(document.querySelectorAll('.sidebar .nav-section'));
    var cards = Array.prototype.slice.call(document.querySelectorAll('.doc-card'));

    input.addEventListener('input', function () {
      var q = input.value.trim().toLowerCase();

      links.forEach(function (link) {
        var text = (link.textContent || '').toLowerCase();
        var match = !q || text.indexOf(q) !== -1;
        link.classList.toggle('search-hidden', !match);
      });

      sections.forEach(function (sec) {
        var visible = sec.querySelectorAll('.nav-link:not(.search-hidden)').length;
        sec.classList.toggle('search-hidden', Boolean(q) && visible === 0);
      });

      cards.forEach(function (card) {
        var text = (card.textContent || '').toLowerCase();
        var match = !q || text.indexOf(q) !== -1;
        card.classList.toggle('search-hidden', !match);
      });
    });
  }

  function initCopyButtons() {
    document.querySelectorAll('.copy-btn').forEach(function (btn) {
      btn.addEventListener('click', function () {
        var wrap = btn.closest('.code-block-wrap');
        if (!wrap) return;
        var codeEl = wrap.querySelector('pre code');
        if (!codeEl) return;
        var text = codeEl.textContent || '';

        function markCopied() {
          var isEn = (document.documentElement.lang || '').toLowerCase().indexOf('en') === 0;
          var original = btn.dataset.label || (isEn ? 'Copy' : '复制');
          btn.textContent = isEn ? 'Copied' : '已复制';
          btn.classList.add('copied');
          setTimeout(function () {
            btn.textContent = original;
            btn.classList.remove('copied');
          }, 1500);
        }

        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(text).then(markCopied).catch(function () {
            fallbackCopy(text, markCopied);
          });
        } else {
          fallbackCopy(text, markCopied);
        }
      });
    });
  }

  function fallbackCopy(text, cb) {
    var ta = document.createElement('textarea');
    ta.value = text;
    ta.style.position = 'fixed';
    ta.style.opacity = '0';
    document.body.appendChild(ta);
    ta.select();
    try {
      document.execCommand('copy');
      if (cb) cb();
    } catch (e) {}
    document.body.removeChild(ta);
  }

  function initTocHighlight() {
    var tocLinks = Array.prototype.slice.call(document.querySelectorAll('.toc-list a'));
    if (!tocLinks.length) return;

    var targets = tocLinks
      .map(function (a) {
        var id = (a.getAttribute('href') || '').replace(/^#/, '');
        return { link: a, el: id ? document.getElementById(id) : null };
      })
      .filter(function (item) {
        return item.el !== null;
      });

    if (!targets.length) return;

    function update() {
      var scrollY = window.scrollY + 110;
      var active = targets[0];
      for (var i = 0; i < targets.length; i++) {
        if (targets[i].el.offsetTop <= scrollY) {
          active = targets[i];
        } else {
          break;
        }
      }
      tocLinks.forEach(function (l) {
        l.classList.remove('active');
      });
      if (active) active.link.classList.add('active');
    }

    window.addEventListener('scroll', update, { passive: true });
    update();
  }

  function initMermaidAndHighlight() {
    if (typeof window.hljs !== 'undefined') {
      try {
        window.hljs.highlightAll();
      } catch (e) {}
    }

    if (typeof window.mermaid !== 'undefined') {
      try {
        window.mermaid.initialize({
          startOnLoad: false,
          theme: 'base',
          themeVariables: {
            primaryColor: '#fff2ed',
            primaryTextColor: '#111827',
            primaryBorderColor: '#ff5a28',
            lineColor: '#6b7280',
            secondaryColor: '#eff6ff',
            tertiaryColor: '#f3f4f6',
            fontFamily: '-apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif',
            fontSize: '13px'
          }
        });
        var nodes = document.querySelectorAll('.mermaid');
        if (nodes.length > 0) {
          window.mermaid.run({ nodes: nodes }).catch(function () {});
        }
      } catch (e) {}
    }
  }

  document.addEventListener('DOMContentLoaded', function () {
    initSidebarToggle();
    initSearchFilter();
    initCopyButtons();
    initTocHighlight();
  });

  window.addEventListener('load', initMermaidAndHighlight);
})();
