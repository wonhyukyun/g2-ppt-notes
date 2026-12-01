/**
 * PPT Notes — Google Slides / PowerPoint(.pptx) 노트 제공용 Apps Script
 *
 * 설정:
 *  1. script.google.com 에서 새 프로젝트를 만들고 이 파일 내용을 Code.gs 에 붙여 넣습니다.
 *  2. 프로젝트 설정(⚙︎) → "appsscript.json 매니페스트 파일 표시"를 켜고 appsscript.json 내용을 붙여 넣습니다.
 *  3. 프로젝트 설정 → 스크립트 속성에 KEY = (아무도 모를 긴 문자열) 을 추가합니다.
 *  4. 배포 → 새 배포 → 유형: 웹 앱, 실행: 나, 액세스 권한: 모든 사용자 → 배포 → 권한 허용
 *  5. 나온 웹 앱 URL(…/exec)과 KEY를 PPT Notes 플러그인 설정에 입력합니다.
 *
 * 요청: GET <웹앱URL>?key=KEY&id=<파일 ID 또는 링크>&action=notes|thumb|ping[&page=<슬라이드 id>]
 *       GET <웹앱URL>?key=KEY&action=list[&q=<이름 검색어>]   ← 내 Drive의 프레젠테이션 목록 (앱에서 바로 고르기)
 *
 * 지원 파일:
 *  - Google Slides 문서: 노트 + 슬라이드 이미지(발표 화면 모드)
 *  - Drive에 올린 PowerPoint(.pptx): 노트만 (파일을 직접 풀어서 읽음, 슬라이드 이미지는 없음)
 */
var MIME_SLIDES = 'application/vnd.google-apps.presentation';
var MIME_PPTX = 'application/vnd.openxmlformats-officedocument.presentationml.presentation';

function doGet(e) {
  var p = (e && e.parameter) || {};
  var key = PropertiesService.getScriptProperties().getProperty('KEY');
  if (!key || p.key !== key) return json_({ ok: false, error: 'unauthorized' });
  try {
    if (p.action === 'list') return json_(list_(p.q || ''));
    var id = extractId_(p.id || '');
    if (!id) return json_({ ok: false, error: '프레젠테이션 링크 또는 ID가 필요합니다' });
    if (p.action === 'ping') return json_({ ok: true });
    var file = DriveApp.getFileById(id);
    var mime = file.getMimeType();
    if (mime === MIME_PPTX) {
      if (p.action === 'thumb') {
        return json_({ ok: false, error: 'PowerPoint(.pptx) 파일은 슬라이드 이미지를 만들 수 없습니다. 발표 화면 모드는 Google Slides로 변환한 문서에서 쓰세요 (파일 → Google Slides로 저장)' });
      }
      return json_(pptxNotes_(file));
    }
    if (mime !== MIME_SLIDES) return json_({ ok: false, error: '프레젠테이션 파일이 아닙니다 (' + mime + ')' });
    if (p.action === 'thumb') return json_(thumb_(id, p.page || ''));
    return json_(notes_(id));
  } catch (err) {
    return json_({ ok: false, error: String((err && err.message) || err) });
  }
}

function extractId_(s) {
  s = String(s).trim();
  var m = s.match(/\/(?:presentation\/d|file\/d)\/([a-zA-Z0-9_-]{20,})/) || s.match(/[?&]id=([a-zA-Z0-9_-]{20,})/);
  if (m) return m[1];
  return /^[a-zA-Z0-9_-]{20,}$/.test(s) ? s : '';
}

// ───────────────────────── Drive 파일 목록 ─────────────────────────

