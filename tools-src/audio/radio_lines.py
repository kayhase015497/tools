"""僚機無線電的台詞與演出指示（build 63 重寫：軍人的決斷）。畫面文字、語音、演出三者同一份來源；build_radio.py 會據此產生 sw-radio-lines.js。
每句：(英, 中, 日, 韓, 情緒指示)。句序＝檔名編號，只往後加。
原則：情緒的強度不減，但人是「扛著」的——中彈先報狀況與打算，陣亡前還在下令；不哀求、不啜泣。
五位聲線共用同一句，日文避免只適合單一性別的自稱（俺／私）。"""
F = 'then the voice breaks into one long, raw, chest-deep roar held for several seconds. '
LINES = {
 'lock': [
  ("Tally one bandit. He's mine.", '目視敵機，這架交給我。', '敵機視認。こちらで仕留める。', '적기 육안 확인. 내가 맡는다.', 'Cool, sharp and certain; a hunter who has done this a hundred times.'),
  ('Good lock. Engaging!', '鎖定完成，開始攻擊！', 'ロック完了、交戦する！', '락온 완료, 교전한다!', 'Crisp, clipped report, then a hard, aggressive commit.'),
  ('Steady… steady… got you.', '穩住……穩住……抓到你了。', '落ち着け……そのまま……捉えた。', '침착하게…… 그대로…… 잡았다.', 'Low and controlled, slow breathing, icy focus; the last words land with quiet menace.'),
  ('Fox two! Missile away!', '飛彈發射！看你往哪跑！', 'フォックスツー！ミサイル発射！', '폭스 투! 미사일 발사!', 'Loud, explosive, full-chested battle call.'),
  ("Two bandits, twelve o'clock. I'll take the leader.", '十二點鐘方向，敵機兩架，我打長機。', '十二時方向、敵機二。長機をやる。', '열두 시 방향, 적기 둘. 선두를 친다.', 'Fast, precise tactical call, all business, decision already made.')],
 'pursue': [
  ("I'm on his six. Not letting go.", '咬住他六點鐘了，甩不掉我的。', '背後を取った。逃がさない。', '놈의 여섯 시를 잡았다. 안 놓친다.', 'Growling through clenched teeth under heavy G-force, relentless.'),
  ("Cut him off! I'll drive him to you!", '你去攔截！我把他趕過去！', '前を塞げ！そっちへ追い込む！', '앞을 막아! 그쪽으로 몰아넣겠다!', 'Barking orders to a wingman, loud, quick, fully in command.'),
  ('Breaking left! Stay on my wing!', '左轉！跟緊我！', '左ブレイク！離れるな！', '좌로 브레이크! 바짝 붙어!', 'Hard shouted order, strained by a crushing turn but rock solid.'),
  ('Closing. Eight hundred… five hundred… guns!', '接近中，八百……五百……開火！', '接近、八百……五百……撃て！', '접근 중, 팔백…… 오백…… 사격!', 'Tight, disciplined countdown, tension rising, then a violent barked order to fire.'),
  ('Full burner! Nobody gets past us!', '加力全開！一架都別放過去！', 'アフターバーナー全開！一機も通すな！', '애프터버너 전개! 한 놈도 통과시키지 마!', 'Rallying roar to the whole squadron, fierce and proud.')],
 'hit': [
  ("I'm hit! Still flying! Staying in the fight!", '我中彈了！還能飛！繼續作戰！', '被弾！まだ飛べる！戦闘を続ける！', '피격! 아직 날 수 있다! 계속 싸운다!', 'Shouted right after a violent impact, grunt of pain, then instantly hard and stubborn.'),
  ('Shields down! Breaking off, cover me!', '護盾失效！我要脫離，掩護我！', 'シールド消失！離脱する、援護しろ！', '보호막이 나갔다! 빠진다, 뒤를 맡아!', 'Urgent, loud, commanding; an order, not a plea.'),
  ("Hull breach! I've got it, keep hitting them!", '艙體破裂！我來處理，你們繼續打！', '船体に穴！こっちで塞ぐ、攻撃を続けろ！', '선체 파손! 내가 막는다, 공격 계속해!', 'Gritting teeth over alarms and rushing air, angry and in control.'),
  ("Four on my tail! I'll drag them into your guns!", '四架咬住我！我把他們引進你們的火網！', '四機に食いつかれた！そっちの火線へ誘い込む！', '네 대가 붙었다! 너희 화망으로 끌고 가겠다!', 'High pressure, quick thinking, fierce resolve, shouting under G-force.'),
  ("Left wing's gone! I can still shoot!", '左翼斷了！武器還能用！', '左翼をやられた！まだ撃てる！', '왼쪽 날개를 잃었다! 아직 쏠 수 있다!', 'A hard grunt of pain, then furious defiance.'),
  ("Cockpit's on fire! Don't wait for me, go!", '座艙起火！別等我，往前衝！', 'コックピット火災！構うな、行け！', '조종석 화재! 기다리지 말고 가!', 'Coughing on smoke, voice rough, but giving a clear, forceful order.'),
  ("Is that all you've got?! Come on!", '就這點本事？！再來啊！', 'その程度か？！かかってこい！', '그 정도냐?! 덤벼라!', 'Battered and furious, roaring a challenge at the enemy.')],
 'final': [
  ("I'm going down. The line is yours now… hold it!", '我要墜毀了。防線交給你們了……守住！', '墜ちる。戦線は任せた……守り抜け！', '추락한다. 전선은 맡긴다…… 지켜내라!', 'Mortally wounded but unbroken; heavy breath, steady voice, the last words a fierce command.'),
  ("Can't save her. It's been an honor, all of you.", '救不回來了。能與各位並肩作戰，是我的榮幸。', 'もう機体は戻らない。共に戦えて、光栄だった。', '기체는 틀렸다. 함께 싸워서 영광이었다.', 'Quiet, dignified farewell of a soldier at peace with it; low, warm, weighty, no tears.'),
  ("Mayday! I've lost control! All units, stay clear! Aaaaaagh!!", '求救！失去控制！各機閃開！啊啊啊啊啊——！！', 'メーデー！制御不能！各機、離れろ！うおおおおお——！！', '메이데이! 제어 불능! 각 기, 비켜라! 으아아아아악——!!', 'Fighting a spinning aircraft with all their strength, shouting warnings to protect the others; ' + F),
  ('Engines are dead. Go on without me. That is an order.', '引擎沒了。你們繼續打……這是命令。', 'エンジン停止。構わず行け……これは命令だ。', '엔진 정지. 나는 두고 가라…… 명령이다.', 'Grim, low, absolutely firm; a commander closing the discussion.'),
  ('Tell my wingman… I kept my word.', '告訴我的僚機……我說到做到。', '僚機に伝えろ……約束は、果たしたと。', '내 윙맨에게 전해…… 약속은 지켰다고.', 'Badly wounded, short of breath, a trace of a proud smile, solid to the last word.'),
  ("Ejection's jammed. Fine… I'll take a few of you with me!", '彈射失效。好……那我就多帶幾個走！', '脱出装置、故障。いいだろう……何機か道連れにしてやる！', '사출 불능. 좋다…… 몇 놈 더 데려가 주마!', 'Cold realisation, a short dark laugh, then rising into a savage battle shout.'),
  ("Don't break formation! Don't look back! Go!", '不准散開！別回頭！衝過去！', '隊形を崩すな！振り返るな！行け！', '대형을 유지해! 돌아보지 마! 가!', 'Roaring final orders to the squadron over explosions, voice hoarse, iron will.'),
  ("I'm burning… keep firing… keep firing! Aaaaaagh!!", '我燒起來了……繼續打……繼續打！啊啊啊啊啊——！！', '火が回った……撃ち続けろ……撃ち続けろ！ぐああああああ——！！', '불이 붙었다…… 계속 쏴…… 계속 쏴! 크아아아아악——!!', 'Enduring terrible pain through clenched teeth, still commanding; ' + F),
  ("If I'm going, you're coming with me! Raaaaaaaagh!!", '要死，就一起死吧！喝啊啊啊啊啊啊——！！', '死ぬなら、お前も道連れだ！うおおおおおおおお——！！', '죽을 거면 너도 같이 간다! 으아아아아아아——!!', 'Ramming charge, wild fury and defiance; then a long, roaring battle cry held for several seconds. ')],
 'kill': [
  ('Splash one. Next.', '確認擊落。下一個。', '一機、落とした。次だ。', '한 대 격추. 다음.', 'Flat, cool, professional; almost casual.'),
  ('Good kill! Good kill!', '命中！確認擊毀！', '当たった！仕留めたぞ！', '명중! 격파 확인!', 'Loud, punchy confirmation, fierce satisfaction.'),
  ("That's five. Drinks are on you.", '第五架了，今晚你請客。', 'これで五機目。今夜はおごりだぞ。', '다섯 대째다. 오늘 술은 네가 사.', 'Dry gallows humour between veterans, relaxed swagger, slight smirk.'),
  ('Scratch one! You picked the wrong fight!', '擊落！你們惹錯人了！', '撃墜！喧嘩を売る相手を間違えたな！', '격추! 상대를 잘못 골랐다!', 'Savage, triumphant roar at the enemy.'),
  ('That one was for my wingman.', '這架，是替我的僚機還的。', '今のは、僚機の分だ。', '방금 건, 내 윙맨 몫이다.', 'Low, cold, controlled anger; grief locked behind the teeth.'),
  ('Good work! Form up, more incoming!', '打得好！整隊，下一批要來了！', 'よくやった！隊形を組め、次が来るぞ！', '잘했다! 대형 갖춰라, 다음이 온다!', 'Strong commanding call, proud of the squad, already on the next fight.')],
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

# ───────────── 蟲群任務（build 106，使用者 2026-12-31 提供中文原稿；英日韓為翻譯，專有名詞用官方譯名） ─────────────
# 陣營：ipc＝存護（築城者、星際和平公司的戰機）；xz＝仙舟（雲騎軍、天舶司的星槎）。句序＝檔名編號，只往後加
# 類別：launch 出擊與每波增援、fight 交戰、hit 中彈、final 陣亡、king 王蟲在場時的交戰句
SWARM = {
 'ipc': {
  'launch': [
   ('Reactors to full, armour locked! Today we are the first wall of this star system — and the last!', '反應爐全功率輸出，裝甲板鎖死！今天，我們就是這片星域的第一道、也是最後一道高牆！', '反応炉、最大出力！装甲固定！今日の我々は、この星域の最初にして最後の壁だ！', '반응로 전출력, 장갑 고정! 오늘 우리가 이 성역의 첫 번째이자 마지막 장벽이다!', 'Powerful rallying speech to the squadron, proud and immovable, voice rising to a shout.'),
   ("Radar's solid red. Too many to count. Good — saves us aiming. All wings, hold the bulwark. All for the Amber Lord!", '雷達全紅，蟲群數量無法估算——很好，省得瞄準了。全中隊，維持壁壘陣型，一切獻給琥珀王！', 'レーダーは真っ赤、数は計測不能——上等だ、狙う手間が省ける。全中隊、防壁陣形を維持！すべては琥珀の王のために！', '레이더가 온통 붉다, 수를 셀 수 없군. 좋아, 조준할 필요도 없겠어. 전 중대, 방벽 대형 유지! 모든 것은 호박의 왕을 위하여!', 'Dry, fearless gallows humour at first, then a solemn, thunderous battle vow on the last sentence.'),
   ("Qlipoth's hammer raised a barrier for the stars. Our wings will hold this swarm from the homes behind us!", '克里珀的巨鎚為星河築起障壁，而我們的機翼，將為身後的家園擋下這場蟲災！', 'クリフォトの鎚は銀河に障壁を築いた。ならば我らの翼は、背後の故郷をこの蝗害から守り抜く！', '클리포트의 망치가 은하에 장벽을 세웠다. 우리의 날개는 등 뒤의 고향을 이 충해로부터 지켜낸다!', 'Solemn and devout like a knight reciting a creed, swelling with conviction.'),
   ("The Company's death benefit will feed three generations. Boys, keep this Propagation trash outside the perimeter!", '公司給的撫卹金足夠養活三代人了，弟兄們，把這群『繁育』的垃圾擋在防衛圈外！', 'カンパニーの弔慰金なら三代は食っていける。野郎ども、「繁殖」のゴミを防衛圏に入れるな！', '컴퍼니 위로금이면 삼대가 먹고산다. 형제들, 「번식」의 쓰레기들을 방어선 밖에서 막아라!', 'Swaggering mercenary, rough laugh in the voice, then a hard barked order.')],
  'fight': [
   ('Main gun charged! Blast those endless shells to stardust! For the Preservation!', '主砲充能完畢，把這些無窮無盡的甲殼轟成星塵！為了存護！', '主砲、充填完了！この無尽の甲殻を星屑に変えてやれ！「存護」のために！', '주포 충전 완료! 저 끝없는 갑각을 별먼지로 만들어라! 「보존」을 위하여!', 'Loud, explosive battle cry over cannon fire.'),
   ("Keep that True Sting off the carrier! Focus fire, crack its shell! May the Amber Lord's gaze be on us!", '別讓那隻真蟄蟲靠近母艦！集中火力打穿牠的甲殼，願琥珀王的目光注視著我們！', 'あの真蟄虫を母艦に近づけるな！火力を集中、殻をぶち抜け！琥珀の王よ、我らを見守りたまえ！', '저 칩충을 모함에 접근시키지 마! 화력 집중, 갑각을 뚫어라! 호박의 왕이시여, 우리를 지켜보소서!', 'Urgent, shouted tactical orders, then a fervent prayer through gritted teeth.'),
   ('All they know is to breed and devour. We stand for order, and for survival! Open fire!', '牠們只會盲目地繁衍與吞噬，而我們代表秩序與存續！開火！', '奴らは闇雲に増え、喰らうだけ。我らは秩序と存続を背負う！撃て！', '놈들은 맹목적으로 번식하고 삼킬 뿐. 우리는 질서와 존속을 짊어진다! 발포!', 'Contemptuous and firm, building to a violent order to fire.'),
   ('You want through? Climb the iron wall of Qlipoth first! Overload the engines — smash it!', '想過去？先踏過克里珀的鐵壁！過載引擎，撞碎牠！', '通りたいか？ならクリフォトの鉄壁を越えてみせろ！エンジン過負荷、叩き潰せ！', '지나가고 싶나? 클리포트의 철벽부터 넘어 봐라! 엔진 과부하, 박살 내 버려!', 'Savage taunt, then a furious roar while accelerating into the enemy.'),
   ('While the wall stands, civilisation will not go dark. Hold on, brothers!', '只要城牆還在，文明就不會熄滅……弟兄們，撐住！', '城壁がある限り、文明の灯は消えない……みんな、持ちこたえろ！', '성벽이 서 있는 한 문명은 꺼지지 않는다…… 형제들, 버텨라!', 'Exhausted, low and heartfelt, then a hoarse shout to hold the line.')],
  'hit': [
   ('Right wing damaged, shields under twenty percent… Doesn\'t matter. While the engine burns, this wall still stands!', '右翼受損，護盾值跌破百分之二十……沒關係，只要引擎還在燒，這堵牆就還沒倒！', '右翼損傷、シールド二十パーセント以下……構わん。エンジンが燃えている限り、この壁は倒れない！', '우익 손상, 보호막 이십 퍼센트 이하…… 상관없다. 엔진이 타오르는 한 이 벽은 무너지지 않는다!', 'Grunt of pain after an impact, clipped damage report, then stubborn, growing defiance.')],
  'final': [
   ("Out of ammo. Ejection's gone. Command, send my last pay home… Let this machine be the wall's final cornerstone. All for the Amber Lord!", '彈藥耗盡，逃生艙彈射系統損毀……指揮部，幫我把最後一筆款項轉給家人。這具機體，就當作防線的最後一塊基石吧——一切獻給琥珀王！', '弾切れ、脱出装置も故障……司令部、最後の給料は家族に頼む。この機体を、防衛線の最後の礎にしてくれ——すべては琥珀の王のために！', '탄약 소진, 사출 장치 파손…… 본부, 마지막 급여는 가족에게 부탁한다. 이 기체를 방어선의 마지막 초석으로 삼아라. 모든 것은 호박의 왕을 위하여!', 'Tired, calm acceptance, a warm thought of family, then a magnificent, roaring final vow.')]},
 'xz': {
  'launch': [
   ('Hold to this oath: we, the Cloud Knights, shall veil the sky like clouds, and shield the Xianzhou! All ships, rise and meet them!', '謹守此誓，吾等雲騎，如雲翳障空，衛蔽仙舟！全艦隊，升空迎敵！', 'この誓いを守らん。我ら雲騎、空を覆う雲のごとく、仙舟を守護せん！全艦隊、発進、迎え撃て！', '이 맹세를 지키노라. 우리 운기군은 하늘을 덮는 구름처럼 선주를 수호하리라! 전 함대, 출격하라!', 'Ceremonial military oath, resonant, dignified and heroic, then a ringing command.'),
   ('By the Reignbow Arbiter! These vermin blot out the sky — today they are the offering to my arrow!', '帝弓司命在上，今日便以這群遮天蔽日的蟲豸，祭我手中鋒鏑！', '帝弓の司命よ、照覧あれ！天を覆うこの虫けらどもを、我が鋒鏑の贄としよう！', '제궁의 사명이시여, 굽어살피소서! 하늘을 뒤덮은 이 벌레들을 오늘 내 화살의 제물로 바치리라!', 'Proud wuxia hero, sharp and burning with killing intent.'),
   ("The Sky-Faring Commission has cleared our lane. Ahead lies battle, and no way back. May the Reignbow's arrow guide our course!", '天舶司已為諸位算清航道，前方唯有死戰，沒有退路。願帝弓的流星，指引我等的航向！', '天舶司が航路を開いた。この先は死戦のみ、退路はない。帝弓の流星よ、我らの針路を導きたまえ！', '천박사가 항로를 열었다. 앞에는 결사전뿐, 물러설 곳은 없다. 제궁의 유성이여, 우리의 항로를 인도하소서!', 'Grave, composed commander, steady and noble, quiet fire in the last sentence.'),
   ("Don't let their numbers rattle you! A Cloud Knight's starfighter only ever charges the heart of the enemy!", '別被牠們的數量嚇破了膽！雲騎的鬥艦，從來只向敵陣最深處衝鋒！', '数に怯むな！雲騎の闘艦は、いつだって敵陣の最奥へ突き進む！', '놈들의 수에 겁먹지 마라! 운기군의 투함은 언제나 적진 가장 깊은 곳으로 돌격한다!', 'Rousing, daring shout to the wing, bright with courage.')],
  'fight': [
   ('Starskiff engines to the limit! Hard evasive — draw these bugs away from the dome shields!', '星槎引擎極限推進！拉出高機動規避，把這群蟲子引離洞天護盾！', '星槎、機関全開！高機動で回避、虫どもを洞天の障壁から引き離せ！', '성차 엔진 한계 출력! 고기동 회피, 저 벌레들을 동천 보호막에서 떼어 내라!', 'Fast, strained under heavy G-force, precise and in control.'),
   ("So fast… No wonder they say she can touch the sky! Come on — let's see if you breed faster than my repeaters tear you down!", '好快的速度……不愧是能觸碰天空的鬥艦！來吧，看看是你們繁育得快，還是我的連弩炮拆得快！', '速い……さすが空に触れた闘艦だ！来い、お前たちが増えるのと、我が連弩砲が砕くのと、どちらが速いか！', '빠르군…… 과연 하늘에 닿았다는 투함이야! 와라, 너희가 번식하는 게 빠른지 내 연노포가 부수는 게 빠른지 보자!', 'Exhilarated breathless wonder, then a cocky, laughing challenge.')],
  'king': [
   ("Weak point locked on that swarm mother. Like drawing a bow — to full draw — one shot, one kill!", '鎖定那頭母蟲的弱點了——猶如挽弓射敵，蓄力滿弦，一擊必殺！', 'あの母蟲の弱点を捉えた——弓を引くがごとく、満月まで引き絞り……一撃必殺！', '저 모충의 약점을 포착했다. 활을 당기듯, 힘껏 당겨서…… 일격필살!', 'Hushed, razor-sharp focus, slowly tightening like a drawn bow, then a sudden explosive shout.')],
  'hit': [
   ("Port-side skiff's on fire, hold formation! 'Veil the sky like clouds' isn't just pretty words — die if you must, but nail them to this sea of stars!", '左舷星槎起火，陣型別亂！『雲翳障空』不是喊著好聽的，死也要把牠們釘死在星海裡！', '左舷の星槎が炎上、陣形を崩すな！「雲のごとく空を覆う」は飾りじゃない、死んでも奴らを星の海に釘付けにしろ！', '좌현 성차에 불이 붙었다, 대형을 유지해! 「구름처럼 하늘을 덮는다」는 말은 장식이 아니다. 죽어서라도 놈들을 별바다에 못 박아라!', 'Shouting over alarms and flames, fierce and furious, iron discipline.')],
  'final': [
   ('Core overheating. She will not make it home… Tell the Helm Master: today, I did not shame the name of the Cloud Knights!', '靈樞核心過熱，鬥艦已無法返航……替我向司舵大人覆命，今日之戰，我沒有辱沒雲騎之名！', '霊枢の炉心が過熱、この艦はもう帰れない……司舵様にお伝えを。今日の戦い、雲騎の名に恥じぬものだったと！', '핵심부 과열, 이 투함은 돌아갈 수 없다…… 사타께 전해 다오. 오늘의 싸움, 운기군의 이름을 더럽히지 않았노라고!', 'Wounded but upright, formal report of a dying soldier, pride swelling through the pain.'),
   ('Reignbow, guard them… This last arrow — I shall loose it with my life! Full speed — ram!', '帝弓保佑……這最後一箭，就用我這條命來射吧！全速撞擊！', '帝弓の加護を……この最後の一矢、我が命で放とう！全速、突撃！', '제궁이여, 굽어살피소서…… 이 마지막 화살은 내 목숨으로 쏘겠다! 전속력으로 돌격!', 'Whispered prayer, a breath, then a blazing suicidal war cry.'),
   ('To guard the Xianzhou beside you all… I have no regrets. Until the next life. Farewell.', '能與諸位同袍並肩守衛仙舟，此生無憾。來世再見了，仙舟！', '皆と肩を並べ仙舟を守れた、悔いはない。また来世で会おう……さらばだ、仙舟！', '전우들과 나란히 선주를 지켰으니 여한이 없다. 다음 생에 다시 만나자, 선주여!', 'Gentle, tender farewell with a faint smile, deeply moving, unhurried.')]},
}
SWARM_CAST = {   # 各陣營兩位專屬聲線：0 男、1 女（依艦的編號固定一位）
 'ipc': ['A burly male fighter pilot in his forties with a deep, gravelly, powerful voice, a wall-builder and soldier of the Preservation',
         'A tough female squadron leader in her late thirties with a low, strong, husky voice, a veteran armoured-fighter pilot'],
 'xz': ['A noble, resolute male officer of an ancient Chinese knightly order in his early thirties, with a clear, resonant, heroic voice, like the lead of a wuxia drama',
        'A valiant female ace pilot of an ancient Chinese knightly order in her late twenties, with a clear, firm, graceful and spirited mature voice, like the heroine of a wuxia drama']}
