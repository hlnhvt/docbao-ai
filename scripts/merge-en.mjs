/**
 * Adds English editions (`en`, see scripts/english.mjs) drafted by the translator to an issue.
 * A draft file is a JSON array of { id, title, summary, keyPoints, body, glossary }.
 * Drafts with problems are reported and left out; the rest are written. Exit code 1 while any
 * article of the issue still lacks a correct English edition.
 *
 *   npm run merge-en -- 2026-12-15 work/drafts/en-1.json work/drafts/en-2.json
 *   npm run merge-en -- 2026-12-15 --missing     # only report what still lacks English
 */
import { readFile, writeFile } from 'node:fs/promises'
import { existsSync } from 'node:fs'
import { ISSUES_DIR } from './dedup.mjs'
import { englishProblems, pickEnglish, withCode } from './english.mjs'

const [date, ...files] = process.argv.slice(2)
if (!/^\d{4}-\d{2}-\d{2}$/.test(date ?? '') || !files.length) {
  console.error('Usage: npm run merge-en -- <YYYY-MM-DD> <draft.json> [draft.json...] | --missing')
  process.exit(2)
}
const path = `${ISSUES_DIR}/${date}.json`
if (!existsSync(path)) {
  console.error(`${path} does not exist`)
  process.exit(2)
}
const issue = JSON.parse(await readFile(path, 'utf8'))
const byId = new Map(issue.articles.map((a) => [a.id, a]))
const problems = []
let merged = 0

if (files[0] !== '--missing') {
  for (const file of files) {
    let drafts
    try {
      drafts = JSON.parse(await readFile(file, 'utf8'))
      if (!Array.isArray(drafts)) throw new Error('not a JSON array')
    } catch (e) {
      problems.push(`${file}: ${e.message}`)
      continue
    }
    for (const d of drafts) {
      const a = byId.get(d?.id)
      if (!a) {
        problems.push(`${file}: unknown id "${d?.id}"`)
        continue
      }
      const en = withCode(a, d)
      const p = englishProblems(a, en)
      if (p.length) {
        problems.push(...p.map((x) => `${file}: ${a.id}: ${x}`))
        continue
      }
      a.en = pickEnglish(en)
      merged++
    }
  }
  if (merged) await writeFile(path, JSON.stringify(issue, null, 2) + '\n')
}

const missing = issue.articles.filter((a) => !a.en).map((a) => a.id)
console.log(`${path}: +${merged} English edition(s); ${issue.articles.length - missing.length}/${issue.articles.length} articles have one`)
if (problems.length) console.log('Problems (fix the draft, then run again):\n  ' + problems.join('\n  '))
if (missing.length) console.log('Still without English: ' + missing.join(', '))
process.exit(problems.length || missing.length ? 1 : 0)
