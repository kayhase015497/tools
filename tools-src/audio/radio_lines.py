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