/** 최근에 보거나 고친 순서로 Google Slides 문서와 .pptx 파일 목록 */
function list_(q) {
  var query = "(mimeType = '" + MIME_SLIDES + "' or mimeType = '" + MIME_PPTX + "') and trashed = false";
  q = String(q).trim().slice(0, 100);
  if (q) query += " and name contains '" + q.replace(/\\/g, '\\\\').replace(/'/g, "\\'") + "'";
  var url = 'https://www.googleapis.com/drive/v3/files?' + [
    'q=' + encodeURIComponent(query),
    'orderBy=' + encodeURIComponent('recency desc'),
    'pageSize=50',
    'fields=' + encodeURIComponent('files(id,name,mimeType,modifiedTime,size)'),
    'includeItemsFromAllDrives=true',
    'supportsAllDrives=true',
  ].join('&');
  var res = UrlFetchApp.fetch(url, { headers: { Authorization: 'Bearer ' + ScriptApp.getOAuthToken() }, muteHttpExceptions: true });
  if (res.getResponseCode() !== 200) return { ok: false, error: 'Drive 목록 오류 ' + res.getResponseCode() + ': ' + res.getContentText().slice(0, 200) };
  var files = (JSON.parse(res.getContentText()).files || []).map(function (f) {
    return { id: f.id, name: f.name, format: f.mimeType === MIME_PPTX ? 'pptx' : 'slides', modified: f.modifiedTime || '', size: Number(f.size || 0) };
  });
  return { ok: true, files: files };
}

// ───────────────────────── Google Slides 문서 ─────────────────────────

/** 슬라이드별 제목과 발표자 노트 */
function notes_(id) {
  var pres = SlidesApp.openById(id);
  var slides = pres.getSlides().map(function (s, i) {
    var text = '';
    try { text = s.getNotesPage().getSpeakerNotesShape().getText().asString(); } catch (e) {}
    var skipped = false;
    try { skipped = s.isSkipped(); } catch (e) {}
    return { index: i + 1, id: s.getObjectId(), title: title_(s), notes: text.replace(/\n+$/, ''), skipped: skipped };
  });
  return { ok: true, id: id, format: 'slides', name: pres.getName(), slides: slides };
}

function title_(slide) {
  var shapes = slide.getShapes();
  var T = SlidesApp.PlaceholderType;
  for (var i = 0; i < shapes.length; i++) {
    try {
      var t = shapes[i].getPlaceholderType();
      if (t === T.TITLE || t === T.CENTERED_TITLE) {
        var s = shapes[i].getText().asString().trim();
        if (s) return s.split('\n')[0];
      }
    } catch (e) {}
  }
  for (var j = 0; j < shapes.length; j++) {
    try {
      var s2 = shapes[j].getText().asString().trim();
      if (s2) return s2.split('\n')[0];
    } catch (e) {}
  }
  return '';
}

/** 슬라이드 한 장을 PNG(base64)로 — 발표 화면 모드(B)용 */
function thumb_(id, pageId) {
  if (!/^[a-zA-Z0-9_.:-]+$/.test(pageId)) return { ok: false, error: 'page 가 필요합니다' };
  var url = 'https://docs.google.com/presentation/d/' + id + '/export/png?pageid=' + encodeURIComponent(pageId);
  var res = UrlFetchApp.fetch(url, {
    headers: { Authorization: 'Bearer ' + ScriptApp.getOAuthToken() },
    muteHttpExceptions: true,
  });
  if (res.getResponseCode() !== 200) return { ok: false, error: '슬라이드 이미지 오류 ' + res.getResponseCode() };
  return { ok: true, page: pageId, mime: 'image/png', data: Utilities.base64Encode(res.getBlob().getBytes()) };
}

// ───────────────────────── PowerPoint(.pptx) ─────────────────────────

// 노트를 읽는 데 필요한 XML만 (이미지·동영상 등은 받지 않음)
var PPTX_WANTED = /^(ppt\/presentation\.xml|ppt\/_rels\/presentation\.xml\.rels|ppt\/slides\/(_rels\/)?slide\d+\.xml(\.rels)?|ppt\/notesSlides\/notesSlide\d+\.xml)$/;

/**
 * Drive의 .pptx 파일에서 노트를 읽는다. 파일이 바뀌지 않았으면 캐시 사용.
 * 큰 파일(50MB 초과)도 읽을 수 있도록 파일 전체를 받지 않고,
 * zip 목차(중앙 디렉터리)를 먼저 읽은 뒤 필요한 XML 조각만 HTTP Range로 받는다.
 */
function pptxNotes_(file) {
  var id = file.getId();
  var cacheKey = 'pptx:' + id + ':' + file.getLastUpdated().getTime();
  var cache = CacheService.getScriptCache();
  var hit = cacheGet_(cache, cacheKey);
  if (hit) return hit;

  var token = ScriptApp.getOAuthToken();
  var url = 'https://www.googleapis.com/drive/v3/files/' + id + '?alt=media&supportsAllDrives=true';
  // 호출 제한에 걸리지 않도록 10건씩 나눠서 요청. 바이트 배열은 변환하지 않고 그대로 쓴다(읽을 때 &255)
  var fetchRanges = function (ranges) {
    var out = [];
    for (var i = 0; i < ranges.length; i += 10) {
      if (i > 0) Utilities.sleep(300);
      var reqs = ranges.slice(i, i + 10).map(function (r) {
        return { url: url, headers: { Authorization: 'Bearer ' + token, Range: 'bytes=' + r[0] + '-' + r[1] }, muteHttpExceptions: true };
      });
      UrlFetchApp.fetchAll(reqs).forEach(function (res) {
        var code = res.getResponseCode();
        if (code !== 206 && code !== 200) throw new Error('Drive 파일 읽기 오류 ' + code);
        out.push(res.getContent());
      });
    }
    return out;
  };
  var inflate = function (raw, crc, size) {
    var gz = Utilities.newBlob(toSigned_(gzipWrap_(raw, crc, size)), 'application/x-gzip');
    return Utilities.ungzip(gz).getDataAsString('UTF-8');
  };
  var decode = function (raw) {
    return Utilities.newBlob(toSigned_(raw)).getDataAsString('UTF-8');
  };

  var files = readZipEntries_(Number(file.getSize()), fetchRanges, PPTX_WANTED, inflate, decode);
  var deck = parsePptx_(files);
  var out = { ok: true, id: file.getId(), format: 'pptx', name: file.getName().replace(/\.pptx$/i, ''), slides: deck };
  cachePut_(cache, cacheKey, out, 21600);
  return out;
}

// ───────── 캐시: gzip 압축 + 90KB 조각으로 나눠 저장 (값 하나당 100KB 제한 회피) ─────────

var CACHE_PIECE = 90000;

function cachePut_(cache, key, obj, ttl) {
  try {
    var gz = Utilities.gzip(Utilities.newBlob(JSON.stringify(obj), 'application/json'));
    var b64 = Utilities.base64Encode(gz.getBytes());
    var n = Math.ceil(b64.length / CACHE_PIECE);
    if (n > 50) return; // 너무 크면 캐시하지 않음 (약 4.5MB 이상)
    var map = {};
    map[key] = String(n);
    for (var i = 0; i < n; i++) map[key + ':' + i] = b64.substr(i * CACHE_PIECE, CACHE_PIECE);
    cache.putAll(map, ttl);
  } catch (e) { /* 캐시 실패는 무시 */ }
}

function cacheGet_(cache, key) {
  try {
    var head = cache.get(key);
    if (!head) return null;
    var n = Number(head), keys = [];
    for (var i = 0; i < n; i++) keys.push(key + ':' + i);
    var got = cache.getAll(keys), b64 = '';
    for (var j = 0; j < n; j++) {
      if (got[keys[j]] == null) return null; // 일부 조각이 만료됨
      b64 += got[keys[j]];
    }
    var blob = Utilities.newBlob(Utilities.base64Decode(b64), 'application/x-gzip');
    return JSON.parse(Utilities.ungzip(blob).getDataAsString('UTF-8'));
  } catch (e) {
    return null;
  }
}

// ───────── zip 부분 읽기 (순수 함수: 로컬 Node에서도 그대로 시험 가능) ─────────

function u8_(b, i) { return b[i] & 255; }
function u16_(b, i) { return u8_(b, i) | (u8_(b, i + 1) << 8); }
function u32_(b, i) { return (u8_(b, i) | (u8_(b, i + 1) << 8) | (u8_(b, i + 2) << 16)) + u8_(b, i + 3) * 16777216; }
function u64_(b, i) { return u32_(b, i) + u32_(b, i + 4) * 4294967296; }
function toUnsigned_(bytes) { var o = new Array(bytes.length); for (var i = 0; i < bytes.length; i++) o[i] = bytes[i] & 255; return o; }
function toSigned_(bytes) { var o = new Array(bytes.length); for (var i = 0; i < bytes.length; i++) o[i] = bytes[i] > 127 ? bytes[i] - 256 : bytes[i]; return o; }
function slice_(b, s, e) { return Array.prototype.slice.call(b, s, e); }

/** raw deflate 데이터에 gzip 머리·꼬리를 붙인다 (Utilities.ungzip 으로 풀기 위해) */
function gzipWrap_(raw, crc, size) {
  var head = [0x1f, 0x8b, 8, 0, 0, 0, 0, 0, 0, 0xff];
  var tail = [crc & 255, (crc >>> 8) & 255, (crc >>> 16) & 255, (crc >>> 24) & 255,
              size & 255, (size >>> 8) & 255, (size >>> 16) & 255, (size >>> 24) & 255];
  return head.concat(slice_(raw, 0, raw.length), tail);
}

/**
 * zip 파일에서 이름이 wanted 에 맞는 항목만 꺼낸다.
 * @param size        파일 크기(바이트)
 * @param fetchRanges [[시작, 끝(포함)], …] → 각 범위의 바이트 배열(0~255)
 * @param inflate     (raw deflate 바이트, crc32, 원래 크기) → 문자열
 * @param decode      (바이트) → UTF-8 문자열
 */
function readZipEntries_(size, fetchRanges, wanted, inflate, decode) {
  // 1) 끝부분에서 EOCD(목차 끝 표시) 찾기
  var tailLen = Math.min(size, 65536 + 22);
  var tailStart = size - tailLen;
  var tail = fetchRanges([[tailStart, size - 1]])[0];
  var eocd = -1;
  for (var i = tail.length - 22; i >= 0; i--) {
    if (u32_(tail, i) === 0x06054b50) { eocd = i; break; }
  }
  if (eocd < 0) throw new Error('pptx(zip) 형식이 아닙니다');
  var cdSize = u32_(tail, eocd + 12), cdOffset = u32_(tail, eocd + 16);
  // zip64 (아주 큰 파일)
  if (cdOffset === 0xffffffff || cdSize === 0xffffffff) {
    var loc = eocd - 20;
    if (loc < 0 || u32_(tail, loc) !== 0x07064b50) throw new Error('zip64 정보를 찾지 못했습니다');
    var z64Off = u64_(tail, loc + 8);
    var z64 = z64Off >= tailStart ? slice_(tail, z64Off - tailStart, z64Off - tailStart + 56) : fetchRanges([[z64Off, z64Off + 55]])[0];
    cdSize = u64_(z64, 40); cdOffset = u64_(z64, 48);
  }

  // 2) 중앙 디렉터리(목차) 읽기
  var cd = cdOffset >= tailStart
    ? slice_(tail, cdOffset - tailStart, cdOffset - tailStart + cdSize)
    : fetchRanges([[cdOffset, cdOffset + cdSize - 1]])[0];
  var entries = [];
  for (var p = 0; p + 46 <= cd.length && u32_(cd, p) === 0x02014b50;) {
    var nameLen = u16_(cd, p + 28), extraLen = u16_(cd, p + 30), commentLen = u16_(cd, p + 32);
    var name = String.fromCharCode.apply(null, toUnsigned_(slice_(cd, p + 46, p + 46 + nameLen)));
    var e = {
      name: name, method: u16_(cd, p + 10), crc: u32_(cd, p + 16),
      csize: u32_(cd, p + 20), usize: u32_(cd, p + 24), offset: u32_(cd, p + 42),
    };
    if (wanted.test(name)) entries.push(e);
    p += 46 + nameLen + extraLen + commentLen;
  }

  // 3) 필요한 항목만 받기. 파일 안에서 가까이 붙어 있는 항목들은 하나의 범위로 묶어서 요청 수를 줄인다
  //    (지역 헤더의 가변 길이를 고려해 항목마다 여유를 둠)
  var GAP = 256 * 1024, SPAN = 8 * 1024 * 1024;
  entries.sort(function (a, b) { return a.offset - b.offset; });
  var groups = [];
  entries.forEach(function (e) {
    var end = Math.min(size - 1, e.offset + 30 + e.name.length + 1024 + e.csize);
    var g = groups[groups.length - 1];
    if (g && e.offset - g.end <= GAP && end - g.start <= SPAN) { g.end = Math.max(g.end, end); g.items.push(e); }
    else groups.push({ start: e.offset, end: end, items: [e] });
  });
  var chunks = groups.length ? fetchRanges(groups.map(function (g) { return [g.start, g.end]; })) : [];
  var files = {};
  groups.forEach(function (g, k) {
    var chunk = chunks[k];
    g.items.forEach(function (e) { readEntry_(e, chunk, e.offset - g.start); });
  });
  function readEntry_(e, b, at) {
    if (u32_(b, at) !== 0x04034b50) throw new Error('zip 항목을 읽지 못했습니다: ' + e.name);
    var start = at + 30 + u16_(b, at + 26) + u16_(b, at + 28);
    var raw = slice_(b, start, start + e.csize);
    if (e.method === 0) files[e.name] = decode(raw);
    else if (e.method === 8) files[e.name] = inflate(raw, e.crc, e.usize);
    else throw new Error('지원하지 않는 압축 방식(' + e.method + '): ' + e.name);
  }
  return files;
}

/**
 * pptx 안의 XML 문자열들(경로 → 내용)로 슬라이드 목록을 만든다.
 * Apps Script 기능을 쓰지 않는 순수 함수라 로컬(Node)에서도 그대로 시험할 수 있다.
 */
function parsePptx_(files) {
  var pres = files['ppt/presentation.xml'] || '';
  var presRels = relMap_(files['ppt/_rels/presentation.xml.rels'] || '');
  // 발표 순서: presentation.xml 의 sldIdLst 순서
  var order = [];
  var re = /<p:sldId\b[^>]*\br:id="([^"]+)"/g, m;
  while ((m = re.exec(pres))) {
    var target = presRels[m[1]];
    if (target) order.push(resolve_('ppt/', target));
  }
  return order.map(function (slidePath, i) {
    var xml = files[slidePath] || '';
    var relPath = slidePath.replace(/slides\/(slide\d+\.xml)$/, 'slides/_rels/$1.rels');
    var rels = relMapByType_(files[relPath] || '');
    var notesTarget = rels.notesSlide;
    var notesXml = notesTarget ? files[resolve_(slidePath.replace(/[^/]+$/, ''), notesTarget)] || '' : '';
    return {
      index: i + 1,
      id: 'pptx-' + (i + 1),
      title: pptxTitle_(xml),
      notes: pptxNotesText_(notesXml),
      skipped: /<p:sld\b[^>]*\bshow="(0|false)"/.test(xml),
    };
  });
}

