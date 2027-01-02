# Douceur — translation brief

Douceur is an iOS app for keeping track of your skincare and makeup: a "shelf" of products with photos,
expiry dates, ratings, collections (e.g. for a trip), usage calendar, statistics. Source language: Russian.
Audience: people who love beauty products, beauty bloggers; any gender.

## Files
- Input: `in/chunk1.json` … `in/chunk4.json` — arrays of `{ "id": number, "ru": "source", "file": "SwiftFile.swift" }`.
  `file` is the screen the phrase comes from — use it as context.
- Output: `tr/<LANG>/chunk1.json` … `chunk4.json` — a JSON object `{ "<id>": "translation", … }` with EVERY id of that chunk.
- First write `tr/<LANG>/glossary.md` (30–60 core terms with your chosen translation) and keep to it in all chunks.

## Hard rules
1. Placeholders `%@` must stay. Same count as in the source. If the word order changes and there are two or more,
   use positional form `%1$@`, `%2$@` (numbered by source order). `%%` is a literal percent sign — keep it as `%%`
   whenever the source phrase has `%@` in it; otherwise keep `%` as is.
2. Plural entries: a source like `средство|средства|средств` is ONE word in plural forms separated by `|`
   (Russian: one | few | many). Return the forms of YOUR language in this exact order and count:
   - en, es, de, it, fr, pt-BR: `singular|plural` (2 forms)
   - pl: `one|few|many` (3 forms: 1 | 2–4 | 5+)
   - ja, ko: a single form, no `|`
   These words are shown right after a number ("3 products"). `средства|средств|средств` is genitive
   ("У 3 средств вышел срок" = "3 products have expired") — give the form that fits after a number in such a sentence.
3. Names that are never translated: `Douceur`, `Pro`, `Spun`, `iCloud`, `App Store`, `TestFlight`, `Sephora`, brand names.
   Russian shop names: «Золотое Яблоко» → `Gold Apple`, «Летуаль» → `L'Etoile` (Latin script in every language).
4. Spun is the app's mascot: a sleepy, kind, naive, slightly careless little friend (a "sleepyhead"). Always `Spun` in Latin
   letters (Russian source says «Спун»). Phrases from `Mascots.swift`, `SpoonWish.swift`, `Delight.swift` and anything that
   Spun says are informal and warm (tu / du / ty / 반말-friendly but polite-soft / casual Japanese), short, a bit playful.
5. Everything else (the app itself) addresses the user politely but lightly, the way good consumer apps in your language do
   (Sie is NOT wanted in German — use neutral/infinitive or "du" as modern apps do; French: vous; Spanish: tú (neutral LatAm/Spain);
   Italian: tu/infinitive; Portuguese BR: você; Polish: impersonal/infinitive forms, avoid gendered past tense;
   Japanese: です/ます; Korean: 해요체).
6. Gender-neutral: never assume the user is a woman. Avoid gendered participles/adjectives about the user.
7. No emoji. No em dash (—). The en dash (–) only where the source has one. Keep « » quotes converted to the normal quotes of your language.
8. Keep it SHORT. These are button labels, chips, tiles on an iPhone screen. A translation should not be noticeably longer than
   the Russian source; for buttons/tabs/chips (1–2 words in source) stay within ~+30% length. Prefer the common short word.
9. Letter case: follow your language's UI convention (English: sentence case, as in the source; German nouns capitalised).
   If the source starts lowercase (it is a fragment inside a sentence), keep it lowercase.
10. Abbreviated weekday/month names (`пн`, `янв`…) → the usual short forms of your language. `дн` / `дн.` = days (abbrev: en "d", de "T.", etc.);
    `мл`, `г`, `шт` = ml, g, pcs.
11. Beauty vocabulary must be what shops and bloggers in your language really use (serum, toner, cushion, tint, SPF…).
    «Уход» = skincare/care section; «Косметичка» = makeup section (makeup bag); «Полка» = the user's shelf (their collection);
    «Средство» = a product; «Подборка» = a collection/set of products; «До дна» = "project pan" / finished to the last drop;
    «Любимое» = favourites; «Срок годности / годен до» = expiry date / best before; «вскрыто» = opened (period after opening).
12. Output must be valid JSON (escape `"` and newlines as `\n`). Do not add or drop ids. Do not translate the ids.

When done, reply with: number of ids translated per chunk, and a short list (max 15) of source phrases that were ambiguous,
with how you resolved them.

## Notes added after translation (for reviewers)
- Emoji: Spun's own lines in `Mascots.swift` have an emoji at the end in the source. Translations were written without it;
  the build script appends the source emoji automatically. Do NOT add emoji to translations yourself.
- id 646 «Отменить» is the Undo action on a toast (not a dialog Cancel; Cancel is «Отмена»).
- id 802 «Нет» is the value of the tile «Открыта» (Opened: No).
- id 22 «М» is a placeholder avatar initial. ids 203, 334–337 are no longer used (ignore them).
- Several sentences are assembled from fragments in code in the Russian order (subscription text ids 727–733,
  comparison ids 1129–1133). Keep fragments so that the Russian concatenation order still gives a correct sentence.
- `Delight.swift` (ids 91–97 area, «Ваша коллекция растёт» etc.) is the APP's voice (polite), not Spun's.
- id 645 «Свои разделы, категории и значки»: «значки» = personal badges/tags on products (not category icons).
- ids 486/487 «Убрать» / «Убрать %@»: a button on the home screen that opens a menu «Закончилось / Выбросить»
  (take the product off the shelf: finished or thrown away).
