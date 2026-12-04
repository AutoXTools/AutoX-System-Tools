/**
 * AutoX Plugin Handler & Remote Repository Manager
 * Target Runtime: Opera 12 Presto (ES5 Strict Conformance)
 * Platform: Mazda Connect CMU FW 74.00.324
 */

(function() {
  'use strict';

  var CORE_PROTECTED_IDS = {
    drive: true,
    plugin_handler: true,
    console: true,
    recovery: true,
    wifi: true
  };

  function isProtectedCorePlugin(id) {
    var key = String(id || '').toLowerCase().replace(/^autox_/, '');
    return !!CORE_PROTECTED_IDS[key];
  }

  var handlerState = {
    isOnline: false,
    isChecking: false,
    environment: 'prod', // 'prod', 'nonprod', 'usb', or 'installed'
    targetBranch: 'Release-Branch',
    activeCategoryTab: '',
    interfaceName: 'wlan0',
    ipAddress: '',
    targetGateway: '',
    latency: '',
    catalog: [],
    busyPlugin: null,
    pendingUninstallId: null,
    pendingUninstallTimer: null,
    systemOta: null,
    systemOtaLoading: false,
    systemOtaBusy: false,
    systemOtaError: ''
  };

  var OTA_CATEGORY_PRIORITY = {
    core: 1,
    access: 2,
    trim: 3,
    app: 4
  };

  function escapeOtaHtml(str) {
    return String(str || '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function formatOtaCategoryLabel(cat) {
    if (!cat) return 'Other';
    var lower = String(cat).toLowerCase();
    return lower.charAt(0).toUpperCase() + lower.slice(1);
  }

  function hideOtaCategoryTabs() {
    var tabsEl = document.getElementById('ph-category-tabs');
    if (tabsEl) {
      tabsEl.style.display = 'none';
      tabsEl.innerHTML = '';
    }
    var scrollEl = document.getElementById('ph-catalog-scroll');
    if (scrollEl) {
      scrollEl.style.height = '370px';
    }
  }

  function updateOtaCategoryTabs(packages, hasSystemOta) {
    if (handlerState.environment === 'usb') {
      hideOtaCategoryTabs();
      return '';
    }

    var arr = packages || [];
    var categoryCounts = {};
    var i, p, catKey;
    for (i = 0; i < arr.length; i++) {
      p = arr[i];
      if (!p || !p.id) continue;
      catKey = String(p.category || 'access').toLowerCase();
      categoryCounts[catKey] = (categoryCounts[catKey] || 0) + 1;
    }

    if (hasSystemOta) {
      categoryCounts.core = (categoryCounts.core || 0) + 1;
    }

    var populatedCategories = [];
    for (var cName in categoryCounts) {
      if (categoryCounts.hasOwnProperty(cName) && categoryCounts[cName] > 0) {
        populatedCategories.push(cName);
      }
    }

    if (populatedCategories.length === 0) {
      hideOtaCategoryTabs();
      return '';
    }

    populatedCategories.sort(function(a, b) {
      var pa = OTA_CATEGORY_PRIORITY.hasOwnProperty(a) ? OTA_CATEGORY_PRIORITY[a] : 99;
      var pb = OTA_CATEGORY_PRIORITY.hasOwnProperty(b) ? OTA_CATEGORY_PRIORITY[b] : 99;
      if (pa !== pb) return pa - pb;
      return a < b ? -1 : (a > b ? 1 : 0);
    });

    var effectiveTab = '';
    if (handlerState.activeCategoryTab && categoryCounts[handlerState.activeCategoryTab] > 0) {
      effectiveTab = handlerState.activeCategoryTab;
    } else {
      effectiveTab = populatedCategories[0];
      handlerState.activeCategoryTab = effectiveTab;
    }

    var tabsEl = document.getElementById('ph-category-tabs');
    if (tabsEl) {
      var channelLabel = 'Release-Branch';
      if (handlerState.environment === 'nonprod') {
        channelLabel = 'Prerelease-Branch';
      } else if (handlerState.environment === 'installed') {
        channelLabel = 'CMU Installed';
      }

      var html = '<span class="ph-tabs-channel-tag">' + escapeOtaHtml(channelLabel) + '</span>';
      for (i = 0; i < populatedCategories.length; i++) {
        var pc = populatedCategories[i];
        var cls = (effectiveTab === pc) ? 'plugin-cat-tab active' : 'plugin-cat-tab';
        html += '<button type="button" class="' + cls + '" onclick="window.setOtaCategoryTab(\'' + escapeOtaHtml(pc) + '\')">' +
          escapeOtaHtml(formatOtaCategoryLabel(pc)) + ' (' + categoryCounts[pc] + ')</button>';
      }
      tabsEl.innerHTML = html;
      tabsEl.style.display = 'block';
    }

    var scrollEl = document.getElementById('ph-catalog-scroll');
    if (scrollEl) {
      scrollEl.style.height = '334px';
    }

    return effectiveTab;
  }

  window.setOtaCategoryTab = function(catKey) {
    handlerState.activeCategoryTab = catKey || '';
    var scrollEl = document.getElementById('ph-catalog-scroll');
    if (scrollEl) {
      scrollEl.scrollTop = 0;
    }
    renderCatalog(handlerState.catalog || []);
  };

  var busyAnimTimer = null;
  var busyAnimStep = 0;

  function buildSpinnerHtml(pluginId) {
    return '<span id="ph-spinner-' + pluginId + '" class="ph-spinner">' +
      '<span class="ph-q ph-q0 on"></span>' +
      '<span class="ph-q ph-q1"></span>' +
      '<span class="ph-q ph-q2"></span>' +
      '<span class="ph-q ph-q3"></span>' +
    '</span>';
  }

  function stopBusyIndicator() {
    if (busyAnimTimer) {
      clearInterval(busyAnimTimer);
      busyAnimTimer = null;
    }
    busyAnimStep = 0;
  }

  function startBusyIndicator(pluginId, targetBtnId) {
    stopBusyIndicator();
    var btn = document.getElementById(targetBtnId || ('ph-btn-' + pluginId));
    if (btn) {
      btn.className = 'ph-btn-action busy';
      btn.disabled = true;
      btn.onclick = null;
      btn.innerHTML = buildSpinnerHtml(pluginId) + 'Working...';
    }
    busyAnimStep = 1;
    busyAnimTimer = setInterval(function() {
      var spinEl = document.getElementById('ph-spinner-' + pluginId);
      if (!spinEl || !spinEl.childNodes || spinEl.childNodes.length < 4) {
        stopBusyIndicator();
        return;
      }
      busyAnimStep = (busyAnimStep + 1) % 5;
      for (var q = 0; q < 4; q++) {
        spinEl.childNodes[q].className = (q < busyAnimStep) ? ('ph-q ph-q' + q + ' on') : ('ph-q ph-q' + q);
      }
    }, 450);
  }

  function logHandler(msg) {
    var sanitizedMsg = String(msg).replace(/<[^>]*>/g, '');
    if (typeof window.log === 'function') {
      window.log('[PLUGIN_HANDLER] ' + sanitizedMsg);
    }
  }

  var activeNetCheckXhr = null;

  function sendXHR(url, callback, timeoutMs) {
    var xhr = new XMLHttpRequest();
    xhr.open('GET', url, true);
    var timer = null;
    var completed = false;

    function finish(err, data) {
      if (completed) return;
      completed = true;
      if (timer) {
        clearTimeout(timer);
        timer = null;
      }
      callback(err, data);
    }

    var tLimit = (typeof timeoutMs === 'number') ? timeoutMs : 60000;
    if (tLimit > 0) {
      timer = setTimeout(function() {
        finish(new Error('Timeout (' + (tLimit / 1000) + 's)'), null);
        try { xhr.abort(); } catch(e) {}
      }, tLimit);
    }

    xhr.onreadystatechange = function() {
      if (xhr.readyState === 4) {
        if (xhr.status >= 200 && xhr.status < 300) {
          var raw = xhr.responseText || '';
          // Strict Guard: If response is HTML, reject as invalid non-JSON response
          var trimmed = String(raw).replace(/^\s+/, '');
          if (trimmed.charAt(0) === '<' && (/^<!doctype/i.test(trimmed) || /^<html/i.test(trimmed) || /^<head/i.test(trimmed))) {
            finish(new Error('Gateway returned HTML instead of JSON'), null);
            return;
          }
          var data = null;
          if (typeof window.parseJsonSafe === 'function') {
            data = window.parseJsonSafe(raw);
          }
          if (!data && raw) {
            try {
              var s = String(raw).replace(/^\s+|\s+$/g, '');
              var start = s.indexOf('{');
              var end = s.lastIndexOf('}');
              if (start !== -1 && end !== -1 && end > start) {
                data = JSON.parse(s.substring(start, end + 1));
              } else {
                data = JSON.parse(s);
              }
            } catch(e) {
              data = null;
            }
          }
          finish(null, data || raw);
        } else if (xhr.status === 0) {
          finish(new Error('HTTP 0 (Network reset)'), null);
        } else {
          finish(new Error('HTTP ' + xhr.status), null);
        }
      }
    };

    try {
      xhr.send(null);
    } catch(sendErr) {
      finish(sendErr, null);
    }

    return xhr;
  }

  window.refreshPluginToolsView = function() {
    if (handlerState.environment === 'usb') {
      window.loadUsbCatalog();
    } else if (handlerState.environment === 'installed') {
      window.loadInstalledPlugins();
    } else {
      window.checkInternetConnection();
    }
  };
  window.refreshOtaToolsView = window.refreshPluginToolsView;

  window.setPluginToolsEnvironment = function(env) {
    var mode = (env === 'usb') ? 'usb' : ((env === 'nonprod') ? 'nonprod' : ((env === 'installed') ? 'installed' : 'prod'));
    handlerState.environment = mode;
    if (handlerState.pendingUninstallTimer) {
      clearTimeout(handlerState.pendingUninstallTimer);
      handlerState.pendingUninstallTimer = null;
    }
    handlerState.pendingUninstallId = null;
    if (mode !== 'usb' && mode !== 'installed') {
      handlerState.targetBranch = (mode === 'nonprod') ? 'Prerelease-Branch' : 'Release-Branch';
    }

    var btnProd = document.getElementById('ph-btn-env-prod');
    var btnNonProd = document.getElementById('ph-btn-env-nonprod');
    var btnUsb = document.getElementById('ph-btn-env-usb');
    var btnInstalled = document.getElementById('ph-btn-env-installed');

    if (btnProd) {
      btnProd.className = (mode === 'prod') ? 'ph-env-btn active-prod' : 'ph-env-btn';
    }
    if (btnNonProd) {
      btnNonProd.className = (mode === 'nonprod') ? 'ph-env-btn active-nonprod' : 'ph-env-btn';
    }
    if (btnUsb) {
      btnUsb.className = (mode === 'usb') ? 'ph-env-btn active-usb' : 'ph-env-btn';
    }
    if (btnInstalled) {
      btnInstalled.className = (mode === 'installed') ? 'ph-env-btn active-installed' : 'ph-env-btn';
    }

    handlerState.catalog = [];
    handlerState.activeCategoryTab = '';
    handlerState.systemOta = null;
    handlerState.systemOtaError = '';
    hideOtaCategoryTabs();
    var container = document.getElementById('ph-catalog-list');

    if (mode === 'usb') {
      logHandler('[CHANNEL] Switched source to: Offline USB (autox/plugins/*.zip)');
      if (container) {
        container.innerHTML = '<div style="color: #9CA3AF; text-align: center; padding: 25px 0; font-size: 13px;">Scanning USB autox/plugins/*.zip packages...</div>';
      }
      window.loadUsbCatalog();
      return;
    }

    if (mode === 'installed') {
      logHandler('[CHANNEL] Switched view to: Installed CMU Plugins');
      if (container) {
        container.innerHTML = '<div style="color: #9CA3AF; text-align: center; padding: 25px 0; font-size: 13px;">Loading installed plugins on CMU...</div>';
      }
      window.loadInstalledPlugins();
      return;
    }

    logHandler('[CHANNEL] Switched OTA repository channel to: ' + (mode === 'nonprod' ? 'Non-Prod (PreRelease-Branch / Prerelease-Branch)' : 'Prod (Release-Branch)'));
    if (container) {
      container.innerHTML = '<div style="color: #9CA3AF; text-align: center; padding: 25px 0; font-size: 13px;">Checking System Tools &amp; Plugin OTA (' + handlerState.targetBranch + ')...</div>';
    }
    var refreshBtn = document.getElementById('ph-btn-check-net');
    if (refreshBtn) {
      refreshBtn.innerText = 'Retry';
      refreshBtn.textContent = 'Retry';
    }
    window.checkInternetConnection();
  };
  window.setOtaToolsEnvironment = window.setPluginToolsEnvironment;

  window.openPluginTools = function() {
    if (activeNetCheckXhr) {
      try { activeNetCheckXhr.abort(); } catch(e) {}
      activeNetCheckXhr = null;
    }

    // Default to Prod channel whenever screen opens
    handlerState.environment = 'prod';
    handlerState.targetBranch = 'Release-Branch';
    handlerState.activeCategoryTab = '';
    handlerState.systemOta = null;
    handlerState.systemOtaError = '';
    hideOtaCategoryTabs();
    if (handlerState.pendingUninstallTimer) {
      clearTimeout(handlerState.pendingUninstallTimer);
      handlerState.pendingUninstallTimer = null;
    }
    handlerState.pendingUninstallId = null;

    var btnProd = document.getElementById('ph-btn-env-prod');
    var btnNonProd = document.getElementById('ph-btn-env-nonprod');
    var btnUsb = document.getElementById('ph-btn-env-usb');
    var btnInstalled = document.getElementById('ph-btn-env-installed');
    var refreshBtn = document.getElementById('ph-btn-check-net');
    if (btnProd) btnProd.className = 'ph-env-btn active-prod';
    if (btnNonProd) btnNonProd.className = 'ph-env-btn';
    if (btnUsb) btnUsb.className = 'ph-env-btn';
    if (btnInstalled) btnInstalled.className = 'ph-env-btn';
    if (refreshBtn) {
      refreshBtn.innerText = 'Retry';
      refreshBtn.textContent = 'Retry';
    }

    var toolsScreen = document.getElementById('plugin-tools-screen');
    var mainBody = document.querySelector('.card-body');
    var mainHeader = document.querySelector('.card-header');
    var mainTabs = document.getElementById('plugin-category-tabs');

    if (toolsScreen) {
      toolsScreen.style.display = 'block';
      if (typeof window.hydratePluginVersions === 'function') {
        window.hydratePluginVersions(toolsScreen);
      }
      if (mainBody) mainBody.style.display = 'none';
      if (mainHeader) mainHeader.style.display = 'none';
      if (mainTabs) mainTabs.style.display = 'none';
    }

    logHandler('Opened OTA Tools screen [Prod Mode: Release-Branch]. Initializing network & System Tools probe...');
    window.checkInternetConnection();
  };
  window.openOtaTools = window.openPluginTools;

  window.closePluginTools = function() {
    stopBusyIndicator();
    handlerState.catalog = null;
    handlerState.activeCategoryTab = '';
    handlerState.systemOtaBusy = false;
    hideOtaCategoryTabs();
    var container = document.getElementById('ph-catalog-list');
    if (container) {
      container.innerHTML = '';
    }
    var toolsScreen = document.getElementById('plugin-tools-screen');
    var mainBody = document.querySelector('.card-body');
    var mainHeader = document.querySelector('.card-header');
    var mainTabs = document.getElementById('plugin-category-tabs');

    if (toolsScreen) {
      toolsScreen.style.display = 'none';
      if (mainBody) mainBody.style.display = 'block';
      if (mainHeader) mainHeader.style.display = 'block';
      if (mainTabs) mainTabs.style.display = 'block';
    }
    
    // Refresh main plugin list if changes occurred
    if (typeof window.refreshAllPluginStatuses === 'function') {
      window.refreshAllPluginStatuses();
    }
  };
  window.closeOtaTools = window.closePluginTools;

  function normalizeVersionStr(v) {
    return String(v || '').replace(/^\s+|\s+$/g, '').replace(/^v+/i, '');
  }

  function compareVersionNumbers(a, b) {
    var partsA = normalizeVersionStr(a).split('.');
    var partsB = normalizeVersionStr(b).split('.');
    var maxLen = partsA.length > partsB.length ? partsA.length : partsB.length;
    var i, mA, mB, nA, nB;

    for (i = 0; i < maxLen; i++) {
      mA = (partsA[i] || '').match(/^(\d+)/);
      mB = (partsB[i] || '').match(/^(\d+)/);
      nA = mA ? parseInt(mA[1], 10) : 0;
      nB = mB ? parseInt(mB[1], 10) : 0;
      if (nA > nB) return 1;
      if (nA < nB) return -1;
    }
    return 0;
  }

  function reconcilePackages(remotePackages, sourceOverride) {
    if (!remotePackages || !remotePackages.length) return [];
    var localMap = {};
    var localList = window.AUTOX_PLUGINS || [];
    for (var j = 0; j < localList.length; j++) {
      if (localList[j] && localList[j].id) {
        localMap[localList[j].id] = localList[j];
      }
    }

    var reconciled = [];
    for (var i = 0; i < remotePackages.length; i++) {
      var rPkg = remotePackages[i];
      if (!rPkg || !rPkg.id) continue;
      var lPkg = localMap[rPkg.id];
      var remoteVer = normalizeVersionStr(rPkg.version || '0.10');
      var localVer = lPkg ? normalizeVersionStr(lPkg.version || '') : '';
      var item = {
        id: rPkg.id,
        title: rPkg.title || (lPkg ? lPkg.title : rPkg.id),
        subtitle: rPkg.subtitle || (lPkg ? lPkg.subtitle : ''),
        author: rPkg.author || (lPkg ? lPkg.author : 'AutoX'),
        version: remoteVer,
        size: rPkg.size || '3.8 KB',
        target: rPkg.target || '',
        category: rPkg.category || 'access',
        order: rPkg.order || 99,
        source: sourceOverride || rPkg.source || 'OTA'
      };

      if (!lPkg) {
        item.reconciledStatus = 'AVAILABLE';
        item.actionLabel = 'Install';
      } else if (compareVersionNumbers(remoteVer, localVer) > 0) {
        item.reconciledStatus = 'UPDATE_AVAILABLE';
        item.actionLabel = 'Upgrade';
        item.localVersion = localVer;
      } else {
        item.reconciledStatus = 'UP_TO_DATE';
        item.actionLabel = 'Reinstall';
        item.localVersion = localVer;
      }
      reconciled.push(item);
    }
    return reconciled;
  }

  function setRetryButtonState(state) {
    var refreshBtn = document.getElementById('ph-btn-check-net');
    if (!refreshBtn) return;
    if (state === 'DISABLED' || state === 'GREYED_OUT') {
      refreshBtn.disabled = true;
      refreshBtn.style.opacity = '0.35';
      refreshBtn.style.color = '#6B7280';
      refreshBtn.style.borderColor = '#374151';
      refreshBtn.style.background = '#14161F';
      refreshBtn.style.cursor = 'not-allowed';
      refreshBtn.style.pointerEvents = 'none';
      refreshBtn.setAttribute('title', 'Enable Wi-Fi first');
    } else if (state === 'CHECKING') {
      refreshBtn.disabled = true;
      refreshBtn.style.opacity = '0.6';
      refreshBtn.style.color = '#F59E0B';
      refreshBtn.style.borderColor = '#3A3E4A';
      refreshBtn.style.background = '#1F222C';
      refreshBtn.style.cursor = 'wait';
      refreshBtn.style.pointerEvents = 'none';
      refreshBtn.removeAttribute('title');
    } else {
      refreshBtn.disabled = false;
      refreshBtn.style.opacity = '1.0';
      refreshBtn.style.color = '#00FF66';
      refreshBtn.style.borderColor = '#3A3E4A';
      refreshBtn.style.background = '#1F222C';
      refreshBtn.style.cursor = 'pointer';
      refreshBtn.style.pointerEvents = 'auto';
      refreshBtn.removeAttribute('title');
    }
  }

  window.checkInternetConnection = function() {
    if (activeNetCheckXhr) {
      try { activeNetCheckXhr.abort(); } catch(e) {}
      activeNetCheckXhr = null;
    }
    handlerState.isChecking = true;

    var dot = document.getElementById('ph-net-dot');
    var text = document.getElementById('ph-net-text');

    if (dot) {
      dot.className = 'dot-indicator';
      dot.style.background = '#F59E0B';
      dot.style.boxShadow = '0 0 8px #F59E0B';
    }
    if (text) {
      text.innerText = 'Checking...';
      text.style.color = '#F59E0B';
    }
    setRetryButtonState('CHECKING');

    logHandler('[PROBE] Initiating network verification & catalog fetch for branch: ' + handlerState.targetBranch + '...');

    var checkUrl = 'cgi-bin/plugin_handler.cgi?action=net_check&branch=' + encodeURIComponent(handlerState.targetBranch) + '&_t=' + (new Date().getTime());
    activeNetCheckXhr = sendXHR(checkUrl, function(err, res) {
      activeNetCheckXhr = null;
      handlerState.isChecking = false;
      if (handlerState.environment === 'usb' || handlerState.environment === 'installed') {
        return;
      }
      var errDetail = err ? (err.message || String(err)) : '';

      var dataObj = res;
      if (typeof res === 'string') {
        if (typeof window.parseJsonSafe === 'function') {
          dataObj = window.parseJsonSafe(res);
        }
        if (!dataObj) {
          try {
            var s = String(res).replace(/^\s+|\s+$/g, '');
            var i1 = s.indexOf('{');
            var i2 = s.lastIndexOf('}');
            if (i1 !== -1 && i2 !== -1) {
              dataObj = JSON.parse(s.substring(i1, i2 + 1));
            }
          } catch(e) {}
        }
      }

      var stat = (dataObj && dataObj.status) ? dataObj.status : '';
      if (!stat && typeof res === 'string') {
        if (res.indexOf('ONLINE_NO_ACCESS') !== -1) {
          stat = 'ONLINE_NO_ACCESS';
        } else if (res.indexOf('ONLINE') !== -1) {
          stat = 'ONLINE';
        }
      }

      if (!err && stat === 'ONLINE') {
        handlerState.isOnline = true;
        handlerState.interfaceName = (dataObj && dataObj.interface) || 'wlan0';
        handlerState.ipAddress = (dataObj && dataObj.ip) || 'DHCP';
        handlerState.targetGateway = (dataObj && dataObj.target) || '8.8.8.8';
        handlerState.latency = (dataObj && (dataObj.google_latency || dataObj.latency)) || '<150ms';
        handlerState.repository = (dataObj && dataObj.repository) || ('AutoXTools/AutoX-System-Tools-Plugins (' + handlerState.targetBranch + ')');

        setRetryButtonState('ENABLED');

        if (dot) {
          dot.className = 'dot-indicator';
          dot.style.background = '#00FF66';
          dot.style.boxShadow = '0 0 10px #00FF66';
        }
        if (text) {
          text.innerText = 'ONLINE';
          text.textContent = 'ONLINE';
          text.style.color = '#00FF66';
        }

        logHandler('[ONLINE] Wi-Fi active. Connected to ' + handlerState.repository + ' and verified catalog.json. IP: ' + handlerState.ipAddress);

        // Single-pass catalog ingestion
        if (dataObj && dataObj.catalog) {
          var rawPkgs = (dataObj.catalog && dataObj.catalog.packages) ? dataObj.catalog.packages : (Array.isArray(dataObj.catalog) ? dataObj.catalog : [dataObj.catalog]);
          handlerState.catalog = reconcilePackages(rawPkgs);
          logHandler('[CATALOG] Retrieved ' + handlerState.catalog.length + ' remote package(s) from catalog.json.');
          renderCatalog(handlerState.catalog);
        } else if (!handlerState.catalog || handlerState.catalog.length === 0) {
          renderNoAccessPlaceholder('No packages found in catalog.json.');
        }
        window.checkSystemOtaUpdate();
      } else if (!err && stat === 'ONLINE_NO_ACCESS') {
        handlerState.isOnline = false;
        handlerState.catalog = [];
        setRetryButtonState('ENABLED');

        if (dot) {
          dot.className = 'dot-indicator';
          dot.style.background = '#F59E0B';
          dot.style.boxShadow = '0 0 10px #F59E0B';
        }
        if (text) {
          text.innerText = 'ONLINE / NO ACCESS';
          text.textContent = 'ONLINE / NO ACCESS';
          text.style.color = '#F59E0B';
        }

        var diagStage = (dataObj && dataObj.diag_stage) ? dataObj.diag_stage : 'UNKNOWN';
        var diagIp = (dataObj && dataObj.ip) ? dataObj.ip : 'NONE';
        var diagGw = (dataObj && dataObj.gateway) ? dataObj.gateway : 'NONE';
        var diagDns = (dataObj && dataObj.dns) ? dataObj.dns : 'NONE';
        var diagHttp = (dataObj && dataObj.http_status) ? ('HTTP ' + dataObj.http_status) : 'NO_HTTP';
        var diagErr = (dataObj && dataObj.diag_error) ? (' | ' + dataObj.diag_error) : '';
        logHandler('[WARN] Online / No Access [' + diagStage + '] (' + handlerState.targetBranch + '): IP=' + diagIp + ' GW=' + diagGw + ' DNS=' + diagDns + ' ' + diagHttp + diagErr);
        var uiMsg = (dataObj && dataObj.message) ? dataObj.message : 'Internet connected, but catalog.json unreachable.';
        if (diagErr) {
          uiMsg = uiMsg + ' (' + diagStage + ': ' + dataObj.diag_error + ')';
        }
        renderNoAccessPlaceholder(uiMsg);
      } else {
        handlerState.isOnline = false;
        handlerState.catalog = [];
        var reason = (dataObj && dataObj.reason) ? dataObj.reason : (errDetail ? errDetail : 'Check failed');
        if (typeof res === 'string' && !dataObj && (!errDetail || errDetail === 'Check failed')) {
          var cleanRes = res.replace(/^\s+/, '');
          if (cleanRes.charAt(0) !== '<') {
            reason = cleanRes.substring(0, 40);
          } else {
            reason = 'Invalid response from gateway (HTML)';
          }
        }
        if (typeof reason === 'string' && reason.indexOf('<') !== -1) {
          reason = 'Invalid response from gateway';
        }
        var stage = (dataObj && typeof dataObj.stage === 'number') ? dataObj.stage : 0;

        var isWifiDisabled = (stage === 1 || reason === 'WIFI_PLUGIN_DISABLED' || (dataObj && dataObj.wifi === 'DISABLED'));
        if (!isWifiDisabled && typeof window.getStoredPluginStatus === 'function') {
          if (window.getStoredPluginStatus('wifi') === 'DISABLED') {
            isWifiDisabled = true;
          }
        }

        if (isWifiDisabled) {
          setRetryButtonState('GREYED_OUT');
        } else {
          setRetryButtonState('ENABLED');
        }

        if (dot) {
          dot.className = 'dot-indicator inactive';
          dot.style.background = '#FF4D4D';
          dot.style.boxShadow = '0 0 10px #FF4D4D';
        }
        if (text) {
          text.innerText = 'OFFLINE';
          text.textContent = 'OFFLINE';
          text.style.color = '#FF4D4D';
        }

        if (isWifiDisabled) {
          logHandler('[OFFLINE] AutoX Wi-Fi Plugin is disabled. Tap Enable Wifi to connect.');
        } else if (reason === 'DEFAULT_WIFI_CREDENTIALS' || (dataObj && dataObj.default_credentials)) {
          logHandler('[WARN] Wi-Fi will not work: default placeholder SSID/password in wifi.conf.');
          logHandler('[CONFIG] Update CLIENT_SSID & CLIENT_PSK in /autox/data/wifi.conf on USB.');
        } else if (stage === 2 || (dataObj && dataObj.reason === 'GOOGLE_PING_FAILED')) {
          logHandler('[OFFLINE] Stage 2/3 Failed: Google Anycast ping (8.8.8.8) timed out.');
        } else {
          logHandler('[OFFLINE] Network check failed: ' + reason + (errDetail ? ' (' + errDetail + ')' : ''));
        }
        renderOfflinePlaceholder(reason, dataObj);
      }
    }, 12000);
  };

  window.loadPluginCatalog = function() {
    if (handlerState.environment === 'usb') {
      window.loadUsbCatalog();
      return;
    }
    if (handlerState.environment === 'installed') {
      window.loadInstalledPlugins();
      return;
    }
    if (!handlerState.isOnline) {
      handlerState.catalog = [];
      renderOfflinePlaceholder();
      return;
    }
    logHandler('[CATALOG] Querying remote repository catalog for branch: ' + handlerState.targetBranch + '...');
    sendXHR('cgi-bin/plugin_handler.cgi?action=catalog&branch=' + encodeURIComponent(handlerState.targetBranch) + '&_t=' + (new Date().getTime()), function(err, data) {
      if (handlerState.environment === 'usb' || handlerState.environment === 'installed') return;

      var dot = document.getElementById('ph-net-dot');
      var text = document.getElementById('ph-net-text');

      if (!err && data && typeof data === 'object') {
        if (data.status === 'OFFLINE') {
          handlerState.isOnline = false;
          handlerState.catalog = [];
          if (dot) {
            dot.className = 'dot-indicator inactive';
            dot.style.background = '#FF4D4D';
            dot.style.boxShadow = '0 0 10px #FF4D4D';
          }
          if (text) {
            text.innerText = 'OFFLINE';
            text.textContent = 'OFFLINE';
            text.style.color = '#FF4D4D';
          }
          logHandler('[OFFLINE] ' + (data.message || data.reason || 'Network offline during catalog refresh.'));
          renderOfflinePlaceholder(data.reason || '', data);
          return;
        }

        if (data.status === 'ONLINE_NO_ACCESS') {
          handlerState.isOnline = false;
          handlerState.catalog = [];
          if (dot) {
            dot.className = 'dot-indicator';
            dot.style.background = '#F59E0B';
            dot.style.boxShadow = '0 0 10px #F59E0B';
          }
          if (text) {
            text.innerText = 'ONLINE / NO ACCESS';
            text.textContent = 'ONLINE / NO ACCESS';
            text.style.color = '#F59E0B';
          }
          var diagStage = data.diag_stage || 'UNKNOWN';
          var diagMsg = data.message || ('Internet connected, but catalog.json unreachable (' + diagStage + ').');
          logHandler('[WARN] Online / No Access [' + diagStage + '] (' + handlerState.targetBranch + '): ' + (data.diag_error || diagMsg));
          renderNoAccessPlaceholder(diagMsg);
          return;
        }

        if (data.status !== 'FAILED' && !data.error) {
          var rawPkgs = null;
          if (data.packages && Object.prototype.toString.call(data.packages) === '[object Array]') {
            rawPkgs = data.packages;
          } else if (Object.prototype.toString.call(data) === '[object Array]') {
            rawPkgs = data;
          } else if (data.catalog && data.catalog.packages && Object.prototype.toString.call(data.catalog.packages) === '[object Array]') {
            rawPkgs = data.catalog.packages;
          } else if (data.catalog && Object.prototype.toString.call(data.catalog) === '[object Array]') {
            rawPkgs = data.catalog;
          }

          if (rawPkgs) {
            handlerState.isOnline = true;
            handlerState.catalog = reconcilePackages(rawPkgs, 'OTA');
            logHandler('[CATALOG] Retrieved ' + handlerState.catalog.length + ' remote package(s) from ' + handlerState.targetBranch + '.');
            renderCatalog(handlerState.catalog);
            return;
          }
        }
      }

      handlerState.catalog = [];
      logHandler('[WARN] Failed to parse remote catalog from ' + handlerState.targetBranch + ' on GitHub repository.');
      renderNoAccessPlaceholder('Failed to retrieve catalog.json from ' + handlerState.targetBranch + ' on GitHub repository.');
    });
  };

  window.loadUsbCatalog = function() {
    if (activeNetCheckXhr) {
      try { activeNetCheckXhr.abort(); } catch(e) {}
      activeNetCheckXhr = null;
    }
    handlerState.isChecking = true;

    var dot = document.getElementById('ph-net-dot');
    var text = document.getElementById('ph-net-text');
    var refreshBtn = document.getElementById('ph-btn-check-net');
    if (dot) {
      dot.className = 'dot-indicator';
      dot.style.background = '#38BDF8';
      dot.style.boxShadow = '0 0 8px #38BDF8';
    }
    if (text) {
      text.innerText = 'USB SCAN';
      text.textContent = 'USB SCAN';
      text.style.color = '#38BDF8';
    }
    setRetryButtonState('CHECKING');
    if (refreshBtn) {
      refreshBtn.innerText = 'Scan';
      refreshBtn.textContent = 'Scan';
    }

    logHandler('[USB] Scanning /tmp/mnt/sd*/autox/plugins/*.zip...');
    sendXHR('cgi-bin/plugin_handler.cgi?action=usb_catalog&_t=' + (new Date().getTime()), function(err, data) {
      handlerState.isChecking = false;
      if (handlerState.environment !== 'usb') return;

      setRetryButtonState('ENABLED');
      if (refreshBtn) {
        refreshBtn.innerText = 'Scan';
        refreshBtn.textContent = 'Scan';
        refreshBtn.style.color = '#38BDF8';
      }

      if (err || !data || data.status === 'ERROR') {
        var msg = (err && err.message) ? err.message : ((data && data.message) ? data.message : 'USB scan failed.');
        if (text) {
          text.innerText = 'USB ERROR';
          text.textContent = 'USB ERROR';
          text.style.color = '#FF4D4D';
        }
        if (dot) {
          dot.style.background = '#FF4D4D';
          dot.style.boxShadow = '0 0 8px #FF4D4D';
        }
        logHandler('[USB] Scan failed: ' + msg);
        renderUsbPlaceholder('USB SCAN ERROR', msg);
        return;
      }

      if (data.status === 'NO_USB') {
        handlerState.catalog = [];
        if (text) {
          text.innerText = 'NO USB';
          text.textContent = 'NO USB';
          text.style.color = '#F59E0B';
        }
        if (dot) {
          dot.style.background = '#F59E0B';
          dot.style.boxShadow = '0 0 8px #F59E0B';
        }
        logHandler('[USB] No USB drive with autox/plugins directory detected.');
        renderUsbPlaceholder('NO USB DRIVE DETECTED', 'Insert a FAT32 USB drive with packaged plugins inside autox/plugins/*.zip and tap Scan.');
        return;
      }

      var rawPkgs = (data && data.packages) ? data.packages : [];
      handlerState.catalog = reconcilePackages(rawPkgs, 'USB');
      if (text) {
        text.innerText = 'USB READY';
        text.textContent = 'USB READY';
        text.style.color = '#38BDF8';
      }
      if (dot) {
        dot.style.background = '#38BDF8';
        dot.style.boxShadow = '0 0 10px #38BDF8';
      }
      if (!handlerState.catalog.length) {
        logHandler('[USB] Mounted ' + (data.path || 'autox/plugins') + ' contains 0 .zip packages.');
        renderUsbPlaceholder('NO .ZIP PACKAGES ON USB', 'Place autox_<id>.zip files inside ' + (data.path || 'autox/plugins') + ' and tap Scan.');
        return;
      }

      logHandler('[USB] Found ' + handlerState.catalog.length + ' packaged plugin(s) in ' + (data.path || 'autox/plugins') + '.');
      renderCatalog(handlerState.catalog);
    }, 10000);
  };

  window.loadInstalledPlugins = function() {
    if (activeNetCheckXhr) {
      try { activeNetCheckXhr.abort(); } catch(e) {}
      activeNetCheckXhr = null;
    }
    handlerState.isChecking = true;

    var dot = document.getElementById('ph-net-dot');
    var text = document.getElementById('ph-net-text');
    var refreshBtn = document.getElementById('ph-btn-check-net');
    if (dot) {
      dot.className = 'dot-indicator';
      dot.style.background = '#818CF8';
      dot.style.boxShadow = '0 0 8px #818CF8';
    }
    if (text) {
      text.innerText = 'INSTALLED';
      text.textContent = 'INSTALLED';
      text.style.color = '#A5B4FC';
    }
    setRetryButtonState('ENABLED');
    if (refreshBtn) {
      refreshBtn.innerText = 'Refresh';
      refreshBtn.textContent = 'Refresh';
      refreshBtn.style.color = '#A5B4FC';
    }

    function buildFromList(list) {
      var items = [];
      var arr = list || [];
      for (var i = 0; i < arr.length; i++) {
        var lp = arr[i];
        if (!lp || !lp.id) continue;
        items.push({
          id: lp.id,
          title: lp.title || lp.id,
          subtitle: lp.subtitle || '',
          author: lp.author || 'AutoX',
          version: normalizeVersionStr(lp.version || '0.10'),
          size: 'CMU',
          category: lp.category || 'access',
          order: lp.order || 99,
          source: 'INSTALLED',
          reconciledStatus: 'INSTALLED_LOCAL',
          isProtected: isProtectedCorePlugin(lp.id)
        });
      }
      return items;
    }

    sendXHR('cgi-bin/plugins.cgi?_t=' + (new Date().getTime()), function(err, pData) {
      handlerState.isChecking = false;
      if (handlerState.environment !== 'installed') return;

      if (!err && pData) {
        var pList = pData.plugins || (Object.prototype.toString.call(pData) === '[object Array]' ? pData : null);
        if (pList) {
          window.AUTOX_PLUGINS = pList;
        }
      }
      handlerState.catalog = buildFromList(window.AUTOX_PLUGINS || []);
      logHandler('[INSTALLED] Loaded ' + handlerState.catalog.length + ' installed plugin(s) on CMU.');
      renderCatalog(handlerState.catalog);
    }, 6000);
  };

  function formatSystemBytes(bytes) {
    var b = parseInt(bytes, 10);
    if (isNaN(b) || b <= 0) return '';
    if (b >= 1048576) return (b / 1048576).toFixed(2) + ' MB';
    return (b / 1024).toFixed(1) + ' KB';
  }

  function buildSystemOtaCardHtml() {
    if (handlerState.environment !== 'prod' && handlerState.environment !== 'nonprod') {
      return '';
    }
    if (!handlerState.isOnline) {
      return '';
    }

    var ota = handlerState.systemOta;
    if (!ota || ota.status !== 'READY') {
      return '';
    }

    var localSysVer = normalizeVersionStr(ota.installed_version || window.AUTOX_SYSTEM_VERSION);
    var availVer = normalizeVersionStr(ota.available_version || '');
    var sizeLabel = formatSystemBytes(ota.zip_bytes);

    var html = '<div id="ph-system-ota-card" class="ph-card" style="border: 1px solid #38BDF8; background: rgba(12, 74, 110, 0.18);">';
    html += '  <table style="width: 100%; border-collapse: collapse;"><tr>';
    html += '    <td style="vertical-align: top; text-align: left;">';
    html += '      <div class="ph-title-row">';
    html += '        <span class="ph-title" style="color: #38BDF8;">AutoX System Tools OTA</span>';
    html += '        <span class="plugin-version-tag">v' + localSysVer + '</span>';
    html += '        <span style="display:inline-block;font-size:10px;font-weight:bold;color:#38BDF8;background:rgba(56,189,248,0.14);border:1px solid rgba(56,189,248,0.45);border-radius:3px;padding:1px 5px;margin-left:6px;vertical-align:middle;">SYSTEM</span>';
    if (sizeLabel) {
      html += '        <span class="ph-size" style="display: inline-block; font-size: 14px; font-weight: bold; color: #8E95AC; margin-left: 8px; vertical-align: baseline;">SIZE ' + sizeLabel + '</span>';
    }
    html += '      </div>';

    if (handlerState.systemOtaError) {
      html += '      <div class="ph-subtitle" style="color: #FF8080;">' + handlerState.systemOtaError + '</div>';
    } else {
      html += '      <div class="ph-subtitle">Core system tools OTA package <span class="ph-author" style="display: inline-block; font-size: 15px; color: #8E95AC; margin-left: 6px; white-space: nowrap;">by AutoX</span></div>';
    }

    html += '    </td>';
    html += '    <td style="width: 1%; vertical-align: middle; text-align: right; white-space: nowrap;">';

    if (handlerState.systemOtaBusy) {
      html += '      <button id="ph-btn-sys-ota" class="ph-btn-action busy" disabled>' + buildSpinnerHtml('sys_ota') + 'Verifying MD5...</button>';
    } else if (ota.update_available) {
      html += '      <button id="ph-btn-sys-ota" class="ph-btn-action download" onclick="window.startSystemOtaUpdate()" style="background: #0284C7; border-color: #38BDF8; color: #FFFFFF;">Update</button>';
    } else {
      html += '      <button id="ph-btn-sys-ota" class="ph-btn-action installed" onclick="window.startSystemOtaUpdate()">Reinstall</button>';
    }

    html += '    </td>';
    html += '  </tr></table>';
    html += '</div>';
    return html;
  }

  window.checkSystemOtaUpdate = function() {
    if (handlerState.environment !== 'prod' && handlerState.environment !== 'nonprod') {
      return;
    }
    var channel = (handlerState.environment === 'nonprod') ? 'nonprod' : 'prod';
    handlerState.systemOtaLoading = true;
    handlerState.systemOtaError = '';
    renderCatalog(handlerState.catalog);

    sendXHR('cgi-bin/system_update.cgi?action=check&channel=' + channel + '&_t=' + (new Date().getTime()), function(err, res) {
      handlerState.systemOtaLoading = false;
      if (handlerState.environment !== 'prod' && handlerState.environment !== 'nonprod') {
        return;
      }
      if (!err && res && typeof res === 'object') {
        handlerState.systemOta = res;
        if (res.status === 'READY') {
          logHandler('[SYSTEM_OTA] ' + res.branch + ': Installed v' + res.installed_version + ' | Available v' + res.available_version + ' | MD5 ' + res.zip_md5);
        } else if (res.message) {
          logHandler('[SYSTEM_OTA] ' + res.message);
        }
      } else {
        handlerState.systemOta = {
          status: 'UNAVAILABLE',
          message: err ? (err.message || 'System OTA check failed') : 'Invalid OTA manifest response'
        };
      }
      renderCatalog(handlerState.catalog);
    }, 15000);
  };

  window.startSystemOtaUpdate = function() {
    if (handlerState.busyPlugin || handlerState.systemOtaBusy) return;
    if (!handlerState.isOnline) {
      logHandler('[ERROR] Wi-Fi connection required for AutoX System Tools OTA.');
      return;
    }
    var ota = handlerState.systemOta;
    if (!ota || ota.status !== 'READY' || !ota.zip_md5) {
      handlerState.systemOtaError = 'Missing System Tools OTA MD5 manifest. Tap Check OTA first.';
      renderCatalog(handlerState.catalog);
      return;
    }

    var channel = (handlerState.environment === 'nonprod') ? 'nonprod' : 'prod';
    handlerState.systemOtaBusy = true;
    handlerState.systemOtaError = '';
    renderCatalog(handlerState.catalog);

    logHandler('[SYSTEM_OTA] Downloading autox_system_tools.zip (' + formatSystemBytes(ota.zip_bytes) + ') from ' + ota.branch + '...');
    logHandler('[SYSTEM_OTA] Enforcing strict MD5 verification: ' + ota.zip_md5);

    sendXHR('cgi-bin/system_update.cgi?action=update&channel=' + channel + '&_t=' + (new Date().getTime()), function(err, res) {
      if (err || !res || res.status !== 'STARTED') {
        handlerState.systemOtaBusy = false;
        var errMsg = (res && res.message) ? res.message : (err ? (err.message || String(err)) : 'OTA verification failed');
        handlerState.systemOtaError = errMsg;
        logHandler('[FAILED] System Tools OTA aborted: ' + errMsg);
        renderCatalog(handlerState.catalog);
        return;
      }

      handlerState.systemOtaBusy = false;
      logHandler('[VERIFIED] MD5 confirmed (' + (res.md5 || ota.zip_md5) + ') for v' + (res.version || ota.available_version) + '. Starting silent reinstall...');
      window.closePluginTools();
      if (typeof window.startOtaReinstallProgress === 'function') {
        window.startOtaReinstallProgress(res.version || ota.available_version, res.md5 || ota.zip_md5);
      }
    }, 120000);
  };

  function renderCatalog(packages) {
    var container = document.getElementById('ph-catalog-list');
    if (!container) return;

    var allPackages = packages || [];
    var sysOtaHtml = buildSystemOtaCardHtml();
    var isTabbedMode = (handlerState.environment !== 'usb');
    var effectiveTab = isTabbedMode ? updateOtaCategoryTabs(allPackages, !!sysOtaHtml) : '';

    if (!isTabbedMode) {
      hideOtaCategoryTabs();
    }

    var visiblePackages = [];
    var vi;
    if (isTabbedMode && effectiveTab) {
      for (vi = 0; vi < allPackages.length; vi++) {
        var vp = allPackages[vi];
        if (!vp) continue;
        var vpCat = String(vp.category || 'access').toLowerCase();
        if (vpCat === effectiveTab) {
          visiblePackages.push(vp);
        }
      }
    } else {
      visiblePackages = allPackages;
    }

    var showSysOtaInTab = (!!sysOtaHtml && (!isTabbedMode || effectiveTab === 'core'));
    var leadingSysHtml = showSysOtaInTab ? sysOtaHtml : '';

    if (!visiblePackages.length && !leadingSysHtml) {
      container.innerHTML = '<div class="ph-card" style="padding: 18px; text-align: center; color: #9CA3AF; font-size: 13px;">No plugins available in this view.</div>';
      return;
    }

    var html = leadingSysHtml;
    for (var i = 0; i < visiblePackages.length; i++) {
      var pkg = visiblePackages[i];
      var isBusy = (handlerState.busyPlugin === pkg.id);
      var statusType = pkg.reconciledStatus || 'AVAILABLE';
      var isProtected = isProtectedCorePlugin(pkg.id);
      var isConfirming = (handlerState.pendingUninstallId === pkg.id);

      var authorName = pkg.author || 'AutoX';
      var sizeText = (typeof pkg.size === 'number' || /^\d+$/.test(String(pkg.size || ''))) ? formatSystemBytes(pkg.size) : (pkg.size || '3.8 KB');
      var isUsbSource = (pkg.source === 'USB');
      var isLocalOnly = (statusType === 'INSTALLED_LOCAL');
      var clickHandler = isUsbSource ? ('window.installUsbPlugin(\'' + pkg.id + '\')') : ('window.downloadAndDeployPlugin(\'' + pkg.id + '\')');
      var sourceBadgeHtml = isUsbSource
        ? '<span style="display:inline-block;font-size:10px;font-weight:bold;color:#38BDF8;background:rgba(56,189,248,0.14);border:1px solid rgba(56,189,248,0.45);border-radius:3px;padding:1px 5px;margin-left:6px;vertical-align:middle;">USB</span>'
        : '';
      var coreBadgeHtml = isProtected
        ? '<span class="ph-core-tag">CORE</span>'
        : '';

      var vStr = String(pkg.version);
      if (vStr.charAt(0) !== 'v' && vStr.charAt(0) !== 'V') {
        vStr = 'v' + vStr;
      }

      html += '<div class="ph-card">';
      html += '  <table style="width: 100%; border-collapse: collapse;"><tr>';
      html += '    <td style="vertical-align: top; text-align: left;">';
      html += '      <div class="ph-title-row">';
      html += '        <span class="ph-title">' + pkg.title + '</span>';
      html += '        <span class="plugin-version-tag">' + vStr + '</span>';
      html +=          coreBadgeHtml;
      html +=          sourceBadgeHtml;
      if (!isLocalOnly) {
        html += '        <span class="ph-size" style="display: inline-block; font-size: 14px; font-weight: bold; color: #8E95AC; margin-left: 8px; vertical-align: baseline;">SIZE ' + sizeText + '</span>';
      }
      html += '      </div>';
      html += '      <div class="ph-subtitle">' + pkg.subtitle + ' <span class="ph-author" style="display: inline-block; font-size: 15px; color: #8E95AC; margin-left: 6px; white-space: nowrap;">by ' + authorName + '</span></div>';
      html += '    </td>';
      html += '    <td style="width: 255px; vertical-align: middle; text-align: right; white-space: nowrap;">';

      if (isBusy) {
        html += '      <button id="ph-btn-' + pkg.id + '" class="ph-btn-action busy" disabled>' + buildSpinnerHtml(pkg.id) + 'Working...</button>';
      } else if (isLocalOnly) {
        if (isProtected) {
          html += '      <span style="display:inline-block;font-size:12px;font-weight:bold;color:#A5B4FC;background:rgba(49,46,129,0.35);border:1px solid rgba(129,140,248,0.4);border-radius:5px;padding:7px 12px;">Protected Core</span>';
        } else {
          var uninstLabel = isConfirming ? 'Confirm?' : 'Uninstall';
          var uninstCls = isConfirming ? 'ph-btn-action uninstall confirming' : 'ph-btn-action uninstall';
          html += '      <button id="ph-btn-uninst-' + pkg.id + '" class="' + uninstCls + '" onclick="window.uninstallPlugin(\'' + pkg.id + '\')">' + uninstLabel + '</button>';
        }
      } else if (statusType === 'UPDATE_AVAILABLE') {
        html += '      <button id="ph-btn-' + pkg.id + '" class="ph-btn-action installed" onclick="' + clickHandler + '">Upgrade</button>';
        if (!isProtected) {
          var upgUninstLabel = isConfirming ? 'Confirm?' : 'Uninstall';
          var upgUninstCls = isConfirming ? 'ph-btn-action uninstall confirming' : 'ph-btn-action uninstall';
          html += '      <button id="ph-btn-uninst-' + pkg.id + '" class="' + upgUninstCls + '" onclick="window.uninstallPlugin(\'' + pkg.id + '\')">' + upgUninstLabel + '</button>';
        }
      } else if (statusType === 'UP_TO_DATE') {
        html += '      <button id="ph-btn-' + pkg.id + '" class="ph-btn-action installed" onclick="' + clickHandler + '">Reinstall</button>';
        if (!isProtected) {
          var repUninstLabel = isConfirming ? 'Confirm?' : 'Uninstall';
          var repUninstCls = isConfirming ? 'ph-btn-action uninstall confirming' : 'ph-btn-action uninstall';
          html += '      <button id="ph-btn-uninst-' + pkg.id + '" class="' + repUninstCls + '" onclick="window.uninstallPlugin(\'' + pkg.id + '\')">' + repUninstLabel + '</button>';
        }
      } else {
        html += '      <button id="ph-btn-' + pkg.id + '" class="ph-btn-action download" onclick="' + clickHandler + '">Install</button>';
      }

      html += '    </td>';
      html += '  </tr></table>';
      html += '</div>';
    }

    container.innerHTML = html;
  }

  function renderUsbPlaceholder(title, msg) {
    hideOtaCategoryTabs();
    var container = document.getElementById('ph-catalog-list');
    if (!container) return;
    container.innerHTML = '<div class="ph-card" style="border: 1px solid #38BDF8; background: rgba(12, 74, 110, 0.22); padding: 20px 16px; text-align: center; border-radius: 6px;">' +
      '<div style="color: #38BDF8; font-weight: bold; font-size: 15px; letter-spacing: 0.5px;">' + title + '</div>' +
      '<div style="color: #D1D5DB; margin-top: 8px; font-size: 13px; line-height: 1.4;">' + msg + '</div>' +
      '<div style="margin-top: 12px;">' +
        '<button class="ph-btn-action download" onclick="window.loadUsbCatalog()" style="padding: 0 22px; height: 36px; line-height: 34px; font-size: 14px;">Scan USB Again</button>' +
      '</div>' +
    '</div>';
  }

  function renderNoAccessPlaceholder(msg) {
    hideOtaCategoryTabs();
    var container = document.getElementById('ph-catalog-list');
    if (!container) return;
    container.innerHTML = '<div class="ph-card" style="border: 1px solid #F59E0B; background: rgba(245, 158, 11, 0.08); padding: 18px; text-align: center; border-radius: 6px;">' +
      '<div style="color: #F59E0B; font-weight: bold; font-size: 16px;">ONLINE / NO ACCESS</div>' +
      '<div style="color: #D1D5DB; margin-top: 8px; font-size: 13px;">' + msg + '</div>' +
      '<div style="color: #9CA3AF; margin-top: 6px; font-size: 12px;">AutoXTools repository catalog.json unreachable on ' + (handlerState.targetBranch || 'target branch') + '. Zero fallback to release.</div>' +
      '<div style="margin-top: 12px;">' +
        '<button class="ph-btn-action download" onclick="window.setPluginToolsEnvironment(\'usb\')" style="padding: 0 20px; height: 36px; line-height: 34px; font-size: 14px; background: #0C4A6E; border-color: #38BDF8;">Scan USB Plugins</button>' +
      '</div>' +
    '</div>';
  }

  function renderOfflinePlaceholder(reason, dataObj) {
    hideOtaCategoryTabs();
    var container = document.getElementById('ph-catalog-list');
    if (!container) return;

    var isWifiDisabled = (reason === 'WIFI_PLUGIN_DISABLED' || (dataObj && dataObj.wifi === 'DISABLED'));
    if (!isWifiDisabled && typeof window.getStoredPluginStatus === 'function') {
      if (window.getStoredPluginStatus('wifi') === 'DISABLED') {
        isWifiDisabled = true;
      }
    }

    var hasDefaultCreds = (reason === 'DEFAULT_WIFI_CREDENTIALS' || (dataObj && dataObj.default_credentials));

    var msg = 'Wi-Fi connection required to discover remote plugins, or scan USB for offline .zip packages.';
    if (isWifiDisabled) {
      msg = 'AutoX Wi-Fi Plugin is currently disabled. Enable Wi-Fi or install packaged .zip plugins from USB.';
    } else if (hasDefaultCreds) {
      msg = 'Wi-Fi connection required for remote catalog. Update wifi.conf or install offline .zip plugins from USB.';
    } else if (reason === 'GOOGLE_PING_FAILED') {
      msg = 'Wi-Fi connected but gateway/internet is unreachable (ping timed out).';
    }

    var html = '<div class="ph-card" style="border: 1px solid #374151; background: rgba(17, 24, 39, 0.6); padding: 20px 16px; text-align: center; border-radius: 6px;">';
    html += '  <div style="color: #FF4D4D; font-weight: bold; font-size: 15px; letter-spacing: 0.5px;">NETWORK DISCONNECTED</div>';
    html += '  <div style="color: #9CA3AF; margin-top: 8px; font-size: 13px; line-height: 1.4;">' + msg + '</div>';

    if (hasDefaultCreds) {
      html += '  <div style="background: rgba(245, 158, 11, 0.12); border: 1px solid #F59E0B; border-radius: 5px; padding: 10px 14px; margin: 12px auto 6px auto; max-width: 540px; text-align: left;">';
      html += '    <div style="color: #F59E0B; font-weight: bold; font-size: 13.5px; margin-bottom: 4px;">Wi-Fi Credentials Not Configured</div>';
      html += '    <div style="color: #E2E8F0; font-size: 12px; line-height: 1.4;">Default placeholder SSID (<strong>YourSSID</strong>) and password detected in <code style="color: #FBBF24;">wifi.conf</code>. Wi-Fi will not work unless the password and SSID are updated on the USB drive at <code style="color: #38BDF8;">/autox/data/wifi.conf</code>.</div>';
      html += '  </div>';
    }

    html += '  <div style="margin-top: 14px;">';
    if (isWifiDisabled) {
      html += '    <button id="ph-btn-enable-wifi" class="ph-btn-action download" onclick="window.enableWifiFromPluginTools()" style="padding: 0 22px; height: 38px; line-height: 36px; font-size: 15px; font-weight: bold; background: #0284C7; border: 1px solid #38BDF8; color: #FFFFFF; border-radius: 6px; cursor: pointer; margin-right: 10px;">Enable Wifi</button>';
    }
    html += '    <button id="ph-btn-scan-usb-offline" class="ph-btn-action download" onclick="window.setPluginToolsEnvironment(\'usb\')" style="padding: 0 22px; height: 38px; line-height: 36px; font-size: 15px; font-weight: bold; background: #0C4A6E; border: 1px solid #38BDF8; color: #FFFFFF; border-radius: 6px; cursor: pointer;">Scan USB Plugins</button>';
    html += '  </div>';

    if (!isWifiDisabled) {
      html += '  <div style="color: #6B7280; margin-top: 8px; font-size: 11px;">Connect to an active hotspot and tap Retry, or tap Scan USB Plugins.</div>';
    }

    html += '</div>';
    container.innerHTML = html;
  }

  window.enableWifiFromPluginTools = function() {
    var btn = document.getElementById('ph-btn-enable-wifi');
    if (btn) {
      btn.disabled = true;
      btn.style.opacity = '0.6';
      btn.innerHTML = '<span class="autox-spinner"></span>Enabling Wifi...';
    }
    logHandler('[WIFI] Enabling AutoX Wi-Fi service...');

    sendXHR('cgi-bin/tweak_toggle.cgi?tweak=wifi&_t=' + (new Date().getTime()), function(err, res) {
      if (err) {
        logHandler('[FAILED] Wi-Fi toggle request failed: ' + (err.message || String(err)));
        if (btn) {
          btn.disabled = false;
          btn.style.opacity = '1.0';
          btn.innerHTML = 'Enable Wifi';
        }
        return;
      }
      logHandler('[WIFI] Wi-Fi enablement signal dispatched. Waiting for driver initialization...');

      if (typeof window.setStoredPluginStatus === 'function') {
        window.setStoredPluginStatus('wifi', 'ENABLED');
      }
      if (typeof window.refreshAllPluginStatuses === 'function') {
        window.refreshAllPluginStatuses();
      }

      setTimeout(function() {
        logHandler('[WIFI] Re-checking network connection...');
        window.checkInternetConnection();
      }, 2500);
    }, 12000);
  };

  function startDeployStatusPolling(pluginId) {
    var pollCount = 0;
    var maxPolls = 35;

    function refreshActiveCatalogView() {
      if (handlerState.environment === 'usb') {
        if (typeof window.loadUsbCatalog === 'function') {
          window.loadUsbCatalog();
        }
      } else if (handlerState.environment === 'installed') {
        if (typeof window.loadInstalledPlugins === 'function') {
          window.loadInstalledPlugins();
        }
      } else {
        if (typeof window.loadPluginCatalog === 'function') {
          window.loadPluginCatalog();
        }
      }
    }

    function checkDeployStatus() {
      pollCount++;
      sendXHR('cgi-bin/plugin_handler.cgi?action=install_status&plugin=' + pluginId + '&_t=' + (new Date().getTime()), function(sErr, sData) {
        var st = (sData && sData.status) ? sData.status : '';
        if (st === 'INSTALLED') {
          stopBusyIndicator();
          handlerState.busyPlugin = null;
          var deployEnabled = !!(sData && (sData.enabled === true || sData.enabled === 'true'));
          var deployRebootReq = !!(sData && (sData.reboot_required === true || sData.reboot_required === 'true'));
          if (typeof window.invalidatePluginUiCache === 'function') {
            window.invalidatePluginUiCache(pluginId);
          }
          logHandler('[SUCCESS] ' + pluginId + ' successfully installed to /tmp/mnt/data_persist/autox/plugins!');
          logHandler('[REGISTRY] Synchronized plugins.json & window.AUTOX_PLUGINS (UI cache refreshed).');
          logHandler('[SEAL] VFS sync executed. Rootfs mounted ro.');

          // Reload dynamic registry from cgi-bin/plugins.cgi to update local cache
          sendXHR('cgi-bin/plugins.cgi?_t=' + (new Date().getTime()), function(pErr, pData) {
            var entryEnabled = false;
            var entryRebootReq = false;
            if (!pErr && pData) {
              var pList = pData.plugins || (Object.prototype.toString.call(pData) === '[object Array]' ? pData : null);
              if (pList) {
                window.AUTOX_PLUGINS = pList;
                for (var pi = 0; pi < pList.length; pi++) {
                  if (pList[pi] && pList[pi].id === pluginId) {
                    entryEnabled = (pList[pi].status === 'ENABLED' || pList[pi].status === 'ACTIVE');
                    entryRebootReq = (pList[pi].reboot_required === true || pList[pi].reboot_required === 'true');
                    break;
                  }
                }
              }
            }
            if (typeof window.loadDynamicPlugins === 'function') {
              window.loadDynamicPlugins();
            }
            if (handlerState.environment !== 'usb' && handlerState.environment !== 'installed' && handlerState.catalog && handlerState.catalog.length) {
              handlerState.catalog = reconcilePackages(handlerState.catalog, 'OTA');
              renderCatalog(handlerState.catalog);
            }
            if (pluginId === 'wifi' && handlerState.environment !== 'usb' && handlerState.environment !== 'installed') {
              logHandler('[WIFI] Re-verifying network link after Wi-Fi update...');
              setTimeout(function() {
                if (handlerState.environment !== 'usb' && handlerState.environment !== 'installed') {
                  window.checkInternetConnection();
                }
              }, 3500);
            } else {
              refreshActiveCatalogView();
            }
            if ((deployEnabled && deployRebootReq) || (entryEnabled && entryRebootReq)) {
              logHandler('[REBOOT] ' + pluginId + ' updated while active (REBOOT_REQUIRED=true). Prompting CMU reboot.');
              if (typeof window.showPluginRebootModal === 'function') {
                window.showPluginRebootModal(pluginId);
              }
            }
          }, 5000);
        } else if (st === 'REMOVED') {
          stopBusyIndicator();
          handlerState.busyPlugin = null;
          if (typeof window.invalidatePluginUiCache === 'function') {
            window.invalidatePluginUiCache(pluginId);
          }
          logHandler('[SUCCESS] ' + pluginId + ' uninstalled and removed from CMU.');
          logHandler('[REGISTRY] Rebuilt plugins.json & window.AUTOX_PLUGINS (UI cache cleared).');
          try {
            if (window.localStorage) {
              window.localStorage.removeItem('autox_tweak_' + pluginId);
            }
          } catch(e) {}
          sendXHR('cgi-bin/plugins.cgi?_t=' + (new Date().getTime()), function(pErr, pData) {
            if (!pErr && pData) {
              var pList = pData.plugins || (Object.prototype.toString.call(pData) === '[object Array]' ? pData : null);
              if (pList) {
                window.AUTOX_PLUGINS = pList;
              }
            }
            if (typeof window.loadDynamicPlugins === 'function') {
              window.loadDynamicPlugins();
            }
            refreshActiveCatalogView();
          }, 5000);
        } else if (st === 'ERROR') {
          stopBusyIndicator();
          handlerState.busyPlugin = null;
          var errDetail = (sData && sData.message) ? sData.message : 'Check deployment logs on CMU.';
          logHandler('[FAILED] CMU operation error: ' + errDetail);
          refreshActiveCatalogView();
        } else {
          if (pollCount < maxPolls) {
            setTimeout(checkDeployStatus, 1500);
          } else {
            stopBusyIndicator();
            handlerState.busyPlugin = null;
            logHandler('[WARN] CMU operation taking longer than expected. Check dashboard.');
            refreshActiveCatalogView();
          }
        }
      }, 3000);
    }

    setTimeout(checkDeployStatus, 1500);
  }

  window.uninstallPlugin = function(pluginId) {
    if (handlerState.busyPlugin) return;
    if (isProtectedCorePlugin(pluginId)) {
      logHandler('[BLOCKED] Core protected plugin "' + pluginId + '" cannot be uninstalled (upgrade only).');
      return;
    }

    if (handlerState.pendingUninstallId !== pluginId) {
      if (handlerState.pendingUninstallTimer) {
        clearTimeout(handlerState.pendingUninstallTimer);
        handlerState.pendingUninstallTimer = null;
      }
      handlerState.pendingUninstallId = pluginId;
      renderCatalog(handlerState.catalog);
      logHandler('[CONFIRM] Tap Confirm? again within 4s to uninstall "' + pluginId + '".');
      handlerState.pendingUninstallTimer = setTimeout(function() {
        handlerState.pendingUninstallId = null;
        handlerState.pendingUninstallTimer = null;
        renderCatalog(handlerState.catalog);
      }, 4000);
      return;
    }

    if (handlerState.pendingUninstallTimer) {
      clearTimeout(handlerState.pendingUninstallTimer);
      handlerState.pendingUninstallTimer = null;
    }
    handlerState.pendingUninstallId = null;
    handlerState.busyPlugin = pluginId;
    startBusyIndicator(pluginId, 'ph-btn-uninst-' + pluginId);

    logHandler('[UNINSTALL] Removing ' + pluginId + ' via Plugin Handler...');
    sendXHR('cgi-bin/plugin_handler.cgi?action=remove&plugin=' + encodeURIComponent(pluginId) + '&_t=' + (new Date().getTime()), function(remErr, remRes) {
      if (remErr || (remRes && remRes.status === 'ERROR')) {
        stopBusyIndicator();
        handlerState.busyPlugin = null;
        logHandler('[FAILED] Uninstall failed: ' + (remErr ? remErr.message : (remRes ? remRes.message : 'Unknown error')));
        renderCatalog(handlerState.catalog);
        return;
      }

      logHandler('[CMU] Running plugin do_uninstall() and cleaning registry...');
      startDeployStatusPolling(pluginId);
    }, 5000);
  };

  window.installUsbPlugin = function(pluginId) {
    if (handlerState.busyPlugin) return;
    handlerState.busyPlugin = pluginId;
    startBusyIndicator(pluginId);

    logHandler('[USB] Installing autox_' + pluginId + '.zip directly from USB autox/plugins...');
    sendXHR('cgi-bin/plugin_handler.cgi?action=install_usb&plugin=' + encodeURIComponent(pluginId) + '&_t=' + (new Date().getTime()), function(deployErr, deployRes) {
      if (deployErr || (deployRes && deployRes.status === 'ERROR')) {
        stopBusyIndicator();
        handlerState.busyPlugin = null;
        logHandler('[FAILED] USB installation launch failed: ' + (deployErr ? deployErr.message : (deployRes ? deployRes.message : 'Unknown error')));
        if (typeof window.loadUsbCatalog === 'function') {
          window.loadUsbCatalog();
        }
        return;
      }

      logHandler('[CMU] Unpacking USB .zip in RAM and installing onto persistent storage...');
      startDeployStatusPolling(pluginId);
    }, 5000);
  };

  window.downloadAndDeployPlugin = function(pluginId) {
    if (handlerState.busyPlugin) return;
    if (!handlerState.isOnline) {
      logHandler('[ERROR] Cannot install or upgrade plugins while offline.');
      return;
    }
    if (!handlerState.catalog || !handlerState.catalog.length) {
      logHandler('[ERROR] No active catalog payload available.');
      return;
    }
    handlerState.busyPlugin = pluginId;
    startBusyIndicator(pluginId);

    logHandler('[START] Initiating download and installation for: ' + pluginId + ' from ' + handlerState.targetBranch);
    logHandler('[TLS] Connecting to AutoXTools/AutoX-System-Tools-Plugins (' + handlerState.targetBranch + ') via native OpenSSL TLS 1.2...');

    // Step 1: Download to /tmp
    var dlUrl = 'cgi-bin/plugin_handler.cgi?action=download&plugin=' + pluginId + '&branch=' + encodeURIComponent(handlerState.targetBranch) + '&_t=' + (new Date().getTime());
    sendXHR(dlUrl, function(err, dlRes) {
      if (err || (dlRes && dlRes.status === 'FAILED')) {
        stopBusyIndicator();
        logHandler('[FAILED] Download error: ' + (err ? err.message : (dlRes ? dlRes.message : 'Unknown error')));
        handlerState.busyPlugin = null;
        if (handlerState.catalog && handlerState.catalog.length) {
          renderCatalog(handlerState.catalog);
        } else {
          window.loadPluginCatalog();
        }
        return;
      }

      logHandler('[STAGED] Download complete: /tmp/autox_downloads/autox_' + pluginId + '.zip staged in RAM.');
      logHandler('[UNZIP] Unpacking archive & verifying autox_' + pluginId + '.sh payload.');
      logHandler('[DEPLOY] Network transfer complete. Socket closed.');
      logHandler('[CMU] Initiating autonomous CMU installation on persistent storage...');

      // Step 2: Trigger CMU execution (acknowledged immediately by CMU, socket closes)
      sendXHR('cgi-bin/plugin_handler.cgi?action=install&plugin=' + pluginId + '&_t=' + (new Date().getTime()), function(deployErr, deployRes) {
        if (deployErr || (deployRes && deployRes.status === 'ERROR')) {
          stopBusyIndicator();
          handlerState.busyPlugin = null;
          logHandler('[FAILED] CMU installation launch failed: ' + (deployErr ? deployErr.message : (deployRes ? deployRes.message : 'Unknown error')));
          if (typeof window.loadPluginCatalog === 'function') {
            window.loadPluginCatalog();
          }
          return;
        }

        logHandler('[CMU] Installation process actively executing on CMU...');
        startDeployStatusPolling(pluginId);
      }, 5000);
    }, 60000);
  };

})();