function relMap_(xml) {
  var out = {}, re = /<Relationship\b([^>]*)\/?>/g, m;
  while ((m = re.exec(xml))) {
    var id = attr_(m[1], 'Id'), target = attr_(m[1], 'Target');
    if (id && target) out[id] = target;
  }
  return out;
}

function relMapByType_(xml) {
  var out = {}, re = /<Relationship\b([^>]*)\/?>/g, m;
  while ((m = re.exec(xml))) {
    var type = attr_(m[1], 'Type') || '', target = attr_(m[1], 'Target');
    var short = type.replace(/^.*\//, '');
    if (short && target && !out[short]) out[short] = target;
  }
  return out;
}

function attr_(s, name) {
  var m = s.match(new RegExp('\\b' + name + '="([^"]*)"'));
  return m ? m[1] : '';
}

/** 상대 경로("../notesSlides/notesSlide1.xml")를 zip 안 경로로 */
function resolve_(base, target) {
  if (target.charAt(0) === '/') return target.slice(1);
  var parts = (base + target).split('/'), out = [];
  for (var i = 0; i < parts.length; i++) {
    if (parts[i] === '..') out.pop();
    else if (parts[i] !== '.' && parts[i] !== '') out.push(parts[i]);
  }
  return out.join('/');
}

function shapes_(xml) {
  return xml.match(/<p:sp\b[\s\S]*?<\/p:sp>/g) || [];
}

function placeholderType_(sp) {
  var m = sp.match(/<p:ph\b([^>]*)\/?>/);
  if (!m) return null;
  return attr_(m[1], 'type') || 'body'; // type 생략 = body(내용) 자리
}

/** <a:p> 문단 단위로 텍스트 추출 (<a:br/>는 줄바꿈) */
function shapeText_(sp) {
  var paras = sp.match(/<a:p\b[\s\S]*?<\/a:p>|<a:p\s*\/>/g) || [];
  return paras.map(function (p) {
    var t = '';
    var re = /<a:t>([\s\S]*?)<\/a:t>|<a:t\/>|<a:br\b[^>]*\/>/g, m;
    while ((m = re.exec(p))) t += m[0].indexOf('<a:br') === 0 ? '\n' : (m[1] || '');
    return unescape_(t);
  }).join('\n');
}

function pptxTitle_(xml) {
  var sps = shapes_(xml), i, t;
  for (i = 0; i < sps.length; i++) {
    t = placeholderType_(sps[i]);
    if (t === 'title' || t === 'ctrTitle') {
      var s = shapeText_(sps[i]).trim();
      if (s) return s.split('\n')[0];
    }
  }
  for (i = 0; i < sps.length; i++) {
    var s2 = shapeText_(sps[i]).trim();
    if (s2) return s2.split('\n')[0];
  }
  return '';
}

function pptxNotesText_(xml) {
  var sps = shapes_(xml);
  for (var i = 0; i < sps.length; i++) {
    if (placeholderType_(sps[i]) === 'body') return shapeText_(sps[i]).replace(/\s+$/, '');
  }
  return '';
}

function unescape_(s) {
  return s
    .replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&apos;/g, "'")
    .replace(/&#x([0-9a-fA-F]+);/g, function (_, h) { return String.fromCodePoint(parseInt(h, 16)); })
    .replace(/&#(\d+);/g, function (_, d) { return String.fromCodePoint(parseInt(d, 10)); })
    .replace(/&amp;/g, '&');
}

function json_(o) {
  return ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON);
}
