// Checks firestore.rules on the Firestore emulator: what the app does must
// pass, and what someone else could try must not.
//
//   firebase emulators:exec --only firestore --project demo-dawwirha "node --test tool/rules_test.mjs"
//
// Needs Java 21+ and firebase-tools, no npm packages. Nothing here can touch
// the real project: a "demo-" project only exists on this machine.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { beforeEach, describe, test } from 'node:test';

const project = process.env.GCLOUD_PROJECT ?? '';
const emulator = process.env.FIRESTORE_EMULATOR_HOST;
if (!emulator || !project.startsWith('demo-')) throw new Error('Run this through firebase emulators:exec with a demo- project (see the top of the file).');

const root = `projects/${project}/databases/(default)/documents`;
const api = `http://${emulator}/v1/${root}`;

// ---- A small Firestore client -------------------------------------------

const ADMIN = Symbol('admin'); // past the rules, to set the scene
const NOW = Symbol('the server’s time');

const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');

/** The emulator takes unsigned sign-ins: 'uid', or 'uid@google.com' for one with a Google account. */
function token(who) {
  const [uid, provider = 'anonymous'] = who.split('@');
  const now = Math.floor(Date.now() / 1000);
  const claims = { sub: uid, user_id: uid, iat: now, auth_time: now, exp: now + 3600, aud: project, iss: `https://securetoken.google.com/${project}` };
  return `${b64({ alg: 'none', typ: 'JWT' })}.${b64({ ...claims, firebase: { sign_in_provider: provider, identities: {} } })}.`;
}

function value(v) {
  if (v === null) return { nullValue: null };
  if (typeof v === 'boolean') return { booleanValue: v };
  if (typeof v === 'number') return Number.isInteger(v) ? { integerValue: `${v}` } : { doubleValue: v };
  if (typeof v === 'string') return { stringValue: v };
  if (v instanceof Date) return { timestampValue: v.toISOString() };
  if (Buffer.isBuffer(v)) return { bytesValue: v.toString('base64') };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(value) } };
  return { mapValue: { fields: fields(v) } };
}
const fields = (o) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, value(v)]));

/** Writes a whole document. A field set to NOW gets the server's time. */
function set(path, data) {
  const plain = Object.fromEntries(Object.entries(data).filter(([, v]) => v !== NOW));
  const stamped = Object.keys(data).filter((k) => data[k] === NOW);
  return { update: { name: `${root}/${path}`, fields: fields(plain) }, updateTransforms: stamped.map((k) => ({ fieldPath: k, setToServerValue: 'REQUEST_TIME' })) };
}

/** Changes only the given fields of a document that is there. */
const patch = (path, data) => ({ ...set(path, data), updateMask: { fieldPaths: Object.keys(data).filter((k) => data[k] !== NOW) }, currentDocument: { exists: true } });
const del = (path) => ({ delete: `${root}/${path}` });

async function call(uid, method, url, body) {
  const auth = uid === ADMIN ? 'owner' : uid && token(uid);
  const r = await fetch(url, { method, headers: { 'content-type': 'application/json', ...(auth && { authorization: `Bearer ${auth}` }) }, body: body && JSON.stringify(body) });
  const text = await r.text();
  return { status: r.status, text, json: text ? JSON.parse(text) : null };
}

const commit = (uid, ...writes) => call(uid, 'POST', `${api}:commit`, { writes });
const get = (uid, path) => call(uid, 'GET', `${api}/${path}`);
const list = (uid, path) => call(uid, 'GET', `${api}/${path}`);

/** The host's inbox query: only messages to [to]; no filter when null. */
const inbox = (uid, code, to) =>
  call(uid, 'POST', `${api}/rooms/${code}:runQuery`, {
    structuredQuery: {
      from: [{ collectionId: 'inbox' }],
      ...(to && { where: { fieldFilter: { field: { fieldPath: 'to' }, op: 'EQUAL', value: value(to) } } }),
    },
  });

async function allowed(result) {
  const r = await result;
  assert.equal(r.status, 200, `should be allowed, got ${r.status}: ${r.text}`);
  return r.json;
}
async function denied(result) {
  const r = await result;
  assert.equal(r.status, 403, `should be denied, got ${r.status}: ${r.text}`);
}

// ---- The app's own writes (lib/online/firestore_backend.dart) --------------

