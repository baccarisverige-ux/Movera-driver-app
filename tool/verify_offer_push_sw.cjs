// G4 decision 1 + E6 (contract v0.18.6 driverOffers.push): checks
// web/firebase-messaging-sw.js against a fake service-worker scope. Run by
// test/g4/g4_offer_push_web_test.dart (node), not a replacement for a real
// phone test.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const source = fs.readFileSync(path.join(__dirname, '..', 'web', 'firebase-messaging-sw.js'), 'utf8');
const contract = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'contracts', 'contract.json'), 'utf8'));

function scope({ visible = false, prefs = null } = {}) {
  const shown = [];
  const handlers = {};
  const cacheStore = new Map();
  if (prefs) cacheStore.set('https://app.test/live/movera-push-prefs.json', JSON.stringify(prefs));
  const self = {
    registration: {
      scope: 'https://app.test/live/firebase-cloud-messaging-push-scope',
      showNotification: (title, options) => { shown.push({ title, options, closed: false }); return Promise.resolve(); },
      // Like the browser: the notices still in the tray with that tag.
      getNotifications: ({ tag } = {}) => Promise.resolve(shown
        .filter((n) => !n.closed && (tag === undefined || n.options.tag === tag))
        .map((n) => ({ close: () => { n.closed = true; } }))),
    },
    clients: {
      matchAll: () => Promise.resolve(visible ? [{ url: 'https://app.test/live/#/', visibilityState: 'visible' }] : [{ url: 'https://app.test/live/#/', visibilityState: 'hidden' }]),
      claim: () => Promise.resolve(),
    },
    addEventListener: (name, fn) => { handlers[name] = fn; },
    skipWaiting: () => {},
    caches: true,
  };
  const caches = {
    open: () => Promise.resolve({ match: (url) => Promise.resolve(cacheStore.has(url) ? { json: () => Promise.resolve(JSON.parse(cacheStore.get(url))) } : undefined) }),
  };
  const context = vm.createContext({ self, caches, URL, Date, Promise, setTimeout, console });
  vm.runInContext(source, context);
  return {
    shown,
    async push(data) {
      let done;
      handlers.push({ data: { json: () => ({ data }) }, waitUntil: (p) => { done = p; } });
      await done;
    },
  };
}

function offer(kind, extra = {}) {
  const loud = contract.driverOffers.push.sound[kind] === 'offer';
  return {
    notificationId: 'ntf_1', kind: 'new_offer', deepLink: 'movera-driver://offers/off_1', offerId: 'off_1', tripId: 'trp_1',
    offerKind: kind, sound: contract.driverOffers.push.sound[kind], vibrate: contract.driverOffers.push.vibrate[kind] ? 'true' : 'false',
    expiresAt: new Date(Date.now() + 120000).toISOString(), title: loud ? 'New trip for you' : 'New trip nearby', body: 'Tap to see the trip', ...extra,
  };
}

