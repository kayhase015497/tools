"""僚機無線電的台詞與演出指示（build 55）。畫面文字、語音、演出三者同一份來源；build_radio.py 會據此產生 sw-radio-lines.js。
每句：(英, 中, 日, 韓, 情緒指示)。句序＝檔名編號，不要更動順序，只往後加。"""
F = 'then the line ends in one long, raw, throat-tearing scream that keeps going for several seconds, rising in pitch. '
LINES = {
 'lock': [
  ('Tally ho — target locked!', '發現目標，已鎖定！', 'ターゲット発見、ロックした！', '표적 발견, 락온 완료!', 'Sharp, adrenaline-charged shout of discovery, fast and hungry for the fight.'),
  ('Radar lock — engaging!', '雷達鎖定，開始攻擊！', 'レーダーロック、交戦開始！', '레이더 락온, 교전 개시!', 'Aggressive, clipped battle shout, teeth clenched, charging in.'),
  ("I've got him in my sights…", '他在我的準星裡了……', '照準に捉えた……', '조준경에 잡았다……', 'Low, tense, predatory near-whisper, holding breath, barely contained excitement.'),
  ('Locked on — fox two! Fox two!', '鎖定完成——飛彈發射！', 'ロックオン——フォックスツー！', '락온 완료——폭스 투!', 'Builds from tense to an explosive full-voiced shout as the missile is fired.')],
 'pursue': [
  ("On his tail — I'm pushing in!", '咬住他的尾巴了，衝上去！', '後ろに食らいついた、突っ込む！', '꼬리를 물었다, 밀어붙인다!', 'Straining against heavy G-force, grunting through clenched teeth, fierce and relentless.'),
  ("Don't let him get away! After him!", '別讓他跑了！快追！', '逃がすな！追え！', '놓치지 마! 쫓아!', 'Yelling urgent orders to the squadron, voice hoarse, frantic pace.'),
  ('Breaking left — stay on that bandit!', '左轉！緊咬那架敵機！', '左旋回！あの敵機を離すな！', '좌선회! 저 적기를 놓치지 마!', 'Grunting under crushing G-force during a hard turn, shouting with effort.'),
  ('Closing in… almost… almost in range!', '正在逼近……快了……快進射程了！', '接近中……もう少し……射程に入る！', '접근 중…… 조금만 더…… 사거리에 들어간다!', 'Breath held, tension mounting word by word, ending in an excited burst.')],
 'hit': [
  ("I'm hit! I'm hit! Systems failing!", '我中彈了！我中彈了！系統失靈！', '被弾した！被弾した！システム異常！', '맞았다! 맞았어! 시스템 이상!', 'Panicked shout right after a violent impact, gasping, voice cracking.'),
  ('Taking fire! Shields are down!', '遭到攻擊！護盾沒了！', '攻撃を受けてる！シールドが消えた！', '공격받고 있다! 보호막이 나갔어!', 'Yelling over explosions, alarmed and breathless, almost screaming the last words.'),
  ('Hull breach! I need cover, now!', '艙體破了！快來掩護我！', '船体が裂けた！援護を！早く！', '선체가 뚫렸다! 엄호해 줘, 빨리!', 'Desperate, furious demand for help, shouting at full volume.'),
  ("They're all over me — somebody help me!", '他們全咬上我了——誰來救救我！', '囲まれた——誰か、誰か助けてくれ！', '놈들한테 포위됐다——누가 좀 살려줘!', 'Terrified, hyperventilating, begging, voice breaking into a near-sob scream.'),
  ('Aaagh! My wing — they got my wing!', '呃啊！機翼——我的機翼被打斷了！', 'ぐあっ！翼が——翼をやられた！', '크아악! 날개가——날개를 맞았어!', 'Starts with a sharp scream of pain, then shocked, agonised shouting.'),
  ("Cockpit's on fire! I can't see a thing!", '座艙起火了！我什麼都看不見！', 'コックピットが燃えてる！何も見えない！', '조종석에 불이 붙었어! 아무것도 안 보여!', 'Choking and coughing on smoke, blind panic, shouting in terror.')],
 'final': [
  ("I'm going down… tell them… we held the line!", '我要墜毀了……告訴他們……我們守住了防線！', '墜ちる……伝えてくれ……戦線は、守り抜いたと！', '추락한다…… 전해줘…… 우리가 전선을 지켰다고!', 'Dying pilot, gasping in pain, fighting back tears, then a broken, defiant shout of pride at the end.'),
  ("Can't hold it… it's been… an honor.", '撐不住了……能跟你們並肩作戰……是我的榮幸。', 'もう持たない……共に戦えて……光栄だった。', '더는 못 버텨…… 함께 싸워서…… 영광이었다.', 'Weak, trembling, sobbing quietly, struggling for every breath, a heartbreaking last goodbye.'),
  ("Mayday! Mayday! I've lost control! Aaaaaaaagh!!", '求救！求救！我失去控制了！啊啊啊啊啊啊——！！', 'メーデー！メーデー！制御不能！うわああああああ——！！', '메이데이! 메이데이! 제어 불능! 으아아아아아악——!!', 'Sheer mortal terror, hyperventilating, frantic; ' + F),
  ('Engines are gone… so long, everyone.', '引擎沒了……各位……再見了。', 'エンジンが死んだ……みんな……さらばだ。', '엔진이 죽었다…… 모두…… 잘 있어.', 'Shaky exhale, resigned, voice cracking with grief, choking back sobs, almost whispering the farewell.'),
  ('Tell my wingmate… I kept… my promise…', '告訴我的僚機……我守住了……約定……', '僚機に伝えてくれ……約束は……守ったと……', '내 윙맨에게 전해줘…… 약속을…… 지켰다고……', 'Mortally wounded, coughing, whispering through tears, fading away with the last words.'),
  ('No… no no no! Aaaaaaaaaagh!!', '不……不要、不要！啊啊啊啊啊啊啊——！！', 'いやだ……いやだ、いやだ！うわああああああああ——！！', '안 돼…… 안 돼, 안 돼! 으아아아아아아악——!!', 'Whimpering in disbelief, panic exploding; ' + F),
  ("I can't eject! I can't get out! Aaaaaaaagh!!", '彈射失效！我出不去！啊啊啊啊啊啊——！！', '脱出できない！出られない！うああああああああ——！！', '탈출이 안 돼! 나갈 수가 없어! 으아아아아아악——!!', 'Slamming the jammed eject handle, crying in terror; ' + F),
  ("Fire! I'm burning! Aaaaaaaaagh!!", '著火了！我燒起來了！啊啊啊啊啊啊——！！', '火が！体に火が！ぐああああああああ——！！', '불이야! 내 몸에 불이! 끄아아아아아악——!!', 'Being burned alive, unbearable agony; ' + F),
  ("If I'm going, you're coming with me! Raaaaaaaagh!!", '要死，就一起死吧！喝啊啊啊啊啊啊——！！', '死ぬなら、お前も道連れだ！うおおおおおおおお——！！', '죽을 거면 너도 같이 간다! 으아아아아아아——!!', 'Kamikaze charge, wild fury and defiance, tears and rage; then a long, roaring battle cry held for several seconds. ')],
 'kill': [
  ('Splash one! Woo!', '擊落一架！漂亮！', '一機撃墜！よし！', '한 대 격추! 좋았어!', 'Explosive triumphant whoop, high on adrenaline.'),
  ('Target destroyed! Moving on!', '目標摧毀！下一個！', '目標撃破！次だ！', '표적 격파! 다음!', 'Fierce, breathless satisfaction, already hunting for the next target.'),
  ("Got him! Who's next?!", '打中了！下一個是誰？！', '仕留めた！次は誰だ？！', '잡았다! 다음은 누구냐?!', 'Cocky, wild laughter in the voice, roaring a challenge.'),
  ('Yes! Burn in hell!', '太好了！下地獄去吧！', 'よっしゃあ！地獄に落ちろ！', '좋았어! 지옥에나 떨어져라!', 'Savage, vengeful roar, screaming at the enemy.'),
  ("That was for my wingman!", '這是為了我的僚機！', '今のは、僚機の仇だ！', '이건 내 윙맨의 복수다!', 'Raging and grieving at once, voice shaking, shouting through tears.')],
}
CTRL = {
 'lift': ('Rail one is yours. Lifting you up.', '一號軌道歸你，正在送你上去。', '一番レールを使え。上げるぞ。', '일번 레일을 쓰게. 올려 보내지.', 'Focused and brisk.'),
 'ready': ('Doors open, lane is clear. Push the throttle when ready!', '閘門開啟，航道淨空。準備好就推油門！', '扉オープン、進路クリア。準備できたらスロットルを！', '문 개방, 항로 확보. 준비되면 스로틀을 밀어라!', 'Urgent and commanding, building excitement.'),
 'out': ('Good launch! Good hunting!', '順利離艦！祝你狩獵愉快！', '発進成功！健闘を祈る！', '발진 성공! 무운을 빈다!', 'Proud, rousing send-off.'),
 'dock': ('Hook caught. Welcome back.', '攔截成功，歡迎回來。', '着艦確認。おかえり。', '착함 확인. 돌아온 걸 환영하네.', 'Relieved, warm exhale after a tense moment.'),
 'parked': ('Refit under way. Missiles and hull, coming up.', '開始整補，飛彈和船體馬上好。', '整備開始。ミサイルと船体、すぐ終わる。', '정비 시작. 미사일과 선체 금방 끝난다.', 'Hurried, practical.'),
 'drone': ('Hold steady. Loading missiles.', '請保持穩定，正在裝填飛彈。', '姿勢を保て。ミサイル装填中。', '자세 유지. 미사일 장전 중.', 'Tense, controlled, eyes on the clock.'),
}
CAST = [   # 五位僚機的聲線；每艘艦依編號固定一位
 'A battle-hardened male fighter pilot in his forties with a rough, gravelly voice',
 'A fiery young female fighter pilot in her twenties with a bright, strong voice',
 'A cocky young male fighter pilot in his twenties with a clear tenor voice',
 'A seasoned female fighter pilot in her thirties with a husky, mature voice',
 'A big, powerful male fighter pilot in his thirties with a deep, booming baritone voice']
CONTROL = 'A composed female flight controller in her thirties with a clear, authoritative voice, during a fierce battle'