const player = (id) => ({ id, name: 'سارة', emoji: '😎', color: 0, score: 0 });
const state = (uid, code, more = {}) => ({ proto: 2, code, hostId: uid, phase: 'lobby', players: [player(uid)], plan: [], round: 0, step: 0, steps: 0, seconds: 0, answered: [], picks: {}, gains: {}, version: 0, ...more });
const room = (uid, code, more = {}) => ({ state: state(uid, code), hostUid: uid, openedAt: NOW, ...more });
const claim = (uid, code, more = {}) => set(`hosts/${uid}`, { code, at: NOW, ...more });
const message = (from, to, body, more = {}) => ({ from, to, body, at: NOW, ...more });
const send = (uid, code, data, id = `m${Math.random()}`.replace('.', '')) => commit(uid, { ...set(`rooms/${code}/inbox/${id}`, data), currentDocument: { exists: false } });

const open = (uid, code) => commit(uid, set(`rooms/${code}`, room(uid, code)), claim(uid, code));
const ago = (hours) => new Date(Date.now() - hours * 3600e3);

const HOST = 'host-uid', SARA = 'sara-uid', OMAR = 'omar-uid';

beforeEach(async () => {
  const r = await fetch(`http://${emulator}/emulator/v1/${root}`, { method: 'DELETE' });
  assert.equal(r.status, 200);
});

describe('opening a room', () => {
  test('a signed-in host opens one', async () => {
    await allowed(open(HOST, '4821'));
    const doc = await allowed(get(SARA, 'rooms/4821'));
    assert.equal(doc.fields.hostUid.stringValue, HOST);
  });

  test('not without signing in', () => denied(open(null, '4821')));

  test('not without claiming it', () => denied(commit(HOST, set('rooms/4821', room(HOST, '4821')))));

  test('not with a claim on another code', () => denied(commit(HOST, set('rooms/4821', room(HOST, '4821')), claim(HOST, '1111'))));

  test('the code is four digits', async () => {
    for (const code of ['482', '48210', 'abcd', '٤٨٢١']) await denied(open(HOST, code));
  });

  test('not in someone else’s name', async () => {
    await denied(commit(HOST, set('rooms/4821', room(HOST, '4821', { hostUid: SARA })), claim(HOST, '4821')));
    await denied(commit(HOST, set('rooms/4821', room(HOST, '4821', { state: state(SARA, '4821') })), claim(HOST, '4821')));
    await denied(commit(HOST, set('rooms/4821', room(HOST, '4821')), claim(SARA, '4821')));
  });

  test('the state is for this very code', () => denied(commit(HOST, set('rooms/4821', room(HOST, '4821', { state: state(HOST, '1111') })), claim(HOST, '4821'))));

  test('the server says when', () => denied(commit(HOST, set('rooms/4821', room(HOST, '4821', { openedAt: new Date(Date.now() + 9e9) })), claim(HOST, '4821'))));

  test('nothing extra in it', async () => {
    await denied(commit(HOST, set('rooms/4821', room(HOST, '4821', { junk: 'x' })), claim(HOST, '4821')));
    const stuffed = state(HOST, '4821', Object.fromEntries(Array.from({ length: 30 }, (_, i) => [`k${i}`, i])));
    await denied(commit(HOST, set('rooms/4821', room(HOST, '4821', { state: stuffed })), claim(HOST, '4821')));
  });

  test('one to ten players', async () => {
    const full = (n) => commit(HOST, set('rooms/4821', room(HOST, '4821', { state: state(HOST, '4821', { players: Array.from({ length: n }, (_, i) => player(`p${i}`)) }) })), claim(HOST, '4821'));
    await denied(full(0));
    await denied(full(11));
    await denied(commit(HOST, set('rooms/4821', room(HOST, '4821', { state: state(HOST, '4821', { players: 'سارة' }) })), claim(HOST, '4821')));
    await allowed(full(10));
  });

  test('not over an open room', async () => {
    await allowed(open(SARA, '4821'));
    await denied(open(HOST, '4821'));
  });

  test('the code of a room from yesterday is free again', async () => {
    await allowed(commit(ADMIN, set('rooms/4821', room(SARA, '4821', { openedAt: ago(23) }))));
    await denied(open(HOST, '4821'));
    await allowed(commit(ADMIN, set('rooms/4821', room(SARA, '4821', { openedAt: ago(25) }))));
    await denied(commit(HOST, set('rooms/4821', room(HOST, '4821')))); // still has to claim it
    await denied(commit(HOST, set('rooms/4821', room(HOST, '4821', { openedAt: ago(-9999) })), claim(HOST, '4821')));
    await allowed(open(HOST, '4821'));
  });

  test('rooms from the first web version end when they said', async () => {
    const old = (at) => commit(ADMIN, set('rooms/4821', { state: state(SARA, '4821'), hostUid: SARA, expireAt: at }));
    await allowed(old(ago(-1)));
    await denied(open(HOST, '4821'));
    await allowed(old(ago(1)));
    await allowed(open(HOST, '4821'));
  });
});

