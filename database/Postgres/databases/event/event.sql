-- 事件：每個站台發生過的事，照偵測規則擋掉惡意來源（黑名單）、寄安全信給本人
CREATE DATABASE event;

ALTER DATABASE event SET search_path = event_log, detection_rule, detection_count, block_list, principal, mail;
ALTER DATABASE event SET jit = off;

ALTER DATABASE event SET synchronous_commit = off;

\connect event

DROP SCHEMA public;
