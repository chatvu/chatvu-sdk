import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { writeFile } from 'node:fs/promises';
import { setTimeout as pause } from 'node:timers/promises';
import { application, register, request, server, service } from '../../tests/testkit.mjs';

const output = process.argv[2];
assert.ok(output, 'Pass a temporary path for the workspace chat test configuration.');

const shopQuestion = 'Which pack suits a short hike?';
const shopFirstReply = 'Choose Daypack 18. It holds water, snacks, and a light layer without extra bulk.';
const shopFollowUp = 'What if I stay out all day in the rain?';
const shopSecondReply = 'Take Trail Pack 24 for lunch and extra layers. Add the Pack Cover to keep your gear dry.';
const replies = new Map([
  ['Where are my saved files?', 'Open the Files tab and tap Saved.'],
  ['Where are saved files?', 'Open Files and look under Saved.'],
  ['Can I change my email?', 'Yes. Open Settings, tap Account, and select Change email.'],
  ['Will I need to sign in again?', 'Yes. Once you verify the new address, use it to sign in.'],
  ['How long does delivery take?', 'Standard delivery takes 3–5 business days. Express delivery takes 1–2 business days.'],
  ['Will my bottle fit the Daypack 18?', 'Yes. A 500 ml bottle fits in the Daypack 18 side pocket.'],
  ['When should I use the Pack Cover?', '- On your Trail Pack 24 in steady rain.\n- When your pack sits outside in the rain.'],
  ['What else should I bring for a day hike?', 'A 500 ml bottle and a light layer are useful additions.'],
  [shopQuestion, shopFirstReply],
]);

const upstream = await server(async (req, res) => {
  if (req.method !== 'POST' || req.url !== '/v1/responses' || req.headers.authorization !== 'Bearer workspace-fixture') {
    res.writeHead(404).end();
    return;
  }
  const chunks = [];
  for await (const chunk of req) chunks.push(chunk);
  const body = JSON.parse(Buffer.concat(chunks).toString());
  const prompt = (item) => item?.content?.find((part) => part.type === 'input_text')?.text;
  const text = prompt(body.input.at(-1));
  const previous = body.input.slice(-3, -1);
  const answer = text === shopFollowUp
    ? prompt(previous[0]) === shopQuestion && previous[1]?.content === shopFirstReply && shopSecondReply
    : replies.get(text);
  if (!answer) {
    res.writeHead(422).end();
    return;
  }
  res.writeHead(200, { 'content-type': 'text/event-stream; charset=utf-8' });
  for (const delta of answer.match(/[\s\S]{1,14}/g)) {
    res.write(`data: ${JSON.stringify({ type: 'response.output_text.delta', delta })}\n\n`);
    await pause(28);
  }
  res.end('data: {"type":"response.completed"}\n\n');
});

const { origin } = await service({
  OPENAI_API_BASE: `${upstream.origin}/v1/`, OPENAI_API_KEY: 'workspace-fixture',
  OPENAI_CHAT_MODEL: 'workspace-chat', OPENAI_TRANSCRIPTION_MODEL: 'workspace-audio',
});
const owner = await register(origin, 'Workspace demo');
assert.equal(owner.status, 201);

async function configureApp(name) {
  const created = await application(origin, owner.cookie, name);
  assert.equal(created.status, 201);
  const configured = await request(origin, `/api/admin/apps/${created.data.id}`, {
    method: 'PATCH', cookie: owner.cookie,
    data: { mode: 'live', theme: 'cobalt', features: { photos: true, documents: true, voice: true } },
  });
  assert.equal(configured.status, 200);
  return created.data;
}

async function newIdentity(serverKey) {
  const proof = await request(origin, '/v1/identity/token', {
    token: serverKey, data: { externalUserId: 'workspace-synthetic-reviewer' },
  });
  assert.equal(proof.status, 201);
  return proof.data.identityToken;
}

const { appKey, serverKey } = await configureApp('Workspace chat');
const shop = await configureApp('Trail Supply');
const session = await request(origin, '/v1/sessions', { data: { appKey, identityToken: await newIdentity(serverKey) } });
assert.equal(session.status, 201);
const token = session.data.token;
const saved = await request(origin, '/v1/chats', { token, data: {} });
assert.equal(saved.status, 201);
const receipt = await request(origin, `/v1/chats/${saved.data.id}/messages`, {
  token, data: { text: 'Where are my saved files?', requestId: randomUUID().replaceAll('-', '') },
});
assert.equal(receipt.status, 200);
assert.match(await new Response(receipt.stream).text(), /tap Saved/);
await writeFile(output, JSON.stringify({
  origin, appKey, identity: await newIdentity(serverKey),
  shop: { appKey: shop.appKey, identity: await newIdentity(shop.serverKey), integrationIdentity: await newIdentity(shop.serverKey) },
}), { flag: 'wx', mode: 0o600 });
console.log('Workspace chat fixture ready');