describe('one room per host', () => {
  beforeEach(() => allowed(open(HOST, '4821')));

  test('no second room while the first is open', () => denied(open(HOST, '1111')));

  test('the first goes when the second opens', async () => {
    await allowed(commit(HOST, del('rooms/4821'), set('rooms/1111', room(HOST, '1111')), claim(HOST, '1111')));
    assert.equal((await get(SARA, 'rooms/4821')).status, 404);
  });

  test('a claim can’t be dropped while the room is open', async () => {
    await denied(commit(HOST, del(`hosts/${HOST}`)));
    await denied(commit(HOST, claim(HOST, '1111')));
  });

  test('a claim on a room someone else took over is no hold', async () => {
    await allowed(commit(ADMIN, set('rooms/4821', room(SARA, '4821'))));
    await allowed(open(HOST, '1111'));
  });

  test('claims are private and hold nothing else', async () => {
    await allowed(get(HOST, `hosts/${HOST}`));
    await denied(get(SARA, `hosts/${HOST}`));
    await denied(list(HOST, 'hosts'));
    await denied(commit(HOST, claim(HOST, '4821', { junk: 'x' })));
    await denied(commit(SARA, claim(SARA, 'abc')));
    await denied(commit(SARA, set(`hosts/${SARA}`, { code: '1111', at: ago(0) })));
  });

  test('nobody touches another host’s claim', async () => {
    await denied(commit(SARA, claim(HOST, '4821')));
    await denied(commit(SARA, claim(OMAR, '1111')));
    await allowed(commit(HOST, del('rooms/4821')));
    await denied(commit(SARA, del(`hosts/${HOST}`)));
    await allowed(commit(HOST, del(`hosts/${HOST}`)));
  });
});

describe('a running room', () => {
  beforeEach(() => allowed(open(HOST, '4821')));

  test('needs its code: rooms can’t be listed', async () => {
    await allowed(get(SARA, 'rooms/4821'));
    await denied(list(SARA, 'rooms'));
    await denied(list(HOST, 'rooms'));
    await denied(get(null, 'rooms/4821'));
  });

  test('the host publishes', () => allowed(commit(HOST, patch('rooms/4821', { state: state(HOST, '4821', { phase: 'intro', version: 1 }) }))));

  test('nobody else does', async () => {
    await denied(commit(SARA, patch('rooms/4821', { state: state(HOST, '4821', { version: 1 }) })));
    await denied(commit(SARA, patch('rooms/4821', { state: state(SARA, '4821'), hostUid: SARA })));
    await denied(commit(null, patch('rooms/4821', { state: state(HOST, '4821') })));
  });

  test('the host can’t stretch it or hand it over', async () => {
    await denied(commit(HOST, { ...patch('rooms/4821', { state: state(HOST, '4821') }), updateTransforms: [{ fieldPath: 'openedAt', setToServerValue: 'REQUEST_TIME' }] }));
    await denied(commit(HOST, patch('rooms/4821', { hostUid: SARA })));
    await denied(commit(HOST, patch('rooms/4821', { state: state(HOST, '1111') })));
  });

  test('only the host closes it', async () => {
    await denied(commit(SARA, del('rooms/4821')));
    await allowed(commit(HOST, del('rooms/4821'), del(`hosts/${HOST}`)));
    // Closing again (the first reply got lost) does no harm.
    await allowed(commit(HOST, del('rooms/4821'), del(`hosts/${HOST}`)));
  });
});