(async () => {
  // Exclusive, app closed, Vibrate on: sound + the contract's pattern.
  let sw = scope({ prefs: { vibrate: true } });
  await sw.push(offer('exclusive'));
  assert.equal(sw.shown.length, 1);
  assert.equal(sw.shown[0].options.silent, false);
  assert.deepEqual([...sw.shown[0].options.vibrate], contract.driverOffers.push.native.webVibratePattern);
  assert.equal(sw.shown[0].options.data.deepLink, 'movera-driver://offers/off_1');
  assert.equal(sw.shown[0].title, 'New trip for you');

  // Hand-sent (assigned) rings like Exclusive.
  sw = scope({ prefs: { vibrate: true } });
  await sw.push(offer('assigned'));
  assert.equal(sw.shown[0].options.silent, false);
  assert.ok(sw.shown[0].options.vibrate);

  // Exclusive with the driver's Vibrate setting off: sound, no vibration.
  sw = scope({ prefs: { vibrate: false } });
  await sw.push(offer('exclusive'));
  assert.equal(sw.shown[0].options.silent, false);
  assert.equal(sw.shown[0].options.vibrate, undefined);

  // No setting saved yet: the default is on (owner 2026-10-31).
  sw = scope();
  await sw.push(offer('exclusive'));
  assert.ok(sw.shown[0].options.vibrate);

  // Radar: quiet.
  sw = scope({ prefs: { vibrate: true } });
  await sw.push(offer('radar'));
  assert.equal(sw.shown[0].options.silent, true);
  assert.equal(sw.shown[0].options.vibrate, undefined);

  // Q1 (owner 2026-11-07, "Toujours afficher"): every push shows a notice,
  // because iOS WebKit removes the push subscription after 3 pushes that show
  // none (maxSilentPushCount = 3). App on screen: shown as usual, same tag.
  sw = scope({ visible: true, prefs: { vibrate: true } });
  await sw.push(offer('exclusive'));
  assert.equal(sw.shown.length, 1);
  assert.equal(sw.shown[0].title, 'New trip for you');
  assert.equal(sw.shown[0].options.silent, false);
  assert.equal(sw.shown[0].options.tag, 'movera-offer-off_1');
  assert.equal(sw.shown[0].options.renotify, true);

  // Run out: still shown (its own text, so iOS counts the push as shown),
  // quiet, on the same tag, then closed at once (owner 2026-11-07): no
  // "New trip for you" left in the tray for an offer that is gone.
  sw = scope({ prefs: { vibrate: true } });
  await sw.push(offer('exclusive', { expiresAt: new Date(Date.now() - 1000).toISOString() }));
  assert.equal(sw.shown.length, 1);
  assert.equal(sw.shown[0].title, 'New trip for you');
  assert.equal(sw.shown[0].options.silent, true);
  assert.equal(sw.shown[0].options.vibrate, undefined);
  assert.equal(sw.shown[0].options.tag, 'movera-offer-off_1');
  assert.equal(sw.shown[0].closed, true, 'a run-out offer notice is closed at once');

  // In time: it stays up (closed only when the offer runs out).
  sw = scope({ prefs: { vibrate: true } });
  await sw.push(offer('exclusive'));
  assert.equal(sw.shown[0].closed, false, 'an open offer notice stays');

  // Run out while the app is on screen: still exactly one notice.
  sw = scope({ visible: true, prefs: { vibrate: true } });
  await sw.push(offer('radar', { expiresAt: new Date(Date.now() - 1000).toISOString() }));
  assert.equal(sw.shown.length, 1);

  // Every kind, on screen or not, in time or run out: one notice each.
  for (const kind of ['exclusive', 'assigned', 'radar']) {
    for (const visible of [false, true]) {
      for (const delta of [120000, -1000]) {
        sw = scope({ visible });
        await sw.push(offer(kind, { expiresAt: new Date(Date.now() + delta).toISOString() }));
        assert.equal(sw.shown.length, 1, `${kind} visible=${visible} delta=${delta}`);
        assert.equal(sw.shown[0].closed, delta < 0, `${kind} visible=${visible} delta=${delta} closed`);
      }
    }
  }

  // A push with no data at all still shows a notice.
  sw = scope();
  await sw.push({});
  assert.equal(sw.shown.length, 1);

  // Any other push is shown as before.
  sw = scope({ visible: true });
  await sw.push({ notificationId: 'ntf_2', kind: 'document_expiring', deepLink: 'movera-driver://documents', title: 'T', body: 'B' });
  assert.equal(sw.shown.length, 1);
  assert.equal(sw.shown[0].options.tag, 'ntf_2');

  // A trip push (Ride Check, a trip message…) is one notice per trip and kind: the
  // tag comes from data.tripId first, then the legacy alias rideId
  // (contract wire.ids.trip), so a newer push for the same trip replaces it.
  sw = scope();
  await sw.push({ notificationId: 'ntf_9', kind: 'ride_check', deepLink: 'movera-driver://trips/trp_1', tripId: 'trp_1', title: 'T', body: 'B' });
  assert.equal(sw.shown[0].options.tag, 'movera-ride-trp_1-ride_check', 'trip push tag from tripId');
  assert.equal(sw.shown[0].options.renotify, true, 'a replaced trip notice alerts again');
  sw = scope();
  await sw.push({ notificationId: 'ntf_10', kind: 'trip_message', rideId: 'r7', title: 'T', body: 'B' });
  assert.equal(sw.shown[0].options.tag, 'movera-ride-r7-trip_message', 'legacy rideId alias');
  sw = scope();
  await sw.push({ notificationId: 'ntf_11', kind: 'trip_message', tripId: 'trp_2', rideId: 'r_old', title: 'T', body: 'B' });
  assert.equal(sw.shown[0].options.tag, 'movera-ride-trp_2-trip_message', 'tripId wins over rideId');
  // Fable 3, 2026-12-22: a chat message never takes the place of a waiting
  // Ride Check or of a ringing call; a second message takes the first one's.
  {
    const trip = { tripId: 'trp_1', deepLink: 'movera-driver://trips/trp_1', title: 'T', body: 'B' };
    for (const first of ['ride_check', 'call_ringing']) {
      sw = scope();
      await sw.push({ ...trip, notificationId: 'n1', kind: first, callId: 'c1' });
      await sw.push({ ...trip, notificationId: 'n2', kind: 'trip_message' });
      await sw.push({ ...trip, notificationId: 'n3', kind: 'trip_message' });
      const [waiting, one, two] = sw.shown.map((n) => n.options.tag);
      assert.notEqual(waiting, one, `a chat notice replaces the ${first} notice`);
      assert.equal(one, two, 'one chat notice per ride');
    }
  }
  // An offer stays one notice per offer (its own expiry and close).
  sw = scope();
  await sw.push(offer('exclusive'));
  assert.equal(sw.shown[0].options.tag, 'movera-offer-off_1');

  console.log('offer push service worker: ok');
})().catch((error) => { console.error(error); process.exit(1); });
