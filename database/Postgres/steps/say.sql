-- 印一段話：之前先 \set say 要印的字
SELECT set_config('app.say', :'say', false) AS say \gset
\encoding :screen
SELECT current_setting('app.say') AS say \gset
\echo
\echo :say
\echo
\encoding UTF8