describe('messages to the host', () => {
  beforeEach(() => allowed(open(HOST, '4821')));

  test('everything the app sends', async () => {
    const bodies = [
      { type: 'join', name: 'سارة', emoji: '😎' },
      { type: 'here' },
      { type: 'answer', step: '0.0.1', value: 2 },
      { type: 'answer', step: '0.1.0', value: HOST },
      { type: 'act', step: '0.2.0', got: OMAR },
      { type: 'act', step: '0.2.0', got: null },
      { type: 'leave' },
    ];
    for (const body of bodies) await allowed(send(SARA, '4821', message(SARA, HOST, body)));
    const found = await allowed(inbox(HOST, '4821', HOST));
    assert.equal(found.filter((x) => x.document).length, bodies.length);
  });

  test('only as yourself, stamped by the server', async () => {
    const join = { type: 'join', name: 'سارة', emoji: '😎' };
    await denied(send(null, '4821', message(SARA, HOST, join)));
    await denied(send(OMAR, '4821', message(SARA, HOST, join)));
    await denied(send(SARA, '4821', message(SARA, HOST, join, { at: ago(5) })));
    await denied(send(SARA, '4821', { from: SARA, to: HOST, body: join }));
    await denied(send(SARA, '4821', { from: SARA, body: join, at: NOW }));
    await denied(send(SARA, '4821', message(SARA, HOST, join, { junk: 'x' })));
    await denied(send(SARA, '4821', message(SARA, 'x'.repeat(65), join)));
    await denied(send(SARA, '4821', message(SARA, [HOST], join)));
  });

  test('nothing the game doesn’t know, nothing huge', async () => {
    const bodies = [
      'join',
      {},
      { type: 'boom' },
      { type: 'join', name: 'x'.repeat(61), emoji: '😎' },
      { type: 'join', name: 5, emoji: '😎' },
      { type: 'join', name: 'سارة', emoji: 'x'.repeat(21) },
      { type: 'join', name: 'سارة', emoji: '😎', junk: 'x' },
      { type: 'answer', step: 'x'.repeat(21), value: 1 },
      { type: 'answer', step: '0.0.1', value: 'x'.repeat(65) },
      { type: 'answer', step: '0.0.1', value: { a: 1 } },
      { type: 'answer', step: '0.0.1', value: ['x'] },
      { type: 'act', step: '0.0.1', got: 'x'.repeat(65) },
      { type: 'act', step: '0.0.1', got: { a: 1 } },
    ];
    for (const body of bodies) await denied(send(SARA, '4821', message(SARA, HOST, body)));
  });

  test('only the host reads and clears them', async () => {
    await allowed(send(SARA, '4821', message(SARA, HOST, { type: 'answer', step: '0.0.1', value: 2 }), 'm1'));
    await denied(inbox(OMAR, '4821', HOST));
    await denied(inbox(SARA, '4821', HOST));
    await denied(inbox(HOST, '4821', null)); // the query itself must ask for its own
    await denied(get(OMAR, 'rooms/4821/inbox/m1'));
    await denied(get(SARA, 'rooms/4821/inbox/m1'));
    await denied(commit(OMAR, del('rooms/4821/inbox/m1')));
    await denied(commit(SARA, del('rooms/4821/inbox/m1')));
    await denied(commit(SARA, patch('rooms/4821/inbox/m1', { body: { type: 'answer', step: '0.0.1', value: 1 } })));
    await denied(commit(HOST, patch('rooms/4821/inbox/m1', { body: { type: 'leave' } })));
    await allowed(inbox(HOST, '4821', HOST));
    await allowed(commit(HOST, del('rooms/4821/inbox/m1')));
  });

  test('a message for someone else never reaches the host', async () => {
    await allowed(send(SARA, '4821', message(SARA, OMAR, { type: 'here' })));
    const found = await allowed(inbox(HOST, '4821', HOST));
    assert.equal(found.filter((x) => x.document).length, 0);
  });
});

