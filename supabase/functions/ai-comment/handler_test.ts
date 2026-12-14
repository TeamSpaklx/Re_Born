import { AI_TIMEOUT_MS, DEFAULT_MODEL, handleAiComment } from './handler.ts'

function assert(value: unknown, message = 'assertion failed'): asserts value {
  if (!value) throw new Error(message)
}
const input = {
  body: '친구와 다퉈서 속상했다',
  emotion: 'sadness',
  intensity: 4,
  factors: ['친구'],
  tone: 'warm',
}
const request = (body: unknown = input) =>
  new Request('http://localhost/ai-comment', {
    method: 'POST',
    body: JSON.stringify(body),
    headers: { 'Content-Type': 'application/json' },
  })
const result = (feedback: unknown) =>
  Response.json({
    status: 'completed',
    output: [
      {
        type: 'message',
        content: [{ type: 'output_text', text: JSON.stringify(feedback) }],
      },
    ],
  })
const dependencies = (fetcher: typeof fetch) => ({
  fetcher,
  getApiKey: () => 'test-key',
  getModel: () => DEFAULT_MODEL,
})
const noFetch: typeof fetch = () => {
  throw new Error('unexpected fetch')
}

Deno.test('인증·메서드·JSON·입력 검증은 AI를 호출하지 않는다', async () => {
  const unauthorized = await handleAiComment(
    request(),
    undefined,
    dependencies(noFetch),
  )
  assert(unauthorized.status === 401)
  const method = await handleAiComment(
    new Request('http://localhost'),
    'user',
    dependencies(noFetch),
  )
  assert(method.status === 400)
  const badJson = await handleAiComment(
    new Request('http://localhost', { method: 'POST', body: '{' }),
    'user',
    dependencies(noFetch),
  )
  assert(badJson.status === 400)
  for (
    const invalid of [
      null,
      [],
      {},
      { ...input, body: ' ' },
      { ...input, body: 'x'.repeat(2001) },
      { ...input, intensity: 0 },
      { ...input, intensity: 6 },
      { ...input, intensity: 1.5 },
      { ...input, emotion: 'gratitude' },
      { ...input, factors: [] },
      { ...input, factors: Array(6).fill('x') },
      { ...input, factors: [null] },
      { ...input, tone: 'other' },
    ]
  ) {
    const response = await handleAiComment(
      request(invalid),
      'user',
      dependencies(noFetch),
    )
    assert(response.status === 400)
    assert((await response.json()).error.code === 'invalid_input')
  }
})

Deno.test('OpenAI 요청 형식·모델·비저장·JSON schema와 응답 정리를 확인한다', async () => {
  const fetcher: typeof fetch = async (url, init) => {
    assert(url === 'https://api.openai.com/v1/responses')
    const body = JSON.parse(init!.body as string)
    assert(body.model === DEFAULT_MODEL && body.store === false)
    assert(body.reasoning.effort === 'none' && body.text.format.strict === true)
    assert(JSON.parse(body.input[0].content).body === input.body)
    assert(init!.signal instanceof AbortSignal)
    return result({
      comment: ' 첫 문장입니다. 두 문장입니다. 세 문장입니다. 네 문장입니다. ',
      suggestions: ['', '  ', '가'.repeat(101), ...Array(15).fill('쉬기')],
    })
  }
  const response = await handleAiComment(
    request({ ...input, ignored: 'do not forward' }),
    'user',
    dependencies(fetcher),
  )
  const body = await response.json()
  assert(response.status === 200)
  assert(!body.comment.includes('네 문장'))
  assert(
    body.suggestions.length === 10 &&
      Array.from(body.suggestions[0]).length === 100,
  )
})

Deno.test('OpenAI 429만 rate_limited이며 다른 실패는 ai_failed다', async () => {
  for (const status of [400, 401, 429, 500, 503]) {
    const fetcher: typeof fetch = async () =>
      new Response('upstream details', { status })
    const response = await handleAiComment(
      request(),
      'user',
      dependencies(fetcher),
    )
    assert(response.status === (status === 429 ? 429 : 502))
    assert(
      (await response.json()).error.code ===
        (status === 429 ? 'rate_limited' : 'ai_failed'),
    )
  }
})

Deno.test('키 없음·네트워크 오류·잘못된 응답·거절·불완전 응답은 ai_failed다', async () => {
  const missing = await handleAiComment(request(), 'user', {
    ...dependencies(noFetch),
    getApiKey: () => undefined,
  })
  assert(missing.status === 502)
  for (
    const fetcher of [
      noFetch,
      async () => new Response('invalid json'),
      async () => result({ comment: ' ', suggestions: [] }),
      async () => result({ comment: 'x', suggestions: [null] }),
      async () => Response.json({ status: 'incomplete', output: [] }),
      async () =>
        Response.json({
          status: 'completed',
          output: [{
            type: 'message',
            content: [{ type: 'refusal', refusal: 'no' }],
          }],
        }),
    ] as (typeof fetch)[]
  ) {
    const response = await handleAiComment(
      request(),
      'user',
      dependencies(fetcher),
    )
    assert(response.status === 502)
    assert((await response.json()).error.code === 'ai_failed')
  }
})

Deno.test('빈 제안과 Unicode 제안을 허용하고 문자열을 코드포인트 기준으로 자른다', async () => {
  for (const suggestions of [[], ['🙂'.repeat(101)]]) {
    const fetcher: typeof fetch = async () =>
      result({ comment: '쉬어 가세요.', suggestions })
    const response = await handleAiComment(
      request(),
      'user',
      dependencies(fetcher),
    )
    const body = await response.json()
    assert(response.status === 200)
    assert(
      suggestions.length === 0
        ? body.suggestions.length === 0
        : Array.from(body.suggestions[0]).length === 100,
    )
  }
})

Deno.test('25초 기본 제한·요청 중단·응답 본문 읽기 시간 제한을 지킨다', async () => {
  assert(AI_TIMEOUT_MS === 25_000)
  let signal: AbortSignal | undefined
  const pendingFetch: typeof fetch = (_url, init) => {
    signal = init!.signal as AbortSignal
    return new Promise(() => {})
  }
  const timeout = await handleAiComment(request(), 'user', {
    ...dependencies(pendingFetch),
    timeoutMs: 5,
  })
  assert(timeout.status === 504 && signal?.aborted)
  assert((await timeout.json()).error.code === 'ai_timeout')
  const slowBody: typeof fetch = async () =>
    new Response(new ReadableStream({ start() {} }))
  const slow = await handleAiComment(request(), 'user', {
    ...dependencies(slowBody),
    timeoutMs: 5,
  })
  assert(slow.status === 504)
})
