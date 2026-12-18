-- 18 Dec 2026: two new reveals, fullMoon and risingSun. Allows their names in user_days.reveal.
-- Not applied anywhere yet: the server has not been deployed.
alter table public.user_days drop constraint if exists user_days_reveal_check;
alter table public.user_days add constraint user_days_reveal_check check (reveal in (
  'royalElephant','bananaLeaf','dancingPeacock','wisdomPack','bloomingLotus','flute',
  'bengalTiger','pichwaiCow','floatingDiya','rangoli','palmLeafManuscript','monsoon',
  'himalayanSunrise','templeDoors','stepwell','banyanTree','riverJourney','jaliWindow',
  'silkTextile','pottersWheel','mangoGrove','conchShell','goldenMandala','indianKite',
  'trishul','shieldAndSword','gada','bowAndArrow','fishTarget','madhubaniFish',
  'turtle','veena','warliVillage','riverCrocodile','spottedDeer','fullMoon','risingSun'));
