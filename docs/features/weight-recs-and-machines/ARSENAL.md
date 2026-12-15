# Arsenal Strength commercial lineup (as of 2026-12-15)

## Sources

All rows come from the manufacturer. No distributor pages were used.

- **Main catalog data:** `https://demo.myarsenalstrength.com/new-products`, the JSON feed that
  `www.myarsenalstrength.com/product-listing` renders from. It returned 113 products: Alpha 39,
  Reloaded 30, Alpha Rack Accessories 17, M-1 15, FORGEX 12. Each product's `hs_url` page was
  fetched and returned HTTP 200 (checked 2026-12-15). The grip and position facts below come from
  each page's description and its "KEY FEATURES" bullets.
- **Shop:** `https://theshop.myarsenalstrength.com/products.json`, the Shopify feed, with 69 published
  products. It sells only the Quick Ship subset. Its collections are reloaded-series (26),
  m-1-series (11), alpha-series (24) and forgex (1).
- The source URL in each row is the main-site product page. For items that are also sold in the
  shop, the shop URL is listed under each table.

## Names and status

- **Nothing in the existing app catalog is discontinued.** All 34 entries are still live on both the
  main site and the shop.
- **Names that differ from the app catalog:**
  - Reloaded ISO Shoulder Press: the main site calls it "RELOADED ISO CONV SHOULDER PRESS" (page
    title "Reloaded Shoulder Press"). The shop calls it "RELOADED ISO SHOULDER PRESS". The current
    name is confirmed.
  - M-1 Leg Extension: the main site calls it "M1 SELECTORIZED SEATED LEG EXTENSION MACHINE".
  - M-1 Lat Pullover: the shop calls it "M-1 SELECTORIZED LAT PULLOVER MACHINE".
  - Reloaded Standing Chest Press: the main catalog name is "ARSENAL RELOADED STANDING CHEST PRESS".
- **Shop data errors:**
  - The shop's ISO Shoulder Press page reuses the ISO Multi Row description. The main-site page was
    used for that row instead.
  - The shop's Donkey Calf Raise has the handle `m-1-selectorized-pec-fly-rear-delt-copy`.
- **Bravo series:** the main site's filter has a "Bravo" checkbox, but the listing JS drops Bravo
  items and the feed contains none. It is not a current line.
- **New series: FORGEX.** It has 12 machines with SKUs 8005–8015 and 9079. They are plate-loaded,
  use a rail-slide linkage and carry "AF-" model codes. Only the Pivot Leg Press is in the shop.
- **New Reloaded models:** the 800x SKUs (Hip Hack Press, Horizontal Leg Press, Linear Smith
  Shoulder Press, Multi Grip Pulldown/High Row) use the newer page template. They are main-site
  only and not in the shop yet.

How the columns were filled:

- **Load:** Reloaded and FORGEX are plate-loaded. The Reloaded series page says "plate loaded
  equipment". FORGEX pages list "standard weight storage" and no stack, so plate-loaded is an
  inference for FORGEX. M-1 is selectorized, with stack sizes from each page.
- **Muscles and exercises:** these are inferred from the machine type when the page doesn't name
  them.
- **Iso:** "yes" only where the page says iso-lateral, unilateral, independent arms or per-leg
  plates. "no" means the page states a single work arm or bar, or the movement is bilateral by
  design. "unknown" means the page doesn't say.

## Reloaded (plate-loaded): 30 machines, 25 already in the app

