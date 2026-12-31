"""僚機無線電的台詞與演出指示（build 63 重寫：軍人的決斷）。畫面文字、語音、演出三者同一份來源；build_radio.py 會據此產生 sw-radio-lines.js。
每句：(英, 中, 日, 韓, 情緒指示, 標記)。句序＝檔名編號，只往後加。標記 'w'＝蟲群任務也能用（沒有提到「架」「敵機」）。
build 106：使用者要求刪掉沒有主題感的句子（10 句），編號已重排，配音檔跟著改名；舊的原音資料夾編號對不上，不要拿來重跑 mix。
原則：情緒的強度不減，但人是「扛著」的——中彈先報狀況與打算，陣亡前還在下令；不哀求、不啜泣。
五位聲線共用同一句，日文避免只適合單一性別的自稱（俺／私）。"""
F = 'then the voice breaks into one long, raw, chest-deep roar held for several seconds. '
LINES = {
 'lock': [
  ('Steady… steady… got you.', '穩住……穩住……抓到你了。', '落ち着け……そのまま……捉えた。', '침착하게…… 그대로…… 잡았다.', 'Low and controlled, slow breathing, icy focus; the last words land with quiet menace.', 'w'),
  ('Fox two! Missile away!', '飛彈發射！看你往哪跑！', 'フォックスツー！ミサイル発射！', '폭스 투! 미사일 발사!', 'Loud, explosive, full-chested battle call.', 'w')],
 'pursue': [
  ("I'm on his six. Not letting go.", '咬住他六點鐘了，甩不掉我的。', '背後を取った。逃がさない。', '놈의 여섯 시를 잡았다. 안 놓친다.', 'Growling through clenched teeth under heavy G-force, relentless.'),
  ('Full burner! Nobody gets past us!', '加力全開！一架都別放過去！', 'アフターバーナー全開！一機も通すな！', '애프터버너 전개! 한 놈도 통과시키지 마!', 'Rallying roar to the whole squadron, fierce and proud.')],
 'hit': [
  ("I'm hit! Still flying! Staying in the fight!", '我中彈了！還能飛！繼續作戰！', '被弾！まだ飛べる！戦闘を続ける！', '피격! 아직 날 수 있다! 계속 싸운다!', 'Shouted right after a violent impact, grunt of pain, then instantly hard and stubborn.', 'w'),
  ("Hull breach! I've got it, keep hitting them!", '艙體破裂！我來處理，你們繼續打！', '船体に穴！こっちで塞ぐ、攻撃を続けろ！', '선체 파손! 내가 막는다, 공격 계속해!', 'Gritting teeth over alarms and rushing air, angry and in control.', 'w'),
  ("Four on my tail! I'll drag them into your guns!", '四架咬住我！我把他們引進你們的火網！', '四機に食いつかれた！そっちの火線へ誘い込む！', '네 대가 붙었다! 너희 화망으로 끌고 가겠다!', 'High pressure, quick thinking, fierce resolve, shouting under G-force.'),
  ("Left wing's gone! I can still shoot!", '左翼斷了！武器還能用！', '左翼をやられた！まだ撃てる！', '왼쪽 날개를 잃었다! 아직 쏠 수 있다!', 'A hard grunt of pain, then furious defiance.', 'w'),
  ("Cockpit's on fire! Don't wait for me, go!", '座艙起火！別等我，往前衝！', 'コックピット火災！構うな、行け！', '조종석 화재! 기다리지 말고 가!', 'Coughing on smoke, voice rough, but giving a clear, forceful order.', 'w'),
  ("Is that all you've got?! Come on!", '就這點本事？！再來啊！', 'その程度か？！かかってこい！', '그 정도냐?! 덤벼라!', 'Battered and furious, roaring a challenge at the enemy.', 'w')],
 'final': [
  ("I'm going down. The line is yours now… hold it!", '我要墜毀了。防線交給你們了……守住！', '墜ちる。戦線は任せた……守り抜け！', '추락한다. 전선은 맡긴다…… 지켜내라!', 'Mortally wounded but unbroken; heavy breath, steady voice, the last words a fierce command.', 'w'),
  ("Can't save her. It's been an honor, all of you.", '救不回來了。能與各位並肩作戰，是我的榮幸。', 'もう機体は戻らない。共に戦えて、光栄だった。', '기체는 틀렸다. 함께 싸워서 영광이었다.', 'Quiet, dignified farewell of a soldier at peace with it; low, warm, weighty, no tears.', 'w'),
  ("Mayday! I've lost control! All units, stay clear! Aaaaaagh!!", '求救！失去控制！各機閃開！啊啊啊啊啊——！！', 'メーデー！制御不能！各機、離れろ！うおおおおお——！！', '메이데이! 제어 불능! 각 기, 비켜라! 으아아아아악——!!', 'Fighting a spinning aircraft with all their strength, shouting warnings to protect the others; ' + F, 'w'),
  ('Engines are dead. Go on without me. That is an order.', '引擎沒了。你們繼續打……這是命令。', 'エンジン停止。構わず行け……これは命令だ。', '엔진 정지. 나는 두고 가라…… 명령이다.', 'Grim, low, absolutely firm; a commander closing the discussion.', 'w'),
  ('Tell my wingman… I kept my word.', '告訴我的僚機……我說到做到。', '僚機に伝えろ……約束は、果たしたと。', '내 윙맨에게 전해…… 약속은 지켰다고.', 'Badly wounded, short of breath, a trace of a proud smile, solid to the last word.', 'w'),
  ("Ejection's jammed. Fine… I'll take a few of you with me!", '彈射失效。好……那我就多帶幾個走！', '脱出装置、故障。いいだろう……何機か道連れにしてやる！', '사출 불능. 좋다…… 몇 놈 더 데려가 주마!', 'Cold realisation, a short dark laugh, then rising into a savage battle shout.', 'w'),
  ("Don't break formation! Don't look back! Go!", '不准散開！別回頭！衝過去！', '隊形を崩すな！振り返るな！行け！', '대형을 유지해! 돌아보지 마! 가!', 'Roaring final orders to the squadron over explosions, voice hoarse, iron will.', 'w'),
  ("I'm burning… keep firing… keep firing! Aaaaaagh!!", '我燒起來了……繼續打……繼續打！啊啊啊啊啊——！！', '火が回った……撃ち続けろ……撃ち続けろ！ぐああああああ——！！', '불이 붙었다…… 계속 쏴…… 계속 쏴! 크아아아아악——!!', 'Enduring terrible pain through clenched teeth, still commanding; ' + F, 'w'),
  ("If I'm going, you're coming with me! Raaaaaaaagh!!", '要死，就一起死吧！喝啊啊啊啊啊啊——！！', '死ぬなら、お前も道連れだ！うおおおおおおおお——！！', '죽을 거면 너도 같이 간다! 으아아아아아아——!!', 'Ramming charge, wild fury and defiance; then a long, roaring battle cry held for several seconds. ', 'w')],
 'kill': [
  ('Scratch one! You picked the wrong fight!', '擊落！你們惹錯人了！', '撃墜！喧嘩を売る相手を間違えたな！', '격추! 상대를 잘못 골랐다!', 'Savage, triumphant roar at the enemy.', 'w'),
  ('That one was for my wingman.', '這架，是替我的僚機還的。', '今のは、僚機の分だ。', '방금 건, 내 윙맨 몫이다.', 'Low, cold, controlled anger; grief locked behind the teeth.'),
  ('Good work! Form up, more incoming!', '打得好！整隊，下一批要來了！', 'よくやった！隊形を組め、次が来るぞ！', '잘했다! 대형 갖춰라, 다음이 온다!', 'Strong commanding call, proud of the squad, already on the next fight.', 'w')],
}
CTRL = {
 'lift': ('Rail one is yours. Lifting you up.', '一號軌道歸你，正在送你上去。', '一番レールを使え。上げるぞ。', '일번 레일을 쓰게. 올려 보내지.', 'Focused and brisk.'),
 'ready': ('Doors open, lane is clear. Push the throttle when ready!', '閘門開啟，航道淨空。準備好就推油門！', '扉オープン、進路クリア。準備できたらスロットルを！', '문 개방, 항로 확보. 준비되면 스로틀을 밀어라!', 'Urgent and commanding, building excitement.'),
 'out': ('Good launch! Good hunting!', '順利離艦！祝你狩獵愉快！', '発進成功！健闘を祈る！', '발진 성공! 무운을 빈다!', 'Proud, rousing send-off.'),
 'dock': ('Hook caught. Welcome back.', '攔截成功，歡迎回來。', '着艦確認。おかえり。', '착함 확인. 돌아온 걸 환영하네.', 'Relieved, warm exhale after a tense moment.'),
 'parked': ('Refit under way. Missiles and hull, coming up.', '開始整補，飛彈和船體馬上好。', '整備開始。ミサイルと船体、すぐ終わる。', '정비 시작. 미사일과 선체 금방 끝난다.', 'Hurried, practical.'),
 'drone': ('Hold steady. Loading missiles.', '請保持穩定，正在裝填飛彈。', '姿勢を保て。ミサイル装填中。', '자세 유지. 미사일 장전 중.', 'Tense, controlled, eyes on the clock.'),
}
CAST = [   # 五位僚機的聲線；每艘艦依編號固定一位。0 號（老鳥）是使用者認可的基準，不要改
 'A battle-hardened male fighter pilot in his forties with a rough, gravelly voice',
 'A tough female fighter ace in her mid thirties with a low, strong, steely chest voice',
 'A rowdy, loud-mouthed male fighter ace in his thirties whose medium-high voice has gone slightly raspy from years of shouting',
 'A young ace pilot heroine from an anime, with a sweet, clear, bright and charming girlish voice',
 'A big, powerful male fighter pilot in his forties with a deep, booming baritone voice']