- id 321 «Осыпаемость» is a BRUSH metric (bristle shedding), next to «Качество ворса», «Плотность набива».
- id 466 «Срок вышел у %@»: %@ is a number with its word, e.g. "3 products".
- «Поездка» is the name of the default collection (a trip); the example «Поездка в Сочи» may be localised to a local destination.
- Number + plural word pairs produced by code ("3 products") are joined with a space, except Japanese and Korean (no space).
- These source phrases were REMOVED from the app after translation (ignore their ids, do not review them):
  month and weekday names (system ones are used now), «е», «крем/маска/сыворотка/вода» from TypeGuess,
  and the sentence fragments « за %@», «пока вы её не отмените…», «Подписка», «Первые %@ бесплатно. Потом подписка»,
  «%@ продлевается автоматически каждый год%@, %@», «Подписка продлевается автоматически каждый месяц%@, %@»,
  «Ещё », «, без пересчёта», «в прошлом месяце», «в прошлом году», «Столько же, сколько %@», «%@ %@, чем %@»,
  «на одно», «на %@», «больше», «меньше», «сейчас %@-я · ».
- They are replaced by whole sentences in `in/delta1.json` (19 entries). In them: «Первые %@ бесплатно» — %@ is a period
  with its word, e.g. "7 days"; « за %@» — %@ is a price like "$9.99"; «на одно больше, чем в прошлом месяце» is a line under
  a big number of finished products on the statistics tile ("one more than last month"); «сейчас %@-я · %@ дн» =
  "now on pack no. %@ · %@ d" (the n-th package of the same product currently in use, and for how many days).

## Answers to reviewers' questions (round 1)
- id 404 «%@ мес» is a chip / picker value for the period after opening: "6 мес", and it CAN be 1. Use an abbreviation
  that is correct for any number (like "6M" printed on the jar, or "mo").
- id 95 «Использовано: %@» — %@ is a bare number (total finished products).
- ids 3, 501 «Копия от %@» — %@ is always a full date with time ("2 Jan 2027, 14:30"), never "today/yesterday".
- id 663 «+ Новое» is a chip at the end of the category row that creates the user's own category («Новое» there = "New", its own string).
- «Apple ID»: keep as in the source for now.

## delta2 (6 new strings)
- «Купить снова? Через 2 недели / месяц / 3 месяца / %@ %@ уйдёт в архив» — subtitle under a finished product in
  "Time to restock": "Buy again? It moves to the archive in 2 weeks / a month / 3 months / N days".
  In the last one the first %@ is a number, the second %@ is the already-localized word for "days" in the right
  plural form (from «день|дня|дней»). Keep both %@ in this order, adjacent, number first.
- «Новое##чип» — chip "+ New" at the end of the category row: creates the user's OWN category (not the product
  status "New"). The "+" sign is drawn separately; translate only the word. Must match how onboarding (id 663) names it.
- «Ещё##раздел» — name of the shelf section / zone for everything else ("Other"), not the "More…" button.
- The «##…» suffix is a context marker, never shown; do not translate or keep it.

## Round 2: review by screenshots
Screens for your language: /private/tmp/claude-501/s/844347830019/scratchpad/shots-lang1/douceur-tests-79-lang/small/<lang>/*.jpg
(15 screens, 760 px; full-size PNGs in ../screenshots/<lang>/). They already include all round-1 fixes and delta1/delta2.
Look for: truncated text ("…"), ugly wraps, labels that overflow chips/tabs/buttons, text left in Russian or in the
wrong language, wrong word for the place it appears in, inconsistent terms across screens, number+word grammar.
Demo content (product names, «Летуаль», RUB prices, brand names) is test data, not a translation issue.
Fix by adding/changing ids in tr/<lang>/fixes.json (find the id by the Russian source in ids.json). Do not touch other
files. If a problem can only be fixed in code/layout (not by a shorter translation), describe it: screen file, what is
wrong, what is needed.

## delta4 (7 new strings) and founder's decisions of 2 Jan 2027
Input: in/delta4.json. Write tr/<lang>/delta4.json ({"id": "translation"}), same rules as before.
- «Бальзам##губы» — product type inside the LIP CARE section: lip balm. Shown as a short chip next to «Скраб», «Масло»
  (the section already says "lips"), so use the short natural word for a lip balm in that context.
- «Взять из магазина по ссылке, функция Pro» — VoiceOver label of the button "Take from a shop by link" when the free
  uses are over ("…, Pro feature"). Must reuse your existing wording of «Взять из магазина по ссылке».
- «ещё %@ бесплатно» — tiny grey note inside that same button, lower case: "3 more free" (%@ is a number 1–4; must read
  fine for 1 too). Very short.
- «Удалить средство?» — alert title. «Карточка, фото и оценки пропадут с полки.» — alert message: the product's card,
  photo and ratings will be gone from the shelf. The buttons are the existing «Удалить» / «Отмена».
- «Эта копия повреждена, …» — error when an iCloud backup copy is damaged and cannot be restored; the shelf stays as it was.
- «Он тот ещё соня. Зато днём бодрый: …» — onboarding text about Spun. DECISION: the origin of the name is removed in
  every language (no "the name comes from the word sleep"). Just: he is quite a sleepyhead; but by day he is lively,
  looks after the shelf and worries when an expiry date is close. App voice (formal "you" is not needed here; it is a
  description in the third person).
Other decisions (apply through tr/<lang>/fixes.json only if your files need a change):
- Night greeting chosen by reviewers stays ("Up late?", "Buenas noches", etc.).
- Spanish stays neutral (Spain + Latin America).
- Polish: decline «Spun» naturally (Poznaj Spuna). Shop names like Sephora: decline or not as a native would in the UI.
- «Шлейф» (perfume metric) = sillage: the trail the scent leaves behind the wearer.
Report in 5 lines max: what you wrote, anything ambiguous.
