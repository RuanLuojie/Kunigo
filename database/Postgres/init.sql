-- 整台伺服器的資料庫結構入口：在這個資料夾用最高權限帳號 postgres 跑 psql -f init.sql（postgres 容器第一次啟動時自動跑）
-- 順序：帳號 → 每一個庫（庫 → schema → 擴充 → 連到別庫的入口 → 函式 → 序列 → 表 → 外部表 → view → 起始資料）
-- 外部表照對方的欄位建的，對方要先建好：person、mail、event → access → edge、service、vault、vector

SET check_function_bodies = false;
SET client_min_messages = warning;

\ir roles/kunigo.sql

\ir databases/person/person.sql
-- \connect 換了連線：函式用到的表還沒建也要建得起來
SET check_function_bodies = false;
SET client_min_messages = warning;
\ir databases/person/schemas/principal/principal.sql
\ir databases/person/schemas/access_key/access_key.sql
\ir databases/person/schemas/mail/mail.sql
\ir databases/person/schemas/asset_registry/asset_registry.sql
\ir databases/person/extensions/moddatetime.sql
\ir databases/person/extensions/pgcrypto.sql
\ir databases/person/extensions/postgres_fdw.sql
\ir databases/person/servers/access.sql
\ir databases/person/servers/mail.sql
\ir databases/person/schemas/principal/functions/asset_names.sql
\ir databases/person/schemas/principal/functions/barred_names.sql
\ir databases/person/schemas/principal/functions/change_value.sql
\ir databases/person/schemas/principal/functions/check_email_unused.sql
\ir databases/person/schemas/principal/functions/describe_change.sql
\ir databases/person/schemas/principal/functions/issue_email.sql
\ir databases/person/schemas/principal/functions/issue_employee_no.sql
\ir databases/person/schemas/principal/functions/issue_setup.sql
\ir databases/person/schemas/principal/functions/keep_created_at.sql
\ir databases/person/schemas/principal/functions/log_change.sql
\ir databases/person/schemas/principal/functions/names_of.sql
\ir databases/person/schemas/principal/functions/replace_asset_codes.sql
\ir databases/person/schemas/principal/functions/notify_account_queued.sql
\ir databases/person/schemas/principal/functions/queue_notice.sql
\ir databases/person/schemas/principal/functions/random_text.sql
\ir databases/person/schemas/principal/functions/stamp_password_changed.sql
\ir databases/person/schemas/principal/functions/set_password.sql
\ir databases/person/schemas/principal/functions/start.sql
\ir databases/person/schemas/principal/tables/principal.sql
\ir databases/person/schemas/access_key/foreign_tables/access_key.sql
\ir databases/person/schemas/access_key/foreign_tables/vw_access.sql
\ir databases/person/schemas/asset_registry/foreign_tables/asset_registry.sql
\ir databases/person/schemas/mail/foreign_tables/mail.sql
\ir databases/person/schemas/principal/views/vw_layout.sql
\ir databases/person/schemas/principal/views/vw_principal.sql

