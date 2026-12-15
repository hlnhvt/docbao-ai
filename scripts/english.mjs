/**
 * The English edition of an issue article (`en`), read by the Đọc Báo Android app for its
 * bilingual / English-only view. It mirrors the Vietnamese text block for block, so the app can
 * show each English paragraph next to its Vietnamese one:
 *
 *   "en": { "title", "summary", "keyPoints": [...], "body": [...], "glossary": [{ "term", "explain" }] }
 *
 * - body, keyPoints and glossary have exactly as many items as the Vietnamese ones, in the same order;
 * - a body item keeps the Vietnamese item's marker ("## ", "- ", "> ");
 * - code blocks ("```...") are the Vietnamese ones, unchanged.
 */

const MARKERS = ['## ', '- ', '> ']
const isCode = (s) => typeof s === 'string' && s.startsWith('```')
const marker = (s) => MARKERS.find((m) => s.startsWith(m)) ?? ''
/** Letters only Vietnamese uses: several of them in one English item means it was not translated. */
const VI_LETTERS = /[ăâđêôơưạảấầẩẫậắằẳẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừửữựỳỵỷỹ]/gi
const MAX_VI_LETTERS = 4

const text = (s) => typeof s === 'string' && s.trim().length > 0
const vietnamese = (s) => (s.match(VI_LETTERS) ?? []).length > MAX_VI_LETTERS

/** Problems of `en` against the Vietnamese article `a` (empty list: fine). */
export function englishProblems(a, en = a.en) {
  const out = []
  if (!en || typeof en !== 'object') return ['en must be an object']
  for (const f of ['title', 'summary']) {
    if (!text(en[f])) out.push(`en.${f} missing`)
    else if (vietnamese(en[f])) out.push(`en.${f} is still Vietnamese`)
  }
  const list = (name, vi, check) => {
    const items = en[name]
    const want = Array.isArray(vi) ? vi.length : 0
    const got = Array.isArray(items) ? items.length : 0
    if (got !== want) return out.push(`en.${name} has ${got} item(s), Vietnamese has ${want}`)
    for (let i = 0; i < want; i++) {
      const p = check(items[i], vi[i])
      if (p) out.push(`en.${name}[${i}]: ${p}`)
    }
  }
  list('body', a.body, (e, v) => {
    if (isCode(v)) return e === v ? null : 'code block must be the Vietnamese one, unchanged'
    if (!text(e)) return 'empty'
    if (marker(e) !== marker(v)) return `must start with "${marker(v) || 'no marker'}" like the Vietnamese item`
    return vietnamese(e) ? 'still Vietnamese' : null
  })
  list('keyPoints', a.keyPoints, (e) => (!text(e) ? 'empty' : vietnamese(e) ? 'still Vietnamese' : null))
  list('glossary', a.glossary, (e) => {
    if (!e || !text(e.term) || !text(e.explain)) return 'needs term and explain'
    return vietnamese(e.explain) ? 'explain is still Vietnamese' : null
  })
  return out
}

/** `en` drafted for `a`, with code blocks taken from the Vietnamese body (translators often retype them). */
export function withCode(a, en) {
  if (!en || !Array.isArray(en.body) || !Array.isArray(a.body) || en.body.length !== a.body.length) return en
  return { ...en, body: en.body.map((e, i) => (isCode(a.body[i]) ? a.body[i] : e)) }
}

/** Only the fields of the English edition, in a fixed order. */
export function pickEnglish(en) {
  const out = { title: en.title, summary: en.summary }
  for (const f of ['keyPoints', 'body', 'glossary']) if (Array.isArray(en[f]) && en[f].length) out[f] = en[f]
  return out
}
