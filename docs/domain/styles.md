# Style catalogue: every named variation, by garment and axis (2026-12-25)

Status: **researched from the web only. NOT verified by a practising tailor.** Source ids (S18-S39) are in `sources.md`. Tags: **[Source]**, **[Convention]**, **[Judgement]**. Online lists are retail/fashion blogs; tailoring schools barely list styles. Counts below are my tallies of what I read, and where a number is my estimate it says so.

## 0. How to read this (for the non-tailor developer)

A **style axis** is one choice a tailor makes independently of the others: neckline, sleeve, closure, and so on. A **preset** (named style) is a customer's one-word request ("katori blouse", "anarkali") that really means a bundle of axis values. The app should store axes, and offer presets as shortcuts. Never enumerate combinations: a blouse has 6 x 2 x 15 x 15 x 7 x 9 x 7 x 6 (about 15 million) combinations on paper.

**Drafting impact classes** (what the Rust drafter must do):
- **A** = changes the pattern geometry: new or different pieces, seams, cuts (princess seam, cups, circular arc, collar piece, pleats).
- **B** = a small parameter on the same base draft (neck width/depth/curve shape, sleeve length, hem length, flare amount, panel count, where the opening is).
- **C** = surface/finish only (embroidery, piping, lining, latkan/tassels, mirror work, lace): no geometry, maybe a note on the job sheet.

Some "options" are really measurements wearing a style hat (deep back = back neck depth). Those are B.

## 1. Headline counts

| Garment | Axes | Options listed | Class A | Class B | Class C | In V1 (A+B only) | Named presets proposed |
|---|---|---|---|---|---|---|---|
| Saree blouse / choli | 8 | 67 | 29 | 37 | 1 | 35 | 15 blouse + 4 choli |
| Lehenga (skirt) | 5 | 25 | 9 | 16 | 0 | 14 | 10 |
| Petticoat | 4 | 14 | 3 | 11 | 0 | 10 | 5 |
| Kameez / kurta (top) | 9 | 75 (31 shared with blouse) | 34 | 41 | 0 | 39 | 16 outfits (shared with bottoms) |
| Salwar-family bottoms | 3 | 16 | 6 | 10 | 0 | 11 | (in outfits) |
| **Total** | 29 | **197 listed, 166 unique** | 81 (66 unique) | 115 (99 unique) | 1 | 109 (93 unique) | ~50 |

Surface finishes (class C: embroidery types, lace, piping, mirror work, gota-patti, tassels, lining, sequins, zardozi, chikankari, bandhani, prints, fringes) are **not enumerated**: the sources I read list 20+ and the list is open-ended. Treat as free text/tags on the job, never as geometry.

**Well-sourced vs estimate**
- Well-sourced (2+ independent pages agree): the four classic blouse constructions (S18, with princess/corset/angrakha/collared confirmed by S20); sleeve lengths and main sleeve shapes (S19, S36, S20); neck names round/square/V/boat/sweetheart/high/halter/keyhole (S33, S20, S21, S35); lehenga silhouettes (S22, S23, S24 agree on 6, union 10); petticoat A-line / 6-panel / fishcut / layered (S29, S30); kurta silhouettes straight / A-line / anarkali / angrakha / kalidar (S25, S26, S27); bottoms patiala / churidar / palazzo / sharara / gharara / dhoti / cigarette (S28, S37, S38 and a search summary).
- **Estimate / [Judgement]**: every per-garment option count is my tally; blouse length options (peplum, jacket, high-low) and closure list beyond hook/zip/tie come from one or no page; lehenga waist position and waist closure; bottoms waist closure and length; petticoat eight-panel; "tiered lehenga". I mark these `src: est` in the appendix.
- Not found: Hindi/Telugu/Tamil/Marathi trade names for neck and sleeve shapes; real kali counts for lehenga by silhouette; how many kalis tailors use for an anarkali (S31 one blog: 20); any BIS/ISO naming standard (none found).

**The long tail is open-ended.** Fashion blogs coin a new name every season (S25 lists 50 "kurta types", S26 lists 30; about a third are fabric/print/embellishment, a third are one neck/sleeve feature, a third are real silhouettes [Judgement tally]). **Where to draw the line:** the app supports (a) every axis value that needs a different *cut line*; (b) nothing that is only fabric, print or embellishment; (c) a free-text "Design notes" field and a photo/reference attachment for anything else. A tailor who gets "one-shoulder ruffle bishop-sleeve with jharokha back" should pick the nearest axes and write the rest.

## 2. Saree blouse / choli

Choli = the same garment family, worn with a lehenga (shorter, often tie-up back; section 2.9). Model it as the saree-blouse garment with a "For saree / For lehenga" toggle that changes defaults, not a fifth garment [Judgement].

### 2.1 Construction (how the bust is shaped) - 6 options
| Option (label) | Also called | What it looks like | Impact | Adds measurements | Source |
|---|---|---|---|---|---|
| Darted blouse | four tucks, 4-dart, classic, regular blouse | Front shaped by four darts (waist, side, armhole, bust line) | B (base draft) | shoulder-to-apex | S18 |
| Half katori | half cup, yoke blouse | Darted front plus a 2-3 in waistband (yoke/patti) that keeps it down when arms are raised | A (yoke piece) | yoke depth (param, not body) | S18, S8 |
| Full katori | katori, cup blouse, bias-cup | Front built from separate bias-cut bust pieces that grip the bust; no bra needed for many wearers | A (cup panels cut on bias) | underbust round, apex-to-apex | S18 |
| Princess cut | princess line, panel blouse | Curved vertical seams from armhole (S18) or shoulder/sleeve centre (S20) over the bust to the hem, instead of darts | A (dart becomes seam; extra panels) | shoulder-to-apex, apex-to-apex, underbust | S18, S20, S10 |
| Corset blouse | boned, lace-up blouse | Princess-type seams, snug, often boned or laced | A | underbust | S20 |
| Angrakha blouse | wrap blouse | Front overlaps like an angrakha | A | none extra | S20 |