\ir databases/mail/mail.sql
-- \connect 換了連線：函式用到的表還沒建也要建得起來
SET check_function_bodies = false;
SET client_min_messages = warning;
\ir databases/mail/schemas/mail/mail.sql
\ir databases/mail/schemas/message_template/message_template.sql
\ir databases/mail/schemas/sender/sender.sql
\ir databases/mail/schemas/brand/brand.sql
\ir databases/mail/extensions/moddatetime.sql
\ir databases/mail/extensions/pgcrypto.sql
\ir databases/mail/schemas/mail/functions/apply_rule.sql
\ir databases/mail/schemas/mail/functions/apply_rules.sql
\ir databases/mail/schemas/mail/functions/box_name.sql
\ir databases/mail/schemas/mail/functions/drop_folder.sql
\ir databases/mail/schemas/mail/functions/fill_text.sql
\ir databases/mail/schemas/mail/functions/inline.sql
\ir databases/mail/schemas/mail/functions/inner.sql
\ir databases/mail/schemas/mail/functions/keep_created_at.sql
\ir databases/mail/schemas/mail/functions/letter_box.sql
\ir databases/mail/schemas/mail/functions/letter_state.sql
\ir databases/mail/schemas/mail/functions/notify_queued.sql
\ir databases/mail/schemas/mail/functions/plain.sql
\ir databases/mail/schemas/mail/functions/receive.sql
\ir databases/mail/schemas/mail/functions/rule_count.sql
\ir databases/mail/schemas/mail/functions/rule_do.sql
\ir databases/mail/schemas/mail/functions/rule_fits.sql
\ir databases/mail/schemas/mail/functions/rule_letters.sql
\ir databases/mail/schemas/mail/functions/screen.sql
\ir databases/mail/schemas/mail/functions/seal_secret.sql
\ir databases/mail/schemas/mail/functions/text_html.sql
\ir databases/mail/schemas/message_template/functions/render.sql
\ir databases/mail/schemas/message_template/functions/embed.sql
\ir databases/mail/schemas/mail/tables/mail.sql
\ir databases/mail/schemas/message_template/tables/message_template.sql
\ir databases/mail/schemas/sender/tables/sender.sql
\ir databases/mail/schemas/brand/tables/brand.sql
\ir databases/mail/schemas/brand/views/vw_brand.sql
\ir databases/mail/schemas/mail/views/vw_mail.sql
\ir databases/mail/schemas/message_template/views/vw_mail_template.sql
\ir databases/mail/schemas/sender/views/vw_sender.sql
\ir databases/mail/schemas/mail/views/vw_mail_event.sql
\ir databases/mail/schemas/message_template/seed/message_template.sql
\ir databases/mail/schemas/message_template/seed/message_template_html.sql

\ir databases/event/event.sql
-- \connect 換了連線：函式用到的表還沒建也要建得起來
SET check_function_bodies = false;
SET client_min_messages = warning;
\ir databases/event/schemas/event_log/event_log.sql
\ir databases/event/schemas/detection_rule/detection_rule.sql
\ir databases/event/schemas/detection_count/detection_count.sql
\ir databases/event/schemas/block_list/block_list.sql
\ir databases/event/schemas/ip_lookup/ip_lookup.sql
\ir databases/event/schemas/principal/principal.sql
\ir databases/event/schemas/mail/mail.sql
\ir databases/event/extensions/moddatetime.sql
\ir databases/event/extensions/postgres_fdw.sql
\ir databases/event/servers/mail.sql
\ir databases/event/servers/person.sql
\ir databases/event/schemas/event_log/functions/chart.sql
\ir databases/event/schemas/event_log/functions/device_name.sql
\ir databases/event/schemas/event_log/functions/judge_event.sql
\ir databases/event/schemas/event_log/functions/keep_created_at.sql
\ir databases/event/schemas/event_log/functions/request_kind.sql
\ir databases/event/schemas/detection_rule/functions/contains.sql
\ir databases/event/schemas/detection_rule/functions/html.sql
\ir databases/event/schemas/detection_rule/functions/match_request.sql
\ir databases/event/schemas/detection_rule/functions/url_decode.sql
\ir databases/event/schemas/block_list/functions/notify_block_changed.sql
\ir databases/event/schemas/detection_rule/tables/detection_rule.sql
\ir databases/event/schemas/detection_count/tables/detection_count.sql
\ir databases/event/schemas/block_list/tables/block_list.sql
\ir databases/event/schemas/event_log/tables/event_log.sql
\ir databases/event/schemas/ip_lookup/tables/ip_lookup.sql
\ir databases/event/schemas/principal/foreign_tables/vw_principal.sql
\ir databases/event/schemas/mail/foreign_tables/mail.sql
\ir databases/event/schemas/mail/foreign_tables/vw_mail_event.sql
\ir databases/event/schemas/block_list/views/vw_block.sql
\ir databases/event/schemas/block_list/views/vw_block_edge.sql
\ir databases/event/schemas/block_list/views/vw_block_list.sql
\ir databases/event/schemas/event_log/views/vw_event_log.sql
\ir databases/event/schemas/event_log/views/vw_change.sql
\ir databases/event/schemas/event_log/views/vw_watch.sql
\ir databases/event/schemas/ip_lookup/views/vw_ip_lookup.sql
\ir databases/event/schemas/detection_rule/seed/detection_rule.sql