MANNER = ('Combat veteran, trained and disciplined: full chest voice, clipped and decisive, in command of their own fear. Speaks LOW from the chest even when shouting, never shrill or high-pitched. Never pleading, never whimpering, never crying, never cute or youthful. '
          'Intense, raw and realistic, like a Hollywood war film; not like reading.')
# 個別聲線的演出基調（build 64）：2 號灑脫豪放的大嗓門、3 號動漫甜音的果敢軍人（使用者嫌原本兩位過於低沉）
MANNERS = {
 2: 'Hearty, dashing and fearless, laughs at danger, every line thrown out at full volume; a disciplined combat veteran, clipped and decisive. Medium-high pitch, NOT deep. Never pleading, never crying. Intense and realistic, not like reading.',
 3: 'Sweet tone but brave, resolute and razor-sharp: a disciplined soldier giving crisp, decisive military radio calls. Confident and strong, never shrill, never whiny, never pleading, never crying. Expressive anime voice acting.'}
CONTROL = 'A composed female flight controller in her thirties with a clear, authoritative voice, during a fierce battle'

# ───────────── 蟲群任務（build 106，使用者 2026-12-31 提供中文原稿；英日韓的譯名與 12 句台詞也由使用者提供，其餘依同一套譯名補齊） ─────────────
# 陣營：ipc＝存護（築城者、星際和平公司的戰機）；xz＝仙舟（雲騎軍、天舶司的星槎）。句序＝檔名編號，只往後加
# 類別：launch 出擊與每波增援、fight 交戰、hit 中彈、final 陣亡、king 王蟲在場時的交戰句
SWARM = {
 'ipc': {
  'launch': [
   ('Reactor at full output, armor plating locked! Today, we are the first—and the last—wall standing in this sector!', '反應爐全功率輸出，裝甲板鎖死！今天，我們就是這片星域的第一道、也是最後一道高牆！', 'リアクター全開、装甲板ロック！今日、我々はこの宙域における最初にして最後の『壁』となる！', '원자로 최대 출력, 장갑판 고정! 오늘 우리가 이 성역의 첫 번째이자 마지막 방벽이 된다!', 'Powerful rallying speech to the squadron, proud and immovable, voice rising to a shout.', 's'),
   ("Radar's completely red, Swarm numbers off the charts—good, saves us the trouble of aiming. All squadrons, hold the bulwark formation. All for the Amber Lord!", '雷達全紅，蟲群數量無法估算——很好，省得瞄準了。全中隊，維持壁壘陣型，一切獻給琥珀王！', 'レーダーが真っ赤だ、虫の群れの数は計測不能——上等だ、狙う手間が省ける。全中隊、防壁陣形を維持しろ。すべてを——琥珀の王に！', '레이더가 온통 붉은색이야, 곤충 떼의 수는 측정 불가——좋아, 조준할 수고를 덜었군. 전 편대, 방벽 대형을 유지하라. 모든 것을——앰버 로드를 위하여!', 'Dry, fearless gallows humour at first, then a solemn, thunderous battle vow on the last sentence.', ''),
   ("Qlipoth's hammer raised a bulwark for the stars. Our wings will hold this Swarm Disaster from the homes behind us!", '克里珀的巨鎚為星河築起障壁，而我們的機翼，將為身後的家園擋下這場蟲災！', 'クリフォトの鎚は銀河に障壁を築いた。ならば我らの翼は、この蝗害から背後の故郷を守り抜く！', '클리포트의 망치가 은하에 장벽을 세웠다. 우리의 날개는 등 뒤의 고향을 이 곤충 떼 재난으로부터 지켜낸다!', 'Solemn and devout like a knight reciting a creed, swelling with conviction.', 's'),
   ("The Company's death benefit feeds three generations. Boys, keep this Propagation trash outside the perimeter!", '公司給的撫卹金足夠養活三代人了，弟兄們，把這群『繁育』的垃圾擋在防衛圈外！', 'カンパニーの弔慰金なら三代は食っていける。野郎ども、『繁殖』のゴミを防衛圏に入れるな！', '컴퍼니 위로금이면 삼대가 먹고산다. 형제들, 「번식」의 쓰레기들을 방어선 밖에서 막아!', 'Swaggering mercenary, rough laugh in the voice, then a hard barked order.', ''),
  ],
  'fight': [
   ('Main cannons charged! Blast those endless carapaces into stardust! For the Preservation!', '主砲充能完畢，把這些無窮無盡的甲殼轟成星塵！為了存護！', '主砲充填完了、あの無尽蔵の甲殻を星屑に変えてやれ！『存護』のために！', '주포 충전 완료, 저 끝없는 껍질들을 별의 먼지로 만들어버려! 「보존」을 위하여!', 'Loud, explosive battle cry over cannon fire.', ''),
   ("Don't let that True Sting near the mothership! Focus fire and pierce its shell—may the Amber Lord's gaze watch over us!", '別讓那隻真蟄蟲靠近母艦！集中火力打穿牠的甲殼，願琥珀王的目光注視著我們！', 'あの真蟄虫を母艦に近づけるな！火力を集中して外殻を撃ち抜け——琥珀の王の眼差しが我らと共にあらんことを！', '저 완전체 칩충이 모함에 접근하지 못하게 막아! 화력을 집중해 외골격을 꿰뚫어라——앰버 로드의 시선이 우리와 함께하시길!', 'Urgent, shouted tactical orders, then a fervent prayer through gritted teeth.', 's'),
   ('All they do is breed and devour. We stand for order, and for survival. Open fire!', '牠們只會盲目地繁衍與吞噬，而我們代表秩序與存續！開火！', '奴らは闇雲に増え、喰らうだけだ。我らは秩序と存続を背負う。撃て！', '놈들은 맹목적으로 번식하고 집어삼킬 뿐. 우리는 질서와 존속을 짊어진다. 발포!', 'Contemptuous and firm, building to a violent order to fire.', 's'),
   ("Want to get past us? Cross Qlipoth's iron wall first! Overloading engines—ramming speed!", '想過去？先踏過克里珀的鐵壁！過載引擎，撞碎牠！', 'ここを通りたいか？まずはクリフォトの鉄壁を越えてみせろ！エンジン過負荷、体当たりするぞ！', '지나가고 싶나? 클리포트의 철벽부터 넘고 말해라! 엔진 과부하, 전속력으로 충돌한다!', 'Savage taunt, then a furious roar while accelerating into the enemy.', ''),
   ("While the wall stands, civilization won't go dark... Hold the line, brothers!", '只要城牆還在，文明就不會熄滅……弟兄們，撐住！', '城壁がある限り、文明の灯は消えない……お前たち、持ちこたえろ！', '성벽이 서 있는 한 문명은 꺼지지 않는다…… 형제들, 버텨라!', 'Exhausted, low and heartfelt, then a hoarse shout to hold the line.', 's'),
  ],
  'hit': [
   ("Right wing hit, shields below twenty percent... Doesn't matter. As long as this engine burns, the wall still stands!", '右翼受損，護盾值跌破百分之二十……沒關係，只要引擎還在燒，這堵牆就還沒倒！', '右翼損傷、シールド二十パーセント以下……構わん。エンジンが燃えている限り、この壁はまだ倒れちゃいない！', '우익 손상, 보호막 이십 퍼센트 이하…… 상관없어. 엔진이 타오르는 한 이 벽은 아직 무너지지 않았다!', 'Grunt of pain after an impact, clipped damage report, then stubborn, growing defiance.', ''),
  ],
  'final': [
   ('Ammo depleted, ejection system fried... Command, wire my final payout to my family. Let this hull serve as the last cornerstone of the defense line—All for the Amber Lord!', '彈藥耗盡，逃生艙彈射系統損毀……指揮部，幫我把最後一筆款項轉給家人。這具機體，就當作防線的最後一塊基石吧——一切獻給琥珀王！', '弾薬尽きた、脱出ポッドも故障か……司令部、最後の報酬は家族に振り込んでくれ。この機体を防衛線の最後の礎とする——すべてを、琥珀の王に！', '탄약 고갈, 탈출 포드 사출 시스템도 파손됐어…… 지휘부, 마지막 수당은 가족들에게 송금해 줘. 이 기체를 방어선의 마지막 주춧돌로 바치겠다——모든 것을, 앰버 로드를 위하여!', 'Tired, calm acceptance, a warm thought of family, then a magnificent, roaring final vow.', ''),
  ],
 },
 'xz': {
  'launch': [
   ('Hold fast to this oath: we, the Cloud Knights, shall be like clouds covering the sky, protecting the Xianzhou! All fighter starskiffs, launch!', '謹守此誓，吾等雲騎，如雲翳障空，衛蔽仙舟！全艦隊，升空迎敵！', 'この誓いを堅守せん。我ら雲騎、雲の如く空を覆い、仙舟を護らん！全闘艦、発進！', '이 맹세를 굳게 지키리라. 우리 운기군은 구름이 하늘을 가리듯, 선주를 수호하리라! 전 투함, 출격하라!', 'Ceremonial military oath, resonant, dignified and heroic, then a ringing command.', 's'),
   ('Reignbow Arbiter above, today we consecrate our blades and arrows with this Swarm that blots out the sun!', '帝弓司命在上，今日便以這群遮天蔽日的蟲豸，祭我手中鋒鏑！', '帝弓の司命よ、照覧あれ。本日、この天を覆う虫豸どもを我が鋒鏑の贄とせん！', '제궁의 사명이시여, 굽어살피소서. 오늘 하늘을 뒤덮은 저 벌레 떼를 내 화살촉의 제물로 바치리라!', 'Proud wuxia hero, sharp and burning with killing intent.', ''),
   ("The Sky-Faring Commission has cleared our lane. Only battle lies ahead; there is no way back. May the Reignbow's arrow guide our course!", '天舶司已為諸位算清航道，前方唯有死戰，沒有退路。願帝弓的流星，指引我等的航向！', '天舶司が航路を開いた。この先は死戦のみ、退路はない。帝弓の流星よ、我らの針路を導きたまえ！', '천박사가 항로를 열었다. 앞에는 결사전뿐, 물러설 곳은 없다. 제궁의 유성이여, 우리의 항로를 인도하소서!', 'Grave, composed commander, steady and noble, quiet fire in the last sentence.', 's'),
   ("Don't let their numbers shake you! A Cloud Knight's fighter starskiff only ever charges the heart of the enemy!", '別被牠們的數量嚇破了膽！雲騎的鬥艦，從來只向敵陣最深處衝鋒！', '数に怯むな！雲騎の闘艦は、いつだって敵陣の最奥へ突き進む！', '놈들의 수에 겁먹지 마라! 운기군의 투함은 언제나 적진 가장 깊은 곳으로 돌격한다!', 'Rousing, daring shout to the wing, bright with courage.', 's'),
  ],
  'fight': [
   ('Push the starskiff engines to the limit! Pull high-G evasive maneuvers and lure the Swarm away from the delve shields!', '星槎引擎極限推進！拉出高機動規避，把這群蟲子引離洞天護盾！', '星槎のエンジンを限界まで吹かせ！高機動回避で虫の群れを洞天のシールドから引き離せ！', '별뗏목 엔진을 한계까지 가동해! 고기동 회피로 곤충 떼를 동천의 보호막에서 유인해 내라!', 'Fast, strained under heavy G-force, precise and in control.', ''),
   ("So fast... No wonder they say she's touched the sky! Come on, let's see who's quicker: you breeding, or my repeaters tearing you down!", '好快的速度……不愧是能觸碰天空的鬥艦！來吧，看看是你們繁育得快，還是我的連弩炮拆得快！', '速い……さすがは空に触れた闘艦だ！来い、貴様らが増えるのと、我が連弩砲が砕くのと、どちらが速いか！', '빠르군…… 과연 하늘에 닿았다는 투함이야! 와라, 너희가 번식하는 게 빠른지 내 연노포가 부수는 게 빠른지 보자!', 'Exhilarated breathless wonder, then a cocky, laughing challenge.', ''),
  ],
  'king': [
   ("Locked onto the broodmother's weak spot—draw the bow full, loose the arrow, one strike to kill!", '鎖定那頭母蟲的弱點了——猶如挽弓射敵，蓄力滿弦，一擊必殺！', '母虫の弱点を捕捉した——弓を引き絞り、一撃で仕留める！', '어미 벌레의 약점을 포착했다——활시위를 끝까지 당겨, 일격에 꿰뚫는다!', 'Hushed, razor-sharp focus, slowly tightening like a drawn bow, then a sudden explosive shout.', 's'),
  ],
  'hit': [
   ("Port starskiff's on fire, hold formation! 'Like clouds covering the sky' isn't just pretty words. Die if you must, but nail them to this sea of stars!", '左舷星槎起火，陣型別亂！『雲翳障空』不是喊著好聽的，死也要把牠們釘死在星海裡！', '左舷の星槎が炎上、陣形を崩すな！『雲の如く空を覆う』は飾り文句ではない。死んでも奴らを星の海に釘付けにしろ！', '좌현 별뗏목에 불이 붙었다, 대형을 유지해! 「구름이 하늘을 가리듯」은 그냥 멋으로 외는 말이 아니다. 죽어서라도 놈들을 별바다에 못 박아라!', 'Shouting over alarms and flames, fierce and furious, iron discipline.', 's'),
  ],
  'final': [
   ("Core overheating, this starskiff won't make it back... Report to the Helm Master for me: today, I did not bring shame to the Cloud Knights!", '靈樞核心過熱，鬥艦已無法返航……替我向司舵大人覆命，今日之戰，我沒有辱沒雲騎之名！', '霊枢コアがオーバーヒートだ、もう帰還は叶わん……司舵殿に伝えてくれ、今日の戦いで雲騎の名は汚さなかったとな！', '영추 코어 과열, 투함은 더 이상 귀환할 수 없어…… 사타님께 전해다오, 오늘 전투에서 운기군의 이름을 욕보이지 않았다고!', 'Wounded but upright, formal report of a dying soldier, pride swelling through the pain.', ''),
   ('May the Reignbow watch over us... This final arrow, I shoot with my life! Full throttle—impact!', '帝弓保佑……這最後一箭，就用我這條命來射吧！全速撞擊！', '帝弓の御加護を……この最後の一矢、我が命をもって放つ！全速突撃！', '제궁의 가호가 함께하길…… 이 마지막 화살은 내 목숨을 시위 삼아 쏘겠다! 전속력 충돌!', 'Whispered prayer, a breath, then a blazing suicidal war cry.', ''),
   ('To guard the Xianzhou beside you all... I have no regrets. Until the next life. Farewell, Xianzhou.', '能與諸位同袍並肩守衛仙舟，此生無憾。來世再見了，仙舟！', '皆と肩を並べ、仙舟を護れた。悔いはない。来世でまた会おう……さらばだ、仙舟！', '전우들과 나란히 선주를 지켰으니 여한이 없다. 다음 생에 다시 만나자, 선주여!', 'Gentle, tender farewell with a faint smile, deeply moving, unhurried.', 's'),
  ],
 },
}
# ───────────── 鐵墓篇（build 106，使用者 2026-12-31 提供四語全文）：故事、自由、會戰共用 ─────────────
# 標記：m＝要有螺絲星在場、t＝要有鐵墓且已現身（會戰沒有鐵墓）、s＝大艦也能說（其餘只有戰機說）
TOMB = {
 'ipc': {
  'launch': [
   ("Planet Screwllum's logic firewall is up! All squadrons, hug the computational barrier perimeter—nobody crosses the safe zone! Today, we are the iron wall standing before Irontomb!", '螺絲星的邏輯防火牆已展開！全中隊緊貼演算屏障邊界，誰也不准飛出保護圈——今天，我們就是擋在『鐵墓』面前的鋼鐵高牆！', 'スクリュー星の論理ファイアウォールが展開された！全中隊、演算障壁の境界線に張り付け、保護圏から一歩も出るな——今日、我々こそが『鉄墓』の前に立ちはだかる鋼鉄の高壁だ！', '스크루별의 로직 방화벽이 펼쳐졌다! 전 편대, 연산 장벽 경계선에 바짝 붙어, 누구도 보호 구역 밖으로 나가지 마——오늘 우리가 「철묘」 앞을 가로막는 강철의 높은 벽이 된다!', 'Commander shouting over a rising barrier, hard and unyielding, then a proud vow swelling to a shout.', 'mts'),
   ("Radar's hit by electronic suppression, fire-control logic throwing errors—then sever auto-targeting and switch to manual optical tracking! Hold the bulwark formation—all for the Amber Lord!", '雷達遭到電戰壓制，火控邏輯正在報錯——那就切斷自動演算，改用手動目視索敵！全體維持壁壘陣型，一切獻給琥珀王！', 'レーダーが電子戦制圧を受け、火器管制ロジックにエラー発生——ならば自動演算を遮断し、手動の目視索敵へ切り替えろ！全機、防壁陣形を維持しろ——すべてを琥珀の王に！', '레이더가 전자전 제압을 당해 사격 통제 로직에 오류가 발생했다——그렇다면 자동 연산을 차단하고 수동 육안 색적으로 전환하라! 전원 방벽 대형을 유지해——모든 것을 앰버 로드를 위하여!', 'Alarms blaring, clipped and unshaken, contempt for the jamming; then a thunderous battle vow.', ''),
   ("The Antimatter Legion is pouring out of the breaches in Irontomb! Qlipoth's great hammer builds barriers across the stars, and our wings will seal this rift of Destruction shut!", '反物質軍團正從『鐵墓』的裂隙裡湧出來！克里珀的巨鎚為星河築起障壁，而我們的機翼，將死死堵住這道毀滅的缺口！', '反物質レギオンが『鉄墓』の亀裂から溢れ出してくるぞ！クリフォトの巨槌が星河に障壁を築くように、我らの翼でこの『壊滅』の穴を死守して塞ぐのだ！', '반물질군단이 「철묘」의 균열에서 쏟아져 나오고 있다! 클리포트의 거대한 망치가 은하에 장벽을 세우듯, 우리의 날개로 저 「파멸」의 틈새를 기어코 틀어막겠다!', 'Awed for a heartbeat at the sheer number of enemies, then iron resolve, roaring the last words.', 'ts'),
   ('The IPC just authorized the highest wartime hazard payout in galactic history! Brothers, keep these Antimatter Legion and Black Tide spawns outside the perimeter, and make it back alive to collect!', '公司開出了銀河史上最高額的戰時撫卹金，弟兄們，把這群反物質軍團和黑潮造物擋在防衛圈之外，活著回去領錢！', 'カンパニーが銀河史上最高額の戦時手当を出してくれたぞ！野郎ども、あの反物質レギオンと黒潮の造物を防衛圏の外に押し留めて、生きて報酬を受け取りに帰るぞ！', '컴퍼니가 은하 역사상 최고액의 전시 수당을 내걸었다! 형제들이여, 저 반물질군단과 검은 물결 조물들을 방어선 밖으로 막아내고 살아서 돈을 받으러 돌아가자!', 'Swaggering mercenary captain, rough laugh in the voice, then a hearty barked order.', ''),
  ],
  'fight': [
   ('Main cannons charged! Blast these surging Voidrangers into stardust! Never let the Antimatter Legion breach the line! For the Preservation!', '主砲充能完畢，把這些湧上來的虛卒轟成星塵！絕不准讓反物質軍團突破防線！為了存護！', '主砲充填完了、押し寄せるヴォイドレンジャーを星屑に変えてやれ！反物質レギオンに防衛線を突破させるな！『存護』のために！', '주포 충전 완료, 밀려드는 공허의 약탈자들을 별의 먼지로 만들어버려! 반물질군단이 방어선을 돌파하게 두지 마! 「보존」을 위하여!', 'Loud, explosive battle cry over cannon fire.', 's'),
   ("Keep that Trampler away from Planet Screwllum's firewall node! Focus fire and pierce its shell—may the Amber Lord's gaze watch over us!", '別讓那頭踐踏者靠近螺絲星的防火牆節點！集中火力打穿牠的外殼，願琥珀王的目光注視著我們！', 'あの蹂躙者をスクリュー星のファイアウォール結節点に近づけるな！火力を集中して外殻を撃ち抜け——琥珀の王の眼差しが我らと共にあらんことを！', '저 유린자가 스크루별의 방화벽 노드에 접근하지 못하게 막아! 화력을 집중해 외골격을 꿰뚫어라——앰버 로드의 시선이 우리와 함께하시길!', 'Urgent, shouted tactical orders, then a fervent prayer through gritted teeth.', 'ms'),
   ('They only know blind Destruction and spreading viruses, while we stand for order and continuation! Fox all—fire everything!', '牠們只會盲目地毀滅與散播病毒，而我們代表秩序與存續！全彈發射！', '奴らは盲目的に破壊とウイルスを撒き散らすだけだが、我々は秩序と存続を体現する！全弾発射！', '놈들은 맹목적으로 파괴와 바이러스만 퍼뜨리지만, 우리는 질서와 존속을 대표한다! 전탄 발사!', 'Contemptuous and firm, building to a violent order to fire.', 's'),
  ],
  'hit': [
   ("Starboard armor corroded by the Black Tide, shields below twenty percent... No matter—as long as the manual stick is still in my hands, this wall hasn't fallen!", '右翼裝甲被黑潮腐蝕，護盾值跌破百分之二十……沒關係，只要手動操縱桿還在手裡，這堵牆就還沒倒！', '右翼の装甲が黒潮に腐食され、シールド値が二十パーセントを切った……構わん、手動操縦桿がこの手にある限り、この壁はまだ倒れていない！', '우익 장갑이 검은 물결에 부식돼 방어막 수치가 20퍼센트 아래로 떨어졌어…… 상관없다, 수동 조종간이 내 손에 쥐여 있는 한 이 벽은 아직 무너지지 않았어!', 'Grunt of pain after an impact, clipped damage report, then stubborn, growing defiance.', ''),
   ("As long as the defense line holds, the coalition won't break... Hold fast, brothers!", '只要防線還在，聯軍的陣腳就不會亂……弟兄們，撐住！', '防衛線がある限り、連合軍の足並みは乱れない……兄弟たち、持ちこたえろ！', '방어선이 버티고 있는 한 연합군의 전열은 무너지지 않는다…… 형제들이여, 버텨라!', 'Exhausted, low and heartfelt, then a hoarse shout to hold the line.', 's'),
  ],
  'final': [
   ('Ammo depleted, ejection system fried... Command, wire my final payout to my family. Let this hull serve as the last cornerstone of the defense line—All for the Amber Lord!', '彈藥耗盡，逃生艙彈射系統損毀……指揮部，幫我把最後一筆款項轉給家人。這具機體，就當作防線的最後一塊基石吧——一切獻給琥珀王！', '弾薬尽きた、脱出ポッドも故障か……司令部、最後の報酬は家族に振り込んでくれ。この機体を防衛線の最後の礎とする——すべてを、琥珀の王に！', '탄약 고갈, 탈출 포드 사출 시스템도 파손됐어…… 지휘부, 마지막 수당은 가족들에게 송금해 줘. 이 기체를 방어선의 마지막 주춧돌로 바치겠다——모든 것을, 앰버 로드를 위하여!', 'Tired, calm acceptance, a warm thought of family, then a magnificent, roaring final vow.', ''),
   ("The logic virus is seizing engine control... Want to get past? Cross Qlipoth's iron wall first! Overloading the reactor—ramming these Black Tide spawns to pieces!", '邏輯病毒正在奪走引擎控制權……想過去？先踏過克里珀的鐵壁！過載反應爐，撞碎這群黑潮造物！', '論理ウイルスがエンジンの制御権を奪いつつある……ここを通りたいか？まずはクリフォトの鉄壁を越えてみせろ！リアクター過負荷、この黒潮の造物ごと体当たりで砕く！', '로직 바이러스가 엔진 제어권을 빼앗고 있어…… 지나가고 싶나? 클리포트의 철벽부터 넘고 말해라! 원자로 과부하, 저 검은 물결 조물들과 함께 부딪혀 부숴버리겠다!', 'Fighting a machine that no longer obeys, teeth clenched, a savage taunt, then a furious roar while ramming.', ''),
  ],
 },
 'xz': {
  'launch': [
   ("Hold fast to this oath: we, the Cloud Knights, shall be like clouds covering the sky, protecting the Xianzhou! Screwllum's computational barrier is open—all fighter starskiff squadrons, launch and engage!", '謹守此誓，吾等雲騎，如雲翳障空，衛蔽仙舟！螺絲星的演算屏障已開，全鬥艦編隊，升空迎敵！', 'この誓いを堅守せん。我ら雲騎、雲の如く空を覆い、仙舟を護らん！スクリュー星の演算障壁が開かれたぞ、全闘艦編隊、発進して迎え撃て！', '이 맹세를 굳게 지키리라. 우리 운기군은 구름이 하늘을 가리듯, 선주를 수호하리라! 스크루별의 연산 장벽이 열렸다, 전 투함 편대, 출격하여 적을 맞이하라!', 'Ceremonial military oath, resonant, dignified and heroic, then a ringing command.', 'ms'),
   ("Reignbow Arbiter above, mere electronic suppression can never blind a Cloud Knight's eyes! Today, we consecrate our blades and arrows with the broken husks of this Antimatter Legion!", '帝弓司命在上，區區電戰壓制豈能蒙蔽雲騎雙眼！今日便以這群反物質軍團的殘軀，祭我手中鋒鏑！', '帝弓の司命よ、照覧あれ。この程度の電子戦制圧で雲騎の双眸は欺けぬ！本日、この反物質レギオンの残骸を我が鋒鏑の贄とせん！', '제궁의 사명이시여, 굽어살피소서. 한낱 전자전 제압 따위가 어찌 운기의 두 눈을 가리겠는가! 오늘 이 반물질군단의 잔해로 내 화살촉의 제물을 삼으리라!', 'Proud wuxia hero, scornful of the enemy tricks, sharp and burning with killing intent.', 's'),
   ("The Sky-Faring Commission has charted your course—ahead lies only battle to the death, with no retreat. May the Reignbow's streaking meteors guide us to pierce that 'Irontomb'!", '天舶司已為諸位算清航道，前方唯有死戰，沒有退路。願帝弓的流星，指引我等刺穿那尊『鐵墓』！', '天舶司が諸君の航路を算定済みだ、前方に待つは死戦のみ、退路はない。帝弓の流星よ、あの『鉄墓』を撃ち貫く我らの針路を導きたまえ！', '천박사가 이미 그대들의 항로를 계산해 두었다, 전방엔 오직 사투뿐 물러설 길은 없다. 제궁의 유성이여, 저 「철묘」를 꿰뚫을 우리의 뱃길을 인도하소서!', 'Grave, composed commander, steady and noble, quiet fire in the last sentence.', 'ts'),
   ("Don't let the oppressive aura of that headless giant break your nerve! A Cloud Knight's fighter starskiff only ever charges straight into the heart of the enemy host!", '別被那尊無頭巨人的壓迫感嚇破了膽！雲騎的鬥艦，從來只向敵陣最深處衝鋒！', 'あの首無しの巨人の威圧感に臆するな！雲騎の闘艦は、いつの世も敵陣の最深部へ突撃するのみだ！', '저 머리 없는 거인의 위압감에 겁먹지 마라! 운기의 투함은 예로부터 오직 적진의 가장 깊은 곳을 향해 돌격할 뿐이다!', 'Rousing, daring shout to the wing, bright with courage.', 'ts'),
  ],
  'fight': [
   ("Starskiff nexus at maximum thrust! Pull high-G evasive maneuvers and lure this Antimatter Legion away from the coalition flagships' shields!", '星槎靈樞極限推進！拉出高機動規避，把這群反物質軍團引離聯軍主艦的護盾！', '星槎の霊枢を限界まで推進しろ！高機動回避で反物質レギオンを連合軍主力艦のシールドから引き離せ！', '별뗏목 영추를 한계까지 추진하라! 고기동 회피로 반물질군단을 연합군 주력함의 보호막에서 유인해 내라!', 'Fast, strained under heavy G-force, precise and in control.', ''),
   ("Locked onto that Black Tide spawn's core—like drawing a bow against the foe, pull to full draw, one strike to kill!", '鎖定那頭黑潮造物的核心了——猶如挽弓射敵，蓄力滿弦，一擊必殺！', 'あの黒潮の造物の核心を捕捉した——弓を引き絞り敵を射るが如く、満月に引き絞り、一撃で仕留める！', '저 검은 물결 조물의 핵심을 포착했다——활시위를 당겨 적을 쏘듯, 만월로 당겨 일격에 꿰뚫는다!', 'Hushed, razor-sharp focus, slowly tightening like a drawn bow, then a sudden explosive shout.', 's'),
   ("What suffocating miasma of Destruction... Truly worthy of a fighter starskiff that has touched the sky! Come on—let's see if your Black Tide spreads faster than my repeating crossbows can cut it down!", '好濃重的毀滅穢氣……不愧是能觸碰天空的鬥艦！來吧，看看是你們黑潮蔓延得快，還是我的連弩炮斬得快！', 'なんと濃密な『壊滅』の穢れか……さすがは空に触れし闘艦だ！来い、お前たちの黒潮が広がるのが早いか、我が連弩砲が斬り伏せるのが早いか勝負だ！', '지독할 만큼 짙은 파멸의 사악한 기운이군…… 과연 하늘에 닿았던 투함답다! 덤벼라, 너희 검은 물결이 번지는 게 빠른지, 내 연노포가 베어 넘기는 게 빠른지 겨뤄보자!', 'Low disgust at the foul air, then a cocky, laughing challenge.', ''),
  ],
  'hit': [
   ("Port starskiff's on fire—hold the formation! 'Like clouds covering the sky' isn't just an empty chant; even in death, we'll nail the Antimatter Legion onto Irontomb's shell!", '左舷星槎起火，陣型別亂！『雲翳障空』不是喊著好聽的，死也要把反物質軍團釘死在『鐵墓』外殼上！', '左舷の星槎が炎上している、陣形を乱すな！『雲の如く空を覆う』は伊達ではない、死してなお反物質レギオンを『鉄墓』の外殻に縫い留めてやる！', "좌현 별뗏목에 불이 붙었다, 진형을 흐트러뜨리지 마라! '구름이 하늘을 가린다'는 말은 헛된 구호가 아니다, 죽어서라도 반물질군단을 「철묘」의 외골격에 못 박아버리겠다!", 'Shouting over alarms and flames, fierce and furious, iron discipline.', 'ts'),
  ],
  'final': [
   ("Nexus core overheating, this fighter starskiff won't make it back... Report to the Helm Master for me: in today's battle, I did not bring shame to the Cloud Knights!", '靈樞核心過熱，鬥艦已無法返航……替我向司舵大人覆命，今日之戰，我沒有辱沒雲騎之名！', '霊枢コアがオーバーヒートだ、もう闘艦は帰還できん……司舵殿に伝えてくれ、今日の戦いで雲騎の名は汚さなかったとな！', '영추 코어 과열, 투함은 더 이상 귀환할 수 없어…… 사타님께 전해다오, 오늘 전투에서 운기군의 이름을 욕보이지 않았다고!', 'Wounded but upright, formal report of a dying soldier, pride swelling through the pain.', ''),
   ("May the Reignbow bless us... This final arrow, I shoot with my life! Dive straight for Irontomb's core and buy time for our comrades inside!", '帝弓保佑……這最後一箭，就用我這條命來射吧！直撲『鐵墓』核心，為內部同袍爭取時間！', '帝弓の御加護を……この最後の一矢、我が命をもって放つ！『鉄墓』の核心へ直進し、内部の同胞に時間を稼ぐのだ！', '제궁의 가호가 함께하길…… 이 마지막 화살은 내 목숨을 시위 삼아 쏘겠다! 「철묘」의 핵심으로 곧장 돌진해 내부 전우들에게 시간을 벌어주리라!', 'Whispered prayer, a breath, then a blazing suicidal war cry.', 't'),
   ('To fight alongside you all and slay a Lord Ravager across the sea of stars—I have no regrets in this life. Until the next life, Xianzhou!', '能與諸位同袍並肩在星海斬滅大君，此生無憾。來世再見了，仙舟！', '同胞諸君と肩を並べ、星海にて絶滅大君を斬り伏せられるならこの生涯に悔いなし。来世でまた会おう、仙舟よ！', '전우들과 어깨를 나란히 하고 별의 바다에서 절멸 대군을 베어 넘길 수 있다면 이 생에 여한은 없다. 다음 생에 다시 만나자, 선주여!', 'Gentle, tender farewell with a faint smile, deeply moving, unhurried.', 'ts'),
  ],
 },
}
# 合成器唸不準的漢字改給假名（畫面仍顯示漢字）
JA_SAY = {'誓い': 'ちかい', '堅守': 'けんしゅ', '護らん': 'まもらん', '護れた': 'まもれた', '照覧': 'しょうらん', '退路': 'たいろ', '最奥': 'さいおう', '怯むな': 'ひるむな', '空を覆': 'そらをおお', '主砲': 'しゅほう', '御加護': 'ごかご', '死戦': 'しせん', '臆する': 'おくする', '鉄墓': 'てつぼ', '蹂躙者': 'じゅうりんしゃ', '造物': 'ぞうぶつ', '巨槌': 'きょつい', '絶滅大君': 'ぜつめつたいくん', '高壁': 'こうへき', '双眸': 'そうぼう', '索敵': 'さくてき', '同胞': 'どうほう', '星河': 'せいが', '結節点': 'けっせつてん', '鋼鉄': 'こうてつ', '穢れ': 'けがれ', '虫豸': 'ちゅうち', '鋒鏑': 'ほうてき', '真蟄虫': 'しんちつちゅう', '星槎': 'せいさ', '仙舟': 'せんしゅう', '雲騎': 'うんき', '司舵殿': 'しだどの', '霊枢': 'れいすう', '帝弓': 'ていきゅう', '洞天': 'どうてん', '闘艦': 'とうかん', '天舶司': 'てんぱくし', '連弩砲': 'れんどほう', '存護': 'そんご', '贄': 'にえ', '蝗害': 'こうがい', '一矢': 'いっし', '母虫': 'ははむし', '貴様ら': 'きさまら', '礎': 'いしずえ', '鎚': 'つち'}
# 各語言的演出基調（使用者 2026-12-31 指定）
SWARM_TONE = {
 'en': 'Hard sci-fi military cockpit delivery: concise, clipped, cool and decisive.',
 'ja': 'Epic and tragic Japanese drama delivery: solemn, archaic warrior dignity.',
 'ko': 'Highly dramatic Korean delivery: solemn archaic vows contrasted with raw, heartfelt last requests.', 'zh': ''}
SWARM_CAST = {   # 各陣營兩位專屬聲線：0 男、1 女（依艦的編號固定一位）
 'ipc': ['A burly male fighter pilot in his forties with a deep, gravelly, powerful voice, a wall-builder and soldier of the Preservation',
         'A tough female squadron leader in her late thirties with a low, strong, husky voice, a veteran armoured-fighter pilot'],
 'xz': ['A noble, resolute male officer of an ancient Chinese knightly order in his early thirties, with a clear, resonant, heroic voice, like the lead of a wuxia drama',
        'A valiant female ace pilot of an ancient Chinese knightly order in her late twenties, with a clear, firm, graceful and spirited mature voice, like the heroine of a wuxia drama']}