Disagreements:
| Topic | Source A | Source B | Recommendation |
|---|---|---|---|
| What "katori" is | S18: half katori = darts + yoke; full katori = separate bias bust pieces | S8 (Textile Learner "katori blouse"): darts + 2.5 in waistband, i.e. S18's half katori | Use S18's two-way split (it is the more careful). **Vesteera's current draft (NIMI Ex.37 yoke blouse with darts) is a half katori** [Judgement]. My earlier glossary line "katori = separate cups" was incomplete; corrected. |
| Princess seam origin | S18: armhole to waist | S20: from sleeve centre/shoulder | Offer "from armhole" as V1; "from shoulder" is the same engine with a different start point (confirm with tailor). |

Limits the trade states [S18, one blog, treat as a tailor's rule of thumb]: full katori cannot do backless, halter or Chinese-collar backs and rejects very small busts; half katori cannot be padded or backless; princess is "the most adaptable". **Product rule:** when construction is katori, grey out back necks that need open backs and say why (warning, not wall).

### 2.2 Padding - 2 options
none; padded (sewn-in cups). Impact B (adds a cup outline/marks over the apex; cup is a bought insert or a small template). Adds underbust, apex-to-apex. Padded blouses save a bra [S18, search summary of S20-family pages]. Padding sits between fabric and lining [S12].

### 2.3 Front neckline - 15 options
| Option | Also called | Plain description | Impact | Source |
|---|---|---|---|---|
| Round | gol gala, evergreen | Simple scoop, same width both sides | B | S33 |
| U / oval | deep round | Deeper scoop, "oval cut is the most traditional" | B | S33, S18-search |
| V | | Pointed at centre | B | S33 |
| Deep V / plunge | | V taken much lower | B (depth only) | S20, S33 |
| Square | | Boxy corners | B | S33 |
| Sweetheart | | Two curves at the bust like a heart | B | S33, S21 |
| Boat | bateau | Wide, shallow, runs toward the shoulder points | B (neck width param needed) | S33, S35 |
| High neck | | Covered, close to the throat | B | S33, S21 |
| Chinese / mandarin collar | band collar | Standing collar band | A (collar piece) | S18, S35 |
| Shirt collar | | Folded collar with front opening | A | S33 |
| Peter Pan collar | | Flat round collar | A | S33 |
| Halter | | Straps meet at the nape, bare shoulders | A | S33, S35 |
| Keyhole | | Teardrop cut-out at the neck | A | S33, S20 |
| Off-shoulder | | Neckline sits on the arms | A | S20, S21 |
| Queen Anne | | High lace-edged neckline over a sweetheart | A | S20 (one source; name not found elsewhere) |

Not enumerated (C): ruffle neck, jewelled neck, sheer neck, buttoned neck [S33]: embellishments on a basic neck.

### 2.4 Back neckline / back design - 15 options
| Option | Also called | Description | Impact | Adds |
|---|---|---|---|---|
| Round | round cut, pot | Matches front round | B | back neck depth |
| Deep U | deep round, scoop | Low rounded back, the classic "deep back" | B | back depth |
| V | | Pointed back | B | back depth |
| Deep V | | V to mid back | B | back depth |
| Deep square | | Low boxy back | B | back depth |
| Boat back | | Wide, shallow | B | neck width |
| Round with dori | tie-back, string back | Round back closed by a tie string and often tassels (latkan) | B (the loops/ties are C) | back depth |
| Keyhole | eye cut | Small cut-out at the upper back | A (cut-out and facing) | cut-out size |
| Jharokha | window cut | Window-shaped cut-out | A | cut-out size |
| Backless / tie-up | open back, strappy back | Back reduced to straps or ties | A (back split into strap pieces) | back depth, back opening width |
| Criss-cross | cross back, crossed straps | Straps cross | A | strap width |
| Racer back | | Net/solid back cut to the shoulder blades | A | back depth |
| Halter back | | Neck strap, open back | A | neck round |
| High collar back | Chinese collar back | Covered back with collar | A | neck round |
| Sheer / net back | illusion back | Net panel over an ordinary neck | C | none |

Sources S34, S35, S20, S18; names vary a lot [Source: S34 lists 15 more that are mostly embellishment variants: bejewelled back, bib, etc.]. A weak source says keep about 2.5 in of fabric on each side of the spine in backless designs or side seams pull forward [web search summary, treat as unverified]. **Fitting risk is real:** deep and open backs change how the blouse sits; recommend a trial piece.

### 2.5 Sleeve length - 7 options
sleeveless (B), strappy/spaghetti straps (A: straps replace armhole edge), cap (B), short (B), elbow/half (B), three-quarter (B), full (B). S19, S36, S2, S20. Adds: sleeveless needs none; cap/short use sleeve round; elbow, 3/4, full need elbow round, sleeve end round (existing fields). Note: Vesteera's Rust still errors on sleeve length 0 (sleeveless).

### 2.6 Sleeve shape - 9 options
| Option | Description | Impact | Adds |
|---|---|---|---|
| Straight / fitted | Normal taper | B | |
| Bell | Widens toward the hem | B (hem width) | sleeve end flare |
| Puff | Gathered, raised cap or gathered hem | A (slash-and-spread) | puff amount |
| Balloon | Gathered at cap and at hem, full in the middle | A | |
| Bishop | Full sleeve gathered into a cuff | A | cuff round |
| Flutter | Circular frill at the edge | A | |
| Cold shoulder | Opening over the shoulder | A | |
| Layered / tiered | Two or more layers | A | |
| Cut-out / slit | Slit or cut in sleeve | A | |
Sources: S19 (16 sleeve types), S36 (10 types), S20, S21. Origami, scalloped edge, ruffle edge, sheer: finishes (C) [S19].

### 2.7 Closure - 7 options (all B)
front hook-and-eye (placket) | front button | back hook | back zip | side zip/hook | dori tie-up back | front knot/tie. S21 (hook, front tie-up, back bow), S35 (front, back, side, tie-up), S-boutique line in S12. Trade note: front-hook is quicker to wear, back-hook looks smoother in front [one boutique, via search summary]. Side opening keeps front and back unbroken for backless or net saree wear [S35]. Impact: where the opening sits and how much overlap/placket to add; no new silhouette.

### 2.8 Length - 6 options
crop / short choli (B), regular (B; 14-17 in typical for blouse, S1, S15), long / kurti-length (B), peplum (A, flare panel), jacket length (A), high-low (B). Only crop/regular/long are sourced as lengths (S1, S15, S18 "long choli" variants). Peplum/jacket/high-low for blouses: **not sourced here**, they are common retail names [Judgement]. Adds: nothing new for length; peplum needs hip round and peplum length.

### 2.9 Choli family (for lehenga) - presets, not new axes
Sources: S40 (choli/lehenga-choli search summaries; Wikipedia "Ghagra choli", Aza "what is lehenga choli", Kalki, House of Indya: pages not read in full). A lehenga choli is lehenga + choli + dupatta. Gujarati/Rajasthani cholis are short, leave the midriff bare [search summaries]; conservative versions are longer with full sleeves [same]; modern: crop top, halter, off-shoulder, corset, one-shoulder, strappy. Dupatta is a flat rectangle: out of scope. **"Kanchli" and other regional choli names: not found. Ask a tailor.**

### 2.10 Blouse presets (named styles) - 15 + 4 choli
Well-sourced named blouse styles: 7 (the four from S18 + corset, angrakha, collared from S20). The rest are my [Judgement] bundles of axes.

| Preset (label) | Sets |
|---|---|
| Classic blouse (4-dart) | darted, round front, round back, short sleeve, front hook, regular length |
| Half katori blouse | half_katori, round, round, short, back hook |
| Katori blouse (full) | full_katori, round, round, short/elbow, front hook |
| Princess-cut blouse | princess, round (or sweetheart), deep U back, short, back hook |
| Padded blouse | princess + padded, sweetheart, deep U, back hook |
| Boat-neck backless blouse | princess, boat, backless tie-up, elbow, back zip or tie |
| Halter blouse | princess, halter, halter back, sleeveless, side zip |
| Collar / shirt blouse | darted, shirt collar, round back, short, front button |
| Puff-sleeve blouse | princess or darted, square, deep U, puff, back hook |
| Elbow-sleeve silk (pattu) blouse | darted, round, deep U, elbow, front hook |
| Sleeveless blouse | darted, deep round, deep U, sleeveless, side/back |
| Peplum blouse | princess, round, round, short, peplum, back zip |
| Corset blouse | corset, sweetheart, deep V back, sleeveless, back lace |
| Angrakha blouse | angrakha, V, deep U, short/elbow, tie |
| Jacket blouse | darted/princess, V, deep U, full, jacket length |
| Lehenga choli (standard) | princess, round or sweetheart, deep U back with dori, short, crop, back hook |
| Gujarati/Rajasthani choli | darted or half katori, round, backless tie-up, short/elbow, crop |
| Long choli | princess, round, round, 3/4 or full, long |
| Crop-top choli | princess, sweetheart/halter, tie-up back, sleeveless/strappy, crop |

## 3. Lehenga (skirt)

Also called ghagra/ghagri, chaniya, paro, paavada, lacha, langa [S24]. The existing Rust draft is a **panelled (kali) lehenga**: identical trapezoids and a waistband. That is one silhouette of eleven.

### 3.1 Silhouette - 11 options
| Option | Also called | Description | Impact | Adds | Source |
|---|---|---|---|---|---|
| Straight | column | Falls from waist, no flare, sometimes side slit | B | hip | S22, S24, S23 |
| A-line | | Fitted at waist, widens to hem | B (one hem width) | | S22, S23, S24 |
| Flared / circular | umbrella, 360 | Full circle(s) of fabric, most volume | A (circle sector: radius from waist; 360/270/180) | flare angle | S22, S23, S24 |
| Double-flared / can-can | layered | Two layers, often net underskirt | A (second skirt) | | S24 |
| Mermaid / fishtail / trumpet | | Fitted from waist to knees, flare below | A (fitted to knee, then godet/flare) | hip, hip depth, waist-to-knee | S22, S23, S24 |
| Panelled / kalidar | kali lehenga | Many stitched panels (kali); each can be a different colour | A (n gores top/bottom width) | kali count, ghera (hem sweep) | S22, S23, S24 |
| Tiered | frill, layered ruffle | Horizontal tiers gathered onto each other | A | tier count | **est** (name in kurta lists S25/S26; not read for lehenga) |
| Gathered / pleated ghagra | chaniya | Wide rectangles pleated or gathered into the waistband | B-ish (rectangle, gather ratio) | gather ratio | S24 ("pleated"), regional (Gujarati) |
| Ghagri (narrow) | | Narrow skirt about six feet around; Jain nuns still wear it | B | | S24 |
| Sharara | | Divided: wide pants flaring from the knee | A (leg pieces; belongs with bottoms, see 6.1) | knee, thigh | S23, S24 |
| Gharara | | Divided: flares from hip/thigh with a knee join | A | thigh, knee | S23 |

Sharara vs gharara: the sources disagree (table in 6.2).
Note S24's "paneled" says **horizontal** panels; S22/S23 say vertical or diagonal. In Indian trade "kali" are vertical gores [Convention: S22, S23 plus petticoat source S30]. Treat S24 as an outlier.

### 3.2 Waist position - 3 options (est)
natural (B), low / hip-hugging (B), high / empire (B; named in S22 tips). Adds hip round and depth to hip; not sourced in detail.

### 3.3 Length - 3 options (B)
floor, ankle, short/calf (knee to mid-calf) [S23]. Floor length must be measured with the heel height she will wear [Judgement].

### 3.4 Trail - 3 options (A)
none, short trail, long trail (extra fabric at the back forms a train) [S22, S24]. Adds trail length.

### 3.5 Waist closure - 5 options (est, B)
drawstring (nada), side zip + hook, back zip, elastic, waistband with hooks. S24 and S23 do not cover closure: **not found for lehenga**; petticoat sources show drawstring/zip/hook [S30]. [Judgement].

### 3.6 Presets - 10 (well-sourced: S22 six, S24 eight, S23 seven; union ten)
A-line, Straight, Flared (circular), Double-flared (can-can), Mermaid/Fishtail, Panelled/Kalidar, Trail, Sharara, Gharara, Ghagra/Chaniya (gathered). Outfit-level combos (lehenga saree, jacket lehenga, dhoti or palazzo lehenga: S23) are **sets of garments**: out of scope; note only.

## 4. Petticoat

### 4.1 Silhouette - 6 options
| Option | Description | Impact | Adds | Source |
|---|---|---|---|---|
| A-line | Gathered skirt from 2 panels; top edge = hip + 3 in; to ankle | B | hip | S30 |
| 6-panel (6 kali) | Straight-cut petticoat; 6 shaped panels | B (panel count) | | S30, S29-search |
| 8-panel (8 kali) | More flare | B | | **not found; est** (code already accepts panels >= 6) |
| Fishcut / mermaid | 4 panels (2 front, 2 back), tight to hip, flare at hem, zip + waistband, often side slit | A | waist-to-hip, waist-to-knee, hem | S30, S29 |
| Layered / can-can | Slim to knee, extra net layer for flare | A | knee length | S29 |
| Shapewear (stretch) | Stretch fabric fishcut with tummy control, seamless | A (negative ease) | | S29-search |

### 4.2 Other axes
Closure (4, B): drawstring (nada; flat strap through a 1.5 in casing) | zip + button waistband | hook/zip | elastic [S30, S29]. Length (2, B): ankle | floor [S30: usually to ankles]. Side slit (2, B): none | slit (fishcut) [S29-search]. Fabric (cotton, satin/silk, crepe) is **C** but changes ease: rigid vs stretch field [S29]. Petticoat presets: A-line, 6-kali straight, Fishcut, Layered (can-can), Shapewear fishcut.

## 5. Kameez / kurta (top)

Also kurti (shorter, fitted retail term), kameez (Punjabi/Pakistani term for the top of a salwar suit). Existing Rust: NIMI Ex.40 plain kameez. Kameez drafts by direct formula on the wearer's measurements, not by standard blocks [search summary of Indian courseware]. Kameez ease: chest 1/4 + 0.5 in, flare 1/4 chest + 4 in, side inlay 1.5 in [S32].

### 5.1 Silhouette - 14 options
| Option | Also called | Description | Impact | Adds | Source |
|---|---|---|---|---|---|
| Straight | | Falls evenly shoulder to hem, no flare | B | hip | S25, S26 |
| A-line | | Fitted top, widens to hem | B (hem flare) | | S25, S26, S32 |
| Flared / fit-and-flare | | More flare from the waist | B | | S25, S26 |
| Anarkali | frock kurta, umbrella kurta | Snug bodice, long flared skirt; knee to floor length; variants floor-length, jacket, cape, layered, gown-style (S27) | A (bodice + n panels) | chest-to-hem, panel count, hem width/panel, height | S27, S25, S31 |
| Kalidar | kali kurta | Many kali panels or pleats for a full flowing shape | A | kali count | S25, S26 |
| Umbrella / circular | | Circle skirt on the kurta | A | | S31-search |
| Angrakha | wrap kurta | Front overlaps and ties, roomy; origin Rajasthani men's wear | A (asymmetric overlap front) | | S25, S26, S27 |
| Empire | | Seam under the bust, fabric released below | A | underbust | S25 |
| Peplum | | Fitted top with flare at waist | A | waist depth | S25, S26 |
| Tiered | | Stacked layers | A | tier count | S25, S26 |
| Gathered / yoke | | Gathered waist or chest yoke | A | | S26, S25 |
| Kaftan / loose | | Loose, wide sleeves | B (big ease) | | S25, S26 |
| Princess-cut kurta | | Curved seams shoulder to hem | A | apex | S25 |
| Shirt / Pathani | button-front long shirt, collar | Button front, collar | A (placket + collar) | neck round | S25, S26 |

**Anarkali vs kalidar overlap**: the trade seems to use both for "many panels"; Anarkali has a separate fitted bodice, kalidar panels may run from the shoulder. Not settled by any source: **ask a tailor** (Q4).
Anarkali numbers from one blog [S31]: 20 panels (2 sets of 10), top width (waist + 8 in)/20, bottom width 6-8 in, panel 40-41 in for ankle, bodice 14 in, bodice width bust/4 + 2 in. Another says 6, 8 or 12 kalis for desired flare [search summary of an instruction sheet; unread]. [Judgement] these are starting numbers only.

### 5.2 Shared with blouse
Neckline: the blouse's 15 front-neck options + cowl (A) + one-shoulder (A) = 17 [S25, S26, S32 sweetheart]. Sleeve length (7) and sleeve shape (9 + kimono (A)) as for blouse; kurtas add balloon/bell/kimono/slit sleeves [S25]. Kameez collar is about 1-1.25 in high, interlined, drafted from half neck round [S32].

### 5.3 Other axes
| Axis | Options (impact B unless noted) | Source |
|---|---|---|
| Length (7) | short (hip, Punjabi) / tunic (mid-thigh, above knee) / above-knee / knee / calf / ankle / floor | S25, S26, S27, S28 |
| Hem shape (6) | straight / curved (shirt-tail) / high-low / asymmetric (A) / tulip overlap (A) / long back trail | S25, S26 |
| Side slit (4) | none / side slits / high slits / front centre slit | S25, S32 (slits with or without) |
| Opening (5) | pullover (none) / side zip / back zip / front placket buttons / neck slit (keyhole placket) | S32, S25 |
| Layering (5, A, not V1) | none / jacket / cape / overlay (double layer) / attached dupatta | S25, S27 |

### 5.4 Outfit presets - 16
Straight kurta set, A-line kurti + churidar, Anarkali (floor-length) + churidar, Punjabi suit (short kameez + Patiala) [S28], Kalidar suit, Angrakha set, Sharara suit, Gharara suit, Palazzo set, Pathani / shirt kurta, Peplum top + palazzo, Princess-cut kurta, High-low kurta, Anarkali with jacket, Cape kurta, Dhoti kurta. Well-sourced: S27 gives 7 anarkali sub-types (floor-length, cape, jacket, layered, gown style, palazzo, churidar: the last two are bottoms); S25/S26 give 50/30 names.

## 6. Salwar-family bottoms

### 6.1 Type - 10 options
| Option | Description | Impact | Adds | Source |
|---|---|---|---|---|
| Salwar (regular) | Loose, gathered at ankle | B | | S28-search |
| Patiala | Deeply pleated at waist and ankle; about twice the fabric length, usually ~4 m; "Patiala shahi" has more pleats | A (pleat/gather) | pleat count | S28 |
| Churidar | Slim, gathers in horizontal folds at ankle; cut on the bias; leg length longer than measured for the gathers | A | thigh, knee, calf, ankle, crotch depth, waist-to-floor | S38, S39 (search summaries) |
| Palazzo | Wide, flared leg from hip | B | hem width | S37 |
| Sharara | Flares from the knee | A | thigh, knee | S23, S37 |
| Gharara | Flares from hip/thigh, knee join | A | thigh, knee | S23, S37 |
| Dhoti salwar | Draped pleats at thigh, taper at ankle | A | | S37 |
| Cigarette | Slim straight, ankle length | B | ankle | S37 |
| Straight pant | Straight leg waist to ankle | B | | S37 |
| Afghani | Cut **not found** | unknown | | S37 (name only) |

### 6.2 Sharara vs gharara disagreement
| Source | Sharara | Gharara |
|---|---|---|
| S23 (Binks) | wide flared divided legs, flare from knee | flares from the hip |
| S37 search summary (Aza, page itself 403) | fitted hip-to-knee, flares from knee | flares from hip or upper thigh |
| Other retail summary (search) | flares gradually and smoothly from the knee | visible seam at the knee where a heavily pleated panel is attached |
| Third summary (search) | | fitted thigh, ruched join at knee, wide flare below |
Recommendation: model both as "fitted thigh + flared lower leg joined at the knee"; sharara joins smooth, gharara ruched/pleated; the start of flare (hip vs knee) is the one thing to ask a tailor (Q6). [Judgement]

### 6.3 Waist (4, est) and length (2, est)
drawstring (nada) | elastic | side zip | waistband with hook; full-ankle length | cropped. **Not sourced**; [Judgement]. Churidar/salwar length is waist-to-floor or to ankle bone.

## 7. Product structure proposal (feeds the designer)

### 7.1 Style step: which axes are visual pickers
Rule of thumb: a picker is visual (drawn thumbnails) when the choice is about a shape the eye recognises; chips when it's a short label.

| Garment | Visual pickers (options on screen) | Chips / dropdowns |
|---|---|---|
| Blouse | Construction (6; first 4 in V1), Front neck (15; 8 V1), Back neck (15; 7 V1), Sleeve length (7) + Sleeve shape (9) | Closure (7), Length (6), Padding (2) |
| Lehenga | Silhouette (11; 5 V1) | Length (3), Waist position (3), Trail (3), Closure (5) |
| Petticoat | Silhouette (6; 4 V1) | Closure (4), Length (2), Slit (2) |
| Kameez/kurta | Silhouette (14), Front neck (17), Sleeve (shared) | Length (7), Hem (6), Slit (4), Opening (5), Layering (5) |
| Bottoms | Type (10) | Waist (4), Length (2) |

**Presets first:** the Style step opens on a row of preset cards (see 2.10, 3.6, 4, 5.4); picking one sets the axes; the tailor then edits any axis. The tile for the "Blouse" garment should show a blouse drawing, not a shirt (developer request; designer). Show at most 8 thumbnails before a "More" button; V1-disabled options appear greyed with "coming soon", not hidden, so the tailor sees the full range (the developer wants all variations displayed).

### 7.2 V1 scope: geometry to build first (class A/B), by how commonly asked [all **unverified**]
Confidence is medium for ordering, low for exact geometry.
1. Blouse: neck/back-neck/sleeve variants (all B, ~35 options): high demand, low cost. **Confidence: medium-high.**
2. Blouse: **princess cut** (A; the most adaptable, S18) then **full katori** (A). Half katori = current yoke draft (exists).
3. Lehenga: kalidar (exists) + A-line + straight + **circular** (A, simple arc) + gathered ghagra.
4. Anarkali kurta (A, S31 formula) + straight/A-line/flared kurta with length, slit, opening, neck, sleeve (B).
5. Churidar and Patiala (A), salwar, palazzo, cigarette (B).
6. Petticoat: A-line, 6-kali, 8-kali, fishcut (A).
7. Deferred (A, hard): mermaid lehenga, can-can, tiered, sharara/gharara/dhoti, backless/halter/keyhole backs, collars, puff/balloon/bishop/flutter sleeves, corset, angrakha, peplum, layering, shapewear petticoat. Order them next by: mermaid lehenga, puff/balloon sleeves, backless tie-up, collar, halter [Judgement].
New geometry engines needed in V1: princess, full katori, circular lehenga, anarkali panels, churidar, Patiala, fishcut petticoat = 7 new + 2 existing (half katori yoke, kali lehenga) + (petticoat 6/8 panels exist).

### 7.3 Presets and measurements
See preset tables. **Measurements added by style** (the form should ask them only when a style needs them; designer to show a "needed for this style" chip):
| Style | Adds |
|---|---|
| Full katori, princess, corset, padded | underbust round, apex-to-apex (existing advanced fields) |
| Backless, deep or keyhole back | back depth (nape to bottom of opening); open-back width |
| Halter, collars | neck round; collar height (a parameter, ~1-1.25 in in S32) |
| Bell, puff, bishop sleeves | sleeve end round, elbow round, flare/puff amount |
| Peplum | hip round, peplum length |
| Circular lehenga | waist, length, flare angle (360/270/180) |
| Mermaid lehenga | hip, hip depth, waist-to-knee, hem flare |
| Panelled lehenga | kali count, ghera (existing fields) |
| Anarkali | chest-to-hem length, panel count, hem width per panel, height |
| Churidar | thigh, knee, calf, ankle, crotch depth, waist-to-floor |
| Patiala | pleat count (fabric about 2x length) |
| Fishcut petticoat | waist-to-hip, waist-to-knee, hem |
| A-line petticoat | waist = hip + 3 in (S30) |

### 7.4 Exact labels a tailor would say (V1)
Blouse: "Darted (4-tuck)", "Half katori", "Full katori", "Princess cut"; "Round", "U / deep round", "V", "Deep V", "Square", "Sweetheart", "Boat", "High neck"; back: "Round", "Deep U", "V", "Deep V", "Deep square", "Boat", "Round with dori"; "Sleeveless", "Cap", "Short", "Elbow", "3/4", "Full"; "Front hook", "Back hook", "Back zip", "Side zip"; "Crop", "Regular", "Long".
Lehenga: "Kalidar (panelled)", "A-line", "Straight", "Flared (circular)", "Gathered ghagra"; "Floor", "Ankle", "Short". Petticoat: "A-line", "6 kali", "8 kali", "Fishcut". Kameez: "Straight", "A-line", "Flared", "Anarkali"; "Churidar", "Patiala", "Salwar", "Palazzo", "Cigarette", "Straight pant". Hindi/regional labels: **not found**; add after talking to a tailor.

## 8. Verify with a practising tailor (styles; <= 8)
1. Is a "katori blouse" in your shop the half version (darts plus a yoke) or the full version (separate bias cups)? Which do customers mean by "katori"?
2. Princess seam: armhole-start or shoulder-start in your shop, and do you add a side dart for large cups?
3. Which five neck shapes and five back shapes cover 90% of your orders? Which of my 15 + 15 do you never cut?
4. Anarkali vs kalidar: where do the panels start (shoulder, bust, waist) and how many kalis for a normal and a heavy anarkali?
5. Lehenga: how many kalis and how much ghera (hem sweep) for A-line, panelled and circular; what waist closure do you use?
6. Sharara vs gharara: where does the flare start (hip or knee) and what is the knee join?
7. Which sleeve shapes (puff, balloon, bishop, bell) do you cut by slash-and-spread and how much extra do you add?
8. Backless and deep backs: how much fabric stays each side of the spine, and what extra do you do at the side seams?

## Appendix A: machine-friendly list (YAML-ish)
Format: `id | label | aliases | impact A/B/C | adds_measurements | v1 | src` where `src: est` means my estimate. Ids are stable snake_case; engineers may map to Dart/Rust enums. **Unverified by tailor.**

```yaml
saree_blouse:
  construction:           # 6
    - darted | Darted (4-tuck) | four tucks, classic | B | shoulder_to_apex | v1: true | S18
    - half_katori | Half katori | yoke blouse, patti | A | yoke_depth(param) | v1: true | S18,S8
    - full_katori | Full katori | katori, cup blouse | A | underbust,apex_distance | v1: true | S18
    - princess | Princess cut | princess line | A | apex_distance,underbust,shoulder_to_apex | v1: true | S18,S20,S10
    - corset | Corset blouse | boned | A | underbust | v1: false | S20
    - angrakha_wrap | Angrakha blouse | wrap | A | - | v1: false | S20
  padding:                # 2
    - none | No padding | - | B | - | v1: true
    - padded_cups | Padded (cups) | cup, padded | B | underbust,apex_distance | v1: false | S12,S18
  front_neck:             # 15
    - round | Round | gol | B | - | v1: true | S33
    - u_oval | U / deep round | oval | B | - | v1: true | S33
    - v | V | - | B | - | v1: true | S33
    - deep_v | Deep V | plunge | B | - | v1: true | S20
    - square | Square | - | B | - | v1: true | S33
    - sweetheart | Sweetheart | - | B | - | v1: true | S33,S21
    - boat | Boat | bateau | B | neck_width | v1: true | S33,S35
    - high_neck | High neck | - | B | neck_round | v1: true | S33,S21
    - chinese_collar | Chinese collar | mandarin | A | neck_round | v1: false | S18
    - shirt_collar | Shirt collar | - | A | neck_round | v1: false | S33
    - peter_pan_collar | Peter Pan collar | - | A | neck_round | v1: false | S33
    - halter | Halter | - | A | neck_round | v1: false | S33,S35
    - keyhole | Keyhole | - | A | - | v1: false | S33,S20
    - off_shoulder | Off-shoulder | - | A | - | v1: false | S20,S21
    - queen_anne | Queen Anne | - | A | - | v1: false | S20
  back_neck:              # 15
    - round | Round | pot | B | back_neck_depth | v1: true | S34
    - deep_u | Deep U | deep round | B | back_neck_depth | v1: true | S34
    - v | V | - | B | back_neck_depth | v1: true | S34
    - deep_v | Deep V | - | B | back_neck_depth | v1: true | S34
    - deep_square | Deep square | - | B | back_neck_depth | v1: true | S34
    - boat_back | Boat | - | B | neck_width | v1: true | S35
    - round_dori | Round with dori | tie back, string | B | back_neck_depth | v1: true | S34,S18
    - keyhole_back | Keyhole | eye cut | A | cutout_size | v1: false | S20,S34
    - jharokha | Jharokha | window cut | A | cutout_size | v1: false | S34
    - backless_tieup | Backless / tie-up | open back | A | back_depth,open_width | v1: false | S35,S34
    - criss_cross | Criss-cross | cross back | A | strap_width | v1: false | S20,S34
    - racer_back | Racer back | - | A | back_depth | v1: false | S34
    - halter_back | Halter back | - | A | neck_round | v1: false | S35
    - high_collar_back | High collar back | - | A | neck_round | v1: false | S18
    - sheer_net_back | Sheer / net back | illusion | C | - | v1: false | S34
  sleeve_length:          # 7
    - sleeveless | Sleeveless | - | B | - | v1: true | S19
    - strappy | Strappy | spaghetti | A | strap_width | v1: false | S19
    - cap | Cap | - | B | sleeve_round | v1: true | S36
    - short | Short | - | B | sleeve_round | v1: true | S19
    - elbow | Elbow | half | B | sleeve_round,elbow_round | v1: true | S19
    - three_quarter | 3/4 | - | B | elbow_round,sleeve_end_round | v1: true | S19
    - full | Full | - | B | elbow_round,sleeve_end_round | v1: true | S19
  sleeve_shape:           # 9
    - straight | Straight | fitted | B | - | v1: true
    - bell | Bell | flared | B | sleeve_end_flare | v1: true | S36,S21
    - puff | Puff | - | A | puff_amount | v1: false | S19
    - balloon | Balloon | - | A | puff_amount | v1: false | S19
    - bishop | Bishop | - | A | cuff_round | v1: false | S19
    - flutter | Flutter | - | A | - | v1: false | S36
    - cold_shoulder | Cold shoulder | - | A | - | v1: false | S19
    - layered | Layered | tiered | A | - | v1: false | S19
    - cutout_slit | Cut-out / slit | - | A | - | v1: false | S19
  closure:                # 7
    - front_hook | Front hook | placket | B | placket_width | v1: true | S21,S35
    - front_button | Front button | - | B | placket_width | v1: false | S21
    - back_hook | Back hook | - | B | - | v1: true | S21,S35
    - back_zip | Back zip | - | B | - | v1: true | S35
    - side_zip | Side zip / hook | side open | B | - | v1: true | S35
    - dori_tie_back | Dori tie-up | tie | B | - | v1: false | S35
    - front_knot_tie | Front knot / tie | - | B | - | v1: false | S21
  length:                 # 6
    - crop | Crop / short | choli | B | - | v1: true | S18
    - regular | Regular | - | B | - | v1: true | S1,S15
    - long | Long | kurti length | B | - | v1: true | S18
    - peplum | Peplum | - | A | hip_round,peplum_length | v1: false | est
    - jacket_length | Jacket | - | A | - | v1: false | est
    - high_low | High-low | - | B | front_length | v1: false | est
  presets: [classic_blouse, half_katori_blouse, katori_blouse, princess_blouse, padded_blouse, boat_backless, halter_blouse, collar_blouse, puff_sleeve_blouse, elbow_silk_blouse, sleeveless_blouse, peplum_blouse, corset_blouse, angrakha_blouse, jacket_blouse, lehenga_choli, gujarati_choli, long_choli, crop_top_choli]   # 15 blouse + 4 choli = 19 entries

lehenga:
  silhouette:             # 11
    - straight | Straight | column | B | hip | v1: true | S22,S23,S24
    - a_line | A-line | - | B | - | v1: true | S22,S23,S24
    - flared_circular | Flared (circular) | umbrella, 360 | A | flare_angle | v1: true | S22,S23,S24
    - cancan | Double-flared (can-can) | layered | A | - | v1: false | S24
    - mermaid | Mermaid / fishtail | trumpet | A | hip,hip_depth,waist_to_knee | v1: false | S22,S23,S24
    - panelled_kalidar | Panelled (kalidar) | kali | A | kali_count,ghera | v1: true | S22,S23,S24
    - tiered | Tiered | frilled | A | tier_count | v1: false | est
    - gathered_ghagra | Gathered ghagra | chaniya | B | gather_ratio | v1: true | S24
    - ghagri_narrow | Ghagri (narrow) | - | B | - | v1: false | S24
    - sharara | Sharara | - | A | thigh,knee | v1: false | S23,S24
    - gharara | Gharara | - | A | thigh,knee | v1: false | S23
  waist_position:         # 3 (est)
    - natural | Natural waist | - | B | - | v1: true | est
    - low | Low / hip-hugging | - | B | hip_depth | v1: true | est
    - high_empire | High / empire | - | B | underbust | v1: false | S22
  length:                 # 3
    - floor | Floor | - | B | heel_height | v1: true | S23
    - ankle | Ankle | - | B | - | v1: true | S23
    - short_calf | Short (calf) | - | B | - | v1: true | S23
  trail:                  # 3
    - none | No trail | - | B | - | v1: true
    - short_trail | Short trail | - | A | trail_length | v1: false | S22,S24
    - long_trail | Long trail | - | A | trail_length | v1: false | S22,S24
  closure:                # 5 (est)
    - drawstring | Drawstring (nada) | - | B | - | v1: true | est
    - side_zip_hook | Side zip + hook | - | B | - | v1: true | est
    - back_zip | Back zip | - | B | - | v1: true | est
    - elastic | Elastic | - | B | - | v1: false | est
    - waistband_hooks | Waistband with hooks | patta | B | - | v1: false | est
  presets: [a_line, straight, flared, cancan, mermaid, kalidar, trail, sharara, gharara, ghagra]   # 10

petticoat:
  silhouette:             # 6
    - a_line | A-line | 2-panel | B | hip | v1: true | S30
    - six_kali | 6 kali | straight cut | B | - | v1: true | S30
    - eight_kali | 8 kali | - | B | - | v1: true | est
    - fishcut | Fishcut | mermaid | A | waist_to_hip,waist_to_knee | v1: true | S30,S29
    - layered_cancan | Layered (can-can) | - | A | knee_length | v1: false | S29
    - shapewear | Shapewear (stretch) | - | A | - | v1: false | S29
  closure:                # 4
    - drawstring | Drawstring (nada) | - | B | - | v1: true | S30
    - zip_waistband | Zip + waistband | - | B | - | v1: true | S30
    - hook_zip | Hook / zip | - | B | - | v1: false | S30
    - elastic | Elastic | - | B | - | v1: true | S29
  length:                 # 2
    - ankle | Ankle | - | B | - | v1: true | S30
    - floor | Floor | - | B | heel_height | v1: true | est
  side_slit:              # 2
    - none | No slit | - | B | - | v1: true
    - side_slit | Side slit | - | B | slit_length | v1: false | S29

kameez:
  silhouette:             # 14
    - straight | Straight | - | B | hip | v1: true | S25,S26
    - a_line | A-line | - | B | hem_flare | v1: true | S25,S26,S32
    - flared | Flared | fit-and-flare | B | hem_flare | v1: true | S25,S26
    - anarkali | Anarkali | frock, umbrella | A | chest_to_hem,panel_count,hem_width_per_panel | v1: true | S27,S31
    - kalidar | Kalidar | kali kurta | A | kali_count | v1: false | S25,S26
    - umbrella_circular | Umbrella (circular) | - | A | - | v1: false | S31
    - angrakha | Angrakha | wrap | A | - | v1: false | S25,S26,S27
    - empire | Empire | - | A | underbust | v1: false | S25
    - peplum | Peplum | - | A | peplum_length | v1: false | S25,S26
    - tiered | Tiered | - | A | tier_count | v1: false | S25,S26
    - gathered_yoke | Gathered / yoke | - | A | - | v1: false | S25,S26
    - kaftan | Kaftan / loose | - | B | - | v1: false | S25,S26
    - princess_kurta | Princess-cut kurta | - | A | apex_distance | v1: false | S25
    - shirt_pathani | Shirt / Pathani | - | A | neck_round | v1: false | S25,S26
  front_neck: ref saree_blouse.front_neck + [cowl A v1 false, one_shoulder A v1 false]   # 17
  sleeve_length: ref saree_blouse.sleeve_length   # 7
  sleeve_shape: ref saree_blouse.sleeve_shape + [kimono A v1 false]   # 10
  length:                 # 7, all B, v1 true
    - short_hip | Short (Punjabi) | - | B | - | S28
    - tunic | Tunic (mid-thigh) | - | B | - | S25
    - above_knee | Above knee | - | B | - | S25
    - knee | Knee | - | B | - | S27
    - calf | Calf | - | B | - | est
    - ankle | Ankle | - | B | - | est
    - floor | Floor | - | B | height | S27
  hem_shape:              # 6
    - straight | Straight | - | B | - | v1: true
    - curved | Curved (shirt-tail) | - | B | - | v1: true | est
    - high_low | High-low | - | B | front_length,back_length | v1: true | S25
    - asymmetric | Asymmetric | - | A | - | v1: false | S25
    - tulip | Tulip | - | A | - | v1: false | S25
    - long_back_trail | Long back trail | - | B | trail_length | v1: false | S25
  side_slit:              # 4, all B, v1 true
    - none | No slit | ; side_slit | Side slits | ; high_slit | High slits | ; front_slit | Front slit | S25,S32
  opening:                # 5
    - pullover | Pullover | - | B | v1: true
    - side_zip | Side zip | - | B | v1: true | S32
    - back_zip | Back zip | - | B | v1: true | est
    - front_placket | Front placket (buttons) | - | B | v1: true | S25
    - neck_slit | Neck slit (keyhole placket) | - | B | v1: false | est
  layering:               # 5
    - none | None | - | B | v1: true
    - jacket | Jacket | - | A | v1: false | S25,S27
    - cape | Cape | - | A | v1: false | S25,S27
    - overlay | Overlay (double layer) | - | A | v1: false | S25
    - attached_dupatta | Attached dupatta | - | A | v1: false | S25
  presets: [straight_set, aline_kurti_churidar, anarkali_floor_churidar, punjabi_patiala, kalidar_suit, angrakha_set, sharara_suit, gharara_suit, palazzo_set, pathani_shirt_kurta, peplum_palazzo, princess_kurta, high_low_kurta, anarkali_jacket, cape_kurta, dhoti_kurta]   # 16

salwar_bottoms:
  type:                   # 10
    - salwar | Salwar (regular) | - | B | - | v1: true | S28
    - patiala | Patiala | pattian wali, shahi | A | pleat_count | v1: true | S28
    - churidar | Churidar | - | A | thigh,knee,calf,ankle,crotch_depth,waist_to_floor | v1: true | S38,S39
    - palazzo | Palazzo | - | B | hem_width | v1: true | S37
    - sharara | Sharara | - | A | thigh,knee | v1: false | S23,S37
    - gharara | Gharara | - | A | thigh,knee | v1: false | S23,S37
    - dhoti | Dhoti salwar | - | A | - | v1: false | S37
    - cigarette | Cigarette | - | B | ankle | v1: true | S37
    - straight_pant | Straight pant | - | B | - | v1: true | S37
    - afghani | Afghani | - | ? | - | v1: false | cut not found
  waist:                  # 4 (est)
    - drawstring | Drawstring (nada) | v1: true ; elastic | Elastic | v1: true ; side_zip | Side zip | v1: true ; waistband_hook | Waistband + hook | v1: false
  length:                 # 2 (est)
    - ankle_full | Full (to ankle) | B | v1: true ; cropped | Cropped | B | v1: true
```

Finishes (class C, free tags, not enumerated): embroidery (zardozi, zari, mirror work, gota-patti, threadwork, chikankari, sequins), prints (block, digital, bandhani, ikat, tie-dye), trims (lace, piping, tassels/latkan, fringe, ruffle edge, scalloped edge, jewelled/beaded neck), lining, horsehair hem, net/sheer inserts, pockets, buttons.