\ir databases/access/access.sql
-- \connect 換了連線：函式用到的表還沒建也要建得起來
SET check_function_bodies = false;
SET client_min_messages = warning;
\ir databases/access/schemas/access_key/access_key.sql
\ir databases/access/schemas/leak_entry/leak_entry.sql
\ir databases/access/schemas/asset_registry/asset_registry.sql
\ir databases/access/schemas/principal/principal.sql
\ir databases/access/schemas/event_log/event_log.sql
\ir databases/access/schemas/mail/mail.sql
\ir databases/access/schemas/message_template/message_template.sql
\ir databases/access/schemas/site_key/site_key.sql
\ir databases/access/extensions/moddatetime.sql
\ir databases/access/extensions/pgcrypto.sql
\ir databases/access/extensions/postgres_fdw.sql
\ir databases/access/servers/event.sql
\ir databases/access/servers/mail.sql
\ir databases/access/servers/person.sql
\ir databases/access/schemas/access_key/functions/device_name.sql
\ir databases/access/schemas/access_key/functions/html.sql
\ir databases/access/schemas/access_key/functions/issue_join_code.sql
\ir databases/access/schemas/access_key/functions/keep_created_at.sql
\ir databases/access/schemas/access_key/functions/log_event.sql
\ir databases/access/schemas/access_key/functions/notify_account_queued.sql
\ir databases/access/schemas/access_key/functions/password_matches.sql
\ir databases/access/schemas/asset_registry/functions/can_enter.sql
\ir databases/access/schemas/access_key/sequences/passkey_no_seq.sql
\ir databases/access/schemas/access_key/tables/access_key.sql
\ir databases/access/schemas/leak_entry/tables/leak_entry.sql
\ir databases/access/schemas/asset_registry/tables/asset_registry.sql
\ir databases/access/schemas/site_key/tables/site_key.sql
\ir databases/access/schemas/event_log/foreign_tables/event_log.sql
\ir databases/access/schemas/principal/foreign_tables/principal.sql
\ir databases/access/schemas/mail/foreign_tables/mail.sql
\ir databases/access/schemas/message_template/foreign_tables/vw_mail_template.sql
\ir databases/access/schemas/access_key/views/vw_access.sql
\ir databases/access/schemas/leak_entry/views/vw_leak.sql
\ir databases/access/schemas/asset_registry/views/vw_grant.sql
\ir databases/access/schemas/site_key/views/vw_site_key.sql
\ir databases/access/schemas/asset_registry/seed/asset_registry.sql

\ir databases/edge/edge.sql
-- \connect 換了連線：函式用到的表還沒建也要建得起來
SET check_function_bodies = false;
SET client_min_messages = warning;
\ir databases/edge/schemas/address/address.sql
\ir databases/edge/schemas/connection/connection.sql
\ir databases/edge/schemas/principal/principal.sql
\ir databases/edge/schemas/access_key/access_key.sql
\ir databases/edge/schemas/block_list/block_list.sql
\ir databases/edge/extensions/moddatetime.sql
\ir databases/edge/extensions/pgcrypto.sql
\ir databases/edge/extensions/postgres_fdw.sql
\ir databases/edge/servers/access.sql
\ir databases/edge/servers/event.sql
\ir databases/edge/servers/person.sql
\ir databases/edge/schemas/address/functions/keep_created_at.sql
\ir databases/edge/schemas/connection/functions/seal_secret.sql
\ir databases/edge/schemas/address/tables/address.sql
\ir databases/edge/schemas/connection/tables/connection.sql
\ir databases/edge/schemas/block_list/foreign_tables/vw_block_edge.sql
\ir databases/edge/schemas/principal/foreign_tables/vw_principal.sql
\ir databases/edge/schemas/access_key/foreign_tables/vw_access.sql
\ir databases/edge/schemas/connection/views/vw_connection.sql
\ir databases/edge/schemas/address/views/vw_address.sql
\ir databases/edge/schemas/address/views/vw_inbox.sql
\ir databases/edge/schemas/address/views/vw_mailbox.sql