| series | product name | load | primary muscles | exercises | grips / position (page-stated) | iso | source |
|---|---|---|---|---|---|---|---|
| Reloaded | Reloaded Incline Fly | plate | chest, front delts | incline chest fly | rotating knurled handles; lumbar-curved bench; adjustable seat | yes (10 lb per arm start) | https://www.myarsenalstrength.com/strength-equipment/reloaded/featured-reloaded/reloaded-incline-fly/ |
| Reloaded | Reloaded Pendulum Squat | plate | quads, glutes | pendulum squat | 4-position adjustable platform; large platform for varied foot placement; adjustable height; large back pad | no | https://www.myarsenalstrength.com/strength-equipment/reloaded/featured-reloaded/reloaded-pendulum-squat |
| Reloaded | Reloaded Lever Row | plate | lats, mid-back, rear delts | chest-supported lever row | rotating/swivel, adjustable-width handles; adjustable foot platform; narrow chest pad | no | https://www.myarsenalstrength.com/strength-equipment/reloaded/upper-body-reloaded/reloaded-lever-row |
| Reloaded | Reloaded Glute Bridge | plate | glutes, hamstrings | glute bridge, hip thrust | adjustable-angle 33"x33" platform (15° adjust); rear roller pad; locking lap pad; side grip handles | no | https://www.myarsenalstrength.com/strength-equipment/reloaded/featured-reloaded/reloaded-glute-bridge |
| Reloaded | Reloaded ISO Multi Row | plate | lats, mid-back, rear delts | seated chest-supported row (multiple grips) | 3 hand positions; knurled 25 mm handles; adjustable seat height and chest pad angle; range limiters | yes (10 lb per arm start) | https://www.myarsenalstrength.com/strength-equipment/reloaded/upper-body-reloaded/reloaded-multi-row |
| Reloaded | Reloaded ISO Conv Shoulder Press (shop: ISO Shoulder Press) | plate | front/side delts, triceps | seated shoulder press | 2 hand positions; knurled 32 mm handles; natural upright pressing position; adjustable seat; gas-assisted range limiters | yes (18 lb per arm start) | https://www.myarsenalstrength.com/strength-equipment/reloaded/upper-body-reloaded/reloaded-shoulder-press |
| Reloaded | Reloaded Linear Leg Press | plate | quads, glutes, hamstrings | 45°-style (35°) leg press, calf press | oversized footplate for varied foot placement; 5" calf block on deck; seat 20° with adjustable angle | no | https://www.myarsenalstrength.com/strength-equipment/reloaded/lower-body-reloaded/reloaded-linear-leg-press |
| Reloaded | Reloaded Standing Chest Press | plate | chest, front delts, triceps | standing converging chest press | standing; 5 horizontal + 2 neutral grip positions; 4-position range limiter; pre-stretch lever | yes (converging, iso-lateral) | https://www.myarsenalstrength.com/reloaded/featured-reloaded/reloaded-standing-chest-press |
| Reloaded | Reloaded Linear Hack Squat | plate | quads, glutes | hack squat | adjustable-angle footplates; 26"x18" back pad; shoulder pads | no | https://www.myarsenalstrength.com/strength-equipment/reloaded/lower-body-reloaded/reloaded-linear-hack-squat |
| Reloaded | Reloaded ISO Incline Press | plate | upper chest, front delts, triceps | seated incline chest press | 2 hand positions; knurled 32 mm handles; adjustable seat height; range limiters | yes (25 lb per arm start) | https://www.myarsenalstrength.com/strength-equipment/reloaded/upper-body-reloaded/reloaded-incline-press |
| Reloaded | Reloaded Tricep Kickback/Dip | plate | triceps | tricep extension (kickback), seated tricep dip | "unique handles allow for various grip options"; adjustable seat pad and back rest | unknown | https://www.myarsenalstrength.com/strength-equipment/reloaded/upper-body-reloaded/reloaded-tricep-kickback-dip/ |
| Reloaded | Reloaded Multi Flex | plate | full body | 30+ variations: press, row, squat, split squat, curls, etc. | foldaway 32 mm knurled handles; top-mounted rotating handles; foldaway split-squat roller pads; multi-directional free-floating arms | yes (25 lb per arm start, free-floating arms) | https://www.myarsenalstrength.com/strength-equipment/reloaded/featured-reloaded/reloaded-multi-flex/ |
| Reloaded | Reloaded Leg Extension/Seated Leg Curl | plate | quads, hamstrings | leg extension, seated leg curl | seated; adjustable back pad; round thigh pad for curl; self-adjusting lower leg pad; pop-pin switch | no | https://www.myarsenalstrength.com/strength-equipment/reloaded/featured-reloaded/ar-le-slc |
| Reloaded | Reloaded Viking Press | plate | delts, triceps, upper traps | standing viking/landmine-style overhead press | knurled handles with 13 angle positions (pop-pin); adjustable start height | yes ("train arms separately or together") | https://www.myarsenalstrength.com/strength-equipment/reloaded/arsenal-reloaded-viking-press |
| Reloaded | Reloaded Vertical Row | plate | lats, mid-back, rear delts | chest-supported row, seated or standing | seated or standing; rotating handles; adjustable-angle chest pad | yes (10 lb per arm start) | https://www.myarsenalstrength.com/strength-equipment/reloaded/upper-body-reloaded/reloaded-vertical-row |
| Reloaded | Reloaded Seated Calf Raise | plate | soleus, calves | seated calf raise | seated; adjustable knee rest and seat; 5.5" round foot block; self-spot handles above knee pads | no | https://www.myarsenalstrength.com/strength-equipment/reloaded/lower-body-reloaded/reloaded-seated-calf-raise/ |
| Reloaded | Reloaded ISO Flat Press | plate | chest, front delts, triceps | lying (supine) chest press | supine/natural lying position; 2 hand positions; knurled 32 mm handles; range limiters | yes (20 lb per arm start) | https://www.myarsenalstrength.com/strength-equipment/reloaded/upper-body-reloaded/reloaded-iso-flat-press |
| Reloaded | Reloaded Power Squat | plate | quads, glutes | power squat (shoulder-loaded lever squat) | oversized footplate for various leg positions; grip handle each side; 2 stop heights | no | https://www.myarsenalstrength.com/strength-equipment/reloaded/lower-body-reloaded/reloaded-power-squat/ |
| Reloaded | Reloaded Bilateral Leg Press | plate | quads, glutes, hamstrings | leg press, single-leg press | two 20"x22" footplates; seat with lumbar support, adjustable angle | yes (each leg independent, 60 lb per footplate) | https://www.myarsenalstrength.com/strength-equipment/reloaded/lower-body-reloaded/reloaded-bilateral-leg-press |
| Reloaded | Reloaded T Bar Row | plate | lats, mid-back, traps | T-bar row (standing bent-over) | standing on wide low-angle platform; 5 handle widths × 3 grips each; optional swivel handle | no | https://www.myarsenalstrength.com/strength-equipment/reloaded/upper-body-reloaded/reloaded-t-bar-row |
| Reloaded | Reloaded Belt Squat | plate | quads, glutes | belt squat, plus "variety of movements" via lever + cable | dual multi-angle adjustable platforms; adjustable belt; multiple handle positions; 2 start positions | no | https://www.myarsenalstrength.com/strength-equipment/reloaded/featured-reloaded/reloaded-belt-squat/ |
| Reloaded | Reloaded Vertical Chest Press | plate | chest, front delts, triceps | seated chest press | 2 starting widths (two-position workarms); adjustable-angle back pad and seat | yes ("iso lateral workarms") | https://www.myarsenalstrength.com/strength-equipment/reloaded/upper-body-reloaded/reloaded-vertical-chest-press |
| Reloaded | Reloaded Linear Smith Row | plate | lats, mid-back, rear delts | chest-supported row | multi-position and rotating handles; handle attachments adjust in width; adjustable chest pad | unknown | https://www.myarsenalstrength.com/reloaded-linear-smith-row-arsenal-strength-equipment |
| Reloaded | Reloaded Vertical Leg Press | plate | quads, glutes, hamstrings | vertical leg press | lying, 90° frame; oversized 36"x18" foot plate; lumbar-supported seat | no | https://www.myarsenalstrength.com/strength-equipment/reloaded/lower-body-reloaded/reloaded-vertical-leg-press |
| Reloaded | Reloaded ISO Lat Pulldown | plate | lats, biceps | lat pulldown | handles pivot 360° and side to side; adjustable seat | yes (20 lb per arm start, counterbalanced arms) | https://www.myarsenalstrength.com/strength-equipment/reloaded/upper-body-reloaded/reloaded-iso-lat-pulldown |
| Reloaded | **Reloaded Posterior Chain Developer** (NEW to app) | plate | hamstrings, glutes, spinal erectors | good morning variations | 7-position lever-adjusted deck; pivoting hip pad | no | https://www.myarsenalstrength.com/strength-equipment/reloaded/upper-body-reloaded/reloaded-posterior-chain-developer |
| Reloaded | **Reloaded Hip Hack Press** (NEW) | plate | quads, glutes | hip-supported hack press / hack squat | hip-supported user position; large adjustable-angle platform; multiple start positions | no | https://www.myarsenalstrength.com/reloaded-hip-hack-press-arsenal-strength-equipment |
| Reloaded | **Reloaded Horizontal Leg Press** (NEW) | plate | quads, glutes, hamstrings | horizontal (seated) leg press, single-leg press | adjustable-angle back pad; large individual foot platforms; adjustable ROM | yes (locking mechanism allows iso-lateral or bilateral) | https://www.myarsenalstrength.com/reloaded-horizontal-leg-press-arsenal-strength-equipment |
| Reloaded | **Reloaded Linear Smith Shoulder Press** (NEW) | plate | delts, triceps | seated shoulder press | multiple knurled grip options; adjustable seat height and back angle | unknown | https://www.myarsenalstrength.com/reloaded-linear-smith-shoulder-press-arsenal-strength-equipment |
| Reloaded | **Reloaded Multi Grip Pulldown/High Row** (NEW) | plate | lats, upper back, biceps | lat pulldown, high row | multiple knurled grips, neutral and supinated; angled chest pad; adjustable seat and thigh pads | yes ("iso-lateral movement") | https://www.myarsenalstrength.com/reloaded-multi-grip-pulldown/high-row-arsenal-strength-equipment |