describe('content', () => {
  // The owner, a phone, someone else with a Google account, and the owner's uid
  // without the account.
  const OWNER = 'owner-uid@google.com', PHONE = 'sara-uid', STRANGER = 'x-uid@google.com', ANONYMOUS_OWNER = 'owner-uid';
  const sha = (data) => createHash('sha256').update(data).digest('hex');
  const packs = '{"items":[{"id":"base"}]}', art = Buffer.from([0, 1, 2, 250]);
  const release = (number, more = {}) => ({
    number,
    format: 1,
    app: '1.0.0',
    files: { 'assets/content/packs.json': sha(packs), 'assets/images/packs/eid.webp': sha(art) },
    texts: { [sha(packs)]: packs },
    note: 'باقة العيد',
    at: NOW,
    by: 'owner-uid',
    ...more,
  });
  const publish = (who, number = 7, more = {}) => commit(who, set(`releases/${number}`, release(number, more)));
  const upload = (who, data = packs) => commit(who, set(`contentFiles/${sha(data)}`, Buffer.isBuffer(data) ? { bytes: data } : { text: data }));

  beforeEach(() => allowed(commit(ADMIN, set('admins/owner-uid', { name: 'المالك' }))));

  test('the owner puts out files, and then the release they are in', async () => {
    await allowed(upload(OWNER));
    await allowed(upload(OWNER, art));
    await allowed(publish(OWNER));
  });

  test('nobody else does', async () => {
    for (const who of [null, PHONE, STRANGER, ANONYMOUS_OWNER]) {
      await denied(upload(who));
      await denied(publish(who));
    }
  });

  test('any phone reads a release and its files, signed in or not', async () => {
    await allowed(upload(OWNER));
    await allowed(publish(OWNER));
    for (const who of [null, PHONE]) {
      const doc = await allowed(get(who, 'releases/7'));
      assert.equal(doc.fields.files.mapValue.fields['assets/content/packs.json'].stringValue, sha(packs));
      assert.equal((await allowed(get(who, `contentFiles/${sha(packs)}`))).fields.text.stringValue, packs);
      assert.equal((await get(who, 'releases/8')).status, 404);
    }
  });

  test('only the owner sees which ones there are', async () => {
    await allowed(publish(OWNER));
    await allowed(list(OWNER, 'releases'));
    for (const who of [null, PHONE, STRANGER]) await denied(list(who, 'releases'));
    await denied(list(OWNER, 'contentFiles'));
  });

  test('what is out stays as it is, for the owner too', async () => {
    await allowed(upload(OWNER));
    await allowed(publish(OWNER));
    await denied(publish(OWNER, 7, { note: 'غيره' }));
    await denied(commit(OWNER, patch('releases/7', { app: '2.0' })));
    await denied(commit(OWNER, del('releases/7')));
    await denied(commit(OWNER, set(`contentFiles/${sha(packs)}`, { text: '{}' })));
    await denied(commit(OWNER, del(`contentFiles/${sha(packs)}`)));
  });

  test('a file is what its name says', async () => {
    await denied(commit(OWNER, set(`contentFiles/${sha(packs)}`, { text: '{}' })));
    await denied(commit(OWNER, set(`contentFiles/${sha(art)}`, { bytes: Buffer.from([1]) })));
    await denied(commit(OWNER, set(`contentFiles/${sha(packs)}`, { text: packs, junk: 'x' })));
    await denied(commit(OWNER, set(`contentFiles/${sha(packs)}`, {})));
    await denied(commit(OWNER, set('contentFiles/packs', { text: packs })));
  });

  test('a release is written the way phones read it', async () => {
    for (const wrong of [
      { number: 8 },
      { format: '1' },
      { app: 'v2' },
      { files: {} },
      { files: 'all' },
      { files: Object.fromEntries(Array.from({ length: 501 }, (_, i) => [`f${i}`, 'x'])) },
      { texts: null },
      { note: 'x'.repeat(501) },
      { at: ago(1) },
      { by: 'sara-uid' },
      { junk: 'x' },
    ]) {
      await denied(publish(OWNER, 7, wrong));
    }
    await denied(commit(OWNER, set('releases/latest', release(7))));
    await denied(publish(OWNER, 0));
    await allowed(publish(OWNER, 7, { texts: {}, note: '' }));
  });

  test('who the owner is, is between them and the console', async () => {
    await allowed(get(OWNER, 'admins/owner-uid'));
    assert.equal((await get(STRANGER, 'admins/x-uid')).status, 404);
    await denied(get(STRANGER, 'admins/owner-uid'));
    await denied(list(OWNER, 'admins'));
    await denied(commit(STRANGER, set('admins/x-uid', { name: 'x' })));
    await denied(commit(OWNER, set('admins/x-uid', { name: 'x' })));
    await denied(commit(OWNER, del('admins/owner-uid')));
  });
});

test('nothing else is open', async () => {
  for (const path of ['secrets/a', 'rooms/4821/other/a', 'config/live', `hosts/${HOST}/more/a`]) {
    await denied(get(HOST, path));
    await denied(commit(HOST, set(path, { a: 1 })));
  }
});
