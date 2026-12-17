-- id 由 event 庫 自己編號，不掛進來；site 在這一頭照這一頭連線的 Application Name 填
CREATE FOREIGN TABLE event_log.event_log (
    type character varying(20) NOT NULL,
    site character varying(20) DEFAULT NULLIF(current_setting('application_name'::text), ''::text) NOT NULL,
    employee_no character varying(40),
    target character varying(255),
    ip_address inet,
    country character(2),
    user_agent text,
    method character varying(10),
    path text,
    status_code integer,
    duration_ms numeric(10,2),
    trace_id character varying(64),
    function_name text,
    message text,
    stack_trace text,
    device character varying(64),
    ua_brands text,
    ua_full_version text,
    platform text,
    platform_version text,
    mobile text,
    model text,
    arch text,
    bitness text,
    city text,
    region text,
    region_code text,
    postal_code text,
    metro_code text,
    continent text,
    latitude text,
    longitude text,
    timezone text,
    device_name text,
    notice_token character varying(64),
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
)
SERVER event
OPTIONS (
    schema_name 'event_log',
    table_name 'event_log'
);



COMMENT ON FOREIGN TABLE event_log.event_log IS '發生過的事，本體在 event 庫，這裡只是指標；改帳號敏感資料時與改動同一個交易寫進去。';

GRANT SELECT, INSERT ON event_log.event_log TO kunigo;