Shop pages for the 26 Quick Ship Reloaded items:
`https://theshop.myarsenalstrength.com/collections/reloaded-series`. Item handles include
`arsenal-strength-reloaded-*`, `arsenal-reloaded-*`, `9074-reloaded-standing-chest-press`,
`9015-reloaded-power-squat`, `9012-bilateral-leg-press`, `reloaded-iso-lat-pulldown` and
`reloaded-linear-smith-row`. None of the 5 new machines are in the shop.

## M-1 (selectorized): 13 machines plus Basic Trainer in scope, 8 already in the app

| series | product name | load | primary muscles | exercises | grips / position (page-stated) | iso | source |
|---|---|---|---|---|---|---|---|
| M-1 | M-1 Selectorized Standing Lateral Raise | selectorized (200 lb) | side delts | standing lateral raise | standing; rotating handles; work-arm pivot for user height | yes ("bilateral or unilaterally") | https://www.myarsenalstrength.com/strength-equipment/m-1/featured-m-1/m1-standing-lateral-raise |
| M-1 | M-1 Selectorized Pec Fly/Rear Delt | selectorized (300 lb) | chest; rear delts | pec fly, rear delt fly | seated; 2 grip options; floating arms; adjustable seat height and ROM | unknown (says "floating arm design", not explicitly iso) | https://www.myarsenalstrength.com/strength-equipment/m-1/upper-body-m-1/m1-pec-fly-rear-delt |
| M-1 | M-1 Selectorized (Seated) Leg Extension | selectorized (150 lb) | quads | leg extension | seated; gas-assisted back pad; self-adjusting lower leg pad | no | https://www.myarsenalstrength.com/strength-equipment/m-1/lower-body-m-1/m1-leg-extension |
| M-1 | M-1 Selectorized Lat Pullover | selectorized (400 lb) | lats | lat pullover | seated with seatbelt; rotating grip bar; adjustable-width elbow pads; angled back pad | no (single grip bar) | https://www.myarsenalstrength.com/m1-selectorized-lat-pullover |
| M-1 | M-1 Selectorized Donkey Calf Raise | selectorized (400 lb) | gastrocnemius | donkey calf raise | bent-over; large elbow pad; adjustable-height lumbar pad; adjustable curved foot block | no | https://www.myarsenalstrength.com/strength-equipment/m-1/featured-m-1/m1-donkey-calf/ |
| M-1 | M-1 Selectorized Standing Calf Raise | selectorized (400 lb) | gastrocnemius | standing calf raise | standing; curved shoulder pads; rounded tread-plated foot block; height adjust | no | https://www.myarsenalstrength.com/strength-equipment/m-1/lower-body-m-1/m1-standing-calf |
| M-1 | M-1 Selectorized Standing Leg Curl | selectorized (150 lb) | hamstrings | standing single-leg curl | standing, upright; thigh support pad; switch between right and left leg | yes (one leg at a time) | https://www.myarsenalstrength.com/strength-equipment/m-1/lower-body-m-1/m1-standing-leg-curl/ |
| M-1 | M-1 Selectorized Lying Leg Curl | selectorized (150 lb) | hamstrings | lying (prone) leg curl | prone; split body pad arched 25°; adjustable elbow pad; roller-arm leg-length adjust | no | https://www.myarsenalstrength.com/strength-equipment/m-1/lower-body-m-1/lying-leg-curl |
| M-1 | **M1 Selectorized Bicep Curl** (NEW) | selectorized | biceps | machine preacher-style bicep curl | seated, adjustable seat; 28" EZ-curl bar handle | no (single bar) | https://www.myarsenalstrength.com/strength-equipment/m-1/upper-body-m-1/m1-selectorized-bicep-curl/ |
| M-1 | **M1 Selectorized Glute Isolator** (NEW) | selectorized (200 lb) | glutes | standing glute kickback (45° kick angle) | knee pad; adjustable elbow pad / upper-body position; multi-position footplate | yes (one leg per rep, implied by kickback; page doesn't say) | https://www.myarsenalstrength.com/strength-equipment/m-1/featured-m-1/m1-glute-isolator/ |
| M-1 | **M1 Selectorized Lat Pulldown** (NEW) | selectorized (300 lb) | lats, biceps | lat pulldown, single-arm pulldown | adjustable thigh rollers; dual pulleys; clip together for standard cable attachments | yes ("bilaterally, unilaterally, or alternating") | https://www.myarsenalstrength.com/strength-equipment/m-1/upper-body-m-1/m1-lat-pulldown-pin-select |
| M-1 | **M1 Selectorized Inner/Outer Thigh** (NEW) | selectorized (300 lb) | adductors; abductors (glute med) | hip adduction, hip abduction | seated; adjustable back rest; walk-through design | no | https://www.myarsenalstrength.com/strength-equipment/m-1/lower-body-m-1/m1-inner-outer-thigh/ |
| M-1 | **M1 Selectorized Overhead Tricep Extension** (NEW) | selectorized (300 lb) | triceps | seated overhead tricep extension | seated, adjustable seat height; revolving bar on work arm; gas-assisted pre-stretch foot lever | no (single bar) | https://www.myarsenalstrength.com/strength-equipment/m-1/featured-m-1/m1-overhead-tricep-extension/ |
| M-1 | **M-1 Basic Trainer** (NEW; modular cable stations) | selectorized (row and pulldown 300 lb; column 250 lb) | lats, mid-back; varies by column | seated (low) row, lat pulldown, adjustable cable column, pull-up | crossbar with two pull-up variations; dual or single pulley options | unknown | https://www.myarsenalstrength.com/strength-equipment/m-1/upper-body/m1-bt |

Shop pages for M-1: `https://theshop.myarsenalstrength.com/collections/m-1-series`. Basic Trainer
configurations are sold as "8 STATION BASIC TRAINER (RW2, LP2, AXO1, AP2)", "8 STATION BASIC
TRAINER-DUAL PULLEYS" and "4 STATION BASIC TRAINER/SPLIT (LP,ACO,RW)".

Excluded as a plain cable station: **M-1 Selectorized Functional Trainer** (SKU 9066). It is a dual
250 lb cable column with 34 height adjustments and a multi-grip pull-up bar, and has no dedicated
named exercise.
`https://www.myarsenalstrength.com/strength-equipment/m-1/featured-m-1/m1-functional-trainer/`

## FORGEX (plate-loaded, new series): 12 machines, none in the app

| series | product name | load | primary muscles | exercises | grips / position (page-stated) | iso | source |
|---|---|---|---|---|---|---|---|
| FORGEX | **ForgeX Converging Chest Press** (AF-CCP+) | plate (inferred) | chest, front delts, triceps | seated converging chest press | upright seated; knurled grip handles; adjustable seat, back angle and ROM | yes | https://www.myarsenalstrength.com/forgex-converging-chest-press-arsenal-strength-equipment |
| FORGEX | **ForgeX Wide Chest Press** (AF-WCP) | plate (inferred) | chest, front delts, triceps | seated wide chest press | upright seated; multiple knurled grip options; adjustable seat, back angle and ROM | yes | https://www.myarsenalstrength.com/forgex-wide-chest-press-arsenal-strength-equipment |
| FORGEX | **ForgeX Upright Decline Fly** (AF-FLY) | plate (inferred) | lower/mid chest | seated decline pec fly | upright seated; large handles for custom grip; adjustable seat height | yes | https://www.myarsenalstrength.com/forgex-upright-decline-fly-arsenal-strength-equipment |
| FORGEX | **ForgeX Diverging Row** (AF-DR+) | plate (inferred) | lats, mid-back, rear delts | chest-supported diverging row | multiple knurled grip options; adjustable chest-pad depth and seat height | yes | https://www.myarsenalstrength.com/forgex-diverging-row-arsenal-strength-equipment |
| FORGEX | **ForgeX Seated Row** (AF-SR) | plate (inferred) | lats, mid-back | seated chest-supported row | rotating floating handles; center post handle for stability; adjustable seat and chest-pad depth | yes | https://www.myarsenalstrength.com/forgex-seated-row-arsenal-strength-equipment |
| FORGEX | **ForgeX Scorpion High Row** (AF-SHR) | plate (inferred) | lats, upper back, rear delts | high row | upright seated; adjustable-angle and adjustable-width knurled grips; adjustable thigh pads, seat and ROM | unknown | https://www.myarsenalstrength.com/forgex-scorpion-high-row-arsenal-strength-equipment |
| FORGEX | **ForgeX Shoulder Press** (AF-SP) | plate (inferred) | delts, triceps | seated shoulder press | multiple knurled grips, wide and narrow; adjustable seat height, back angle and back depth | yes | https://www.myarsenalstrength.com/forgex-shoulder-press-arsenal-strength-equipment |
| FORGEX | **ForgeX Seated ISO Bicep Curl** (AF-BC) | plate (inferred) | biceps | seated bicep curl | upright seated; adjustable rotating handles; adjustable seat height | yes | https://www.myarsenalstrength.com/forgex-seated-iso-bicep-curl-arsenal-strength-equipment |
| FORGEX | **ForgeX Seated Tricep Extension** (AF-TE) | plate (inferred) | triceps | seated tricep extension | upright seated; ergonomic knurled grip; adjustable back pad (depth/angle) and seat | unknown | https://www.myarsenalstrength.com/forgex-seated-tricep-extension-arsenal-strength-equipment |
| FORGEX | **ForgeX Leg Extension** (AF-LE) | plate (inferred) | quads | leg extension | seated, side entry; adjustable back pad and lower leg pads | unknown | https://www.myarsenalstrength.com/forgex-leg-extension-arsenal-strength-equipment |
| FORGEX | **ForgeX Lying Leg Curl** (AF-LLC) | plate (inferred) | hamstrings | lying leg curl | prone, side entry; adjustable elbow pad and lower roller pads | unknown | https://www.myarsenalstrength.com/strength-equipment/forgex-lying-leg-curl-arsenal-strength-equipment |
| FORGEX | **ForgeX Pivot Leg Press** (AF-PLP) | plate (inferred) | quads, glutes, hamstrings | pivot leg press | adjustable back pad; large tread platform for varied foot placement; support handles; lock/unlock lever | unknown | https://www.myarsenalstrength.com/forgex-pivot-leg-press-arsenal-strength-equipment (shop: https://theshop.myarsenalstrength.com/products/forgex-pivot-leg-press) |

## Alpha: Smith Machine plus specialty pieces with a distinct exercise, 1 already in the app

Pure benches, racks and storage are excluded; they are listed at the end of this section.

| series | product name | load | primary muscles | exercises | grips / position (page-stated) | iso | source |
|---|---|---|---|---|---|---|---|
| Alpha | Alpha Smith Machine (0 or 7 Degree) | plate (barbell sled) | full body | smith squat, smith bench/incline press, standing smith shoulder press, etc. | 0° or 7° bar path; 8 ft tall (standing press for 6'6" user); walk-through | no | https://www.myarsenalstrength.com/strength-equipment/alpha/racks-alpha/alpha-smith-machine |
| Alpha | **Alpha Standing Preacher Curl Bench** (NEW) | free weight | biceps | standing preacher curl, spider curl | standing; 35° pad, adjustable height and reversible (angled or straight side) for spider curl | n/a (free weight) | https://www.myarsenalstrength.com/strength-equipment/alpha/benches-and-storage-alpha/standing-preacher-curl-bench/ |
| Alpha | **Alpha Glute/Ham Developer** (NEW) | bodyweight (band pegs) | hamstrings, glutes, erectors | glute-ham raise, back extension | swing-arm footplate adjust; split pads; safety handles | no | https://www.myarsenalstrength.com/strength-equipment/alpha/benches-and-storage-alpha/alpha-glute-hamstring-developer/ |
| Alpha | **Alpha 45 Degree Back Extension** (NEW) | bodyweight (band pegs) | erectors, glutes, hamstrings | 45° back extension (hyperextension) | large foot platform for wide foot placement; 7-height pad | no | https://www.myarsenalstrength.com/strength-equipment/alpha/benches-and-storage-alpha/alpha-45-degree-back-extension |
| Alpha | **Alpha Vertical Knee Raise/Dip Station** (NEW) | bodyweight | abs/hip flexors; triceps, chest | captain's chair knee raise, dip | backrest 20° tilt; handles angled 60° inward; dip handles | no | http://www.myarsenalstrength.com/strength-equipment/alpha/benches-and-storage-alpha/alpha-vertical-knee-raise/ |
| Alpha | **Alpha Sissy Squat Stand** (NEW) | bodyweight | quads | sissy squat | four rollers hold user; adjustable rear roller | no | https://www.myarsenalstrength.com/strength-equipment/alpha/benches-and-storage-alpha/sissy-squat-stand/ |
| Alpha | **Alpha Push Pull Sled** (NEW) | plate | legs, full body | sled push, sled pull/drag | "weight/grip placement, attachments" (no specifics) | no | http://www.myarsenalstrength.com/strength-equipment/alpha/benches-and-storage-alpha/alpha-sled |
| Alpha | **Alpha Dumbbell/Row Kickback Bench** (NEW, borderline) | free weight | lats, triceps | dumbbell row, dumbbell pullover, overhead tricep extension, kickback | bench angled 5°; dumbbell cradle between hand rest and knee pad | n/a | http://www.myarsenalstrength.com/strength-equipment/alpha/benches-and-storage-alpha/alpha-db-row-kickback-bench/ |

### Alpha Rack Accessories: rack attachments with a distinct exercise

| series | product name | load | primary muscles | exercises | grips / position (page-stated) | iso | source |
|---|---|---|---|---|---|---|---|
| Alpha Rack Acc. | **Alpha-7 Powerslide Jammer Arms (pair)** | plate | full body: shoulders, chest, legs | jammer press, push press, standing chest press | multiple grip options; arms slide to multiple press heights | yes (independent pair of arms) | https://www.myarsenalstrength.com/alpha-rack-accessories/alpha-jammer |
| Alpha Rack Acc. | **Alpha Landmine Attachment (bolt on)** | barbell | full body | landmine press, landmine row, landmine squat, rotations | two pivot points | n/a | https://www.myarsenalstrength.com/alpha-rack-accessories/alpha-landmine |
| Alpha Rack Acc. | **Alpha Split Squat** (attachment) | free weight / bodyweight | quads, glutes | Bulgarian split squat | two roller pads | yes (single-leg) | https://www.myarsenalstrength.com/alpha-rack-accessories/alpha-splitsquat |
| Alpha Rack Acc. | **Alpha 7 Powerslide Dip Attachment** | bodyweight | triceps, chest | dip | unknown | no | https://www.myarsenalstrength.com/alpha-rack-accessories/alpha-7-ps-dip |

Excluded Alpha items:

- **Benches:** Flat, Olympic Flat, Incline, Decline, Military (w/ breaker arms), Adjustable
  Decline, Adjustable Lumbar Incline, Multi Adjustable, Upright Utility, Competition Flat, and
  Bent-Over Row Bench w/ special bar (a barbell row bench).
- **Racks:** Alpha-7 and Alpha-11 Half, Power and Double Half Racks; Combo Rack; Monolift.
- **Squat Box, Deadlift Jack**, and all dumbbell, kettlebell, barbell and plate storage.
- **Rack accessories:** safety straps, chain holder, connectors, storage shelves.

## Missing from the app catalog: 34 rows

- **Reloaded (5):** Posterior Chain Developer, Hip Hack Press, Horizontal Leg Press, Linear Smith
  Shoulder Press, Multi Grip Pulldown/High Row.
- **M-1 (6):** Bicep Curl, Glute Isolator, Lat Pulldown, Inner/Outer Thigh, Overhead Tricep
  Extension, Basic Trainer (row/pulldown stations).
- **FORGEX (12):** Converging Chest Press, Wide Chest Press, Upright Decline Fly, Diverging Row,
  Seated Row, Scorpion High Row, Shoulder Press, Seated ISO Bicep Curl, Seated Tricep Extension,
  Leg Extension, Lying Leg Curl, Pivot Leg Press.
- **Alpha (7):** Standing Preacher Curl Bench, Glute/Ham Developer, 45 Degree Back Extension,
  Vertical Knee Raise/Dip Station, Sissy Squat Stand, Push Pull Sled, DB/Row Kickback Bench
  (borderline).
- **Alpha Rack Accessories (4):** Jammer Arms, Landmine, Split Squat, Dip Attachment.

The highest-value additions are the 23 true machines: 5 Reloaded, 6 M-1 and 12 FORGEX. The Alpha
and rack-accessory rows are free-weight or bodyweight stations. Include them only if the app
catalogs that kind of equipment.