\ir databases/service/service.sql
-- \connect 換了連線：函式用到的表還沒建也要建得起來
SET check_function_bodies = false;
SET client_min_messages = warning;
\ir databases/service/schemas/request/request.sql
\ir databases/service/schemas/customer/customer.sql
\ir databases/service/schemas/principal/principal.sql
\ir databases/service/schemas/design/design.sql
\ir databases/service/schemas/pm/pm.sql
\ir databases/service/schemas/embedding/embedding.sql
\ir databases/service/schemas/message/message.sql
\ir databases/service/extensions/moddatetime.sql
\ir databases/service/extensions/pgcrypto.sql
\ir databases/service/extensions/postgres_fdw.sql
\ir databases/service/servers/person.sql
\ir databases/service/servers/vector.sql
\ir databases/service/schemas/request/functions/fixed_option.sql
\ir databases/service/schemas/request/functions/keep_created_at.sql
\ir databases/service/schemas/request/functions/mark_request_closed.sql
\ir databases/service/schemas/request/functions/notify_request_queued.sql
\ir databases/service/schemas/request/functions/number_request.sql
\ir databases/service/schemas/request/functions/number_request_action.sql
\ir databases/service/schemas/request/functions/number_request_message.sql
\ir databases/service/schemas/customer/functions/number_customer.sql
\ir databases/service/schemas/pm/functions/need_words.sql
\ir databases/service/schemas/pm/functions/need_find.sql
\ir databases/service/schemas/message/functions/fill_message.sql
\ir databases/service/schemas/message/functions/only_undo.sql
\ir databases/service/schemas/message/functions/seal_secret.sql
\ir databases/service/schemas/message/functions/notify_message.sql
\ir databases/service/schemas/request/sequences/request_action_seq.sql
\ir databases/service/schemas/request/sequences/request_message_seq.sql
\ir databases/service/schemas/customer/sequences/customer_no_seq.sql
\ir databases/service/schemas/customer/tables/customer.sql
\ir databases/service/schemas/request/tables/request.sql
\ir databases/service/schemas/design/tables/design.sql
\ir databases/service/schemas/pm/tables/pm.sql
\ir databases/service/schemas/message/tables/message.sql
\ir databases/service/schemas/principal/foreign_tables/vw_principal.sql
\ir databases/service/schemas/embedding/foreign_tables/vw_embedding.sql
\ir databases/service/schemas/customer/views/vw_customer.sql
\ir databases/service/schemas/request/views/vw_request.sql
\ir databases/service/schemas/design/views/vw_design.sql
\ir databases/service/schemas/pm/views/vw_pm.sql
\ir databases/service/schemas/message/views/vw_message.sql

\ir databases/vault/vault.sql
-- \connect 換了連線：函式用到的表還沒建也要建得起來
SET check_function_bodies = false;
SET client_min_messages = warning;
\ir databases/vault/schemas/vault_entry/vault_entry.sql
\ir databases/vault/schemas/principal/principal.sql
\ir databases/vault/schemas/mail/mail.sql
\ir databases/vault/schemas/message_template/message_template.sql
\ir databases/vault/extensions/moddatetime.sql
\ir databases/vault/extensions/pgcrypto.sql
\ir databases/vault/extensions/postgres_fdw.sql
\ir databases/vault/servers/mail.sql
\ir databases/vault/servers/person.sql
\ir databases/vault/schemas/vault_entry/functions/breach_items.sql
\ir databases/vault/schemas/vault_entry/functions/keep_created_at.sql
\ir databases/vault/schemas/vault_entry/functions/only_undo.sql
\ir databases/vault/schemas/vault_entry/functions/record_breach.sql
\ir databases/vault/schemas/vault_entry/tables/vault_entry.sql
\ir databases/vault/schemas/principal/foreign_tables/principal.sql
\ir databases/vault/schemas/mail/foreign_tables/mail.sql
\ir databases/vault/schemas/message_template/foreign_tables/message_template.sql
\ir databases/vault/schemas/vault_entry/views/vw_vault.sql

\ir databases/vector/vector.sql
-- \connect 換了連線：函式用到的表還沒建也要建得起來
SET check_function_bodies = false;
SET client_min_messages = warning;
\ir databases/vector/schemas/embedding/embedding.sql
\ir databases/vector/schemas/pm/pm.sql
\ir databases/vector/extensions/moddatetime.sql
\ir databases/vector/extensions/vector.sql
\ir databases/vector/extensions/postgres_fdw.sql
\ir databases/vector/servers/service.sql
\ir databases/vector/schemas/embedding/functions/keep_created_at.sql
\ir databases/vector/schemas/embedding/tables/embedding.sql
\ir databases/vector/schemas/pm/foreign_tables/vw_pm.sql
\ir databases/vector/schemas/embedding/views/vw_embedding_source.sql
\ir databases/vector/schemas/embedding/views/vw_embedding.sql
