(() => {
  const $ = (id) => document.getElementById(id);

  // Elements
  const fetchForm = $('fetchForm');
  const urlInput = $('urlInput');
  const clearBtn = $('clearBtn');
  const pasteBtn = $('pasteBtn');
  const fetchBtn = $('fetchBtn');
  const fetchLabel = fetchBtn.querySelector('.btn-label');
  const fetchSpinner = fetchBtn.querySelector('.spinner');

  const errorBanner = $('errorBanner');
  const errorText = $('errorText');
  const dismissErrorBtn = $('dismissErrorBtn');

  const previewCard = $('previewCard');
  const previewThumb = $('previewThumb');
  const thumbFallback = $('thumbFallback');
  const durationBadge = $('durationBadge');
  const platformBadge = $('platformBadge');
  const resBadge = $('resBadge');
  const fpsBadge = $('fpsBadge');
  const hdrBadge = $('hdrBadge');
  const watermarkBadge = $('watermarkBadge');
  const videoTitle = $('videoTitle');
  const videoUploader = $('videoUploader');
  const statsSep = $('statsSep');
  const videoStats = $('videoStats');
  const optionsGrid = $('optionsGrid');
  const losslessNoteText = $('losslessNoteText');
  const containerBtns = Array.from(document.querySelectorAll('#containerToggle .cnt-btn'));

  const downloadBtn = $('downloadBtn');
  const downloadBtnLabel = $('downloadBtnLabel');
  const resetBtn = $('resetBtn');
  const progressPanel = $('progressPanel');
  const progressStage = $('progressStage');
  const progressMeta = $('progressMeta');
  const progressFill = $('progressFill');

  const donePanel = $('donePanel');
  const doneSub = $('doneSub');
  const saveFileLink = $('saveFileLink');
  const doneOpenFolderBtn = $('doneOpenFolderBtn');

  const historyList = $('historyList');
  const historyEmpty = $('historyEmpty');
  const historyCount = $('historyCount');

  const openFolderBtn = $('openFolderBtn');
  const aboutBtn = $('aboutBtn');
  const aboutModal = $('aboutModal');
  const closeAboutBtn = $('closeAboutBtn');
  const installPwaBtn = $('installPwaBtn');
  const settingsBtn = $('settingsBtn');
  const settingsModal = $('settingsModal');
  const closeSettingsBtn = $('closeSettingsBtn');
  const themeToggle = $('themeToggle');
  const themeDescText = $('themeDescText');
  const toast = $('toast');

  // Auth elements
  const authGate = $('authGate');
  const mainAppShell = $('mainAppShell');
  const userBadge = $('userBadge');
  const userBadgeName = $('userBadgeName');
  const welcomeBanner = $('welcomeBanner');
  const welcomeUser = $('welcomeUser');
  const loginOpenBtn = $('loginOpenBtn');
  const logoutBtn = $('logoutBtn');
  const skipAuthBtn = $('skipAuthBtn');
  const authForm = $('authForm');
  const authUsername = $('authUsername');
  const authPassword = $('authPassword');
  const authError = $('authError');
  const authErrorText = $('authErrorText');

  // State
  let currentVideo = null;
  let selectedOption = null;
  let selectedContainer = 'auto';
  let pollTimer = null;
  let toastTimer = null;

  containerBtns.forEach((btn) => {
    btn.addEventListener('click', () => {
      selectedContainer = btn.dataset.container || 'auto';
      containerBtns.forEach((b) => b.classList.toggle('active', b === btn));
    });
  });

  // Helpers
  function showToast(msg, duration = 2800) {
    toast.textContent = msg;
    toast.classList.remove('hidden');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => toast.classList.add('hidden'), duration);
  }

  function showError(msg) {
    errorText.textContent = msg;
    errorBanner.classList.remove('hidden');
  }

  function hideError() {
    errorBanner.classList.add('hidden');
  }

  function formatCount(n) {
    if (!n || n <= 0) return '';
    if (n >= 1_000_000) return `${(n / 1_000_000).toFixed(1)}M`;
    if (n >= 1_000) return `${(n / 1_000).toFixed(1)}K`;
    return String(n);
  }

  function formatDuration(sec, fallbackStr) {
    if (fallbackStr) return fallbackStr;
    if (!sec || sec <= 0) return '';
    const total = Math.round(sec);
    const m = Math.floor(total / 60);
    const s = total % 60;
    return `${m}:${String(s).padStart(2, '0')}`;
  }

  function setFetching(loading) {
    fetchBtn.disabled = loading;
    fetchLabel.textContent = loading ? 'Fetching...' : 'Fetch';
    fetchSpinner.classList.toggle('hidden', !loading);
  }

  function stopPolling() {
    if (pollTimer) {
      clearInterval(pollTimer);
      pollTimer = null;
    }
  }

  let shieldToken = '';
  let shieldReadyPromise = null;

  async function ensureShieldToken() {
    if (shieldToken) return shieldToken;
    if (!shieldReadyPromise) {
      shieldReadyPromise = fetch('/api/shield')
        .then((r) => r.json())
        .then((d) => {
          shieldToken = d.token || '';
          return shieldToken;
        })
        .catch(() => '');
    }
    return shieldReadyPromise;
  }

  async function api(url, opts = {}) {
    const method = (opts.method || 'GET').toUpperCase();
    const extraHeaders = { ...(opts.headers || {}) };
    if (method !== 'GET' && method !== 'HEAD') {
      const tok = await ensureShieldToken();
      if (tok) extraHeaders['X-ClipFlow-Shield'] = tok;
    }
    const res = await fetch(url, {
      headers: { 'Content-Type': 'application/json', ...extraHeaders },
      ...opts,
    });
    const data = await res.json().catch(() => ({}));
    if (!res.ok) {
      throw new Error(data.error || `Request failed (${res.status})`);
    }
    return data;
  }

  // URL Input interactions
  urlInput.addEventListener('input', () => {
    clearBtn.classList.toggle('hidden', !urlInput.value.trim());
  });

  clearBtn.addEventListener('click', () => {
    urlInput.value = '';
    clearBtn.classList.add('hidden');
    hideError();
    urlInput.focus();
  });

  pasteBtn.addEventListener('click', async () => {
    try {
      const text = (await navigator.clipboard.readText()).trim();
      if (!text) {
        showToast('Clipboard is empty.');
        return;
      }
      urlInput.value = text;
      clearBtn.classList.remove('hidden');
      if (/^https?:\/\//i.test(text)) {
        fetchVideoInfo(text);
      }
    } catch {
      showToast('Press Ctrl+V inside the box to paste.');
      urlInput.focus();
    }
  });

  dismissErrorBtn.addEventListener('click', hideError);

  fetchForm.addEventListener('submit', (e) => {
    e.preventDefault();
    const url = urlInput.value.trim();
    if (!url) return;
    fetchVideoInfo(url);
  });

  // Fetch metadata
  async function fetchVideoInfo(url) {
    stopPolling();
    hideError();
    setFetching(true);
    donePanel.classList.add('hidden');
    progressPanel.classList.add('hidden');

    try {
      const data = await api('/api/info', {
        method: 'POST',
        body: JSON.stringify({ url }),
      });
      currentVideo = data;
      renderPreview(data);
    } catch (err) {
      showError(err.message);
      previewCard.classList.add('hidden');
    } finally {
      setFetching(false);
    }
  }

  function renderPreview(video) {
    // Thumbnail
    if (video.thumbnail) {
      previewThumb.src = video.thumbnail;
      previewThumb.classList.remove('hidden');
      thumbFallback.classList.add('hidden');
      previewThumb.onerror = () => {
        previewThumb.classList.add('hidden');
        thumbFallback.classList.remove('hidden');
      };
    } else {
      previewThumb.classList.add('hidden');
      thumbFallback.classList.remove('hidden');
    }

    const dur = formatDuration(video.duration, video.duration_string);
    if (dur) {
      durationBadge.textContent = dur;
      durationBadge.classList.remove('hidden');
    } else {
      durationBadge.classList.add('hidden');
    }

    // Platform badge
    const plat = (video.platform || 'Video').toLowerCase();
    platformBadge.textContent = video.platform || 'Video';
    platformBadge.className = 'platform-badge';
    if (plat.includes('instagram')) platformBadge.classList.add('instagram');
    else if (plat.includes('youtube')) platformBadge.classList.add('youtube');

    watermarkBadge.classList.toggle('hidden', !video.watermark_free);

    // Resolution / FPS / HDR stream summary badges
    const ss = video.stream_summary || {};
    if (ss.max_resolution_label) {
      resBadge.textContent = ss.max_resolution_label;
      resBadge.classList.remove('hidden');
    } else {
      resBadge.classList.add('hidden');
    }
    if (ss.max_fps) {
      fpsBadge.textContent = `${ss.max_fps}fps`;
      fpsBadge.classList.remove('hidden');
    } else {
      fpsBadge.classList.add('hidden');
    }
    hdrBadge.classList.toggle('hidden', !ss.is_hdr);

    if (losslessNoteText) {
      const dims = ss.raw_width && ss.raw_height ? `${ss.raw_width}×${ss.raw_height}` : '';
      const fpsTxt = ss.max_fps ? `${ss.max_fps}fps` : '';
      const bitrateTxt = ss.max_bitrate_mbps ? `${ss.max_bitrate_mbps} Mbps` : '';
      const specParts = [dims, fpsTxt, ss.max_codec, bitrateTxt].filter(Boolean);
      losslessNoteText.textContent = specParts.length
        ? `Highest source stream: ${specParts.join(' · ')} — direct stream copy (zero re-encoding).`
        : 'Direct stream copy · Zero re-encoding (original pixels, FPS & bitrate preserved).';
    }

    videoTitle.textContent = video.title || 'Untitled Video';
    videoUploader.textContent = video.uploader || video.platform || '';

    const statsParts = [];
    if (video.view_count) statsParts.push(`${formatCount(video.view_count)} views`);
    if (video.like_count) statsParts.push(`${formatCount(video.like_count)} likes`);
    if (statsParts.length) {
      videoStats.textContent = statsParts.join(' · ');
      statsSep.classList.remove('hidden');
    } else {
      videoStats.textContent = '';
      statsSep.classList.add('hidden');
    }

    // Options
    optionsGrid.innerHTML = '';
    selectedOption = video.options?.[0] || null;

    (video.options || []).forEach((opt, idx) => {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'opt-card' + (idx === 0 ? ' selected' : '');
      btn.dataset.type = opt.type || 'video';
      btn.innerHTML = `
        <div class="opt-top">
          <span class="opt-title">${escapeHtml(opt.label)}</span>
          ${opt.badge ? `<span class="opt-badge">${escapeHtml(opt.badge)}</span>` : ''}
        </div>
        <div class="opt-detail">${escapeHtml(opt.detail || '')}</div>
      `;
      btn.addEventListener('click', () => {
        selectedOption = opt;
        optionsGrid.querySelectorAll('.opt-card').forEach((el) => el.classList.remove('selected'));
        btn.classList.add('selected');
        updateDownloadBtnLabel();
      });
      optionsGrid.appendChild(btn);
    });

    updateDownloadBtnLabel();
    downloadBtn.disabled = false;
    previewCard.classList.remove('hidden');
    previewCard.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
  }

  function updateDownloadBtnLabel() {
    if (!selectedOption) {
      downloadBtnLabel.textContent = 'Download';
      return;
    }
    const kind = selectedOption.type === 'audio' ? 'Audio' : 'Video';
    downloadBtnLabel.textContent = `Download ${selectedOption.label} (${kind})`;
  }

  function escapeHtml(str) {
    return String(str || '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  // Start download
  downloadBtn.addEventListener('click', async () => {
    if (!currentVideo || !selectedOption) return;
    hideError();
    stopPolling();
    donePanel.classList.add('hidden');
    progressPanel.classList.remove('hidden');
    progressStage.textContent = 'Starting download...';
    progressMeta.textContent = '0%';
    progressFill.style.width = '3%';
    downloadBtn.disabled = true;

    try {
      const start = await api('/api/download', {
        method: 'POST',
        body: JSON.stringify({
          url: currentVideo.url,
          mode: selectedOption.id,
          format_id: selectedOption.format_id || null,
          direct_token: selectedOption.direct_token || '',
          direct_ext: selectedOption.direct_ext || 'mp4',
          container: selectedContainer,
          quality_label: selectedOption.label || '',
          title: currentVideo.title,
          uploader: currentVideo.uploader,
          platform: currentVideo.platform,
          thumbnail: currentVideo.thumbnail || '',
        }),
      });
      pollProgress(start.job_id);
    } catch (err) {
      progressPanel.classList.add('hidden');
      downloadBtn.disabled = false;
      showError(err.message);
    }
  });

  function pollProgress(jobId) {
    pollTimer = setInterval(async () => {
      try {
        const job = await api(`/api/progress/${jobId}`);
        progressStage.textContent = job.stage || 'Working...';
        const pct = Number(job.percent || 0);
        progressFill.style.width = `${Math.max(2, Math.min(100, pct))}%`;

        const metaParts = [`${pct.toFixed(0)}%`];
        if (job.speed) metaParts.push(job.speed);
        if (job.eta) metaParts.push(`ETA ${job.eta}`);
        progressMeta.textContent = metaParts.join(' · ');

        if (job.status === 'done') {
          stopPolling();
          downloadBtn.disabled = false;
          progressPanel.classList.add('hidden');
          doneSub.textContent = `${job.filename}${job.size_label ? ' · ' + job.size_label : ''}`;
          saveFileLink.href = job.download_url;
          saveFileLink.setAttribute('download', job.filename || 'download');
          donePanel.classList.remove('hidden');
          showToast('Download complete!');
          loadHistory();
        } else if (job.status === 'error') {
          stopPolling();
          downloadBtn.disabled = false;
          progressPanel.classList.add('hidden');
          showError(job.error || 'Download failed.');
        }
      } catch (err) {
        stopPolling();
        downloadBtn.disabled = false;
        progressPanel.classList.add('hidden');
        showError(err.message);
      }
    }, 450);
  }

  resetBtn.addEventListener('click', () => {
    stopPolling();
    currentVideo = null;
    selectedOption = null;
    previewCard.classList.add('hidden');
    urlInput.value = '';
    clearBtn.classList.add('hidden');
    hideError();
    urlInput.focus();
  });

  // Open downloads folder
  async function openFolder() {
    try {
      await api('/api/open-folder', { method: 'POST', body: '{}' });
    } catch (err) {
      showToast(err.message);
    }
  }

  openFolderBtn.addEventListener('click', openFolder);
  doneOpenFolderBtn.addEventListener('click', openFolder);

  // History
  async function loadHistory() {
    try {
      const data = await api('/api/history');
      const items = data.items || [];
      historyCount.textContent = String(items.length);
      historyList.innerHTML = '';
      historyEmpty.classList.toggle('hidden', items.length > 0);

      items.forEach((item) => {
        const row = document.createElement('div');
        row.className = 'hist-item';

        const thumbHtml = item.thumbnail
          ? `<img class="hist-thumb" src="${escapeHtml(item.thumbnail)}" alt="" loading="lazy" />`
          : `<div class="hist-thumb-ph">▶</div>`;

        const actionHtml = item.exists
          ? `<a class="btn-hist-save" href="${escapeHtml(item.download_url)}" download="${escapeHtml(item.filename)}">Save</a>`
          : `<span class="setting-sub">Moved/Deleted</span>`;

        row.innerHTML = `
          ${thumbHtml}
          <div class="hist-info">
            <div class="hist-title">${escapeHtml(item.title || item.filename)}</div>
            <div class="hist-meta">
              <span class="hist-tag">${escapeHtml(item.platform || 'Video')}</span>
              <span class="hist-tag">${escapeHtml(item.quality || '')}</span>
              ${item.size_label ? `<span>${escapeHtml(item.size_label)}</span>` : ''}
            </div>
          </div>
          <div class="hist-actions">
            ${actionHtml}
            <button class="btn-clear" data-del="${escapeHtml(item.job_id)}" title="Remove from history & delete file" aria-label="Delete">
              <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round">
                <path d="M3 6h18M8 6V4h8v2M19 6l-1 14H6L5 6" />
              </svg>
            </button>
          </div>
        `;

        const img = row.querySelector('img.hist-thumb');
        if (img) {
          img.onerror = () => {
            const ph = document.createElement('div');
            ph.className = 'hist-thumb-ph';
            ph.textContent = '▶';
            img.replaceWith(ph);
          };
        }

        row.querySelector('[data-del]').addEventListener('click', async () => {
          try {
            await api(`/api/history/${item.job_id}`, { method: 'DELETE' });
            showToast('Removed.');
            loadHistory();
          } catch (err) {
            showToast(err.message);
          }
        });

        historyList.appendChild(row);
      });
    } catch {
      // Ignore silent load error
    }
  }

  // Theme Switcher (Liquid Glass / Light)
  const THEME_KEY = 'clipflow_theme';

  function applyTheme(choice) {
    const mode = choice === 'light' ? 'light' : 'liquid';
    localStorage.setItem(THEME_KEY, mode);
    document.documentElement.setAttribute('data-theme', mode);

    if (themeToggle) {
      themeToggle.querySelectorAll('.cnt-btn').forEach((btn) => {
        btn.classList.toggle('active', btn.dataset.themeChoice === mode);
      });
    }
    if (themeDescText) {
      themeDescText.textContent = `${mode === 'light' ? 'Light' : 'Liquid Glass'} mode active.`;
    }
  }

  if (themeToggle) {
    themeToggle.querySelectorAll('.cnt-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        applyTheme(btn.dataset.themeChoice || 'liquid');
      });
    });
  }
  applyTheme(localStorage.getItem(THEME_KEY) || 'liquid');

  // Settings Modal
  settingsBtn.addEventListener('click', () => {
    settingsModal.classList.remove('hidden');
  });

  closeSettingsBtn.addEventListener('click', () => settingsModal.classList.add('hidden'));
  settingsModal.addEventListener('click', (e) => {
    if (e.target === settingsModal) settingsModal.classList.add('hidden');
  });

  // About Modal
  aboutBtn.addEventListener('click', () => aboutModal.classList.remove('hidden'));
  closeAboutBtn.addEventListener('click', () => aboutModal.classList.add('hidden'));
  aboutModal.addEventListener('click', (e) => {
    if (e.target === aboutModal) aboutModal.classList.add('hidden');
  });

  // PWA Service Worker & Install Prompt
  if ('serviceWorker' in navigator) {
    navigator.serviceWorker.register('/sw.js').catch(() => {});
  }
  let deferredInstallPrompt = null;
  window.addEventListener('beforeinstallprompt', (e) => {
    e.preventDefault();
    deferredInstallPrompt = e;
    installPwaBtn.classList.remove('hidden');
  });
  installPwaBtn.addEventListener('click', async () => {
    if (!deferredInstallPrompt) return;
    deferredInstallPrompt.prompt();
    await deferredInstallPrompt.userChoice;
    deferredInstallPrompt = null;
    installPwaBtn.classList.add('hidden');
  });

  // Auto-handle links shared from Android Share Sheet (?url=... or ?text=...)
  function checkSharedLink() {
    const params = new URLSearchParams(window.location.search);
    const shared = params.get('url') || params.get('text') || '';
    const match = shared.match(/https?:\/\/\S+/i);
    if (match) {
      urlInput.value = match[0];
      clearBtn.classList.remove('hidden');
      window.history.replaceState({}, '', '/');
      fetchVideoInfo(match[0]);
    }
  }

  // ── Mode Tabs (Downloader | Enhance Studio) ──
  const tabDownloadBtn = $('tabDownloadBtn');
  const tabEnhanceBtn = $('tabEnhanceBtn');
  const downloadPane = $('downloadPane');
  const enhancePane = $('enhancePane');

  function switchTab(mode) {
    const isEnhance = mode === 'enhance';
    tabDownloadBtn.classList.toggle('active', !isEnhance);
    tabEnhanceBtn.classList.toggle('active', isEnhance);
    tabDownloadBtn.setAttribute('aria-selected', String(!isEnhance));
    tabEnhanceBtn.setAttribute('aria-selected', String(isEnhance));
    downloadPane.classList.toggle('hidden', isEnhance);
    enhancePane.classList.toggle('hidden', !isEnhance);
  }
  tabDownloadBtn.addEventListener('click', () => switchTab('download'));
  tabEnhanceBtn.addEventListener('click', () => switchTab('enhance'));

  // ── Enhance & Upload Mastering Studio ──
  const enhanceDropZone = $('enhanceDropZone');
  const enhanceFileInput = $('enhanceFileInput');
  const enhanceFileName = $('enhanceFileName');
  const enhanceFileSub = $('enhanceFileSub');
  const enhancePresetGrid = $('enhancePresetGrid');
  const strengthToggle = $('strengthToggle');
  const fpsToggle = $('fpsToggle');
  const enhanceStartBtn = $('enhanceStartBtn');
  const enhanceError = $('enhanceError');
  const enhanceErrorText = $('enhanceErrorText');
  const enhanceProgressPanel = $('enhanceProgressPanel');
  const enhanceStage = $('enhanceStage');
  const enhancePct = $('enhancePct');
  const enhanceFill = $('enhanceFill');
  const enhanceDonePanel = $('enhanceDonePanel');
  const enhanceDoneSub = $('enhanceDoneSub');
  const enhanceSaveLink = $('enhanceSaveLink');

  let enhanceFile = null;
  let enhancePreset = 'tiktok';
  let enhanceStrength = 'crisp';
  let enhanceFps = '60';
  let enhancePollTimer = null;

  function setSelectedFile(file) {
    if (!file) return;
    enhanceFile = file;
    const mb = (file.size / (1024 * 1024)).toFixed(1);
    enhanceFileName.textContent = file.name;
    enhanceFileSub.textContent = `${mb} MB · Ready to master`;
    enhanceStartBtn.disabled = false;
    enhanceError.classList.add('hidden');
    enhanceDonePanel.classList.add('hidden');
  }

  enhanceFileInput.addEventListener('change', (e) => setSelectedFile(e.target.files?.[0]));
  ['dragenter', 'dragover'].forEach((evt) => {
    enhanceDropZone.addEventListener(evt, (e) => {
      e.preventDefault();
      enhanceDropZone.classList.add('dragover');
    });
  });
  ['dragleave', 'drop'].forEach((evt) => {
    enhanceDropZone.addEventListener(evt, (e) => {
      e.preventDefault();
      enhanceDropZone.classList.remove('dragover');
    });
  });
  enhanceDropZone.addEventListener('drop', (e) => {
    const f = e.dataTransfer?.files?.[0];
    if (f) setSelectedFile(f);
  });

  enhancePresetGrid.querySelectorAll('.opt-card').forEach((card) => {
    card.addEventListener('click', () => {
      enhancePreset = card.dataset.preset || 'tiktok';
      enhancePresetGrid.querySelectorAll('.opt-card').forEach((c) => c.classList.toggle('selected', c === card));
    });
  });
  strengthToggle.querySelectorAll('.cnt-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      enhanceStrength = btn.dataset.strength || 'crisp';
      strengthToggle.querySelectorAll('.cnt-btn').forEach((b) => b.classList.toggle('active', b === btn));
    });
  });
  fpsToggle.querySelectorAll('.cnt-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      enhanceFps = btn.dataset.fps || '60';
      fpsToggle.querySelectorAll('.cnt-btn').forEach((b) => b.classList.toggle('active', b === btn));
    });
  });

  enhanceStartBtn.addEventListener('click', async () => {
    if (!enhanceFile) return;
    clearInterval(enhancePollTimer);
    enhanceError.classList.add('hidden');
    enhanceDonePanel.classList.add('hidden');
    enhanceProgressPanel.classList.remove('hidden');
    enhanceStage.textContent = 'Uploading to local FFmpeg studio...';
    enhancePct.textContent = '2%';
    enhanceFill.style.width = '2%';
    enhanceStartBtn.disabled = true;

    try {
      const tok = await ensureShieldToken();
      const res = await fetch('/api/enhance', {
        method: 'POST',
        headers: {
          'X-ClipFlow-Shield': tok,
          'X-File-Name': encodeURIComponent(enhanceFile.name),
          'X-Enhance-Preset': enhancePreset,
          'X-Enhance-Strength': enhanceStrength,
          'X-Enhance-FPS': enhanceFps,
        },
        body: enhanceFile,
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) throw new Error(data.error || `Upload failed (${res.status})`);

      enhancePollTimer = setInterval(async () => {
        try {
          const job = await api(`/api/progress/${data.job_id}`);
          enhanceStage.textContent = job.stage || 'Mastering...';
          const pct = Number(job.percent || 0);
          enhancePct.textContent = `${pct.toFixed(0)}%`;
          enhanceFill.style.width = `${Math.max(2, Math.min(100, pct))}%`;

          if (job.status === 'done') {
            clearInterval(enhancePollTimer);
            enhanceStartBtn.disabled = false;
            enhanceProgressPanel.classList.add('hidden');
            enhanceDoneSub.textContent = `${job.orig_size_label || ''} → ${job.size_label || ''} · ${job.filename}`;
            enhanceSaveLink.href = job.download_url;
            enhanceSaveLink.setAttribute('download', job.filename || 'enhanced.mp4');
            enhanceDonePanel.classList.remove('hidden');
            showToast('Mastered video ready!');
            loadHistory();
          } else if (job.status === 'error') {
            clearInterval(enhancePollTimer);
            enhanceStartBtn.disabled = false;
            enhanceProgressPanel.classList.add('hidden');
            enhanceErrorText.textContent = job.error || 'Enhancement failed.';
            enhanceError.classList.remove('hidden');
          }
        } catch (err) {
          clearInterval(enhancePollTimer);
          enhanceStartBtn.disabled = false;
          enhanceProgressPanel.classList.add('hidden');
          enhanceErrorText.textContent = err.message;
          enhanceError.classList.remove('hidden');
        }
      }, 500);
    } catch (err) {
      enhanceStartBtn.disabled = false;
      enhanceProgressPanel.classList.add('hidden');
      enhanceErrorText.textContent = err.message;
      enhanceError.classList.remove('hidden');
    }
  });

  // Auth Gate & Session Flow (Create Account only)

  function setAuthenticatedUI(username, guest = false) {
    const loggedIn = Boolean(username);
    const showApp = loggedIn || guest;
    authGate.classList.toggle('hidden', showApp);
    mainAppShell.classList.toggle('hidden', !showApp);
    userBadge.classList.toggle('hidden', !loggedIn);
    welcomeBanner.classList.toggle('hidden', !loggedIn);
    logoutBtn.classList.toggle('hidden', !loggedIn);
    loginOpenBtn.classList.toggle('hidden', loggedIn);
    if (showApp) {
      if (loggedIn) {
        userBadgeName.textContent = `@${username}`;
        welcomeUser.textContent = `@${username}`;
        localStorage.removeItem('clipflow_guest');
      }
      loadHistory();
      checkSharedLink();
    }
  }

  skipAuthBtn.addEventListener('click', () => {
    localStorage.setItem('clipflow_guest', '1');
    setAuthenticatedUI(null, true);
  });

  loginOpenBtn.addEventListener('click', () => {
    localStorage.removeItem('clipflow_guest');
    setAuthenticatedUI(null, false);
  });

  authForm.addEventListener('submit', async (e) => {
    e.preventDefault();
    authError.classList.add('hidden');
    try {
      const data = await api('/api/auth/register', {
        method: 'POST',
        body: JSON.stringify({
          username: authUsername.value.trim(),
          password: authPassword.value,
        }),
      });
      authPassword.value = '';
      showToast('Account created!');
      setAuthenticatedUI(data.username);
    } catch (err) {
      authErrorText.textContent = err.message;
      authError.classList.remove('hidden');
    }
  });

  logoutBtn.addEventListener('click', async () => {
    try {
      await api('/api/auth/logout', { method: 'POST', body: '{}' });
    } catch {}
    setAuthenticatedUI(null);
    showToast('Signed out.');
  });

  async function initSession() {
    try {
      const data = await api('/api/auth/me');
      if (data.authenticated) {
        setAuthenticatedUI(data.username, false);
      } else {
        const isGuest = localStorage.getItem('clipflow_guest') === '1';
        setAuthenticatedUI(null, isGuest);
      }
    } catch {
      const isGuest = localStorage.getItem('clipflow_guest') === '1';
      setAuthenticatedUI(null, isGuest);
    }
  }

  // Boot
  const splashOverlay = $('splashOverlay');
  if (splashOverlay) {
    setTimeout(() => {
      splashOverlay.classList.add('hide');
      setTimeout(() => splashOverlay.remove(), 480);
    }, 1250);
  }
  initSession();
})();
