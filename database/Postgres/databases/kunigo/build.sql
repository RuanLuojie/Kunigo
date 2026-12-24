-- kunigo 庫裡面的東西照這個順序建：第一次（:is_new）全部建；更新時擴充、schema、表照 updates.sql 改，函式、外部表、view、起始資料整份換成這一版的
BEGIN;
SET LOCAL check_function_bodies = false;
SET LOCAL client_min_messages = warning;

\ir ../../steps/clear.sql

\if :is_new
\ir extensions/moddatetime.sql
\ir extensions/pgcrypto.sql
\ir extensions/postgres_fdw.sql
\ir schemas/customer/customer.sql
\ir schemas/request/request.sql
\ir schemas/design/design.sql
\ir schemas/pm/pm.sql
\ir schemas/contract/contract.sql
\ir schemas/quotation/quotation.sql
\ir schemas/message/message.sql
\ir schemas/vault_entry/vault_entry.sql
\ir schemas/embedding/embedding.sql
\ir schemas/site_key/site_key.sql
\ir schemas/brand/brand.sql
\ir schemas/principal/principal.sql
\ir schemas/access_key/access_key.sql
\ir schemas/event_log/event_log.sql
\ir servers/shared.sql
\else
\ir updates.sql
\endif

\ir schemas/public/functions/keep_created_at.sql
\ir schemas/public/functions/refuse.sql
\ir ../shared/schemas/public/functions/undo_seconds.sql
\ir ../shared/schemas/public/functions/can_undo.sql
\ir schemas/public/functions/files_fault.sql
\ir schemas/customer/functions/budget_end.sql
\ir schemas/customer/functions/check_customer.sql
\ir schemas/customer/functions/log_customer.sql
\ir schemas/customer/functions/name_taken.sql
\ir schemas/customer/functions/number_customer.sql
\ir schemas/request/functions/check_request.sql
\ir schemas/request/functions/log_request.sql
\ir schemas/request/functions/number_request.sql
\ir schemas/request/functions/open_order.sql
\ir schemas/design/functions/check_design.sql
\ir schemas/design/functions/check_said.sql
\ir schemas/design/functions/give_link.sql
\ir schemas/design/functions/keep_agree.sql
\ir schemas/design/functions/log_design.sql
\ir schemas/design/functions/take_agree.sql
\ir schemas/design/functions/tell_pm.sql
\ir schemas/pm/functions/check_pm.sql
\ir schemas/pm/functions/check_said.sql
\ir schemas/pm/functions/give_sample.sql
\ir schemas/pm/functions/log_pm.sql
\ir schemas/pm/functions/mark_seen.sql
\ir schemas/pm/functions/need_find.sql
\ir schemas/pm/functions/need_words.sql
\ir schemas/pm/functions/notify_need.sql
\ir schemas/pm/functions/open_case.sql
\ir schemas/pm/functions/only_undo.sql
\ir schemas/pm/functions/said_in_design.sql
\ir schemas/pm/functions/split_plan.sql
\ir schemas/pm/functions/stage_fault.sql
\ir schemas/pm/functions/turn_agree.sql
\ir schemas/contract/functions/name_taken.sql
\ir schemas/contract/functions/check_contract.sql
\ir schemas/contract/functions/check_file.sql
\ir schemas/contract/functions/known_fields.sql
\ir schemas/contract/functions/sort_fields.sql
\ir schemas/contract/functions/log_contract.sql
\ir schemas/contract/functions/make_contract.sql
\ir schemas/contract/functions/only_undo.sql
\ir schemas/quotation/functions/check_quotation.sql
\ir schemas/quotation/functions/sheet_faults.sql
\ir schemas/quotation/functions/apply_faults.sql
\ir schemas/quotation/functions/log_quotation.sql
\ir schemas/quotation/functions/only_draft.sql
\ir schemas/quotation/functions/order_sheet.sql
\ir schemas/message/functions/fill_message.sql
\ir schemas/message/functions/notify_message.sql
\ir schemas/message/functions/only_undo.sql
\ir schemas/message/functions/pair_code.sql
\ir schemas/message/functions/most_members.sql
\ir schemas/message/functions/seal_secret.sql
\ir schemas/vault_entry/functions/check_entry.sql
\ir schemas/vault_entry/functions/log_key.sql
\ir schemas/vault_entry/functions/log_vault.sql
\ir schemas/vault_entry/functions/only_undo.sql
\ir schemas/brand/functions/time_zone.sql
\ir schemas/event_log/functions/changed_no.sql
\ir schemas/event_log/functions/changed_text.sql
\ir schemas/event_log/functions/log_change.sql
\ir schemas/event_log/functions/record.sql

\if :is_new
\ir schemas/customer/tables/customer.sql
\ir schemas/request/tables/request.sql
\ir schemas/design/tables/design.sql
\ir schemas/pm/tables/pm.sql
\ir schemas/contract/tables/contract.sql
\ir schemas/quotation/tables/quotation.sql
\ir schemas/message/tables/message.sql
\ir schemas/vault_entry/tables/vault_entry.sql
\ir schemas/embedding/tables/embedding.sql
\ir schemas/site_key/tables/site_key.sql
\endif

\ir schemas/brand/foreign_tables/vw_brand.sql
\ir schemas/principal/foreign_tables/vw_principal.sql
\ir schemas/access_key/foreign_tables/vw_access_key.sql
\ir schemas/event_log/foreign_tables/event_log.sql
\ir schemas/event_log/foreign_tables/vw_event_log.sql

\ir schemas/customer/views/vw_customer.sql
\ir schemas/request/views/vw_request.sql
\ir schemas/design/views/vw_design.sql
\ir schemas/contract/views/vw_contract.sql
\ir schemas/quotation/views/vw_quotation.sql
\ir schemas/pm/views/vw_pm.sql
\ir schemas/message/views/vw_message.sql
\ir schemas/vault_entry/views/vw_vault_entry.sql
\ir schemas/embedding/views/vw_embedding.sql
\ir schemas/site_key/views/vw_site_key.sql

\ir ../../steps/resume.sql

\ir schemas/site_key/seed/site_key.sql
\ir schemas/customer/seed/customer.sql
\ir schemas/pm/seed/pm.sql
\ir schemas/contract/seed/contract.sql

\ir ../../steps/finish.sql
COMMIT;
