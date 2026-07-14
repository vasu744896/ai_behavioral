--
-- PostgreSQL database dump
--


-- Dumped from database version 15.17
-- Dumped by pg_dump version 15.16

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: prj_5C-apTSR4fMl; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA "prj_5C-apTSR4fMl";


--
-- Name: prj_5C-apTSR4fMl_auth; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA "prj_5C-apTSR4fMl_auth";


--
-- Name: prj_5C-apTSR4fMl_storage; Type: SCHEMA; Schema: -; Owner: -
--

CREATE SCHEMA "prj_5C-apTSR4fMl_storage";


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: crm_campaigns; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_campaigns (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name text NOT NULL,
    subject text,
    html_body text,
    text_body text,
    status text DEFAULT 'draft'::text,
    list_id uuid,
    filter_query jsonb,
    list_ids jsonb,
    style_preset text,
    images jsonb,
    scheduled_at timestamp with time zone,
    sent_at timestamp with time zone,
    total_recipients integer DEFAULT 0,
    total_sent integer DEFAULT 0,
    total_opened integer DEFAULT 0,
    total_clicked integer DEFAULT 0,
    created_at timestamp with time zone DEFAULT now(),
    goal_id uuid,
    CONSTRAINT crm_campaigns_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'scheduled'::text, 'sending'::text, 'sent'::text, 'failed'::text])))
);


--
-- Name: crm_campaigns_claim_due(integer); Type: FUNCTION; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE FUNCTION "prj_5C-apTSR4fMl".crm_campaigns_claim_due(p_limit integer) RETURNS SETOF "prj_5C-apTSR4fMl".crm_campaigns
    LANGUAGE plpgsql
    AS $$
BEGIN
RETURN QUERY UPDATE crm_campaigns
SET status = 'sending', sent_at = NULL
WHERE id IN (
SELECT due_id FROM (
SELECT id AS due_id FROM crm_campaigns
WHERE status = 'scheduled' AND scheduled_at <= NOW()
ORDER BY scheduled_at
FOR UPDATE SKIP LOCKED
LIMIT p_limit
) due_rows
)
RETURNING *;
END $$;


--
-- Name: crm_flow_step_queue; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_flow_step_queue (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    flow_id uuid NOT NULL,
    contact_id uuid NOT NULL,
    resume_step_order integer NOT NULL,
    run_at timestamp with time zone NOT NULL,
    attempts integer DEFAULT 0 NOT NULL,
    max_attempts integer DEFAULT 5 NOT NULL,
    last_error text,
    event_data jsonb DEFAULT '{}'::jsonb NOT NULL,
    locked_at timestamp with time zone,
    locked_by text,
    finished_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: crm_flow_queue_claim(integer, text, integer); Type: FUNCTION; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE FUNCTION "prj_5C-apTSR4fMl".crm_flow_queue_claim(p_limit integer, p_worker text, p_lock_seconds integer DEFAULT 300) RETURNS SETOF "prj_5C-apTSR4fMl".crm_flow_step_queue
    LANGUAGE plpgsql
    AS $$
BEGIN
RETURN QUERY UPDATE crm_flow_step_queue
SET locked_at = NOW(),
locked_by = p_worker,
attempts = attempts + 1
WHERE id IN (
SELECT due_id FROM (
SELECT id AS due_id FROM crm_flow_step_queue
WHERE finished_at IS NULL
AND attempts < max_attempts
AND run_at <= NOW()
AND (locked_at IS NULL OR locked_at < NOW() - make_interval(secs => p_lock_seconds))
ORDER BY run_at
FOR UPDATE SKIP LOCKED
LIMIT p_limit
) due_rows
)
RETURNING *;
END $$;


--
-- Name: crm_goal_work; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_goal_work (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    goal_id uuid,
    kind text NOT NULL,
    payload jsonb DEFAULT '{}'::jsonb NOT NULL,
    status text DEFAULT 'pending'::text NOT NULL,
    not_before timestamp with time zone DEFAULT now() NOT NULL,
    attempts integer DEFAULT 0 NOT NULL,
    max_attempts integer DEFAULT 5 NOT NULL,
    last_error text,
    locked_at timestamp with time zone,
    locked_by text,
    finished_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT crm_goal_work_kind_check CHECK ((kind = ANY (ARRAY['rematch'::text, 'classify'::text, 'reply'::text, 'evaluate'::text, 'send'::text]))),
    CONSTRAINT crm_goal_work_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'processing'::text, 'done'::text, 'failed'::text])))
);


--
-- Name: crm_goal_work_claim(integer, text, integer); Type: FUNCTION; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE FUNCTION "prj_5C-apTSR4fMl".crm_goal_work_claim(p_limit integer, p_worker text, p_lock_seconds integer DEFAULT 300) RETURNS SETOF "prj_5C-apTSR4fMl".crm_goal_work
    LANGUAGE plpgsql
    AS $$
BEGIN
RETURN QUERY UPDATE crm_goal_work
SET locked_at = NOW(),
locked_by = p_worker,
status = 'processing',
attempts = attempts + 1
WHERE id IN (
SELECT due_id FROM (
SELECT id AS due_id FROM crm_goal_work
WHERE finished_at IS NULL
AND status IN ('pending', 'processing')
AND attempts < max_attempts
AND not_before <= NOW()
AND (locked_at IS NULL OR locked_at < NOW() - make_interval(secs => p_lock_seconds))
ORDER BY not_before
FOR UPDATE SKIP LOCKED
LIMIT p_limit
) due_rows
)
RETURNING *;
END $$;


--
-- Name: crm_sends; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_sends (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    goal_id uuid,
    campaign_id uuid,
    flow_id uuid,
    contact_id uuid,
    direction text DEFAULT 'outbound'::text NOT NULL,
    source text,
    created_by text,
    status text DEFAULT 'draft'::text NOT NULL,
    to_email text,
    from_email text,
    subject text,
    body text,
    draft_body text,
    approved_by text,
    approved_at timestamp with time zone,
    mailgun_message_id text,
    in_reply_to text,
    thread_references text,
    idempotency_key text,
    error text,
    metadata jsonb DEFAULT '{}'::jsonb,
    sent_at timestamp with time zone,
    locked_at timestamp with time zone,
    locked_by text,
    attempts integer DEFAULT 0 NOT NULL,
    max_attempts integer DEFAULT 5 NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT crm_sends_direction_check CHECK ((direction = ANY (ARRAY['outbound'::text, 'inbound'::text]))),
    CONSTRAINT crm_sends_source_check CHECK ((source = ANY (ARRAY['campaign'::text, 'flow'::text, 'reply'::text, 'manual'::text]))),
    CONSTRAINT crm_sends_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'pending_approval'::text, 'approved'::text, 'sending'::text, 'sent'::text, 'failed'::text, 'cancelled'::text, 'received'::text])))
);


--
-- Name: crm_sends_claim_due(integer, text, integer); Type: FUNCTION; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE FUNCTION "prj_5C-apTSR4fMl".crm_sends_claim_due(p_limit integer, p_worker text, p_lock_seconds integer DEFAULT 300) RETURNS SETOF "prj_5C-apTSR4fMl".crm_sends
    LANGUAGE plpgsql
    AS $$
BEGIN
RETURN QUERY UPDATE crm_sends
SET status = 'sending',
locked_at = NOW(),
locked_by = p_worker,
attempts = attempts + 1
WHERE id IN (
SELECT due_id FROM (
SELECT id AS due_id FROM crm_sends
WHERE direction = 'outbound'
AND status = 'approved'
AND attempts < max_attempts
AND (locked_at IS NULL OR locked_at < NOW() - make_interval(secs => p_lock_seconds))
ORDER BY created_at
FOR UPDATE SKIP LOCKED
LIMIT p_limit
) due_rows
)
RETURNING *;
END $$;


--
-- Name: auth_uid(); Type: FUNCTION; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE FUNCTION "prj_5C-apTSR4fMl_auth".auth_uid() RETURNS uuid
    LANGUAGE sql
    AS $$
  SELECT NULLIF(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;


--
-- Name: role(); Type: FUNCTION; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE FUNCTION "prj_5C-apTSR4fMl_auth".role() RETURNS text
    LANGUAGE sql
    AS $$
  SELECT COALESCE(current_setting('request.jwt.claim.role', true), 'anon')
$$;


--
-- Name: foldername(text); Type: FUNCTION; Schema: prj_5C-apTSR4fMl_storage; Owner: -
--

CREATE FUNCTION "prj_5C-apTSR4fMl_storage".foldername(name text) RETURNS text[]
    LANGUAGE sql IMMUTABLE
    AS $$
  SELECT string_to_array(name, '/')
$$;


--
-- Name: admin_profiles; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".admin_profiles (
    user_id uuid NOT NULL,
    is_admin boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: crm_appointments; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_appointments (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    calendar_id uuid,
    contact_id uuid,
    contact_email text NOT NULL,
    contact_name text,
    contact_phone text,
    title text,
    starts_at timestamp with time zone NOT NULL,
    ends_at timestamp with time zone NOT NULL,
    status text DEFAULT 'confirmed'::text,
    notes text,
    source text DEFAULT 'manual'::text,
    google_event_id text,
    calendly_event_id text,
    assigned_user_id text,
    assigned_membership_id uuid,
    participant_count integer DEFAULT 1,
    metadata jsonb DEFAULT '{}'::jsonb,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT crm_appointments_source_check CHECK ((source = ANY (ARRAY['manual'::text, 'public_link'::text, 'google'::text, 'calendly'::text]))),
    CONSTRAINT crm_appointments_status_check CHECK ((status = ANY (ARRAY['confirmed'::text, 'cancelled'::text, 'completed'::text, 'no_show'::text, 'rescheduled'::text])))
);


--
-- Name: crm_availability; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_availability (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    calendar_id uuid,
    day_of_week integer NOT NULL,
    start_time time without time zone NOT NULL,
    end_time time without time zone NOT NULL,
    is_active boolean DEFAULT true,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT crm_availability_day_of_week_check CHECK (((day_of_week >= 0) AND (day_of_week <= 6)))
);


--
-- Name: crm_calendar_members; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_calendar_members (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    calendar_id uuid,
    user_id text NOT NULL,
    user_google_calendar_id text,
    priority integer DEFAULT 0,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: crm_calendars; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_calendars (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name text DEFAULT 'Default Calendar'::text NOT NULL,
    slug text,
    description text,
    calendar_type text DEFAULT 'personal'::text,
    owner_user_id text,
    max_participants integer DEFAULT 1,
    date_range_days integer,
    slot_duration integer DEFAULT 30,
    slot_interval integer DEFAULT 0,
    max_bookings_per_day integer,
    min_notice_hours integer DEFAULT 1,
    buffer_before integer DEFAULT 0,
    buffer_after integer DEFAULT 0,
    timezone text DEFAULT 'America/New_York'::text,
    is_active boolean DEFAULT true,
    meeting_location_type text DEFAULT 'custom'::text,
    meeting_location_value text,
    google_calendar_id text,
    google_refresh_token text,
    calendly_user_uri text,
    calendly_webhook_id text,
    metadata jsonb DEFAULT '{}'::jsonb,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    calendly_connection_id uuid,
    host_notify_on_booking boolean DEFAULT true,
    CONSTRAINT crm_calendars_calendar_type_check CHECK ((calendar_type = ANY (ARRAY['personal'::text, 'round_robin'::text, 'class'::text, 'collective'::text])))
);


--
-- Name: crm_calendly_connections; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_calendly_connections (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id text NOT NULL,
    calendly_user_uri text NOT NULL,
    calendly_user_email text,
    calendly_user_name text,
    calendly_org_uri text,
    encrypted_access_token text NOT NULL,
    signing_key text NOT NULL,
    webhook_id text,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: crm_contact_lists; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_contact_lists (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    contact_id uuid NOT NULL,
    list_id uuid NOT NULL,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: crm_contacts; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_contacts (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    email text NOT NULL,
    name text,
    phone text,
    sms_opt_in boolean DEFAULT false,
    address jsonb,
    source text DEFAULT 'manual'::text,
    tags text[] DEFAULT '{}'::text[],
    metadata jsonb DEFAULT '{}'::jsonb,
    ecom_customer_id uuid,
    total_orders integer DEFAULT 0,
    total_spent integer DEFAULT 0,
    last_order_at timestamp with time zone,
    subscribed boolean DEFAULT true,
    subscribed_at timestamp with time zone DEFAULT now(),
    unsubscribed_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    first_order_at timestamp with time zone,
    purchased_product_ids text[] DEFAULT '{}'::text[],
    purchased_product_names text[] DEFAULT '{}'::text[]
);


--
-- Name: crm_events; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_events (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    contact_id uuid,
    campaign_id uuid,
    event_type text NOT NULL,
    metadata jsonb DEFAULT '{}'::jsonb,
    created_at timestamp with time zone DEFAULT now(),
    channel text DEFAULT 'email'::text NOT NULL,
    goal_id uuid,
    flow_id uuid,
    send_id uuid,
    event_key text,
    CONSTRAINT crm_events_channel_check CHECK ((channel = ANY (ARRAY['email'::text, 'sms'::text]))),
    CONSTRAINT crm_events_event_type_check CHECK ((event_type = ANY (ARRAY['sent'::text, 'opened'::text, 'clicked'::text, 'bounced'::text, 'unsubscribed'::text, 'opt_out'::text, 'delivered'::text, 'failed'::text, 'undelivered'::text, 'replied'::text, 'converted'::text])))
);


--
-- Name: crm_flow_logs; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_flow_logs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    flow_id uuid,
    step_id uuid,
    contact_id uuid,
    trigger_event text NOT NULL,
    status text DEFAULT 'executed'::text,
    metadata jsonb DEFAULT '{}'::jsonb,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT crm_flow_logs_status_check CHECK ((status = ANY (ARRAY['executed'::text, 'failed'::text, 'skipped'::text])))
);


--
-- Name: crm_flow_steps; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_flow_steps (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    flow_id uuid,
    step_order integer NOT NULL,
    action_type text NOT NULL,
    action_config jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT crm_flow_steps_action_type_check CHECK ((action_type = ANY (ARRAY['send_email'::text, 'add_tag'::text, 'add_to_list'::text, 'wait'::text])))
);


--
-- Name: crm_flows; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_flows (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name text NOT NULL,
    trigger_type text NOT NULL,
    trigger_config jsonb DEFAULT '{}'::jsonb,
    is_active boolean DEFAULT true,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    cron_job_name text,
    goal_id uuid,
    CONSTRAINT crm_flows_trigger_type_check CHECK ((trigger_type = ANY (ARRAY[(('contact'::text || chr(46)) || 'subscribed'::text), (('order'::text || chr(46)) || 'placed'::text), (('contact'::text || chr(46)) || 'tagged'::text), (('user'::text || chr(46)) || 'registered'::text), (('appointment'::text || chr(46)) || 'booked'::text), (('schedule'::text || chr(46)) || 'cron'::text)])))
);


--
-- Name: crm_goal_actions; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_goal_actions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    goal_id uuid NOT NULL,
    action_type text NOT NULL,
    target_table text,
    target_id uuid,
    status text DEFAULT 'created'::text,
    metadata jsonb DEFAULT '{}'::jsonb,
    created_at timestamp with time zone DEFAULT now()
);


--
-- Name: crm_goal_contacts; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_goal_contacts (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    goal_id uuid NOT NULL,
    contact_id uuid NOT NULL,
    status text DEFAULT 'active'::text NOT NULL,
    conversation_state text DEFAULT 'ai_active'::text NOT NULL,
    matched_at timestamp with time zone DEFAULT now(),
    last_touched_at timestamp with time zone,
    converted_at timestamp with time zone,
    conversion_reason text,
    messages_sent integer DEFAULT 0 NOT NULL,
    replies_received integer DEFAULT 0 NOT NULL,
    insights jsonb DEFAULT '{}'::jsonb,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT crm_goal_contacts_convstate_check CHECK ((conversation_state = ANY (ARRAY['ai_active'::text, 'paused'::text, 'human'::text]))),
    CONSTRAINT crm_goal_contacts_status_check CHECK ((status = ANY (ARRAY['active'::text, 'converted'::text, 'exited'::text, 'suppressed'::text])))
);


--
-- Name: crm_goal_runs; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_goal_runs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    goal_id uuid NOT NULL,
    run_type text DEFAULT 'plan'::text NOT NULL,
    status text DEFAULT 'running'::text NOT NULL,
    selection_stats jsonb DEFAULT '{}'::jsonb,
    processing_stats jsonb DEFAULT '{}'::jsonb,
    metadata jsonb DEFAULT '{}'::jsonb,
    error text,
    started_at timestamp with time zone DEFAULT now(),
    completed_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now(),
    CONSTRAINT crm_goal_runs_status_check CHECK ((status = ANY (ARRAY['running'::text, 'completed'::text, 'failed'::text]))),
    CONSTRAINT crm_goal_runs_type_check CHECK ((run_type = ANY (ARRAY['plan'::text, 'tick'::text, 'classify'::text, 'reply'::text, 'evaluate'::text])))
);


--
-- Name: crm_goals; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_goals (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    objective_text text NOT NULL,
    status text DEFAULT 'draft'::text NOT NULL,
    category text,
    tags text[] DEFAULT '{}'::text[],
    config jsonb DEFAULT '{}'::jsonb NOT NULL,
    success_criteria jsonb DEFAULT '{}'::jsonb,
    plan jsonb DEFAULT '{}'::jsonb,
    rules jsonb DEFAULT '{}'::jsonb,
    instructions text,
    sender jsonb DEFAULT '{}'::jsonb,
    created_by text,
    last_run_at timestamp with time zone,
    last_processed_at timestamp with time zone,
    last_contact_match_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    CONSTRAINT crm_goals_status_check CHECK ((status = ANY (ARRAY['draft'::text, 'planning'::text, 'needs_approval'::text, 'active'::text, 'paused'::text, 'completed'::text, 'failed'::text])))
);


--
-- Name: crm_lists; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".crm_lists (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    name text NOT NULL,
    description text,
    filter_query jsonb,
    is_dynamic boolean DEFAULT false,
    created_at timestamp with time zone DEFAULT now(),
    goal_id uuid
);


--
-- Name: dropoff_screens; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".dropoff_screens (
    id bigint NOT NULL,
    screen_name text NOT NULL,
    users_affected integer DEFAULT 0 NOT NULL,
    dropoff_pct numeric(5,2) DEFAULT 0 NOT NULL,
    reason text,
    severity text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    age text DEFAULT 'All Ages'::text,
    time_since_signup text DEFAULT 'All Users'::text,
    language text DEFAULT 'All Languages'::text,
    region text DEFAULT 'All Regions'::text,
    device text DEFAULT 'All Devices'::text,
    CONSTRAINT dropoff_screens_severity_check CHECK ((severity = ANY (ARRAY['high'::text, 'medium'::text, 'low'::text])))
);


--
-- Name: dropoff_screens_id_seq; Type: SEQUENCE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE SEQUENCE "prj_5C-apTSR4fMl".dropoff_screens_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: dropoff_screens_id_seq; Type: SEQUENCE OWNED BY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER SEQUENCE "prj_5C-apTSR4fMl".dropoff_screens_id_seq OWNED BY "prj_5C-apTSR4fMl".dropoff_screens.id;


--
-- Name: error_events; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".error_events (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    "timestamp" timestamp with time zone DEFAULT now() NOT NULL,
    type text NOT NULL,
    message text NOT NULL,
    endpoint text,
    device text,
    region text,
    patients_affected integer DEFAULT 0 NOT NULL,
    user_id uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: feature_adoption_screens; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".feature_adoption_screens (
    id bigint,
    screen_name text,
    users_affected integer,
    dropoff_pct numeric(5,2),
    reason text,
    severity text,
    created_at timestamp with time zone,
    age text,
    time_since_signup text,
    language text,
    region text,
    device text
);


--
-- Name: feature_usage; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".feature_usage (
    id bigint NOT NULL,
    group_name text NOT NULL,
    group_icon text NOT NULL,
    group_color text NOT NULL,
    action_name text NOT NULL,
    users integer DEFAULT 0 NOT NULL,
    percent numeric(5,2) DEFAULT 0 NOT NULL,
    actions_count integer DEFAULT 0 NOT NULL,
    trend_pct numeric(5,2) DEFAULT 0 NOT NULL,
    is_positive_metric boolean DEFAULT true NOT NULL,
    sort_order integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    age text DEFAULT 'All Ages'::text,
    time_since_signup text DEFAULT 'All Users'::text,
    language text DEFAULT 'All Languages'::text,
    region text DEFAULT 'All Regions'::text,
    device text DEFAULT 'All Devices'::text
);


--
-- Name: feature_usage_id_seq; Type: SEQUENCE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE SEQUENCE "prj_5C-apTSR4fMl".feature_usage_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: feature_usage_id_seq; Type: SEQUENCE OWNED BY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER SEQUENCE "prj_5C-apTSR4fMl".feature_usage_id_seq OWNED BY "prj_5C-apTSR4fMl".feature_usage.id;


--
-- Name: funnel_steps; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".funnel_steps (
    id bigint NOT NULL,
    step_order integer NOT NULL,
    step_name text NOT NULL,
    users integer DEFAULT 0 NOT NULL,
    dropoff_pct numeric(5,2) DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    age text DEFAULT 'All Ages'::text,
    time_since_signup text DEFAULT 'All Users'::text,
    language text DEFAULT 'All Languages'::text,
    region text DEFAULT 'All Regions'::text,
    device text DEFAULT 'All Devices'::text
);


--
-- Name: funnel_steps_id_seq; Type: SEQUENCE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE SEQUENCE "prj_5C-apTSR4fMl".funnel_steps_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: funnel_steps_id_seq; Type: SEQUENCE OWNED BY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER SEQUENCE "prj_5C-apTSR4fMl".funnel_steps_id_seq OWNED BY "prj_5C-apTSR4fMl".funnel_steps.id;


--
-- Name: saved_views; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".saved_views (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    name text NOT NULL,
    config jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: user_journeys; Type: TABLE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl".user_journeys (
    id bigint NOT NULL,
    path_steps text[] NOT NULL,
    users integer DEFAULT 0 NOT NULL,
    share_pct numeric(5,2) DEFAULT 0 NOT NULL,
    avg_duration_seconds integer DEFAULT 0 NOT NULL,
    conversion_rate numeric(5,2) DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    age text DEFAULT 'All Ages'::text,
    time_since_signup text DEFAULT 'All Users'::text,
    language text DEFAULT 'All Languages'::text,
    region text DEFAULT 'All Regions'::text,
    device text DEFAULT 'All Devices'::text
);


--
-- Name: user_journeys_id_seq; Type: SEQUENCE; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE SEQUENCE "prj_5C-apTSR4fMl".user_journeys_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: user_journeys_id_seq; Type: SEQUENCE OWNED BY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER SEQUENCE "prj_5C-apTSR4fMl".user_journeys_id_seq OWNED BY "prj_5C-apTSR4fMl".user_journeys.id;


--
-- Name: identities; Type: TABLE; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl_auth".identities (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid,
    provider text NOT NULL,
    identity_data jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now()
);


--
-- Name: users; Type: TABLE; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl_auth".users (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    email text,
    encrypted_password text,
    email_confirmed_at timestamp with time zone,
    phone text,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    last_sign_in_at timestamp with time zone,
    raw_app_meta_data jsonb DEFAULT '{}'::jsonb,
    raw_user_meta_data jsonb DEFAULT '{}'::jsonb,
    is_anonymous boolean DEFAULT false,
    phone_confirmed_at timestamp with time zone,
    confirmation_token text,
    confirmation_sent_at timestamp with time zone,
    recovery_token text,
    recovery_sent_at timestamp with time zone
);


--
-- Name: buckets; Type: TABLE; Schema: prj_5C-apTSR4fMl_storage; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl_storage".buckets (
    id text NOT NULL,
    name text NOT NULL,
    public boolean DEFAULT false,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    file_size_limit bigint,
    allowed_mime_types text[]
);


--
-- Name: objects; Type: TABLE; Schema: prj_5C-apTSR4fMl_storage; Owner: -
--

CREATE TABLE "prj_5C-apTSR4fMl_storage".objects (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    bucket_id text,
    name text NOT NULL,
    owner uuid,
    created_at timestamp with time zone DEFAULT now(),
    updated_at timestamp with time zone DEFAULT now(),
    last_accessed_at timestamp with time zone,
    metadata jsonb DEFAULT '{}'::jsonb,
    path_tokens text[],
    version text
);


--
-- Name: dropoff_screens id; Type: DEFAULT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".dropoff_screens ALTER COLUMN id SET DEFAULT nextval('"prj_5C-apTSR4fMl".dropoff_screens_id_seq'::regclass);


--
-- Name: feature_usage id; Type: DEFAULT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".feature_usage ALTER COLUMN id SET DEFAULT nextval('"prj_5C-apTSR4fMl".feature_usage_id_seq'::regclass);


--
-- Name: funnel_steps id; Type: DEFAULT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".funnel_steps ALTER COLUMN id SET DEFAULT nextval('"prj_5C-apTSR4fMl".funnel_steps_id_seq'::regclass);


--
-- Name: user_journeys id; Type: DEFAULT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".user_journeys ALTER COLUMN id SET DEFAULT nextval('"prj_5C-apTSR4fMl".user_journeys_id_seq'::regclass);


--
-- Data for Name: admin_profiles; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".admin_profiles (user_id, is_admin, created_at) FROM stdin;
\.


--
-- Data for Name: crm_appointments; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_appointments (id, calendar_id, contact_id, contact_email, contact_name, contact_phone, title, starts_at, ends_at, status, notes, source, google_event_id, calendly_event_id, assigned_user_id, assigned_membership_id, participant_count, metadata, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: crm_availability; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_availability (id, calendar_id, day_of_week, start_time, end_time, is_active, created_at) FROM stdin;
abcbba54-cd0c-413a-93e8-09d9457fe37c	e032297e-a507-4ba2-8a08-e26f9ac3fbe0	1	09:00:00	17:00:00	t	2026-04-25 07:56:11.217225+00
ea66fb3e-26f5-4518-a4c2-dd9d45306229	e032297e-a507-4ba2-8a08-e26f9ac3fbe0	2	09:00:00	17:00:00	t	2026-04-25 07:56:11.217225+00
4a0c6ae2-c539-40e0-8569-f172c152caff	e032297e-a507-4ba2-8a08-e26f9ac3fbe0	3	09:00:00	17:00:00	t	2026-04-25 07:56:11.217225+00
112c8b13-8ccb-4106-9784-d63e0746d8bb	e032297e-a507-4ba2-8a08-e26f9ac3fbe0	4	09:00:00	17:00:00	t	2026-04-25 07:56:11.217225+00
aff75853-065e-4a06-9248-6733978a4e9f	e032297e-a507-4ba2-8a08-e26f9ac3fbe0	5	09:00:00	17:00:00	t	2026-04-25 07:56:11.217225+00
\.


--
-- Data for Name: crm_calendar_members; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_calendar_members (id, calendar_id, user_id, user_google_calendar_id, priority, created_at) FROM stdin;
8ab11e51-7d34-4623-a820-bd5ecc91c700	e032297e-a507-4ba2-8a08-e26f9ac3fbe0	69eb001bd4f74180e2f66673	\N	0	2026-04-25 07:56:11.093861+00
\.


--
-- Data for Name: crm_calendars; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_calendars (id, name, slug, description, calendar_type, owner_user_id, max_participants, date_range_days, slot_duration, slot_interval, max_bookings_per_day, min_notice_hours, buffer_before, buffer_after, timezone, is_active, meeting_location_type, meeting_location_value, google_calendar_id, google_refresh_token, calendly_user_uri, calendly_webhook_id, metadata, created_at, updated_at, calendly_connection_id, host_notify_on_booking) FROM stdin;
e032297e-a507-4ba2-8a08-e26f9ac3fbe0	Default Calendar	\N	\N	personal	69eb001bd4f74180e2f66673	1	\N	30	0	\N	1	0	0	America/New_York	t	custom	\N	\N	\N	\N	\N	{}	2026-04-25 07:56:11.001219+00	2026-04-25 07:56:11.001219+00	\N	t
\.


--
-- Data for Name: crm_calendly_connections; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_calendly_connections (id, user_id, calendly_user_uri, calendly_user_email, calendly_user_name, calendly_org_uri, encrypted_access_token, signing_key, webhook_id, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: crm_campaigns; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_campaigns (id, name, subject, html_body, text_body, status, list_id, filter_query, list_ids, style_preset, images, scheduled_at, sent_at, total_recipients, total_sent, total_opened, total_clicked, created_at, goal_id) FROM stdin;
\.


--
-- Data for Name: crm_contact_lists; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_contact_lists (id, contact_id, list_id, created_at) FROM stdin;
\.


--
-- Data for Name: crm_contacts; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_contacts (id, email, name, phone, sms_opt_in, address, source, tags, metadata, ecom_customer_id, total_orders, total_spent, last_order_at, subscribed, subscribed_at, unsubscribed_at, created_at, updated_at, first_order_at, purchased_product_ids, purchased_product_names) FROM stdin;
\.


--
-- Data for Name: crm_events; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_events (id, contact_id, campaign_id, event_type, metadata, created_at, channel, goal_id, flow_id, send_id, event_key) FROM stdin;
\.


--
-- Data for Name: crm_flow_logs; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_flow_logs (id, flow_id, step_id, contact_id, trigger_event, status, metadata, created_at) FROM stdin;
\.


--
-- Data for Name: crm_flow_step_queue; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_flow_step_queue (id, flow_id, contact_id, resume_step_order, run_at, attempts, max_attempts, last_error, event_data, locked_at, locked_by, finished_at, created_at) FROM stdin;
\.


--
-- Data for Name: crm_flow_steps; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_flow_steps (id, flow_id, step_order, action_type, action_config, created_at) FROM stdin;
\.


--
-- Data for Name: crm_flows; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_flows (id, name, trigger_type, trigger_config, is_active, created_at, updated_at, cron_job_name, goal_id) FROM stdin;
422e5ac6-32c8-4949-89a8-59775dd5f1af	Welcome Email	contact.subscribed	{}	f	2026-04-24 05:41:52.408139+00	2026-04-24 05:41:52.408139+00	\N	\N
\.


--
-- Data for Name: crm_goal_actions; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_goal_actions (id, goal_id, action_type, target_table, target_id, status, metadata, created_at) FROM stdin;
\.


--
-- Data for Name: crm_goal_contacts; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_goal_contacts (id, goal_id, contact_id, status, conversation_state, matched_at, last_touched_at, converted_at, conversion_reason, messages_sent, replies_received, insights, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: crm_goal_runs; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_goal_runs (id, goal_id, run_type, status, selection_stats, processing_stats, metadata, error, started_at, completed_at, created_at) FROM stdin;
\.


--
-- Data for Name: crm_goal_work; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_goal_work (id, goal_id, kind, payload, status, not_before, attempts, max_attempts, last_error, locked_at, locked_by, finished_at, created_at) FROM stdin;
\.


--
-- Data for Name: crm_goals; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_goals (id, objective_text, status, category, tags, config, success_criteria, plan, rules, instructions, sender, created_by, last_run_at, last_processed_at, last_contact_match_at, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: crm_lists; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_lists (id, name, description, filter_query, is_dynamic, created_at, goal_id) FROM stdin;
\.


--
-- Data for Name: crm_sends; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".crm_sends (id, goal_id, campaign_id, flow_id, contact_id, direction, source, created_by, status, to_email, from_email, subject, body, draft_body, approved_by, approved_at, mailgun_message_id, in_reply_to, thread_references, idempotency_key, error, metadata, sent_at, locked_at, locked_by, attempts, max_attempts, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: dropoff_screens; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".dropoff_screens (id, screen_name, users_affected, dropoff_pct, reason, severity, created_at, age, time_since_signup, language, region, device) FROM stdin;
2	Booking Friction Reduces Completion	2615	31.80	Lack of clear slot visibility and delayed confirmation significantly lowers booking completion and return rates.	high	2026-04-24 09:48:24.855184+00	All Ages	All Users	All Languages	All Regions	All Devices
3	Technical Errors Trigger Abandonment	1980	26.40	Repeated API errors and slow responses during booking increase abandonment risk by over 2.5x.	medium	2026-04-24 09:48:24.855184+00	All Ages	All Users	All Languages	All Regions	All Devices
4	High Disengagement Risk Signals Drop-off	1542	22.10	Users with low engagement and high predicted disengagement risk are far more likely to abandon workflows.	medium	2026-04-24 09:48:24.855184+00	All Ages	All Users	All Languages	All Regions	All Devices
5	Negative Feedback Pinpoints UX Issues	1208	18.70	Complaints about availability, complexity, and performance align with the highest drop-off points.	medium	2026-04-24 09:48:24.855184+00	All Ages	All Users	All Languages	All Regions	All Devices
1	Early Inaction Drives Drop-off	3840	42.30	Users who don’t complete a key action within their first 3 sessions are 3.2x more likely to drop off.	high	2026-04-24 09:48:24.855184+00	All Ages	All Users	All Languages	All Regions	All Devices
\.


--
-- Data for Name: error_events; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".error_events (id, "timestamp", type, message, endpoint, device, region, patients_affected, user_id, created_at) FROM stdin;
c0e4525f-558e-459e-9b80-f4bf045dbaca	2026-04-19 03:56:42.073852+00	Network Error	503 Service Unavailable	/api/appointments	iOS App	Riyadh (Central)	19	\N	2026-04-24 09:28:16.568003+00
826bdde9-eb2d-48d3-bed4-c5417e407ecd	2026-04-20 23:39:03.968906+00	Network Error	Invalid Response Format	/api/auth/login	iOS App	Madinah (Western / North-West)	7	\N	2026-04-24 09:28:16.568003+00
78b7af19-8e8d-4167-a94e-8f60236b87eb	2026-04-21 22:09:15.606088+00	Timeout	503 Service Unavailable	/api/lab-results	iOS App	Madinah (Western / North-West)	4	\N	2026-04-24 09:28:16.568003+00
9884e702-5c46-4067-b64a-a9215539927d	2026-04-24 08:58:59.163307+00	Auth Error	Connection Refused	/api/appointments	Android App	Riyadh (Central)	5	\N	2026-04-24 09:28:16.568003+00
658ed145-dc68-4c71-a14f-5061a51c5045	2026-04-18 22:43:19.959342+00	API Failure	500 Internal Server Error	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-24 09:28:16.568003+00
329b8c5f-20ca-4f7b-98e7-8e56c3464897	2026-04-21 02:30:15.822291+00	Timeout	Invalid Response Format	/api/medications	iOS App	Riyadh (Central)	6	\N	2026-04-24 09:28:16.568003+00
60261fe4-ffb9-4dee-a332-1d19b0a5064f	2026-04-22 02:42:22.932628+00	Timeout	Invalid Response Format	/api/lab-results	iOS App	Riyadh (Central)	2	\N	2026-04-24 09:28:16.568003+00
ee31e96f-7c9d-49f9-bcf3-1e5b9c9e75ee	2026-04-22 05:06:02.776433+00	App Error	Invalid Response Format	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-24 09:28:16.568003+00
fa561789-a87c-4069-8299-b97e4df4acaf	2026-04-20 08:24:35.523844+00	API Failure	Network Error	/api/notifications	Android App	Jeddah (Western)	1	\N	2026-04-24 09:28:16.568003+00
67ac3729-f8b1-4695-ad22-b732b64225c7	2026-04-21 17:22:56.595103+00	Network Error	Network Error	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-24 09:28:16.568003+00
515a6408-95cf-4d39-bf95-807fd7854cff	2026-04-23 19:29:26.603183+00	Network Error	Connection Refused	/api/auth/refresh	iOS App	Madinah (Western / North-West)	4	\N	2026-04-24 09:28:16.568003+00
6c2f3540-f314-47a2-8c0f-e7a755c3b2dd	2026-04-24 20:32:14.992+00	Network Error	500 Internal Server Error	/api/lab-results	Android App	Jeddah (Western)	16	\N	2026-05-12 05:00:00+00
48702902-c2d9-49a7-9ce2-6e462e4f5318	2026-04-24 20:54:08.183+00	Validation Error	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-05-12 05:00:00+00
d52e8d73-f8aa-465f-b5b4-cb22a31ea8d2	2026-04-24 20:54:38.759+00	Auth Error	500 Internal Server Error	/api/medications	iOS App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
34c504eb-23f2-489f-a455-0b54b2027e99	2026-04-24 22:19:52.346+00	Network Error	Null Reference Exception - Medications	/api/medications	iOS App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
d3297074-82d4-439e-a83a-8d770a6afe94	2026-04-24 22:29:41.609+00	Network Error	500 Internal Server Error	/api/prescriptions	iOS App	Madinah (Western / North-West)	19	\N	2026-05-12 05:00:00+00
4c6aa26a-801f-47d8-812d-ec2f38cb16b6	2026-04-24 22:32:51.971+00	Validation Error	Invalid Token - /api/auth/refresh	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-05-12 05:00:00+00
827599fb-b04c-4234-a4e2-23f63ddba7af	2026-04-22 01:06:40.631849+00	Auth Error	Connection Refused	/api/auth/login	Android App	Jeddah (Western)	18	\N	2026-04-24 09:28:16.568003+00
a257854a-163e-44e9-9aae-51c52b4165f8	2026-04-24 22:38:28.009+00	API Failure	Invalid Response Format	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-05-12 05:00:00+00
70ebbe78-bccc-4dc3-ae4e-37636a085ebe	2026-04-22 12:20:17.912706+00	Validation Error	Connection Refused	/api/medications	iOS App	Riyadh (Central)	6	\N	2026-04-24 09:28:16.568003+00
23ac4b5d-da94-41ed-a31b-60a03d2f2fe2	2026-04-24 23:09:55.604+00	API Failure	503 Service Unavailable	/api/appointments	iOS App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
e0685806-77e3-4d2c-940c-865aeaaa8cac	2026-04-22 22:28:54.300421+00	Validation Error	503 Service Unavailable	/api/lab-results	iOS App	Jeddah (Western)	10	\N	2026-04-24 09:28:16.568003+00
0db649f2-f0dd-4e87-9906-3db960a88245	2026-04-17 18:04:05.718948+00	API Failure	Invalid Response Format	/api/auth/refresh	Android App	Madinah (Western / North-West)	2	\N	2026-04-24 09:28:16.568003+00
cd4dc7ee-74c9-4735-bdb8-88024a00ce94	2026-04-23 13:12:48.34952+00	App Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Riyadh (Central)	3	\N	2026-04-24 09:28:16.568003+00
527edf19-1b0f-4ad6-a063-0fbd2fe12c43	2026-04-18 12:38:34.420627+00	API Failure	400 Bad Request	/api/auth/refresh	iOS App	Riyadh (Central)	16	\N	2026-04-24 09:28:16.568003+00
3b92d3b6-860d-4710-bc97-253f7ece1980	2026-04-24 05:21:20.620298+00	App Error	400 Bad Request	/api/prescriptions	Android App	Riyadh (Central)	16	\N	2026-04-24 09:28:16.568003+00
da17138a-d84c-48ff-a30f-74593e6bd762	2026-04-21 17:14:32.670363+00	App Error	Connection Refused	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-24 09:28:16.568003+00
1f91a77e-0576-4ac3-9990-c0528a3240a8	2026-04-23 08:23:20.315181+00	Auth Error	Invalid Response Format	/api/appointments	iOS App	Jeddah (Western)	5	\N	2026-04-24 09:28:16.568003+00
d36cc3a6-7db8-491d-8d2a-6e24e7529e3a	2026-04-24 07:17:45.557852+00	Auth Error	Invalid Response Format	/api/auth/refresh	Android App	Madinah (Western / North-West)	4	\N	2026-04-24 09:28:16.568003+00
5da92c92-7157-4ad0-83d5-56bca8465a9a	2026-04-20 13:40:09.365875+00	Validation Error	500 Internal Server Error	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-24 09:28:16.568003+00
d3a1ed2f-6093-478c-81f0-367a6ede302e	2026-04-22 22:08:16.112174+00	Auth Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Jeddah (Western)	20	\N	2026-04-24 09:28:16.568003+00
0466f65d-0a17-4059-b727-628a7e995122	2026-04-21 20:57:59.854119+00	Auth Error	Request Timeout	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-24 09:28:16.568003+00
3cbf3fe9-c588-4950-901a-a4d2c6f53143	2026-04-23 09:04:06.234592+00	App Error	400 Bad Request	/api/notifications	iOS App	Jeddah (Western)	20	\N	2026-04-24 09:28:16.568003+00
573505d0-e2df-4c97-9140-4c24afc454e3	2026-04-23 23:59:27.624401+00	App Error	500 Internal Server Error	/api/appointments	iOS App	Riyadh (Central)	16	\N	2026-04-24 09:28:16.568003+00
021ca2c4-9b2c-4a6f-93f1-b6c93c045423	2026-04-19 20:35:22.289387+00	App Error	Invalid Response Format	/api/patients	Android App	Madinah (Western / North-West)	12	\N	2026-04-24 09:28:16.568003+00
b9996dfb-02e4-407c-975c-d2e7f764e03a	2026-04-20 14:54:03.381678+00	Network Error	Request Timeout	/api/appointments	Android App	Riyadh (Central)	9	\N	2026-04-24 09:28:16.568003+00
a7f2eab4-49f9-4229-85da-4bf96933e60c	2026-04-19 17:41:19.506792+00	Validation Error	Connection Refused	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-24 09:28:16.568003+00
5cebffa1-6767-4f1a-a5d7-09c273067eb0	2026-04-22 13:09:52.689705+00	Auth Error	500 Internal Server Error	/api/patients	iOS App	Riyadh (Central)	3	\N	2026-04-24 09:28:16.568003+00
8a220b72-31cc-4a54-b26d-cd6da15a3adb	2026-04-22 18:17:12.828699+00	Timeout	Invalid Response Format	/api/medications	Android App	Riyadh (Central)	11	\N	2026-04-24 09:28:16.568003+00
891bddfa-082d-47c6-88b1-4e7da0105648	2026-04-19 10:21:37.68718+00	Auth Error	Connection Refused	/api/lab-results	Android App	Jeddah (Western)	16	\N	2026-04-24 09:28:16.568003+00
0e6874d1-dfc5-413b-8cc4-06e7e1028c5d	2026-04-22 12:42:29.868045+00	App Error	503 Service Unavailable	/api/notifications	iOS App	Madinah (Western / North-West)	1	\N	2026-04-24 09:28:16.568003+00
53c04e18-bf16-4ada-9642-bfdd675150cc	2026-04-21 21:45:42.253412+00	Network Error	Network Error	/api/auth/refresh	iOS App	Riyadh (Central)	7	\N	2026-04-24 09:28:16.568003+00
493afed7-14e7-4b45-a3f2-6a7f5d92c678	2026-04-22 14:14:23.710459+00	Network Error	Request Timeout	/api/patients	Android App	Riyadh (Central)	2	\N	2026-04-24 09:28:16.568003+00
a43a75ff-85d0-4500-a4d8-e2273397739d	2026-04-19 17:13:27.240069+00	Timeout	400 Bad Request	/api/auth/refresh	Android App	Riyadh (Central)	15	\N	2026-04-24 09:28:16.568003+00
965bbc76-a6a6-499b-8444-142ba938860b	2026-04-20 15:36:23.763927+00	App Error	Connection Refused	/api/prescriptions	iOS App	Jeddah (Western)	4	\N	2026-04-24 09:28:16.568003+00
d605172f-1114-43dd-bf90-9067d954fcc6	2026-04-20 01:00:50.378981+00	Timeout	503 Service Unavailable	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-24 09:28:16.568003+00
2e43b62b-47e2-4ac5-aa50-4e1d34382e46	2026-04-19 21:25:45.831043+00	App Error	Null Reference Exception - Medications	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-24 09:28:16.568003+00
4764f480-aa42-4b75-916b-b5bd219382d0	2026-04-20 09:12:44.128015+00	Network Error	Null Reference Exception - Medications	/api/patients	iOS App	Jeddah (Western)	11	\N	2026-04-24 09:28:16.568003+00
5acc9844-2a65-414b-aba7-43026b346ce1	2026-04-19 11:20:42.335015+00	Validation Error	500 Internal Server Error	/api/auth/refresh	iOS App	Madinah (Western / North-West)	4	\N	2026-04-24 09:28:16.568003+00
cd0e8d1b-9ca4-4f34-a2d4-acacb468af55	2026-04-19 04:14:10.152602+00	App Error	Network Error	/api/auth/refresh	Android App	Riyadh (Central)	14	\N	2026-04-24 09:28:16.568003+00
397e3bef-7e20-4c3d-9b22-c81581f7ae0c	2026-04-19 06:06:22.873087+00	Timeout	Invalid Response Format	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-24 09:28:16.568003+00
ac0f0a71-7e70-4725-b4c6-32bb8a5c72c4	2026-04-22 20:54:46.872518+00	Auth Error	503 Service Unavailable	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-24 09:28:16.568003+00
7d8d6b1d-d501-4d50-8c0b-31407d885c69	2026-04-24 23:21:37.649+00	API Failure	Network Error	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-05-12 05:00:00+00
22435b26-e886-4bea-95d6-c5999c6f1cb3	2026-04-17 13:00:07.576034+00	Timeout	Invalid Response Format	/api/notifications	Android App	Riyadh (Central)	16	\N	2026-04-24 09:28:16.568003+00
090963a9-8801-49c4-8cef-04b4996b9722	2026-04-22 18:24:38.779407+00	Auth Error	400 Bad Request	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-24 09:28:16.568003+00
42ac9315-3c70-465c-b736-2cd4bfd9a684	2026-04-24 23:56:08.391+00	Network Error	Request Timeout	/api/medications	iOS App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
430c7f2b-958a-4b5d-b3b7-fc7e255d523c	2026-04-24 23:58:42.254+00	Timeout	500 Internal Server Error	/api/patients	iOS App	Jeddah (Western)	6	\N	2026-05-12 05:00:00+00
db1c5134-b628-4421-aef1-af76cceffeaa	2026-04-25 00:03:41.3+00	API Failure	Connection Refused	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-05-12 05:00:00+00
df0504cb-b597-4538-9963-734109b836bf	2026-04-25 00:11:58.898+00	Auth Error	Connection Refused	/api/auth/refresh	iOS App	Riyadh (Central)	20	\N	2026-05-12 05:00:00+00
de42673c-1da3-414b-9242-f82ad7c67222	2026-04-24 03:31:29.330872+00	App Error	400 Bad Request	/api/patients	iOS App	Jeddah (Western)	3	\N	2026-04-24 09:28:16.568003+00
bc19459f-b22b-4fa6-990f-7aa69e75532d	2026-04-20 21:48:33.949145+00	Network Error	500 Internal Server Error	/api/patients	iOS App	Madinah (Western / North-West)	10	\N	2026-04-24 09:28:16.568003+00
68bd23b8-5417-4f68-a0a7-63094c10d358	2026-04-25 01:12:06.271+00	Timeout	500 Internal Server Error	/api/auth/refresh	Android App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
23df83fa-630a-4e2e-919e-6f27aaab8b44	2026-04-22 14:01:33.531572+00	API Failure	503 Service Unavailable	/api/auth/login	iOS App	Jeddah (Western)	11	\N	2026-04-24 09:28:16.568003+00
fd441789-c379-41fc-8a89-70a6dd37671c	2026-04-25 01:25:36.558+00	Network Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
9472e39e-6f39-4d87-ba2a-555cf52c23da	2026-04-25 01:55:19.379+00	Auth Error	500 Internal Server Error	/api/auth/refresh	iOS App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
8b845538-a3f8-4079-9493-befd0137780f	2026-04-21 00:56:54.071969+00	API Failure	Invalid Response Format	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-24 09:28:16.568003+00
50603083-67f6-42d9-ba55-8d4d7cc8f795	2026-04-22 16:35:46.301659+00	App Error	503 Service Unavailable	/api/appointments	iOS App	Jeddah (Western)	3	\N	2026-04-24 09:28:16.568003+00
c4bbab33-f3bb-412f-b21b-b521463e9d32	2026-04-25 02:00:43.271+00	App Error	400 Bad Request	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-05-12 05:00:00+00
e82561f5-3907-49bb-965d-95c965bd7282	2026-04-19 02:07:41.230156+00	Network Error	Invalid Response Format	/api/notifications	Android App	Madinah (Western / North-West)	8	\N	2026-04-24 09:28:16.568003+00
79a52a6d-6c9c-453b-9a72-75082a74aa17	2026-04-25 02:24:13.823+00	Validation Error	Null Reference Exception - Medications	/api/patients	iOS App	Madinah (Western / North-West)	4	\N	2026-05-12 05:00:00+00
897b76ba-1de0-4603-b8c8-a20f840b5e0d	2026-04-25 02:30:16.519+00	Network Error	Network Error	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-05-12 05:00:00+00
d3a20bb8-0289-4cff-8340-97a49aa9fccd	2026-04-20 02:32:54.476154+00	Network Error	Invalid Response Format	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-24 09:28:16.568003+00
c4a2d6bd-605d-431b-b175-4681f8469777	2026-04-18 11:38:49.26181+00	API Failure	Connection Refused	/api/lab-results	iOS App	Riyadh (Central)	7	\N	2026-04-24 09:28:16.568003+00
52e18d86-01b2-4fae-865e-11717e329389	2026-04-18 10:15:44.270984+00	Timeout	Invalid Response Format	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-24 09:28:16.568003+00
abeeba29-2b0b-493c-ae2e-d8623977d41a	2026-04-22 05:11:26.256402+00	App Error	Request Timeout	/api/lab-results	Android App	Jeddah (Western)	20	\N	2026-04-24 09:28:16.568003+00
eaee1703-9962-47a3-b199-2a301a4fec1b	2026-04-17 17:01:44.98884+00	Auth Error	503 Service Unavailable	/api/lab-results	Android App	Jeddah (Western)	20	\N	2026-04-24 09:28:16.568003+00
f625cb5c-c2a3-49e0-b2cf-5f776fc44091	2026-04-21 23:46:09.116808+00	Timeout	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-24 09:28:16.568003+00
5691c56c-8f80-4c25-861b-6897fbebdf38	2026-04-17 17:11:42.223472+00	App Error	Invalid Response Format	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-24 09:28:16.568003+00
9241a6d1-e8ed-4950-85c1-e142c500026c	2026-04-22 15:47:17.897205+00	API Failure	503 Service Unavailable	/api/appointments	iOS App	Riyadh (Central)	5	\N	2026-04-24 09:28:16.568003+00
b8650542-a09d-49c3-95fe-6f5706f8c863	2026-04-19 15:27:05.742353+00	Validation Error	Network Error	/api/patients	iOS App	Riyadh (Central)	12	\N	2026-04-24 09:28:16.568003+00
35720c77-b04f-44d9-a7be-b507b71ba9a0	2026-04-24 05:44:17.856075+00	Timeout	503 Service Unavailable	/api/lab-results	iOS App	Madinah (Western / North-West)	8	\N	2026-04-24 09:28:16.568003+00
c5e1d788-8a8d-427b-9641-a42110d2b109	2026-04-21 07:30:34.495227+00	Auth Error	Network Error	/api/auth/refresh	iOS App	Riyadh (Central)	2	\N	2026-04-24 09:28:16.568003+00
f1adfc42-0dca-456e-bb12-c4b20ce003ef	2026-04-21 14:20:15.784425+00	Validation Error	Request Timeout	/api/prescriptions	Android App	Riyadh (Central)	15	\N	2026-04-24 09:28:16.568003+00
97a74eb9-4bfa-4b96-bb72-5a1b1aeb3818	2026-04-21 09:32:36.207629+00	Network Error	503 Service Unavailable	/api/auth/refresh	iOS App	Jeddah (Western)	10	\N	2026-04-24 09:28:16.568003+00
2461842a-699c-46f3-b7dc-c67c1aaaf858	2026-04-22 14:00:39.188418+00	Timeout	Connection Refused	/api/patients	iOS App	Jeddah (Western)	11	\N	2026-04-24 09:28:16.568003+00
5d194a29-3158-4ec7-94a2-09b132e99f2d	2026-04-23 11:18:31.424487+00	Timeout	Network Error	/api/lab-results	iOS App	Madinah (Western / North-West)	15	\N	2026-04-24 09:28:16.568003+00
11555e7c-daad-4d20-91ee-3c1f3b3d77a1	2026-04-19 11:19:41.636666+00	App Error	Request Timeout	/api/medications	iOS App	Riyadh (Central)	10	\N	2026-04-24 09:28:16.568003+00
501cadda-2a7d-4eb9-ba2a-373644781616	2026-04-21 09:39:37.792739+00	App Error	Invalid Response Format	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-24 09:28:16.568003+00
a3510d66-0ce5-4f6f-9a07-9353aa664ebd	2026-04-21 15:36:53.144761+00	Auth Error	Request Timeout	/api/patients	iOS App	Madinah (Western / North-West)	8	\N	2026-04-24 09:28:16.568003+00
ad29c906-b479-4d21-975e-1e19f66ccf2b	2026-04-20 13:55:59.497758+00	Timeout	503 Service Unavailable	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-24 09:28:16.568003+00
f1216d89-3bb9-4053-bc97-e89a29b8d47f	2026-04-20 19:01:04.173471+00	API Failure	Network Error	/api/patients	Android App	Jeddah (Western)	4	\N	2026-04-24 09:28:16.568003+00
a2ffd2be-f2ce-4c85-8460-8fda69b379ec	2026-04-17 17:48:01.066424+00	App Error	500 Internal Server Error	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-24 09:28:16.568003+00
c78180e7-bf26-4eb4-b6da-269a13609a3f	2026-04-18 01:23:34.222821+00	Auth Error	Network Error	/api/notifications	Android App	Jeddah (Western)	18	\N	2026-04-24 09:28:16.568003+00
674fb204-c705-429c-9cdb-43ccac6c4be2	2026-04-20 13:05:19.103846+00	Network Error	Connection Refused	/api/auth/login	Android App	Madinah (Western / North-West)	15	\N	2026-04-24 09:28:16.568003+00
b9a488c3-4eb5-4c83-af13-4d0a16ac231a	2026-04-18 16:32:07.299825+00	Network Error	Connection Refused	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-24 09:28:16.568003+00
f798b4e4-c755-4328-a9aa-1f5eef8dc194	2026-04-23 08:46:07.052247+00	API Failure	400 Bad Request	/api/appointments	Android App	Madinah (Western / North-West)	15	\N	2026-04-24 09:28:16.568003+00
20b4d597-6f70-45e7-a79f-c050b22ccf2d	2026-04-18 09:34:41.441371+00	Auth Error	Invalid Response Format	/api/auth/refresh	Android App	Jeddah (Western)	2	\N	2026-04-24 09:28:16.568003+00
cadb8d6a-be1e-4be3-a848-9ef1e2f09b18	2026-04-18 23:50:47.847513+00	App Error	500 Internal Server Error	/api/lab-results	Android App	Riyadh (Central)	16	\N	2026-04-24 09:28:16.568003+00
be8b32c1-7d71-401d-b4b1-a0bb5e0065c6	2026-04-22 19:21:32.764516+00	Timeout	400 Bad Request	/api/notifications	Android App	Jeddah (Western)	7	\N	2026-04-24 09:28:16.568003+00
566c2251-b8ca-442e-af52-a5a09bb4f29d	2026-04-17 16:51:53.336452+00	API Failure	Connection Refused	/api/appointments	Android App	Riyadh (Central)	5	\N	2026-04-24 09:28:16.568003+00
00893732-14fd-408a-9796-466f72fd65ca	2026-04-19 23:29:59.337292+00	API Failure	Request Timeout	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-24 09:28:16.568003+00
dc4eae11-f2e6-42df-8ef8-7734b6e7019b	2026-04-19 12:53:37.537827+00	Timeout	400 Bad Request	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-24 09:28:16.568003+00
770a2e12-0c16-4970-b007-f22baca6fadd	2026-04-18 19:13:05.272009+00	API Failure	500 Internal Server Error	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-24 09:28:16.568003+00
6b2252f6-337d-45d7-a173-980d39994684	2026-04-21 11:05:41.707562+00	API Failure	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-24 09:28:16.568003+00
bdd98267-2f19-44fe-a102-e0db47d1b107	2026-04-22 02:04:31.138218+00	App Error	Null Reference Exception - Medications	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-24 09:28:16.568003+00
e46af794-075f-4254-a486-b800d33419ef	2026-04-20 13:06:39.141528+00	App Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Madinah (Western / North-West)	18	\N	2026-04-24 09:28:16.568003+00
8bfa93e1-7335-4bff-afe4-7feedb00fab3	2026-04-20 13:04:29.625829+00	Timeout	500 Internal Server Error	/api/notifications	iOS App	Riyadh (Central)	3	\N	2026-04-24 09:28:16.568003+00
c71ff1e5-0cd0-4657-a430-96c4832fb005	2026-04-18 05:05:39.832208+00	API Failure	400 Bad Request	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-24 09:28:16.568003+00
7aa43c9c-a932-412c-b525-ac889aa1531d	2026-04-18 13:35:30.112151+00	Validation Error	Null Reference Exception - Medications	/api/notifications	Android App	Riyadh (Central)	11	\N	2026-04-24 09:28:16.568003+00
8cb7d749-8780-4b70-9b22-8293ed893bff	2026-04-22 11:42:55.168854+00	Validation Error	500 Internal Server Error	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-24 09:28:16.568003+00
7999dcb2-a257-4a8b-9828-f2574de06db5	2026-04-19 02:25:28.969027+00	App Error	500 Internal Server Error	/api/auth/login	iOS App	Riyadh (Central)	6	\N	2026-04-24 09:28:16.568003+00
11bb49bf-19d0-49c5-bbb0-edf9be1a9840	2026-04-23 20:19:39.670067+00	Timeout	Connection Refused	/api/notifications	iOS App	Jeddah (Western)	15	\N	2026-04-24 09:28:16.568003+00
2c8a812b-9759-4a19-a623-8c86abd5d68d	2026-04-25 02:55:14.26+00	Network Error	400 Bad Request	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-05-12 05:00:00+00
f0b3fcd9-11ec-4ef8-8521-d7224030a3a4	2026-04-23 11:13:57.042601+00	API Failure	503 Service Unavailable	/api/notifications	Android App	Jeddah (Western)	4	\N	2026-04-24 09:28:16.568003+00
07a4991e-99a1-4f8d-9019-167fc12c0932	2026-04-25 03:40:07.734+00	Auth Error	500 Internal Server Error	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-05-12 05:00:00+00
43f3aae1-0e6e-46bc-b93b-bf1a1f2a3743	2026-04-25 03:46:56.885+00	API Failure	503 Service Unavailable	/api/lab-results	Android App	Riyadh (Central)	13	\N	2026-05-12 05:00:00+00
1248d0e9-0ad7-4e73-934a-b9cf3fc58075	2026-04-25 03:50:21.98+00	Auth Error	Invalid Response Format	/api/auth/login	Android App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
df0bbcb0-f4ca-4282-9e4e-755bbbb1ec7c	2026-04-25 03:59:06.141+00	App Error	Request Timeout	/api/auth/login	iOS App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
6d2fd143-3273-43ec-9e55-d8590142a7af	2026-04-25 04:20:21.841+00	Network Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Riyadh (Central)	7	\N	2026-05-12 05:00:00+00
266967f9-91a6-4966-9bde-84acc39c070f	2026-04-22 16:22:34.909525+00	Auth Error	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Jeddah (Western)	19	\N	2026-04-24 09:28:16.568003+00
dfa08157-5bcd-4672-8de4-70593e638ffe	2026-04-25 04:33:04.688+00	Auth Error	500 Internal Server Error	/api/medications	iOS App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
ae26c13c-e76c-4757-866c-a30cd1d0c704	2026-04-18 22:46:06.891113+00	Auth Error	Connection Refused	/api/medications	Android App	Jeddah (Western)	20	\N	2026-04-24 09:28:16.568003+00
b3db795e-181a-49cc-988f-4059cc07dfe6	2026-04-18 19:10:55.879547+00	Auth Error	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Jeddah (Western)	12	\N	2026-04-24 09:28:16.568003+00
a736e017-8ecc-4f45-9f81-d85e79835d30	2026-04-25 04:39:55.285+00	Validation Error	Request Timeout	/api/medications	iOS App	Jeddah (Western)	8	\N	2026-05-12 05:00:00+00
c39bb522-0eb6-4df1-90bd-0ae5cc052511	2026-04-18 21:33:11.091243+00	Validation Error	Invalid Response Format	/api/appointments	iOS App	Jeddah (Western)	11	\N	2026-04-24 09:28:16.568003+00
8062920a-edb2-4b65-984d-67f025e44677	2026-04-23 14:24:07.788854+00	Timeout	503 Service Unavailable	/api/medications	iOS App	Jeddah (Western)	2	\N	2026-04-24 09:28:16.568003+00
a8cc2eca-7b1b-4bb9-a3ff-a73793ec0a26	2026-04-22 23:18:23.039+00	App Error	400 Bad Request	/api/prescriptions	iOS App	Jeddah (Western)	5	\N	2026-04-24 09:28:16.568003+00
9b864e9e-b307-47f6-8746-3f2255f4e633	2026-04-25 04:54:47.167+00	API Failure	400 Bad Request	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-05-12 05:00:00+00
378315c6-2745-4fa5-a6e8-81ae0664e02a	2026-04-20 17:47:12.75821+00	Timeout	Invalid Token - /api/auth/refresh	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-24 09:28:16.568003+00
274dd7b0-2bf4-48e1-bd24-adb8610e53cb	2026-04-23 17:21:03.566138+00	API Failure	Request Timeout	/api/lab-results	iOS App	Madinah (Western / North-West)	6	\N	2026-04-24 09:28:16.568003+00
9bf0a240-3180-4723-802a-99b68853cd98	2026-04-24 08:20:42.182392+00	Network Error	503 Service Unavailable	/api/prescriptions	iOS App	Riyadh (Central)	19	\N	2026-04-24 09:28:16.568003+00
fed04623-7ea9-4d8d-ab24-b1644441221a	2026-04-21 03:49:57.037503+00	Timeout	503 Service Unavailable	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-24 09:28:16.568003+00
ce9b94de-6ceb-4324-97df-416119ac2884	2026-04-18 19:50:40.871796+00	API Failure	Connection Refused	/api/lab-results	iOS App	Jeddah (Western)	16	\N	2026-04-24 09:28:16.568003+00
dbec14bb-120b-4dab-a34b-926c2374c6ab	2026-04-21 07:03:52.656402+00	Timeout	400 Bad Request	/api/medications	iOS App	Madinah (Western / North-West)	20	\N	2026-04-24 09:28:16.568003+00
71798163-de6f-4124-ab17-b21fcbde426e	2026-04-18 11:41:20.271165+00	API Failure	Network Error	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-24 09:28:16.568003+00
f18ad2a5-209e-4296-a76a-5903e67fa28d	2026-04-25 04:54:52.486+00	App Error	Invalid Response Format	/api/patients	Android App	Madinah (Western / North-West)	13	\N	2026-05-12 05:00:00+00
63c4dc63-c498-46a5-952f-5cc8742e73e8	2026-04-25 05:37:44.118+00	Network Error	Null Reference Exception - Medications	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-05-12 05:00:00+00
5e8b1fa3-90a3-427e-bff8-cf470e6735a5	2026-04-18 16:50:14.146507+00	Network Error	Invalid Response Format	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-24 09:28:16.568003+00
fc0020cd-debe-41b0-9971-55b649200c51	2026-04-21 11:45:12.01611+00	Validation Error	Network Error	/api/prescriptions	iOS App	Madinah (Western / North-West)	18	\N	2026-04-24 09:28:16.568003+00
33f6b3d4-27f4-4eac-b33e-75e5145a39ff	2026-04-23 10:07:08.820444+00	Validation Error	Connection Refused	/api/notifications	iOS App	Jeddah (Western)	10	\N	2026-04-24 09:28:16.568003+00
567ef08a-1f42-4147-afd2-d95c51a1f5f5	2026-04-21 20:06:06.209274+00	App Error	400 Bad Request	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-24 09:28:16.568003+00
2fdd2e38-1f11-4bf3-9420-4d5a837d0073	2026-04-22 20:38:55.811885+00	Timeout	Network Error	/api/auth/refresh	iOS App	Madinah (Western / North-West)	7	\N	2026-04-24 09:28:16.568003+00
5b64f32f-e48a-47d3-9e41-0a13fc928415	2026-04-19 22:27:40.200344+00	Validation Error	400 Bad Request	/api/appointments	iOS App	Madinah (Western / North-West)	14	\N	2026-04-24 09:28:16.568003+00
34349b15-e533-41ac-a96b-71b554da80d1	2026-04-23 09:58:55.273639+00	Validation Error	Invalid Response Format	/api/prescriptions	Android App	Jeddah (Western)	9	\N	2026-04-24 09:28:16.568003+00
0bae26c7-f45d-41c8-9c8e-da1acadc755e	2026-04-18 07:55:42.557397+00	Auth Error	400 Bad Request	/api/notifications	Android App	Jeddah (Western)	11	\N	2026-04-24 09:28:16.568003+00
06d2186f-a15c-4479-8dd4-93630606f901	2026-04-22 05:36:46.948902+00	Validation Error	Request Timeout	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-24 09:28:16.568003+00
fffaafb6-b4d8-4a52-b364-629c0f797d23	2026-04-23 15:27:02.705724+00	Network Error	503 Service Unavailable	/api/prescriptions	Android App	Riyadh (Central)	6	\N	2026-04-24 09:28:16.568003+00
fa906606-d11c-45e2-9b23-eb3e284eff8c	2026-04-17 23:33:43.129625+00	Validation Error	Connection Refused	/api/auth/login	Android App	Madinah (Western / North-West)	7	\N	2026-04-24 09:28:16.568003+00
e5dc850c-dd2a-4a47-9b21-d132cb88dbc0	2026-04-17 18:46:35.150286+00	Auth Error	Invalid Token - /api/auth/refresh	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-24 09:28:16.568003+00
1fdad07b-6f8f-43ee-8a44-5e14bf092c11	2026-04-23 04:38:04.595495+00	API Failure	Invalid Token - /api/auth/refresh	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-24 09:28:16.568003+00
1beca458-206b-49a6-b059-f90d372cf1f7	2026-04-18 14:26:39.200924+00	Network Error	Request Timeout	/api/medications	Android App	Riyadh (Central)	15	\N	2026-04-24 09:28:16.568003+00
a18bf9d4-996f-4c28-beeb-37ddfadd94c3	2026-04-17 13:50:36.777614+00	Network Error	Invalid Response Format	/api/medications	Android App	Jeddah (Western)	14	\N	2026-04-24 09:28:16.568003+00
c3b913b4-771d-4ff1-bae9-ba6652ce8b34	2026-04-25 05:39:20.948+00	API Failure	Network Error	/api/prescriptions	Android App	Madinah (Western / North-West)	7	\N	2026-05-12 05:00:00+00
36555dfb-adf0-49be-8996-8ef887a75ebb	2026-04-18 01:22:38.613479+00	Validation Error	Invalid Response Format	/api/prescriptions	iOS App	Jeddah (Western)	10	\N	2026-04-24 09:28:16.568003+00
a2431e27-4905-4685-b2f1-2c743a0f444c	2026-04-25 06:08:29.473+00	Timeout	Invalid Response Format	/api/patients	iOS App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
41670702-e5e9-4653-9b06-e5352d234b7e	2026-04-21 12:06:34.027958+00	Timeout	Connection Refused	/api/auth/login	Android App	Jeddah (Western)	2	\N	2026-04-24 09:28:16.568003+00
fb9fe0d7-31f9-497e-aa2c-975225d27855	2026-04-23 16:17:24.55749+00	App Error	Invalid Response Format	/api/appointments	iOS App	Jeddah (Western)	7	\N	2026-04-24 09:28:16.568003+00
6676767f-5956-49d1-8b81-bf3335f68269	2026-04-23 02:14:18.318326+00	Timeout	Null Reference Exception - Medications	/api/notifications	iOS App	Madinah (Western / North-West)	12	\N	2026-04-24 09:28:16.568003+00
c31e55f4-52e2-46d4-9de2-9e75f940e64f	2026-04-23 16:32:07.529563+00	Validation Error	Request Timeout	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-24 09:28:16.568003+00
3072a746-77da-47d5-948e-866b8fd2c944	2026-04-18 20:55:34.391508+00	Timeout	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Jeddah (Western)	18	\N	2026-04-24 09:28:16.568003+00
664b6f54-5b66-4460-bc33-f44bee4d892a	2026-04-25 06:08:37.885+00	Network Error	Network Error	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-05-12 05:00:00+00
65b52cab-29b2-4839-80d1-2ea03e9c8ad7	2026-04-25 06:26:46.215+00	API Failure	Invalid Token - /api/auth/refresh	/api/patients	Android App	Jeddah (Western)	7	\N	2026-05-12 05:00:00+00
ec099ecc-ff29-4e89-9352-3c01ff6e4079	2026-04-21 00:52:23.856459+00	Timeout	Network Error	/api/patients	iOS App	Madinah (Western / North-West)	8	\N	2026-04-24 09:28:16.568003+00
e1283687-3176-43d5-93e2-b53f500536b4	2026-04-25 06:32:10.081+00	Timeout	Invalid Response Format	/api/prescriptions	Android App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
c178872b-5e27-4126-9ad4-6b95b9fba904	2026-04-22 10:32:10.523769+00	API Failure	Connection Refused	/api/lab-results	iOS App	Madinah (Western / North-West)	13	\N	2026-04-24 09:28:16.568003+00
93cca2d8-b4be-44cd-9e4e-f1c5146907fc	2026-04-17 13:31:39.980527+00	Validation Error	Connection Refused	/api/auth/refresh	iOS App	Jeddah (Western)	13	\N	2026-04-24 09:28:16.568003+00
b01161b4-0f6d-4420-9b0e-54c9959d8cbf	2026-04-20 23:05:22.345533+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/refresh	iOS App	Madinah (Western / North-West)	16	\N	2026-04-24 09:28:16.568003+00
b3b3fe77-7c4d-44ab-9773-76309e419148	2026-04-20 15:19:18.575942+00	API Failure	500 Internal Server Error	/api/patients	Android App	Madinah (Western / North-West)	20	\N	2026-04-24 09:28:16.568003+00
aa761adb-aef9-49d9-8ec6-8bb743073633	2026-04-25 06:48:10.222+00	Network Error	Null Reference Exception - Medications	/api/appointments	Android App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
d76bc5f0-1bb9-4f91-ad14-6fa2c40b9cc1	2026-04-25 07:06:41.84+00	Timeout	500 Internal Server Error	/api/appointments	iOS App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
3d623ab8-7cfb-489d-800a-7d766c84032d	2026-04-25 07:13:24.373+00	Network Error	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
ae416748-a972-4439-9371-ac1058aca76b	2026-04-21 13:36:35.981018+00	Auth Error	400 Bad Request	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-24 09:28:16.568003+00
2ad143e8-0c40-4109-b41d-925f090d2bbc	2026-04-25 07:15:38.682+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Madinah (Western / North-West)	7	\N	2026-05-12 05:00:00+00
afa265e6-b4db-4c54-8ab8-3ae5252332c1	2026-04-19 09:58:16.554576+00	Validation Error	Connection Refused	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-24 09:28:16.568003+00
74d3f129-bc2c-4d50-bc08-8ae48faf1ee1	2026-04-22 12:52:04.073226+00	App Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-24 09:28:16.568003+00
824ad5cf-03e4-458c-b31b-fd6a67c2c8ca	2026-04-21 08:59:58.229016+00	Timeout	Request Timeout	/api/appointments	iOS App	Madinah (Western / North-West)	2	\N	2026-04-24 09:28:16.568003+00
8e41bc77-9dc1-4441-adc2-514118e50df9	2026-04-21 13:53:53.666158+00	Validation Error	Network Error	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-24 09:28:16.568003+00
db3471d8-5ebf-432f-a35d-adbed2b91af0	2026-04-21 09:39:35.086247+00	Network Error	Invalid Response Format	/api/notifications	Android App	Jeddah (Western)	15	\N	2026-04-24 09:28:16.568003+00
fad4ee47-ccc9-416d-be16-020c0633a4fc	2026-04-20 00:48:14.235959+00	Auth Error	400 Bad Request	/api/prescriptions	Android App	Riyadh (Central)	1	\N	2026-04-24 09:28:16.568003+00
e2ed3df3-33d2-43f6-bbcc-6e7237e22a93	2026-04-21 13:23:13.453893+00	Validation Error	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-24 09:28:16.568003+00
3f4fd394-d7b8-4efb-9241-c55f1be1207b	2026-04-21 14:38:11.427869+00	Timeout	Invalid Response Format	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-24 09:28:16.568003+00
1e7969df-c9de-45d8-865e-6a264e2dcc4e	2026-04-23 12:24:28.246452+00	Auth Error	503 Service Unavailable	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-24 09:28:16.568003+00
6a477b8a-bfa1-47eb-8013-5cc334351408	2026-04-17 10:24:22.114841+00	Network Error	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Jeddah (Western)	9	\N	2026-04-24 09:28:16.568003+00
4b449291-bffb-4347-89a0-42c77a45ac41	2026-04-17 19:12:01.186135+00	Auth Error	Null Reference Exception - Medications	/api/patients	iOS App	Jeddah (Western)	9	\N	2026-04-24 09:28:16.568003+00
fa9d39f9-f710-44a9-b380-bc27a125273b	2026-04-18 04:32:17.622858+00	Auth Error	500 Internal Server Error	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-24 09:28:16.568003+00
6b880876-3120-42f6-ab69-3f57e4b28a06	2026-04-24 06:43:13.806839+00	App Error	Null Reference Exception - Medications	/api/medications	iOS App	Madinah (Western / North-West)	10	\N	2026-04-24 09:28:16.568003+00
8fe8a01b-dc99-405c-902f-aa4889f9d5c9	2026-04-24 06:14:15.925312+00	Auth Error	Invalid Response Format	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-24 09:28:16.568003+00
2048493c-c6fe-4a18-81a0-38e5ea3f7639	2026-04-23 20:22:36.542045+00	Network Error	503 Service Unavailable	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-24 09:28:16.568003+00
52f0b522-60b3-4751-a439-e67817d40006	2026-04-21 12:26:57.929552+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Jeddah (Western)	20	\N	2026-04-24 09:28:16.568003+00
78607cc6-d1c6-4b8a-aa8c-442eb45afc68	2026-04-19 16:29:15.735444+00	Validation Error	Invalid Response Format	/api/lab-results	Android App	Riyadh (Central)	9	\N	2026-04-24 09:28:16.568003+00
b5f6615c-367d-426d-a018-b6b720d25c74	2026-04-20 18:00:25.608872+00	Validation Error	Invalid Response Format	/api/lab-results	iOS App	Jeddah (Western)	7	\N	2026-04-24 09:28:16.568003+00
2afeb24f-1b02-4339-a37b-06a6e47cc1c0	2026-04-19 02:44:18.728362+00	Network Error	Invalid Response Format	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-24 09:28:16.568003+00
bce8f20d-4c77-4cf7-bd7f-ba5e702d9361	2026-04-18 22:52:27.680373+00	Timeout	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Riyadh (Central)	9	\N	2026-04-24 09:28:16.568003+00
7ca043ba-4dd8-4e03-b466-122a4580cde2	2026-04-20 23:41:40.668763+00	App Error	400 Bad Request	/api/auth/refresh	Android App	Madinah (Western / North-West)	10	\N	2026-04-24 09:28:16.568003+00
b1af8340-b09c-4457-832c-bfd5ded6fa42	2026-04-17 10:02:20.730332+00	API Failure	Null Reference Exception - Medications	/api/appointments	Android App	Riyadh (Central)	6	\N	2026-04-24 09:28:16.568003+00
109a8421-c5ae-4b5e-b58e-b05c0ec40f2a	2026-04-21 23:04:21.922156+00	Validation Error	400 Bad Request	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-24 09:28:16.568003+00
3fe16095-2fe1-4d6b-acbc-2ff21708e94a	2026-04-21 07:52:53.945818+00	App Error	Null Reference Exception - Medications	/api/auth/login	Android App	Jeddah (Western)	20	\N	2026-04-24 09:28:16.568003+00
bc464c97-815c-49cd-82d0-b9072e5a88f5	2026-04-17 18:11:30.358829+00	Validation Error	Network Error	/api/medications	Android App	Riyadh (Central)	20	\N	2026-04-24 09:28:16.568003+00
8bb958c3-274e-4753-8863-95f566ed568d	2026-04-19 04:28:09.328458+00	Network Error	Network Error	/api/lab-results	Android App	Madinah (Western / North-West)	11	\N	2026-04-24 09:28:16.568003+00
19b39c44-eb83-44d2-9894-0dbed474bd27	2026-04-21 13:19:36.378613+00	Network Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Madinah (Western / North-West)	1	\N	2026-04-24 09:28:16.568003+00
373f06f0-10d5-4ced-89ef-2f0c3ce2b306	2026-04-25 07:26:20.244+00	Auth Error	400 Bad Request	/api/lab-results	Android App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
13500b25-e43a-4261-a218-763a13cf8480	2026-04-25 08:31:22.618+00	Auth Error	503 Service Unavailable	/api/patients	iOS App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
284356c8-c533-439a-a5a9-60526c473893	2026-04-21 10:46:57.407744+00	Network Error	Null Reference Exception - Medications	/api/appointments	iOS App	Jeddah (Western)	4	\N	2026-04-24 09:28:16.568003+00
cb53aeac-1a67-4fa9-b146-495be6f1a098	2026-04-25 08:42:25.902+00	Network Error	500 Internal Server Error	/api/notifications	Android App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
6b9075c3-29b6-4413-a03b-ea82c484ec42	2026-04-25 09:12:56.899+00	Auth Error	500 Internal Server Error	/api/appointments	iOS App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
860c6109-3ff2-417b-8184-f2371870e4c9	2026-04-17 19:06:16.364649+00	Network Error	Invalid Response Format	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-24 09:28:16.568003+00
27a0896e-ea66-4fb6-a468-bbc7fcdc94c0	2026-04-25 11:18:28.68+00	API Failure	Connection Refused	/api/auth/refresh	Android App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
84c4ae8f-8d7e-4418-984a-5c6b0d8fe57f	2026-04-25 11:25:19.42+00	API Failure	503 Service Unavailable	/api/auth/login	iOS App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
5c7d21d4-22aa-41c0-b8a2-2168212f951c	2026-04-25 11:49:19.353+00	Validation Error	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Jeddah (Western)	19	\N	2026-05-12 05:00:00+00
a6fcc8f2-807a-486f-a8d0-8531fc6531ef	2026-04-25 12:14:06.918+00	Timeout	Request Timeout	/api/patients	Android App	Madinah (Western / North-West)	9	\N	2026-05-12 05:00:00+00
1ab0d979-309f-41f6-a0ea-7cbdd0931f93	2026-04-21 02:21:02.592147+00	Timeout	Request Timeout	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-24 09:28:16.568003+00
f3d30d67-58ef-4336-9f29-6692b4c745ea	2026-04-25 12:37:09.136+00	API Failure	Null Reference Exception - Medications	/api/notifications	Android App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
886bfc10-92a4-448e-a1bb-616eb63df1c8	2026-04-25 13:02:28.541+00	Auth Error	Null Reference Exception - Medications	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-05-12 05:00:00+00
3791e581-8e64-4811-ad98-b18d8f54932c	2026-04-18 00:10:19.354326+00	Network Error	503 Service Unavailable	/api/auth/login	iOS App	Madinah (Western / North-West)	8	\N	2026-04-24 09:28:16.568003+00
d6e236f8-c158-47c6-bd40-2f3c066f1631	2026-04-22 04:31:40.330841+00	Validation Error	Connection Refused	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-24 09:28:16.568003+00
9ce52d17-fe0a-4eb2-b4f9-b2bf74762e6c	2026-04-25 13:13:13.826+00	API Failure	500 Internal Server Error	/api/auth/login	iOS App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
aeb6dac9-4658-44f5-bb6e-744bcf9a456e	2026-04-25 13:41:39.835+00	Network Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
1f280de2-a09f-4705-bdf5-c361eef02020	2026-04-19 21:59:06.474094+00	Network Error	Null Reference Exception - Medications	/api/prescriptions	iOS App	Madinah (Western / North-West)	1	\N	2026-04-24 09:28:16.568003+00
cf888f69-bbcc-42fa-b777-684480ef96f2	2026-04-24 06:01:29.377439+00	Network Error	500 Internal Server Error	/api/auth/login	iOS App	Madinah (Western / North-West)	9	\N	2026-04-24 09:28:16.568003+00
19496d79-63b6-4fea-bcab-36a54053b94e	2026-04-20 19:53:53.797528+00	Auth Error	Connection Refused	/api/patients	iOS App	Riyadh (Central)	8	\N	2026-04-24 09:28:16.568003+00
2a260eae-ae36-4381-92cb-0fd93c00cf57	2026-04-24 08:27:40.111615+00	Timeout	400 Bad Request	/api/medications	iOS App	Madinah (Western / North-West)	19	\N	2026-04-24 09:28:16.568003+00
2b2a1fa1-8635-4335-b3bb-c359d32ae749	2026-04-19 05:36:40.033557+00	Timeout	Connection Refused	/api/appointments	Android App	Riyadh (Central)	9	\N	2026-04-24 09:28:16.568003+00
ba9579a4-022a-4ac5-bbfe-57b74502741d	2026-04-22 17:41:09.185072+00	API Failure	Request Timeout	/api/medications	Android App	Jeddah (Western)	14	\N	2026-04-24 09:28:16.568003+00
0040681b-a3e6-4c99-9750-c067f375790b	2026-04-19 05:36:00.729304+00	API Failure	Request Timeout	/api/patients	iOS App	Madinah (Western / North-West)	15	\N	2026-04-24 09:28:16.568003+00
1cbfdf79-b389-4c6a-ab02-b23ca634f93f	2026-04-20 07:25:22.018333+00	API Failure	Connection Refused	/api/appointments	iOS App	Riyadh (Central)	5	\N	2026-04-24 09:28:16.568003+00
f808c867-3729-493a-a78c-24fa15b972c4	2026-04-22 14:32:26.590951+00	Timeout	Null Reference Exception - Medications	/api/patients	iOS App	Jeddah (Western)	8	\N	2026-04-24 09:28:16.568003+00
aec07276-7f55-49cf-907d-d03f2e65c6b4	2026-04-18 23:04:15.749734+00	Validation Error	Request Timeout	/api/appointments	iOS App	Riyadh (Central)	10	\N	2026-04-24 09:28:16.568003+00
4277325e-5430-40fd-9307-b5fe777a3001	2026-04-19 05:52:56.093602+00	App Error	Invalid Response Format	/api/medications	Android App	Riyadh (Central)	14	\N	2026-04-24 09:28:16.568003+00
d2c02009-71f1-493e-abc3-d953ea1da96a	2026-04-20 05:20:13.835831+00	App Error	Null Reference Exception - Medications	/api/auth/login	iOS App	Madinah (Western / North-West)	15	\N	2026-04-24 09:28:16.568003+00
bc880c72-e4fa-404f-bf9c-4decc6c5d391	2026-04-18 07:48:26.53911+00	Validation Error	Null Reference Exception - Medications	/api/notifications	iOS App	Riyadh (Central)	10	\N	2026-04-24 09:28:16.568003+00
9ce11dbe-073a-44db-b1b2-1e3314bf3340	2026-04-22 23:59:29.148399+00	Auth Error	Request Timeout	/api/medications	Android App	Jeddah (Western)	2	\N	2026-04-24 09:28:16.568003+00
a98fba03-2c51-4102-8078-32ec1380bbc2	2026-04-20 15:00:17.792567+00	Auth Error	Network Error	/api/appointments	Android App	Madinah (Western / North-West)	16	\N	2026-04-24 09:28:16.568003+00
14e57129-c07e-4817-ae19-ee9c3cf082ef	2026-04-23 02:00:45.685903+00	Validation Error	Invalid Response Format	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-24 09:28:16.568003+00
97db6c4a-13b3-43c2-bca4-2163f6b5b03d	2026-04-17 10:45:59.681192+00	Network Error	400 Bad Request	/api/lab-results	Android App	Riyadh (Central)	18	\N	2026-04-24 09:28:16.568003+00
9dddf0d8-85a7-4bb3-999f-8a90f92a4e33	2026-04-22 19:52:46.414702+00	Validation Error	Connection Refused	/api/auth/login	iOS App	Jeddah (Western)	5	\N	2026-04-24 09:28:16.568003+00
0ae0dfaa-e8d9-4538-a788-76e680a2d884	2026-04-18 04:06:27.684269+00	Auth Error	Connection Refused	/api/prescriptions	iOS App	Riyadh (Central)	6	\N	2026-04-24 09:28:16.568003+00
b447500a-4df5-484b-86f7-6bd6167f2ff3	2026-04-19 15:52:49.897945+00	API Failure	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Madinah (Western / North-West)	15	\N	2026-04-24 09:28:16.568003+00
1badfd2f-3082-484a-a040-104369a77207	2026-04-17 18:44:12.441008+00	Auth Error	Connection Refused	/api/prescriptions	iOS App	Riyadh (Central)	8	\N	2026-04-24 09:28:16.568003+00
dc6323f9-5386-489e-bc28-aba3b8a67a73	2026-04-19 09:04:31.127187+00	App Error	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Jeddah (Western)	12	\N	2026-04-24 09:28:16.568003+00
0bd137aa-0209-46f5-8572-17447aa5b759	2026-04-21 04:28:26.897113+00	Timeout	Connection Refused	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-24 09:28:16.568003+00
35beadf9-f3a4-4879-9be2-9b8486a957fc	2026-04-23 17:08:51.469357+00	API Failure	500 Internal Server Error	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-24 09:28:16.568003+00
073f6e2b-3aac-4cec-b3ed-51161c6628f0	2026-04-21 01:51:00.246427+00	App Error	Connection Refused	/api/notifications	Android App	Riyadh (Central)	18	\N	2026-04-24 09:28:16.568003+00
f0e11521-d535-4dd2-ba0f-5fbfec20ab39	2026-04-19 08:54:33.890249+00	API Failure	Invalid Response Format	/api/prescriptions	Android App	Riyadh (Central)	20	\N	2026-04-24 09:28:16.568003+00
4ee1656a-fa85-4282-813d-483d0346c1f9	2026-04-24 00:39:14.561112+00	Network Error	Invalid Token - /api/auth/refresh	/api/patients	Android App	Jeddah (Western)	14	\N	2026-04-24 09:28:16.568003+00
939b2cf4-3049-4a06-a20c-5121e8863618	2026-04-24 05:29:18.83267+00	Auth Error	500 Internal Server Error	/api/patients	Android App	Riyadh (Central)	4	\N	2026-04-24 09:28:16.568003+00
469e6b0a-b6df-4c33-ba12-0f0f0ed16ed2	2026-04-21 08:21:34.659506+00	App Error	Null Reference Exception - Medications	/api/appointments	Android App	Riyadh (Central)	15	\N	2026-04-24 09:28:16.568003+00
4869c68c-330e-45fa-9b5f-789bc5fef454	2026-04-21 07:55:36.311292+00	Network Error	Connection Refused	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-24 09:28:16.568003+00
38cbe26c-37f7-410a-ba87-cf83b5339add	2026-04-23 05:17:30.52772+00	Auth Error	400 Bad Request	/api/medications	Android App	Jeddah (Western)	10	\N	2026-04-24 09:28:16.568003+00
982e4d0d-ed7b-484f-8ce0-59220b245854	2026-04-18 08:10:38.356934+00	API Failure	503 Service Unavailable	/api/auth/login	Android App	Madinah (Western / North-West)	2	\N	2026-04-24 09:28:16.568003+00
63938f7c-1525-4020-88ca-2966924502d9	2026-04-24 04:30:41.243016+00	App Error	503 Service Unavailable	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-24 09:28:16.568003+00
8f576ef4-6b33-4bc3-b6fe-4382687cb797	2026-04-22 17:31:37.132705+00	Auth Error	Invalid Response Format	/api/lab-results	iOS App	Madinah (Western / North-West)	8	\N	2026-04-24 09:28:16.568003+00
90f90f99-ddba-41ce-a588-72c5eb41cede	2026-04-25 13:59:59.409+00	Timeout	Connection Refused	/api/appointments	iOS App	Jeddah (Western)	8	\N	2026-05-12 05:00:00+00
cf4b78f8-9a88-40b8-a238-18e90bc1d0ce	2026-04-25 14:23:57.616+00	Network Error	Null Reference Exception - Medications	/api/medications	Android App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
0d3865cc-875f-4b7a-9c6d-48c0cc511fb5	2026-04-25 14:36:40.484+00	Validation Error	Connection Refused	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
ce99707d-382c-461d-813d-6ab79710face	2026-04-21 00:34:04.981671+00	API Failure	Invalid Response Format	/api/auth/refresh	Android App	Madinah (Western / North-West)	2	\N	2026-04-24 09:28:16.568003+00
756e20b0-989b-48fb-a51e-834c6990b69a	2026-04-21 22:37:46.606774+00	Network Error	500 Internal Server Error	/api/auth/refresh	iOS App	Madinah (Western / North-West)	13	\N	2026-04-24 09:28:16.568003+00
6bce52ff-c202-431f-9c26-ff8cebdc264d	2026-04-25 14:58:47.496+00	Validation Error	500 Internal Server Error	/api/auth/refresh	Android App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
7a48f700-4c13-4891-8768-bcd3f87c1f8c	2026-04-21 09:43:42.667426+00	API Failure	500 Internal Server Error	/api/notifications	iOS App	Jeddah (Western)	15	\N	2026-04-24 09:28:16.568003+00
c82550ad-539a-4e0c-ac19-64887d752948	2026-04-25 15:38:17.976+00	App Error	503 Service Unavailable	/api/notifications	Android App	Riyadh (Central)	4	\N	2026-05-12 05:00:00+00
088f5010-5d74-4d19-a489-496e7519685a	2026-04-22 02:40:36.860157+00	Network Error	Null Reference Exception - Medications	/api/appointments	Android App	Madinah (Western / North-West)	4	\N	2026-04-24 09:28:16.568003+00
fcf6edd2-7542-4767-ac15-e7f9fe7b04c7	2026-04-25 15:46:40.72+00	Auth Error	Null Reference Exception - Medications	/api/appointments	Android App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
236ba120-b265-4232-9495-87e7c73a5951	2026-04-22 09:40:21.162009+00	Network Error	Connection Refused	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-24 09:28:16.568003+00
491e4ca0-7432-46a5-8730-f6b146a1acbe	2026-04-18 16:26:21.429791+00	App Error	500 Internal Server Error	/api/auth/refresh	iOS App	Madinah (Western / North-West)	9	\N	2026-04-24 09:28:16.568003+00
9755fe4e-1b2e-45d5-be52-8f4be08f6ea6	2026-04-21 08:09:10.134356+00	App Error	503 Service Unavailable	/api/appointments	iOS App	Riyadh (Central)	9	\N	2026-04-24 09:28:16.568003+00
28a78280-e43a-4dbe-8579-4a19839bdb41	2026-04-19 06:06:38.340017+00	API Failure	Connection Refused	/api/auth/refresh	Android App	Riyadh (Central)	13	\N	2026-04-24 09:28:16.568003+00
e51b486f-cf03-4a88-88c5-674b2a11be1a	2026-04-18 01:08:55.503905+00	Timeout	400 Bad Request	/api/auth/login	iOS App	Jeddah (Western)	16	\N	2026-04-24 09:28:16.568003+00
f16ad208-3ef6-4e73-8179-ebe9282aa743	2026-04-22 03:51:08.948633+00	App Error	Request Timeout	/api/medications	Android App	Madinah (Western / North-West)	4	\N	2026-04-24 09:28:16.568003+00
d1482353-aa7e-4fe7-952c-1134ad4cccea	2026-04-23 22:42:31.554983+00	App Error	Request Timeout	/api/notifications	iOS App	Madinah (Western / North-West)	14	\N	2026-04-24 09:28:16.568003+00
d9bba11e-f8c6-4005-9f1e-c0a9671d4af9	2026-04-25 16:05:57.3+00	Validation Error	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
f67d3301-bde4-47b6-8590-9860b2c29700	2026-04-18 02:54:56.007371+00	App Error	Invalid Response Format	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-24 09:28:16.568003+00
f5d070a0-e282-4332-9dd0-514be9174713	2026-04-19 13:44:21.443246+00	Auth Error	Invalid Response Format	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-24 09:28:16.568003+00
eb65fa75-ff74-4383-8669-f9dd9034396e	2026-04-23 06:07:24.833702+00	API Failure	400 Bad Request	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-24 09:28:16.568003+00
605d7f72-ffac-4c82-a2a7-0e268feb8959	2026-04-25 16:23:05.905+00	API Failure	Connection Refused	/api/medications	iOS App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
e0d9c3d4-a0ba-40f3-a6d8-5703170f1745	2026-04-25 16:39:01.897+00	Validation Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
e103c8e5-9d21-4b2a-b545-ffc3dc649aec	2026-04-22 06:53:43.013536+00	App Error	503 Service Unavailable	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-24 09:28:16.568003+00
7703c1a0-ed61-4896-83f9-bfde23ad119c	2026-04-18 14:51:20.207731+00	Auth Error	Network Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-24 09:28:16.568003+00
1f093286-0121-40e2-aab7-670cd3788a99	2026-04-19 15:27:18.5929+00	App Error	Request Timeout	/api/patients	iOS App	Riyadh (Central)	12	\N	2026-04-24 09:28:16.568003+00
fce1231b-9023-4cee-9e87-3a17b82947c4	2026-04-25 17:16:09.488+00	App Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Riyadh (Central)	6	\N	2026-05-12 05:00:00+00
08d80589-0dc0-4a1f-b27f-bba7712bc56a	2026-04-21 02:43:22.75963+00	Network Error	Null Reference Exception - Medications	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-24 09:28:16.568003+00
f64096c7-1c57-40e3-ba9b-db1d28aab2c9	2026-04-22 13:26:13.072672+00	Validation Error	400 Bad Request	/api/notifications	iOS App	Jeddah (Western)	9	\N	2026-04-24 09:28:16.568003+00
591f8282-0db9-4057-859f-7aa652176c74	2026-04-24 06:07:31.665683+00	Timeout	400 Bad Request	/api/auth/refresh	iOS App	Riyadh (Central)	17	\N	2026-04-24 09:28:16.568003+00
5bcbec29-76ae-4c01-9e61-0d36f5ffff87	2026-04-20 23:43:54.073104+00	Network Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Jeddah (Western)	2	\N	2026-04-24 09:28:16.568003+00
508c64b6-e3fa-4ed6-a594-32328235e9ab	2026-04-21 04:15:37.29148+00	App Error	400 Bad Request	/api/appointments	Android App	Riyadh (Central)	12	\N	2026-04-24 09:28:16.568003+00
4ad8ae62-4654-4630-a5fd-9fd567be20e0	2026-04-18 23:08:35.372043+00	Auth Error	400 Bad Request	/api/auth/login	iOS App	Madinah (Western / North-West)	5	\N	2026-04-24 09:28:16.568003+00
b6eb01e7-78bb-48bf-81d2-b98cda11fc30	2026-04-22 16:51:18.636742+00	Validation Error	500 Internal Server Error	/api/lab-results	Android App	Jeddah (Western)	17	\N	2026-04-24 09:28:16.568003+00
3b7003ea-e9a4-4fd9-a9bb-3c92bf16d081	2026-04-17 12:02:35.332403+00	Timeout	400 Bad Request	/api/medications	iOS App	Jeddah (Western)	16	\N	2026-04-24 09:28:16.568003+00
6579f3c2-504f-43dc-b480-5ee9534f0942	2026-04-20 06:29:17.989382+00	Network Error	Null Reference Exception - Medications	/api/auth/login	Android App	Jeddah (Western)	19	\N	2026-04-24 09:28:16.568003+00
3a1e9dc9-85fd-4f71-b77f-a1b9c3e9b70b	2026-04-24 02:11:10.947877+00	API Failure	503 Service Unavailable	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-24 09:28:16.568003+00
6f0d75e9-d371-46e9-a1d0-436c8673b57a	2026-04-21 21:30:15.362234+00	API Failure	Request Timeout	/api/medications	Android App	Jeddah (Western)	17	\N	2026-04-24 09:28:16.568003+00
29263272-94c2-49e0-a558-5ff3757c5540	2026-04-19 00:03:20.78086+00	Validation Error	Invalid Token - /api/auth/refresh	/api/notifications	iOS App	Jeddah (Western)	20	\N	2026-04-24 09:28:16.568003+00
02aff47e-35a9-4a87-8a26-2af19f5cc9a6	2026-04-23 12:18:08.856129+00	API Failure	500 Internal Server Error	/api/notifications	Android App	Riyadh (Central)	6	\N	2026-04-24 09:28:16.568003+00
613e7919-21ae-4ca1-9b82-3c633dbad85c	2026-04-19 01:16:03.91199+00	Network Error	Network Error	/api/patients	iOS App	Riyadh (Central)	13	\N	2026-04-24 09:28:16.568003+00
85727eac-bdd8-4c50-a352-a0ab3f0cbf20	2026-04-23 13:58:54.908123+00	Network Error	Invalid Response Format	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-24 09:28:16.568003+00
eb6ee631-a41d-4631-9917-dc01949fb960	2026-04-21 04:08:53.591264+00	Auth Error	Connection Refused	/api/auth/login	Android App	Madinah (Western / North-West)	11	\N	2026-04-24 09:28:16.568003+00
1ac0b58a-7280-4aaf-96f3-20bedf54c519	2026-04-19 19:03:00.190249+00	Validation Error	Invalid Response Format	/api/auth/login	Android App	Jeddah (Western)	3	\N	2026-04-24 09:28:16.568003+00
d480a415-184d-451c-a4c1-1d00c12a98a8	2026-04-21 07:09:31.660433+00	Validation Error	Request Timeout	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-24 09:28:16.568003+00
c1a1c198-9c70-4863-846f-8d90fff6b197	2026-04-23 18:40:26.429519+00	App Error	Invalid Response Format	/api/lab-results	Android App	Riyadh (Central)	9	\N	2026-04-24 09:28:16.568003+00
18959d0a-8c4f-4f49-b1a3-5900d984ee9f	2026-04-20 10:12:33.612949+00	App Error	503 Service Unavailable	/api/patients	Android App	Riyadh (Central)	13	\N	2026-04-24 09:28:16.568003+00
297de2d2-5f37-40fd-a539-1da92a938095	2026-04-17 22:35:56.68888+00	API Failure	Invalid Response Format	/api/medications	Android App	Jeddah (Western)	15	\N	2026-04-24 09:28:16.568003+00
f2e125c3-91f1-4257-b5cd-81d8cb429d37	2026-04-20 17:43:16.541218+00	API Failure	500 Internal Server Error	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-24 09:28:16.568003+00
78e10f7e-74dd-427a-a4ee-951fdbb02b39	2026-04-24 00:19:12.658357+00	Validation Error	500 Internal Server Error	/api/patients	iOS App	Madinah (Western / North-West)	17	\N	2026-04-24 09:28:16.568003+00
819a8ee2-1cfc-4e04-83da-6a0db95c9e8d	2026-04-25 17:27:16.284+00	Network Error	Connection Refused	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-05-12 05:00:00+00
d03f1c20-2839-4e8e-bec1-2272fffcb434	2026-04-20 12:18:51.103557+00	Auth Error	Invalid Response Format	/api/prescriptions	Android App	Madinah (Western / North-West)	16	\N	2026-04-24 09:28:16.568003+00
e1f423d4-2822-4ee3-b91f-0ccf29f7d7ea	2026-04-22 20:37:41.894798+00	Validation Error	Request Timeout	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-24 09:28:16.568003+00
bd706cd2-6f5e-41e2-9c14-970ab713d79f	2026-04-18 05:15:31.662148+00	Validation Error	400 Bad Request	/api/medications	iOS App	Madinah (Western / North-West)	19	\N	2026-04-24 09:28:16.568003+00
3049c9ac-474e-40db-902f-adb92747e56d	2026-04-22 16:01:36.275455+00	Auth Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Jeddah (Western)	17	\N	2026-04-24 09:28:16.568003+00
154f4cc9-e97e-4145-9e08-27fdc6f656b0	2026-04-19 01:05:36.260289+00	Auth Error	503 Service Unavailable	/api/auth/login	Android App	Riyadh (Central)	13	\N	2026-04-24 09:28:16.568003+00
4533a1ea-9bab-41ef-ac6a-da21400065d7	2026-04-25 17:38:44.04+00	App Error	Invalid Response Format	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-05-12 05:00:00+00
c45ed491-e7f0-4f05-9399-ff411a35ae80	2026-04-25 18:50:40.163+00	Validation Error	400 Bad Request	/api/auth/login	Android App	Jeddah (Western)	20	\N	2026-05-12 05:00:00+00
734c97cd-9dad-4e6e-85f6-485345144bc7	2026-04-25 18:58:39.06+00	Timeout	Invalid Response Format	/api/appointments	Android App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
556a2f6a-8b62-4eda-a9bb-39e2cd4d0c31	2026-04-17 11:33:44.065136+00	Auth Error	Connection Refused	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-24 09:28:16.568003+00
70ca8faa-3768-4adb-8749-9c8254b781a8	2026-04-20 05:36:44.258548+00	Network Error	Invalid Response Format	/api/appointments	iOS App	Riyadh (Central)	12	\N	2026-04-24 09:28:16.568003+00
58c0f084-688d-4866-b186-c77cf010bc65	2026-04-25 19:11:47.268+00	Timeout	Request Timeout	/api/prescriptions	iOS App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
c0a0b6eb-4312-4140-b23a-bf2c9cfb1f78	2026-04-20 02:24:38.848796+00	Timeout	Connection Refused	/api/auth/login	iOS App	Riyadh (Central)	11	\N	2026-04-24 09:28:16.568003+00
c0b42a4e-b12d-42db-b15e-3b992435adf5	2026-04-22 04:39:24.514279+00	API Failure	400 Bad Request	/api/prescriptions	iOS App	Madinah (Western / North-West)	2	\N	2026-04-24 09:28:16.568003+00
a92cf6ce-0721-40fe-825c-2c494634262a	2026-04-25 19:39:40.382+00	API Failure	Null Reference Exception - Medications	/api/patients	iOS App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
6f5c2cf8-e398-47cf-9721-197fc692bd05	2026-04-25 20:26:47.587+00	Auth Error	Request Timeout	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-05-12 05:00:00+00
789da62b-42a1-4924-99b9-ee4b6565afd5	2026-04-25 20:42:40.877+00	App Error	400 Bad Request	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
41ef2666-affb-4d4a-8de1-dbcf27a5dd7c	2026-04-24 07:17:44.405071+00	Validation Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Jeddah (Western)	8	\N	2026-04-24 09:28:16.568003+00
5358733e-1228-46e2-8c5a-1be64d29498d	2026-04-20 11:26:26.347261+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Jeddah (Western)	11	\N	2026-04-24 09:28:16.568003+00
90da1c62-f3bd-46e4-b097-b0fd336e56dd	2026-04-17 22:10:20.01088+00	Timeout	400 Bad Request	/api/prescriptions	Android App	Riyadh (Central)	12	\N	2026-04-24 09:28:16.568003+00
6a040480-ecab-46e8-a68e-a8021bb3c3c0	2026-04-25 20:56:05.951+00	Auth Error	400 Bad Request	/api/prescriptions	iOS App	Riyadh (Central)	19	\N	2026-05-12 05:00:00+00
5e9ab9b5-8921-4881-889b-f6704e417bac	2026-04-25 21:39:25.997+00	Network Error	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
a5344f0f-4081-432e-9a51-5aea92e8e63c	2026-04-21 02:30:05.267537+00	Network Error	500 Internal Server Error	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-24 09:28:16.568003+00
c0518cb4-67b0-4ee2-bc4c-471e548c6d2e	2026-04-21 02:36:52.645641+00	Validation Error	400 Bad Request	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-24 09:28:16.568003+00
bfc40514-e290-426d-8db9-7d13f0a341c8	2026-04-25 21:40:28.332+00	Network Error	Network Error	/api/notifications	Android App	Jeddah (Western)	5	\N	2026-05-12 05:00:00+00
8c0d6e02-93e7-4833-9ee7-79eb28b5974c	2026-04-25 21:52:14.258+00	API Failure	Invalid Response Format	/api/auth/login	Android App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
aab34eb5-6960-43a3-b2bb-48a7d0f9fa28	2026-04-24 06:53:21.73746+00	Network Error	503 Service Unavailable	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-24 09:28:16.568003+00
aa522331-0c98-41c4-8114-57f2e97a5f53	2026-04-25 22:43:58.16+00	Network Error	400 Bad Request	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-05-12 05:00:00+00
f6990070-e217-4e80-9d41-ed0933e87bde	2026-04-18 15:25:17.358077+00	App Error	503 Service Unavailable	/api/prescriptions	iOS App	Madinah (Western / North-West)	7	\N	2026-04-24 09:28:16.568003+00
af8a22ab-cf67-4d7d-b889-5baa3cf7d9a4	2026-04-23 10:03:57.140917+00	Validation Error	400 Bad Request	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-24 09:28:16.568003+00
b4659fee-87ab-4de3-8f0f-4498960ac5e1	2026-04-17 15:50:03.895226+00	Timeout	400 Bad Request	/api/appointments	iOS App	Jeddah (Western)	20	\N	2026-04-24 09:28:16.568003+00
052cc67d-7594-4020-ab7d-0aeff211fb29	2026-04-25 22:58:55.481+00	Network Error	Null Reference Exception - Medications	/api/appointments	Android App	Madinah (Western / North-West)	3	\N	2026-05-12 05:00:00+00
8ad8f14d-2198-45ad-a441-0ac082ef1be4	2026-04-23 08:27:13.317062+00	Network Error	Network Error	/api/auth/login	Android App	Jeddah (Western)	10	\N	2026-04-24 09:28:16.568003+00
d8aea8c2-23c3-482d-b3e5-1e4c1159f0ca	2026-04-17 10:47:42.305605+00	App Error	Null Reference Exception - Medications	/api/notifications	Android App	Madinah (Western / North-West)	5	\N	2026-04-24 09:28:16.568003+00
487dc345-06f8-442a-b9b5-8293709e307c	2026-04-20 21:01:32.823506+00	Auth Error	503 Service Unavailable	/api/medications	iOS App	Madinah (Western / North-West)	17	\N	2026-04-24 09:28:16.568003+00
26f7e43f-9767-42ef-bf66-d7dea2213fdc	2026-04-23 15:52:11.906094+00	App Error	Connection Refused	/api/appointments	iOS App	Madinah (Western / North-West)	7	\N	2026-04-24 09:28:16.568003+00
32e3523e-85ab-4059-81a2-0429e8ddeaf4	2026-04-17 18:43:06.911398+00	Validation Error	Connection Refused	/api/medications	iOS App	Riyadh (Central)	1	\N	2026-04-24 09:28:16.568003+00
20291659-f0a7-44da-8739-30cdfb7b504a	2026-04-19 06:29:23.916716+00	Auth Error	Invalid Response Format	/api/lab-results	iOS App	Jeddah (Western)	4	\N	2026-04-24 09:28:16.568003+00
0c9ab9ff-aee0-44e6-8910-dab84a329200	2026-04-23 00:53:11.533261+00	Auth Error	Network Error	/api/auth/refresh	iOS App	Jeddah (Western)	20	\N	2026-04-24 09:28:16.568003+00
a46d799a-2b11-4f71-a04e-6822dc64d063	2026-04-17 22:03:57.196322+00	API Failure	Request Timeout	/api/auth/login	iOS App	Madinah (Western / North-West)	6	\N	2026-04-24 09:28:16.568003+00
f66dd652-8f5c-4b72-ad64-cc0796c655f4	2026-04-22 21:59:00.551125+00	Timeout	Request Timeout	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-24 09:28:16.568003+00
9ecabfc1-3bbf-4625-8bef-7b287cf5f67f	2026-04-22 10:25:11.13448+00	Network Error	Network Error	/api/medications	Android App	Jeddah (Western)	2	\N	2026-04-24 09:28:16.568003+00
507827b2-4b1d-4496-8b84-7c123a6b247f	2026-04-18 11:22:57.939417+00	Validation Error	Request Timeout	/api/lab-results	Android App	Riyadh (Central)	20	\N	2026-04-24 09:28:16.568003+00
4238991a-5739-47c2-bee3-4692010e9626	2026-04-22 03:47:24.633866+00	Network Error	Null Reference Exception - Medications	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-24 09:28:16.568003+00
4b54330f-e935-4b4a-b11a-060a30927215	2026-04-18 09:26:36.588732+00	Timeout	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Madinah (Western / North-West)	12	\N	2026-04-24 09:28:16.568003+00
b9b13834-4cf9-41b7-a9b9-7a194e8b4078	2026-04-17 21:08:37.189421+00	Network Error	400 Bad Request	/api/prescriptions	Android App	Riyadh (Central)	18	\N	2026-04-24 09:28:16.568003+00
b17857c3-548f-4672-861d-6510e6120665	2026-04-19 06:47:26.515766+00	App Error	Null Reference Exception - Medications	/api/auth/login	Android App	Jeddah (Western)	19	\N	2026-04-24 09:28:16.568003+00
c92f9f88-fc78-4041-b076-2f7b9802d6f4	2026-04-21 11:24:43.157221+00	Network Error	Invalid Response Format	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-24 09:28:16.568003+00
4e2ad09f-06f3-485a-9734-6df9f243aa1a	2026-04-23 11:55:33.85136+00	API Failure	Invalid Token - /api/auth/refresh	/api/patients	Android App	Jeddah (Western)	7	\N	2026-04-24 09:28:16.568003+00
4821ba24-e465-450f-a28b-3905e2f35d65	2026-04-25 23:50:33.443+00	Auth Error	Request Timeout	/api/lab-results	Android App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
ddf5d49a-7214-4ff9-bf87-489462875a0e	2026-04-24 08:31:32.19167+00	Timeout	Request Timeout	/api/medications	iOS App	Jeddah (Western)	11	\N	2026-04-24 09:28:16.568003+00
1ffdd81a-8108-4f9f-a365-69377383d5c8	2026-04-20 01:12:28.584372+00	Timeout	Connection Refused	/api/auth/login	iOS App	Jeddah (Western)	6	\N	2026-04-24 09:28:16.568003+00
d288d843-7e15-4bfd-9342-8482e4120ff2	2026-04-26 00:07:51.472+00	Network Error	Connection Refused	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-05-12 05:00:00+00
482e5ae0-a3ab-451f-a372-7fe9aaa21502	2026-04-26 00:11:35.479+00	Network Error	Connection Refused	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
45591d39-4c6d-4a81-8c7f-ab332cb273c4	2026-04-18 00:26:38.823686+00	Network Error	Network Error	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-24 09:28:16.568003+00
d2c19362-431d-4c73-ae47-a4c3905e157a	2026-04-22 18:28:28.409509+00	Timeout	Request Timeout	/api/lab-results	Android App	Riyadh (Central)	6	\N	2026-04-24 09:28:16.568003+00
6b1e6f61-50c8-43bf-9f76-60b656654505	2026-04-17 10:17:03.489446+00	Auth Error	Request Timeout	/api/notifications	Android App	Madinah (Western / North-West)	13	\N	2026-04-24 09:28:16.568003+00
3a40c988-8b08-4d55-b38f-115003204fb0	2026-04-24 07:21:18.746917+00	Timeout	Request Timeout	/api/patients	Android App	Jeddah (Western)	1	\N	2026-04-24 09:28:16.568003+00
8ac138d8-494c-46f3-a278-6f54f4ea6c55	2026-04-19 19:03:01.973503+00	App Error	503 Service Unavailable	/api/auth/refresh	iOS App	Riyadh (Central)	18	\N	2026-04-24 09:28:16.568003+00
10a7fe62-3ff2-4c69-ae3a-71229b545823	2026-04-18 02:58:55.987228+00	Validation Error	500 Internal Server Error	/api/prescriptions	Android App	Madinah (Western / North-West)	5	\N	2026-04-24 09:28:16.568003+00
894a700b-ab61-459d-ad76-57761670731e	2026-04-26 00:35:44.484+00	Validation Error	Invalid Response Format	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-05-12 05:00:00+00
a0cb7554-80eb-4208-b0b9-ce24ce1cc59c	2026-04-19 00:35:41.584949+00	API Failure	500 Internal Server Error	/api/lab-results	iOS App	Riyadh (Central)	5	\N	2026-04-24 09:28:16.568003+00
88c36165-6865-4775-a9ee-b1daf45387e1	2026-04-26 00:38:48.637+00	App Error	503 Service Unavailable	/api/prescriptions	iOS App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
1c38be96-eadd-44ef-9a73-b242165b90ab	2026-04-26 00:56:26.887+00	API Failure	Connection Refused	/api/appointments	Android App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
71687998-6cd5-4333-80ba-5c9388a3be0b	2026-04-26 01:45:06.075+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-05-12 05:00:00+00
c00b3921-c2b6-475e-9a0c-2c74fb64f169	2026-04-26 02:06:32.62+00	App Error	Invalid Response Format	/api/lab-results	Android App	Riyadh (Central)	19	\N	2026-05-12 05:00:00+00
e13bee66-c8a7-45d7-86f0-00c8c9a1b985	2026-04-26 02:37:14.499+00	Timeout	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-05-12 05:00:00+00
deccb651-d037-4e17-a6a2-53783bbf8a6e	2026-04-23 17:28:53.432821+00	App Error	400 Bad Request	/api/appointments	iOS App	Jeddah (Western)	7	\N	2026-04-24 09:28:16.568003+00
7eb6d5f1-3d58-4662-8c01-09e248766b15	2026-04-26 02:44:27.196+00	Timeout	Request Timeout	/api/auth/refresh	Android App	Riyadh (Central)	7	\N	2026-05-12 05:00:00+00
aea49fc4-33d8-45bd-9ec9-b165541bc9c9	2026-04-26 02:49:46.53+00	Auth Error	Request Timeout	/api/patients	iOS App	Madinah (Western / North-West)	9	\N	2026-05-12 05:00:00+00
e35d6862-d237-4ac1-bf4e-4b64e53fb183	2026-04-20 00:08:19.531726+00	App Error	500 Internal Server Error	/api/patients	iOS App	Jeddah (Western)	10	\N	2026-04-24 09:28:16.568003+00
5d270b00-a7fe-4ed9-a214-ac1d6a2afc36	2026-04-26 03:42:22.465+00	Auth Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Jeddah (Western)	9	\N	2026-05-12 05:00:00+00
e6f4fc06-3c78-46de-b411-ee8c29241587	2026-04-22 09:20:33.930471+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Jeddah (Western)	7	\N	2026-04-24 09:28:16.568003+00
579063f9-63fa-467e-b94a-1fd0befe390c	2026-04-23 18:15:04.626514+00	App Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Jeddah (Western)	5	\N	2026-04-24 09:28:16.568003+00
fb99d516-9ed2-4ece-9df3-f72b6f963979	2026-04-18 18:19:25.489202+00	App Error	500 Internal Server Error	/api/prescriptions	iOS App	Jeddah (Western)	5	\N	2026-04-24 09:28:16.568003+00
14ef706b-35f1-40a7-8f28-b51cb35ef39c	2026-04-22 20:38:38.39965+00	App Error	Request Timeout	/api/medications	iOS App	Madinah (Western / North-West)	9	\N	2026-04-24 09:28:16.568003+00
d50dda7f-e2db-428c-938c-0434e58226f1	2026-04-20 17:53:31.148544+00	Network Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Riyadh (Central)	3	\N	2026-04-24 09:28:16.568003+00
ee1b471e-dc66-4c06-b5f7-a53320396589	2026-04-20 08:10:35.803654+00	Auth Error	Null Reference Exception - Medications	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-24 09:28:16.568003+00
d6387d1f-8a8d-4943-993e-f1b0fef68300	2026-04-20 13:21:48.623773+00	API Failure	Network Error	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-24 09:28:16.568003+00
f3260fa8-db18-414f-8578-39dbe69194b3	2026-04-21 17:33:00.3909+00	Network Error	Connection Refused	/api/medications	iOS App	Madinah (Western / North-West)	17	\N	2026-04-24 09:28:16.568003+00
b785a607-7ee8-4194-abee-104b0bc4e7b2	2026-04-17 21:29:43.645793+00	Validation Error	Request Timeout	/api/lab-results	iOS App	Riyadh (Central)	8	\N	2026-04-24 09:28:16.568003+00
1d89e33f-73dc-48a7-9e58-45b39eb84e30	2026-04-20 00:01:41.903354+00	Validation Error	Request Timeout	/api/prescriptions	iOS App	Jeddah (Western)	15	\N	2026-04-24 09:28:16.568003+00
db630c23-f981-404f-824c-8ac6348b01ae	2026-04-23 03:38:40.142398+00	Auth Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Jeddah (Western)	18	\N	2026-04-24 09:28:16.568003+00
477b48b3-635f-4448-bc00-7b0f8a41f78c	2026-04-21 10:36:17.989639+00	Timeout	Invalid Response Format	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-24 09:28:16.568003+00
ed51b494-89fd-4b2d-8774-3eb6333f219f	2026-04-24 03:07:41.06267+00	API Failure	500 Internal Server Error	/api/auth/login	Android App	Madinah (Western / North-West)	13	\N	2026-04-24 09:28:16.568003+00
4abae745-baf2-4f9c-aac4-a5815fb34ef6	2026-04-17 13:00:38.365334+00	Validation Error	Request Timeout	/api/auth/login	iOS App	Riyadh (Central)	13	\N	2026-04-24 09:28:16.568003+00
b2a1b665-c4e0-4298-b3c1-c413b74b7736	2026-04-18 18:48:22.832392+00	App Error	400 Bad Request	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-24 09:28:16.568003+00
9985ca19-62b3-4670-9fff-ecab3ae0cd04	2026-04-23 03:36:46.156228+00	Auth Error	Network Error	/api/auth/login	Android App	Jeddah (Western)	4	\N	2026-04-24 09:28:16.568003+00
0d09bda2-5ca6-43ae-b4f5-005a2fc4dddc	2026-04-22 12:29:40.555191+00	Timeout	Connection Refused	/api/notifications	iOS App	Jeddah (Western)	7	\N	2026-04-24 09:28:16.568003+00
73d11f04-5231-4668-a542-2d34c4d202ec	2026-04-22 07:42:50.544651+00	API Failure	503 Service Unavailable	/api/auth/login	iOS App	Jeddah (Western)	1	\N	2026-04-24 09:28:16.568003+00
ef6f43ed-65da-4ef5-85dd-f9b69b7846c7	2026-04-21 12:15:17.826527+00	Auth Error	Connection Refused	/api/auth/login	Android App	Madinah (Western / North-West)	20	\N	2026-04-24 09:28:16.568003+00
b0ec3a12-a07f-4b28-8a45-f68747aca004	2026-04-18 11:24:01.576241+00	App Error	Invalid Token - /api/auth/refresh	/api/patients	Android App	Jeddah (Western)	16	\N	2026-04-24 09:28:16.568003+00
40083712-3dec-4ce8-9244-a103b8177df0	2026-04-23 08:54:04.093071+00	API Failure	400 Bad Request	/api/medications	Android App	Riyadh (Central)	20	\N	2026-04-24 09:28:16.568003+00
395c0ff7-82f1-414c-b2a6-1cc3c565a8c2	2026-04-22 14:04:16.612295+00	API Failure	400 Bad Request	/api/auth/refresh	Android App	Riyadh (Central)	20	\N	2026-04-24 09:28:16.568003+00
5a58165c-62c9-489e-8441-e7116fd64444	2026-04-20 19:45:25.117417+00	Validation Error	Connection Refused	/api/notifications	Android App	Jeddah (Western)	16	\N	2026-04-24 09:28:16.568003+00
721f31c7-7c74-43ff-b3a0-aa2138fa7ae0	2026-04-18 11:28:27.917856+00	App Error	Connection Refused	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-24 09:28:16.568003+00
cedc0fd8-f671-4bd6-9f77-8cf4f5bba506	2026-04-24 05:06:57.303152+00	Timeout	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Riyadh (Central)	12	\N	2026-04-24 09:28:16.568003+00
90440608-8f5a-474d-b093-1dccde133781	2026-04-21 21:32:12.749397+00	App Error	Connection Refused	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-24 09:28:16.568003+00
386915c3-eebf-442c-82e3-203a9fbbb33a	2026-04-24 00:51:09.498673+00	API Failure	Request Timeout	/api/appointments	Android App	Madinah (Western / North-West)	4	\N	2026-04-24 09:28:16.568003+00
2b25ad57-d33a-466f-b701-6bc93c1b3929	2026-04-17 19:59:02.39807+00	API Failure	Invalid Response Format	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-24 09:28:16.568003+00
c1f1e979-1677-4b5a-a256-6769b3e3b6f2	2026-04-22 13:57:43.580358+00	App Error	Connection Refused	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-24 09:28:16.568003+00
2e18d0ec-88ab-4e42-b06e-44eb41237993	2026-04-18 18:04:37.336943+00	Timeout	Invalid Response Format	/api/medications	Android App	Jeddah (Western)	20	\N	2026-04-24 09:28:16.568003+00
828fa34e-b71d-4da7-9459-1d2e6f1ce808	2026-04-26 04:25:40.295+00	Validation Error	Network Error	/api/patients	iOS App	Madinah (Western / North-West)	9	\N	2026-05-12 05:00:00+00
033c263a-f24a-47fb-aa63-62364885d031	2026-04-18 15:18:21.184897+00	Auth Error	500 Internal Server Error	/api/prescriptions	Android App	Madinah (Western / North-West)	15	\N	2026-04-24 09:28:16.568003+00
34411af4-1aec-4a06-ac6c-e13d50afbd7e	2026-04-19 13:06:13.628029+00	App Error	Network Error	/api/patients	iOS App	Madinah (Western / North-West)	9	\N	2026-04-24 09:28:16.568003+00
b32e2815-f4f6-4092-b85a-5c9d30ba5469	2026-04-20 14:17:13.495247+00	Network Error	500 Internal Server Error	/api/appointments	iOS App	Riyadh (Central)	18	\N	2026-04-24 09:28:16.568003+00
e5eadfd9-6eda-4212-8468-d3815c8e49ed	2026-04-18 12:02:35.109029+00	Network Error	400 Bad Request	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-24 09:28:16.568003+00
be2767a5-05ef-4ef1-b10f-4023a3126bd0	2026-04-26 04:41:40.585+00	API Failure	500 Internal Server Error	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
7d2868b3-3a93-44e3-9185-1135e8a29f13	2026-04-21 06:47:16.482667+00	Auth Error	400 Bad Request	/api/medications	Android App	Madinah (Western / North-West)	16	\N	2026-04-24 09:28:16.568003+00
9277b387-8dc5-4e93-87f4-223cb143e8f4	2026-04-18 09:30:43.507932+00	Validation Error	Network Error	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-24 09:28:16.568003+00
ba0551ee-3f03-4c2b-a4a5-c51db6552bee	2026-04-26 04:42:45.726+00	Timeout	Network Error	/api/appointments	Android App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
844189ed-283f-4845-8b2e-74e58252c790	2026-04-21 12:19:32.308911+00	Timeout	Connection Refused	/api/lab-results	iOS App	Jeddah (Western)	3	\N	2026-04-24 09:28:16.568003+00
49066f36-ba53-45d9-85e7-cf0514b7bbe2	2026-04-26 04:53:27.543+00	API Failure	Connection Refused	/api/lab-results	iOS App	Riyadh (Central)	20	\N	2026-05-12 05:00:00+00
bbc1fab2-62e7-43fc-afbd-5402b3b05ed0	2026-04-24 04:21:41.091893+00	Network Error	400 Bad Request	/api/auth/login	iOS App	Riyadh (Central)	16	\N	2026-04-24 09:28:16.568003+00
a592c615-1c6c-4f5b-a995-1ee77fdbf861	2026-04-22 04:41:47.131496+00	Validation Error	400 Bad Request	/api/auth/login	iOS App	Riyadh (Central)	7	\N	2026-04-24 09:28:16.568003+00
ade96951-78f7-490b-a987-1d1414a05b49	2026-04-18 03:32:48.273184+00	Timeout	Request Timeout	/api/auth/login	Android App	Riyadh (Central)	14	\N	2026-04-24 09:28:16.568003+00
beb6f83a-4cbe-424d-86c1-9230771e8f42	2026-04-20 14:38:44.108259+00	Validation Error	400 Bad Request	/api/auth/login	iOS App	Riyadh (Central)	13	\N	2026-04-24 09:28:16.568003+00
2b40bac6-f087-450e-aebc-c649c615a7f8	2026-04-26 05:02:10.121+00	App Error	400 Bad Request	/api/medications	Android App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
0a752ca8-ee4b-4b46-ad00-d5ad271c94fe	2026-04-23 16:10:16.569141+00	Network Error	500 Internal Server Error	/api/lab-results	iOS App	Jeddah (Western)	5	\N	2026-04-24 09:28:16.568003+00
e588d480-6535-4f8d-9d8a-fa6e82bb8156	2026-04-26 05:40:16.846+00	Timeout	Invalid Response Format	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-05-12 05:00:00+00
990e7ac3-e44d-41b8-9c67-d2296355064f	2026-04-26 05:43:38.84+00	Network Error	Network Error	/api/auth/refresh	Android App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
768eb8ec-9f3a-4b20-9727-957cd7fa4c9f	2026-04-26 05:46:19.33+00	Timeout	Invalid Response Format	/api/auth/refresh	Android App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
5d49bf23-0c78-44ed-8fb2-ffbc3c66874d	2026-04-26 05:53:34.343+00	Auth Error	Null Reference Exception - Medications	/api/auth/login	iOS App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
d996a5a8-0f0d-428f-8eee-9345aa7a49e4	2026-04-23 19:27:11.955936+00	Validation Error	Request Timeout	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-24 09:28:16.568003+00
97bb1b09-44a6-42b6-ad92-e7c3eb0c7e8d	2026-04-26 05:54:43.512+00	App Error	Request Timeout	/api/patients	iOS App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
ef7551dc-2fcc-4660-8cac-576b97c45afe	2026-04-19 20:06:12.45874+00	App Error	400 Bad Request	/api/auth/refresh	iOS App	Madinah (Western / North-West)	15	\N	2026-04-24 09:28:16.568003+00
65872a26-9a51-49f9-8f35-bd344e026823	2026-04-26 06:03:31.569+00	Network Error	Null Reference Exception - Medications	/api/medications	iOS App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
3ef6a4eb-8315-49a4-80c4-ac0dc737c459	2026-04-20 23:50:16.331981+00	Auth Error	Connection Refused	/api/patients	Android App	Riyadh (Central)	12	\N	2026-04-24 09:28:16.568003+00
5875889a-b580-421c-8443-2019ce275e6e	2026-04-22 12:12:58.611161+00	App Error	Invalid Response Format	/api/auth/login	Android App	Riyadh (Central)	10	\N	2026-04-24 09:28:16.568003+00
a5b0a36f-9945-49cd-be26-6f52fb3ec637	2026-04-17 14:08:48.308506+00	API Failure	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Jeddah (Western)	17	\N	2026-04-24 09:28:16.568003+00
5fd6d9a3-8da7-458a-b0c4-9a9bc5a72172	2026-04-22 11:40:15.555367+00	Timeout	400 Bad Request	/api/patients	Android App	Madinah (Western / North-West)	14	\N	2026-04-24 09:28:16.568003+00
093648e0-1484-4545-81c7-ed50f5550393	2026-04-23 20:10:22.915903+00	Network Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-24 09:28:16.568003+00
62cbae0b-d5ab-4d46-b241-945120976291	2026-04-23 04:06:35.703835+00	Validation Error	400 Bad Request	/api/prescriptions	Android App	Riyadh (Central)	7	\N	2026-04-24 09:28:16.568003+00
7e96df5a-4350-4f9a-bc2f-37c0ea8b535b	2026-04-22 09:27:46.147951+00	Timeout	Request Timeout	/api/lab-results	Android App	Madinah (Western / North-West)	8	\N	2026-04-24 09:28:16.568003+00
a9d8bd76-be4c-4a77-9d1d-1e246c8f85ef	2026-04-18 22:33:46.318318+00	App Error	Request Timeout	/api/notifications	iOS App	Madinah (Western / North-West)	20	\N	2026-04-24 09:28:16.568003+00
e42c265e-6dc3-4ea4-a825-c3bf37fff1b3	2026-04-17 09:38:54.377973+00	App Error	Invalid Response Format	/api/auth/refresh	Android App	Madinah (Western / North-West)	10	\N	2026-04-24 09:28:16.568003+00
3faf440f-5985-4564-b185-3b2764d35874	2026-04-21 12:29:11.385383+00	Network Error	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Madinah (Western / North-West)	4	\N	2026-04-24 09:28:16.568003+00
4bd1e7c9-b9de-4426-981e-b7b2bf7b0e7d	2026-04-20 17:14:24.197242+00	Timeout	Network Error	/api/medications	Android App	Riyadh (Central)	18	\N	2026-04-24 09:28:16.568003+00
4bf80aaf-d512-4b73-9da0-9259c5823146	2026-04-18 05:57:26.257239+00	Network Error	Network Error	/api/auth/login	Android App	Riyadh (Central)	18	\N	2026-04-24 09:28:16.568003+00
46f0bf60-af50-47b9-bdcb-721fc94606de	2026-04-20 11:36:28.036263+00	App Error	Invalid Response Format	/api/patients	iOS App	Jeddah (Western)	2	\N	2026-04-24 09:28:16.568003+00
0c0feb54-eaa5-4529-9831-819c1c666abd	2026-04-21 22:49:48.776503+00	API Failure	400 Bad Request	/api/auth/refresh	iOS App	Riyadh (Central)	18	\N	2026-04-24 09:28:16.568003+00
9d40ff6f-86ea-47ca-baba-d6dd7dcb27e7	2026-04-19 02:38:36.517919+00	Validation Error	400 Bad Request	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-24 09:28:16.568003+00
85e290bc-0e31-410a-8eaa-28216071525d	2026-04-22 21:31:35.169182+00	Validation Error	400 Bad Request	/api/auth/login	Android App	Madinah (Western / North-West)	7	\N	2026-04-24 09:28:16.568003+00
7a6fbe5e-7990-45ab-ad68-c5f2d7f770ed	2026-04-20 00:15:57.782094+00	App Error	400 Bad Request	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-24 09:28:16.568003+00
042edef4-a6d8-4ff6-92b5-912b4c5ae7d7	2026-04-24 05:07:41.396402+00	Auth Error	Request Timeout	/api/auth/login	Android App	Jeddah (Western)	10	\N	2026-04-24 09:28:16.568003+00
086ffa4b-c52a-4852-a64c-e77b759e2487	2026-04-20 05:22:18.82551+00	Timeout	500 Internal Server Error	/api/appointments	Android App	Riyadh (Central)	20	\N	2026-04-24 09:28:16.568003+00
fd7b58e8-ffe6-40a8-a032-ce1c8f7b43e3	2026-04-21 00:00:18.718225+00	API Failure	Network Error	/api/prescriptions	Android App	Jeddah (Western)	4	\N	2026-04-24 09:28:16.568003+00
5c41df14-15e2-49c1-9cdd-a8341b807f2c	2026-04-19 22:40:51.848343+00	Auth Error	400 Bad Request	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-24 09:28:16.568003+00
6b952472-bcc8-4b1f-8648-6550bf2bf616	2026-04-17 10:47:20.142318+00	Network Error	500 Internal Server Error	/api/patients	Android App	Madinah (Western / North-West)	7	\N	2026-04-24 09:28:16.568003+00
5c7b9936-abc7-4096-9f29-1ba02809ef00	2026-04-17 18:49:12.532862+00	Validation Error	400 Bad Request	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-24 09:28:16.568003+00
9dafefe4-8c6d-4f61-b46d-ed8a26f35777	2026-04-22 19:12:26.618833+00	Timeout	Connection Refused	/api/lab-results	Android App	Madinah (Western / North-West)	19	\N	2026-04-24 09:28:16.568003+00
9c56d2af-f4c8-4655-8bd8-12e3f4970256	2026-04-21 13:46:54.97506+00	Network Error	503 Service Unavailable	/api/medications	Android App	Riyadh (Central)	8	\N	2026-04-24 09:28:16.568003+00
f8c2a936-b07f-4bf1-b0bf-e3f7c6f6a163	2026-04-26 06:42:46.226+00	API Failure	500 Internal Server Error	/api/auth/refresh	Android App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
4c2beb3c-b64a-4880-800a-1c12fb51d874	2026-04-19 15:17:42.968474+00	Validation Error	503 Service Unavailable	/api/auth/login	iOS App	Riyadh (Central)	10	\N	2026-04-24 09:28:16.568003+00
1372b4a4-fc45-4516-b43f-adbe9387a4d0	2026-04-26 06:47:09.232+00	Auth Error	Connection Refused	/api/auth/refresh	iOS App	Madinah (Western / North-West)	9	\N	2026-05-12 05:00:00+00
8a1c39f5-2f9c-4a5e-a029-f290e1668c2a	2026-04-23 11:01:13.993624+00	Validation Error	Connection Refused	/api/auth/login	iOS App	Madinah (Western / North-West)	11	\N	2026-04-24 09:28:16.568003+00
b859a5a5-e2e6-4d00-8245-4ba547cef20f	2026-04-26 06:49:34.88+00	App Error	400 Bad Request	/api/auth/refresh	iOS App	Riyadh (Central)	7	\N	2026-05-12 05:00:00+00
78a05727-c612-472d-b4aa-3524b708b758	2026-04-26 06:59:59.203+00	API Failure	Request Timeout	/api/auth/login	iOS App	Jeddah (Western)	19	\N	2026-05-12 05:00:00+00
f6b73312-a840-4005-b3b0-f740f6ddcd8b	2026-04-20 22:08:54.214134+00	API Failure	Network Error	/api/auth/refresh	iOS App	Jeddah (Western)	16	\N	2026-04-24 09:28:16.568003+00
de88aa00-25db-4664-ab30-633bfa5a4271	2026-04-26 07:09:49.257+00	Timeout	Invalid Response Format	/api/medications	Android App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
0de86f77-dfb2-48a1-9ab1-058886fdac46	2026-04-18 15:11:11.729648+00	Validation Error	Request Timeout	/api/notifications	Android App	Riyadh (Central)	9	\N	2026-04-24 09:28:16.568003+00
dc89f1b2-1c80-4064-87e5-dab7b0281855	2026-04-26 07:14:52.807+00	API Failure	503 Service Unavailable	/api/notifications	iOS App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
b342a3f7-49f5-4e7d-87ca-c1c5d986d768	2026-04-26 07:41:21.686+00	Network Error	Connection Refused	/api/notifications	Android App	Jeddah (Western)	10	\N	2026-05-12 05:00:00+00
8647ed02-ba54-4732-b614-6d1e1762f953	2026-04-26 07:44:07.618+00	Auth Error	503 Service Unavailable	/api/auth/login	iOS App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
60ae60ed-0ec5-4add-a61b-1c164a9c7678	2026-04-23 19:40:19.90575+00	App Error	400 Bad Request	/api/lab-results	iOS App	Jeddah (Western)	6	\N	2026-04-24 09:28:16.568003+00
49daa754-f642-4e62-984d-13e9a4aba8d5	2026-04-26 07:46:12.118+00	API Failure	Null Reference Exception - Medications	/api/appointments	Android App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
e7c01a75-c53e-4256-8775-3ca525b06f0a	2026-04-26 07:53:43.765+00	API Failure	Connection Refused	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-05-12 05:00:00+00
059de704-30bc-4da3-b140-5e5f816605e2	2026-04-19 07:52:43.259764+00	API Failure	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Jeddah (Western)	6	\N	2026-04-24 09:28:16.568003+00
7d214c92-dea4-44c0-9567-6e9daa9d9c7f	2026-04-21 21:42:45.004309+00	API Failure	Request Timeout	/api/medications	Android App	Riyadh (Central)	1	\N	2026-04-24 09:28:16.568003+00
3bbef903-3d60-44db-9d47-909c62182bf4	2026-04-24 00:08:34.772019+00	Validation Error	400 Bad Request	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-24 09:28:16.568003+00
df42e892-d62c-4e1b-aa19-36332035c940	2026-04-26 08:49:39.224+00	Validation Error	500 Internal Server Error	/api/auth/refresh	iOS App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
56cea43d-ff91-402b-b3c8-29ade2212926	2026-04-26 09:04:09.588+00	Auth Error	Network Error	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-05-12 05:00:00+00
219376e8-2bdd-41c4-97ad-63b1607ddc5f	2026-04-23 13:43:28.131373+00	Auth Error	503 Service Unavailable	/api/auth/refresh	iOS App	Riyadh (Central)	12	\N	2026-04-24 09:28:16.568003+00
ab1e6b00-a9bd-4374-8dea-4bc6f93cc3df	2026-04-23 15:37:18.888494+00	App Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Jeddah (Western)	14	\N	2026-04-24 09:28:16.568003+00
a424cd63-f3c8-40d5-887d-b31e22edad82	2026-04-21 23:16:54.218851+00	Timeout	400 Bad Request	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-24 09:28:16.568003+00
66d2df6b-3d3d-406e-a26e-e5521043a5fb	2026-04-18 07:47:55.171746+00	API Failure	Network Error	/api/medications	Android App	Madinah (Western / North-West)	15	\N	2026-04-24 09:28:16.568003+00
9fce1579-970b-4963-8529-468a7ad7c495	2026-04-23 17:39:30.444937+00	Validation Error	Null Reference Exception - Medications	/api/patients	Android App	Riyadh (Central)	20	\N	2026-04-24 09:28:16.568003+00
d2350747-f58d-40ce-95ce-9430bd40989d	2026-04-17 11:54:38.521928+00	App Error	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-24 09:28:16.568003+00
7e25a84a-9ac4-4f1c-9589-a760f38b4206	2026-04-20 04:32:34.295166+00	Auth Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-24 09:28:16.568003+00
975197ea-0fd8-4d80-990a-7347bc9b429a	2026-04-21 23:59:30.408183+00	Auth Error	Invalid Response Format	/api/lab-results	Android App	Madinah (Western / North-West)	9	\N	2026-04-24 09:28:16.568003+00
9995b274-fb1f-4c96-9c83-f528820cc2cf	2026-04-19 03:31:20.177176+00	API Failure	Null Reference Exception - Medications	/api/medications	Android App	Madinah (Western / North-West)	9	\N	2026-04-24 09:28:16.568003+00
3330b8d7-1563-4b75-987d-86cafc75859c	2026-04-20 07:53:12.153903+00	Timeout	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-24 09:28:16.568003+00
477c15e3-b1dc-4591-ac3e-1e66cced2fa9	2026-04-21 16:50:54.643811+00	App Error	500 Internal Server Error	/api/prescriptions	iOS App	Madinah (Western / North-West)	3	\N	2026-04-24 09:28:16.568003+00
0783d4a3-5048-4231-b99b-b31a74f015ee	2026-04-19 23:27:46.860876+00	Timeout	400 Bad Request	/api/auth/login	iOS App	Riyadh (Central)	1	\N	2026-04-24 09:28:16.568003+00
ac14d3b1-1550-4d75-a0e8-67408c81fdd4	2026-04-21 11:38:35.581817+00	Validation Error	Network Error	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-24 09:28:16.568003+00
a98f28b1-10bd-4982-b343-e002ee9750c4	2026-04-22 04:44:17.896569+00	Validation Error	503 Service Unavailable	/api/prescriptions	iOS App	Jeddah (Western)	8	\N	2026-04-24 09:28:16.568003+00
1388dc1e-9e34-4d70-9ae0-a36556a82769	2026-04-18 11:47:54.600127+00	Auth Error	Null Reference Exception - Medications	/api/lab-results	Android App	Jeddah (Western)	6	\N	2026-04-24 09:28:16.568003+00
6d881d9a-1972-4cac-84ec-bb40cbe383d1	2026-04-24 08:28:35.053415+00	Auth Error	503 Service Unavailable	/api/notifications	iOS App	Jeddah (Western)	5	\N	2026-04-24 09:28:16.568003+00
0dc83267-6ef6-4c76-b9a8-da45ba4b14e0	2026-04-19 22:10:30.391439+00	Network Error	503 Service Unavailable	/api/medications	iOS App	Riyadh (Central)	3	\N	2026-04-24 09:28:16.568003+00
2f5e4425-5019-4b94-84eb-7b152d5e90e7	2026-04-23 22:20:38.594639+00	App Error	500 Internal Server Error	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-24 09:28:16.568003+00
e82786cc-c6bf-4217-ba23-b08ae52e8d96	2026-04-21 04:49:42.289025+00	Validation Error	Request Timeout	/api/prescriptions	Android App	Jeddah (Western)	2	\N	2026-04-24 09:28:16.568003+00
676925a3-b330-4aa6-a9d5-3ad579603f32	2026-04-23 16:38:01.486073+00	API Failure	Request Timeout	/api/lab-results	Android App	Madinah (Western / North-West)	4	\N	2026-04-24 09:28:16.568003+00
1bc613d5-2fdb-41cc-a146-0a494a05fdc3	2026-04-21 00:10:34.358692+00	Validation Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Riyadh (Central)	2	\N	2026-04-24 09:28:16.568003+00
a7ecc6f2-32c7-4c2d-a15b-d030f7095d91	2026-04-24 04:40:49.744633+00	Validation Error	Invalid Response Format	/api/auth/refresh	Android App	Jeddah (Western)	14	\N	2026-04-24 09:28:16.568003+00
d22f4586-3ac3-42af-8396-18c3772bbfd1	2026-04-19 11:43:33.054022+00	Timeout	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Madinah (Western / North-West)	4	\N	2026-04-24 09:28:16.568003+00
ceb38d5e-ea57-4de2-ba5b-3b2ad7ccaff4	2026-04-21 14:14:45.402583+00	Auth Error	Connection Refused	/api/lab-results	Android App	Madinah (Western / North-West)	8	\N	2026-04-24 09:28:16.568003+00
012f33a5-9abc-4d26-bf39-36cd48adf758	2026-04-22 20:18:51.746832+00	API Failure	Connection Refused	/api/medications	Android App	Madinah (Western / North-West)	19	\N	2026-04-24 09:28:16.568003+00
7b653d2c-6561-4e26-89b6-242fa2b879e5	2026-04-21 13:55:34.652746+00	Network Error	400 Bad Request	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-24 09:28:16.568003+00
f03b0a76-9f8a-4fc7-8584-14fac394189b	2026-04-21 02:09:14.766946+00	Auth Error	503 Service Unavailable	/api/medications	Android App	Jeddah (Western)	8	\N	2026-04-24 09:28:16.568003+00
4b0b43a2-a607-4303-a3b3-d17c851713d0	2026-04-23 03:37:11.565725+00	Auth Error	Network Error	/api/auth/refresh	Android App	Jeddah (Western)	16	\N	2026-04-24 09:28:16.568003+00
e564f3b2-74c6-49d0-9fd9-2a05170fdd18	2026-04-19 04:14:29.037634+00	Validation Error	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Madinah (Western / North-West)	6	\N	2026-04-24 09:28:16.568003+00
780fe658-9a20-47bd-a34c-017dbad77243	2026-04-23 23:36:03.654672+00	API Failure	500 Internal Server Error	/api/medications	iOS App	Jeddah (Western)	8	\N	2026-04-24 09:28:16.568003+00
2a009f88-51d2-4b41-9822-f2d86203ece9	2026-04-26 09:52:48.395+00	Validation Error	Connection Refused	/api/patients	iOS App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
6e12b402-4b7c-4896-ab6b-f972154e0cb4	2026-04-26 09:55:40.634+00	Validation Error	500 Internal Server Error	/api/patients	iOS App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
98415267-d257-4b7f-b34c-47a73c35c175	2026-04-26 09:56:45.71+00	Timeout	500 Internal Server Error	/api/auth/login	Android App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
185a0e6b-f752-4f1b-a502-b4e9ae7076d8	2026-04-19 19:09:50.107972+00	Validation Error	Request Timeout	/api/patients	iOS App	Madinah (Western / North-West)	9	\N	2026-04-24 09:28:16.568003+00
63d5ae9c-0a05-4b37-bd68-857e2a615b1e	2026-04-23 15:58:53.994643+00	API Failure	Network Error	/api/medications	Android App	Madinah (Western / North-West)	11	\N	2026-04-24 09:28:16.568003+00
a4722de0-d28c-4335-8d80-d26aad96bf84	2026-04-24 06:23:09.525621+00	API Failure	500 Internal Server Error	/api/patients	iOS App	Jeddah (Western)	4	\N	2026-04-24 09:28:16.568003+00
cf737b2c-e844-4350-af2c-a713add671fe	2026-04-26 10:11:56.873+00	API Failure	Null Reference Exception - Medications	/api/medications	Android App	Madinah (Western / North-West)	9	\N	2026-05-12 05:00:00+00
24f0e425-15ff-4101-9180-5099a8ea6562	2026-04-26 10:34:48.833+00	App Error	503 Service Unavailable	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-05-12 05:00:00+00
b046da8e-9681-43cd-ba5e-e6735d5059c8	2026-04-23 23:33:53.135443+00	App Error	Connection Refused	/api/notifications	iOS App	Jeddah (Western)	16	\N	2026-04-24 09:28:16.568003+00
66cf6fe3-56ee-4613-b026-d1b3528ec927	2026-04-18 16:04:46.822352+00	API Failure	400 Bad Request	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-24 09:28:16.568003+00
67b63aed-5164-48e0-b850-ab7c520bc599	2026-04-21 07:32:52.330101+00	API Failure	503 Service Unavailable	/api/patients	Android App	Jeddah (Western)	3	\N	2026-04-24 09:28:16.568003+00
1d79093e-3420-47be-805b-be0b46a09a02	2026-04-26 10:55:36.891+00	Validation Error	Connection Refused	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-05-12 05:00:00+00
b0c3970f-a5a1-4873-9e89-0bfb7ac35ab3	2026-04-21 21:31:02.759094+00	Validation Error	Connection Refused	/api/auth/refresh	iOS App	Madinah (Western / North-West)	8	\N	2026-04-24 09:28:16.568003+00
ba104943-2108-465e-93a6-ed988d2e46a5	2026-04-18 18:00:40.39278+00	Network Error	500 Internal Server Error	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-24 09:28:16.568003+00
8ce2d424-3d40-41a7-b0ea-c41a6f297756	2026-04-17 13:03:19.771598+00	API Failure	400 Bad Request	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-24 09:28:16.568003+00
3d398d84-0ac8-4a1f-bd2f-784488031228	2026-04-26 11:35:48.677+00	Auth Error	Invalid Response Format	/api/notifications	iOS App	Jeddah (Western)	16	\N	2026-05-12 05:00:00+00
e0a01fd5-fd10-4b13-9daa-da310b57730b	2026-04-19 03:16:48.888725+00	Timeout	Network Error	/api/auth/refresh	iOS App	Jeddah (Western)	2	\N	2026-04-24 09:28:16.568003+00
c5c9e105-5500-49e2-bdc2-5be44101f955	2026-04-18 03:29:45.799212+00	Timeout	Network Error	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-24 09:28:16.568003+00
23ed70c6-2d2b-4509-a095-2c9c362fea70	2026-04-21 08:45:44.396136+00	Validation Error	503 Service Unavailable	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-24 09:28:16.568003+00
9b4a0f80-f194-4b4e-8fe9-0b439df8410b	2026-04-21 05:51:23.35174+00	Timeout	Invalid Response Format	/api/auth/login	iOS App	Madinah (Western / North-West)	12	\N	2026-04-24 09:28:16.568003+00
b9a499c5-ad61-4df1-b610-ccc91f6b1ab6	2026-04-23 12:28:24.925544+00	API Failure	503 Service Unavailable	/api/auth/login	iOS App	Riyadh (Central)	2	\N	2026-04-24 09:28:16.568003+00
82dfb70d-98f5-4995-8c3f-8aa9d805da14	2026-04-19 23:42:26.306705+00	Network Error	400 Bad Request	/api/auth/login	Android App	Riyadh (Central)	8	\N	2026-04-24 09:28:16.568003+00
d2e29a1b-92af-4c9c-8754-da5e87cb26f2	2026-04-18 20:00:19.05343+00	Network Error	Null Reference Exception - Medications	/api/appointments	Android App	Jeddah (Western)	4	\N	2026-04-24 09:28:16.568003+00
b752f8af-836a-4f13-a91f-55c0e1f28ca6	2026-04-26 11:48:01.1+00	Validation Error	Invalid Response Format	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-05-12 05:00:00+00
984d377d-ffa9-460b-b1cf-a4b844939d0f	2026-04-23 17:20:52.651521+00	Network Error	Request Timeout	/api/notifications	iOS App	Madinah (Western / North-West)	11	\N	2026-04-24 09:28:16.568003+00
3a497833-d2fd-422f-a51b-03d127152be7	2026-04-22 17:45:44.644124+00	Validation Error	Null Reference Exception - Medications	/api/lab-results	Android App	Jeddah (Western)	20	\N	2026-04-24 09:28:16.568003+00
8a9ea757-6238-4d14-9ff6-bdc7b98db307	2026-04-26 11:52:05.497+00	Network Error	400 Bad Request	/api/notifications	Android App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
f970f486-c9cc-4c7c-83f2-bbb6f7a70ca8	2026-04-26 11:52:12.65+00	API Failure	Invalid Response Format	/api/patients	Android App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
f4c6aa74-540c-48d7-af3a-9707b72669d6	2026-04-21 03:56:11.504572+00	Auth Error	500 Internal Server Error	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-24 09:28:16.568003+00
cf13da30-282e-4cb7-9648-8374e9ea48b6	2026-04-26 13:34:02.483+00	Timeout	Request Timeout	/api/lab-results	Android App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
5a9a2cca-086e-4376-82f7-3200da4ee9f5	2026-04-20 16:58:26.192164+00	API Failure	Connection Refused	/api/appointments	iOS App	Riyadh (Central)	11	\N	2026-04-24 09:28:16.568003+00
cb6b9f99-3c94-4e16-81e2-004887594c53	2026-04-18 11:17:43.437172+00	Network Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-24 09:28:16.568003+00
e50cc6ee-8138-4e35-8b63-526436db9ca4	2026-04-18 14:20:19.414661+00	App Error	Request Timeout	/api/medications	iOS App	Jeddah (Western)	9	\N	2026-04-24 09:28:16.568003+00
39395301-fc83-4faa-ad3b-a950f4e45b7c	2026-04-22 18:00:16.979879+00	Validation Error	500 Internal Server Error	/api/medications	Android App	Madinah (Western / North-West)	9	\N	2026-04-24 09:28:16.568003+00
edf28867-7c38-43a5-bbce-cddc24b4c3b0	2026-04-24 06:55:03.293161+00	App Error	500 Internal Server Error	/api/medications	iOS App	Riyadh (Central)	5	\N	2026-04-24 09:28:16.568003+00
c2ecdbad-74ae-4d38-a795-c8f7186bc609	2026-04-23 08:14:38.34293+00	Validation Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	iOS App	Jeddah (Western)	14	\N	2026-04-24 09:28:16.568003+00
26ec23a5-d4fc-4608-a70f-a644712eb4d1	2026-04-17 14:25:15.984087+00	API Failure	400 Bad Request	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-24 09:28:16.568003+00
630329af-a47c-4d38-bb9f-19e67b7e7685	2026-04-22 03:04:52.240394+00	Timeout	503 Service Unavailable	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-24 09:28:16.568003+00
f0c0fcc4-4628-44d6-ae2d-ae273c021802	2026-04-19 20:29:59.456951+00	Network Error	500 Internal Server Error	/api/auth/login	Android App	Madinah (Western / North-West)	5	\N	2026-04-24 09:28:16.568003+00
6779ac8e-6c08-44da-bbf9-0aefa8500c8c	2026-04-18 13:37:54.983833+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Madinah (Western / North-West)	9	\N	2026-04-24 09:28:16.568003+00
0babc60d-fbba-4751-8fe1-660d6d322ac8	2026-04-22 08:34:56.955697+00	Timeout	503 Service Unavailable	/api/lab-results	Android App	Jeddah (Western)	18	\N	2026-04-24 09:28:16.568003+00
2b1907c3-9579-477e-a3b9-96f039cb6ded	2026-04-23 01:52:34.090804+00	Auth Error	400 Bad Request	/api/patients	iOS App	Riyadh (Central)	17	\N	2026-04-24 09:28:16.568003+00
c4a4c9df-100d-429d-89c8-bd9791eace57	2026-04-21 17:14:37.526011+00	Network Error	Request Timeout	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-24 09:28:16.568003+00
21e97aa9-3653-429c-803b-777203617334	2026-04-21 05:52:33.438167+00	Network Error	Network Error	/api/prescriptions	Android App	Jeddah (Western)	12	\N	2026-04-24 09:28:16.568003+00
9658a6ed-c498-4745-bb78-4b80b0e6d643	2026-04-23 10:14:51.864269+00	Network Error	400 Bad Request	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-24 09:28:16.568003+00
f962a7d7-496f-4307-958e-4208d49fa0ff	2026-04-20 12:00:08.443609+00	App Error	Request Timeout	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-24 09:28:16.568003+00
074e624a-1495-4375-8de4-fd84d541e80e	2026-04-17 10:43:42.185913+00	API Failure	Connection Refused	/api/medications	Android App	Riyadh (Central)	15	\N	2026-04-24 09:28:16.568003+00
4c4b810d-bf87-44a2-a1db-808c0120fdd6	2026-04-21 01:33:16.404737+00	Validation Error	Connection Refused	/api/medications	Android App	Riyadh (Central)	14	\N	2026-04-24 09:28:16.568003+00
8c5786e5-9354-4b29-b26e-0c83394a2af8	2026-04-21 02:23:39.231281+00	Network Error	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Riyadh (Central)	9	\N	2026-04-24 09:28:16.568003+00
f95126bd-bcc6-43da-8d73-0422340b1832	2026-04-22 08:22:11.323035+00	Auth Error	500 Internal Server Error	/api/patients	iOS App	Madinah (Western / North-West)	7	\N	2026-04-24 09:28:16.568003+00
34ab7d7b-1c43-4726-9ad1-f8f55922b9c2	2026-04-26 13:47:18.568+00	Timeout	Request Timeout	/api/patients	Android App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
be467b38-aeaf-4595-811f-242cc0d9edc1	2026-04-20 23:41:34.037121+00	App Error	500 Internal Server Error	/api/auth/refresh	iOS App	Madinah (Western / North-West)	19	\N	2026-04-24 09:28:16.568003+00
df03c9b6-5506-493a-a3a8-66d9aaff550f	2026-04-19 10:39:41.480544+00	Network Error	503 Service Unavailable	/api/prescriptions	iOS App	Madinah (Western / North-West)	13	\N	2026-04-24 09:28:16.568003+00
4931188f-e253-442e-aaa3-98ae3558501c	2026-04-21 18:44:56.327191+00	Validation Error	503 Service Unavailable	/api/auth/refresh	iOS App	Riyadh (Central)	15	\N	2026-04-24 09:28:16.568003+00
b5ea30a5-a67c-46a0-95e2-790e86435bcc	2026-04-26 14:16:11.935+00	Auth Error	Connection Refused	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-05-12 05:00:00+00
739dd2bb-536b-4ca3-8e83-ae0c123f4315	2026-04-26 14:30:16.764+00	Timeout	Invalid Response Format	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-05-12 05:00:00+00
96f29e78-045d-456c-a379-b2139161e60f	2026-04-21 05:52:13.914273+00	Timeout	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-24 09:28:16.568003+00
dc61a118-3ef3-4879-a5e0-b40267be0a7b	2026-04-26 15:19:48.352+00	API Failure	Null Reference Exception - Medications	/api/notifications	Android App	Jeddah (Western)	9	\N	2026-05-12 05:00:00+00
6a4ea5d0-0f5a-44b2-b5a2-c3024eae5be6	2026-04-23 15:01:21.391759+00	Validation Error	400 Bad Request	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-24 09:28:16.568003+00
c53684bc-ef78-4cd5-9fdc-6c62bd0e7065	2026-04-17 12:14:33.612175+00	App Error	Request Timeout	/api/notifications	iOS App	Riyadh (Central)	17	\N	2026-04-24 09:28:16.568003+00
92248227-29a6-43a4-9bff-3fd461ce8b85	2026-04-20 23:14:06.572596+00	API Failure	Null Reference Exception - Medications	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-24 09:28:16.568003+00
cae7d1cd-cee5-411e-9c1a-e639eae22c4c	2026-04-26 15:36:32.495+00	Auth Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-05-12 05:00:00+00
3ce347c6-52dd-4a72-86e9-70e004230e1a	2026-04-20 05:50:18.941963+00	API Failure	Invalid Response Format	/api/patients	iOS App	Riyadh (Central)	7	\N	2026-04-24 09:28:16.568003+00
db4bd259-31cf-4612-80b5-9209a1bd0b4e	2026-04-26 15:41:52.036+00	App Error	Invalid Response Format	/api/medications	Android App	Madinah (Western / North-West)	3	\N	2026-05-12 05:00:00+00
8299d0af-c0e1-43d5-b1d1-11ab50644e86	2026-04-21 13:09:10.423576+00	Network Error	500 Internal Server Error	/api/notifications	iOS App	Jeddah (Western)	14	\N	2026-04-24 09:28:16.568003+00
f4f2a543-6a30-46d1-96cf-345427afd509	2026-04-18 02:02:58.847815+00	App Error	Connection Refused	/api/lab-results	Android App	Jeddah (Western)	1	\N	2026-04-24 09:28:16.568003+00
8b2750c7-1bec-47ec-9f7f-b51acb76fd49	2026-04-21 17:19:08.89269+00	Auth Error	Connection Refused	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-24 09:28:16.568003+00
6e16c155-12fe-4f75-9cb7-09b285ac9ea1	2026-04-20 16:22:14.574337+00	App Error	400 Bad Request	/api/auth/refresh	Android App	Riyadh (Central)	13	\N	2026-04-24 09:28:16.568003+00
489a6895-c290-4df1-87ad-95b7daae11ac	2026-04-17 13:10:50.024707+00	App Error	Invalid Response Format	/api/auth/refresh	iOS App	Riyadh (Central)	17	\N	2026-04-24 09:28:16.568003+00
78a11520-66a2-41e7-b81a-c7e1b10f9f3e	2026-04-26 15:45:21.477+00	API Failure	503 Service Unavailable	/api/medications	Android App	Jeddah (Western)	19	\N	2026-05-12 05:00:00+00
e1044784-2043-4aed-875d-05ec010b0426	2026-04-26 15:59:47.134+00	Auth Error	Request Timeout	/api/patients	iOS App	Riyadh (Central)	20	\N	2026-05-12 05:00:00+00
01522821-f34f-4709-b8d1-e9c78a168fad	2026-04-26 16:36:17.885+00	Validation Error	503 Service Unavailable	/api/patients	Android App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
38be3ff4-a1c2-4795-b1be-543b759b3300	2026-04-26 16:43:27.943+00	Auth Error	Request Timeout	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-05-12 05:00:00+00
760c4bd1-125d-411d-9d36-85a22c0dcc26	2026-04-26 16:44:51.624+00	Validation Error	400 Bad Request	/api/notifications	iOS App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
84b3626d-16ee-47b4-a93b-b9a32258d858	2026-04-26 16:58:49.041+00	Timeout	Request Timeout	/api/patients	Android App	Madinah (Western / North-West)	19	\N	2026-05-12 05:00:00+00
a5cd6d06-b64a-4a79-ae18-6c4d58fe15d6	2026-04-18 12:26:25.059189+00	API Failure	Network Error	/api/appointments	iOS App	Riyadh (Central)	7	\N	2026-04-24 09:28:16.568003+00
650cbb07-933c-4f38-ad6e-dd4cfb744eb1	2026-04-24 07:34:17.887936+00	API Failure	400 Bad Request	/api/medications	iOS App	Jeddah (Western)	10	\N	2026-04-24 09:28:16.568003+00
26d6a2b4-1ac4-423c-97cf-77e666a7a996	2026-04-21 22:33:46.329679+00	App Error	Request Timeout	/api/auth/login	Android App	Jeddah (Western)	13	\N	2026-04-24 09:28:16.568003+00
551c1ea1-a9fa-4fb0-9c5d-9629cf48c859	2026-04-19 06:10:20.390654+00	Validation Error	Request Timeout	/api/appointments	iOS App	Riyadh (Central)	20	\N	2026-04-24 09:28:16.568003+00
c1f497ec-0897-48e9-818b-19114ffee85a	2026-04-18 14:32:24.004497+00	Timeout	Connection Refused	/api/patients	iOS App	Jeddah (Western)	5	\N	2026-04-24 09:28:16.568003+00
31b7b38d-50bf-46dd-85bb-f9cf2f568d5d	2026-04-19 11:37:17.11001+00	Auth Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-24 09:28:16.568003+00
9d187129-d7f8-4ee6-b0f9-49b87a028e6a	2026-04-21 05:24:04.87904+00	Timeout	500 Internal Server Error	/api/notifications	Android App	Madinah (Western / North-West)	12	\N	2026-04-24 09:28:16.568003+00
132b58a6-a2a4-4a80-bc95-bd34f640b4c6	2026-04-17 22:37:41.049313+00	Timeout	Connection Refused	/api/auth/refresh	iOS App	Riyadh (Central)	17	\N	2026-04-24 09:28:16.568003+00
9512b194-585e-4746-a973-6c04591a29af	2026-04-23 15:36:12.046343+00	Network Error	500 Internal Server Error	/api/notifications	Android App	Riyadh (Central)	13	\N	2026-04-24 09:28:16.568003+00
633b6357-9d84-497c-aaaa-06814e457544	2026-04-18 18:28:45.555911+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Madinah (Western / North-West)	6	\N	2026-04-24 09:28:16.568003+00
0972b7d6-f2f2-46bd-9b87-d9d644daf19a	2026-04-18 04:39:21.492251+00	Timeout	Invalid Response Format	/api/prescriptions	Android App	Jeddah (Western)	20	\N	2026-04-24 09:28:16.568003+00
5226d55d-99d9-4b69-b19b-1433c4bd1bba	2026-04-20 13:22:54.015595+00	Network Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Riyadh (Central)	5	\N	2026-04-24 09:28:16.568003+00
4e93181b-9e91-4cef-9086-52ba309762e0	2026-04-21 03:35:11.80001+00	API Failure	503 Service Unavailable	/api/prescriptions	Android App	Madinah (Western / North-West)	10	\N	2026-04-24 09:28:16.568003+00
e554ea8e-6cdf-4846-9177-3a4b33904ad4	2026-04-23 12:19:44.200482+00	Validation Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Jeddah (Western)	19	\N	2026-04-24 09:28:16.568003+00
8daf3cc2-d7d5-4807-ad2c-e4e83b4a070c	2026-04-19 10:22:37.891018+00	Timeout	Request Timeout	/api/lab-results	Android App	Jeddah (Western)	15	\N	2026-04-24 09:28:16.568003+00
0ee4b225-a5a0-476d-b9d1-25a668881604	2026-04-20 06:37:01.174143+00	App Error	503 Service Unavailable	/api/auth/refresh	Android App	Jeddah (Western)	10	\N	2026-04-24 09:28:16.568003+00
507480e3-1024-4964-b44e-65d2c2cb9379	2026-04-19 14:44:22.175505+00	Timeout	Invalid Response Format	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-24 09:28:16.568003+00
2898d5d9-034e-4b05-a24c-1f52c7484083	2026-04-17 12:06:09.75126+00	API Failure	400 Bad Request	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-24 09:28:16.568003+00
e1c8d900-8481-46ce-9ec8-d413b10e0284	2026-04-17 14:20:44.685662+00	Auth Error	500 Internal Server Error	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-24 09:28:16.568003+00
66515fb0-e6a1-4a38-b9e6-ca9f98845133	2026-04-19 18:32:43.243009+00	Network Error	Connection Refused	/api/lab-results	Android App	Riyadh (Central)	9	\N	2026-04-24 09:28:16.568003+00
4a708127-c7e2-4e8e-b458-ffa470a9409e	2026-04-22 14:03:43.536997+00	API Failure	Network Error	/api/medications	Android App	Riyadh (Central)	3	\N	2026-04-24 09:28:16.568003+00
1a1be197-943b-44fb-b462-9caf8d215705	2026-04-22 17:55:17.882792+00	Network Error	500 Internal Server Error	/api/lab-results	Android App	Jeddah (Western)	10	\N	2026-04-24 09:28:16.568003+00
98e51534-abc6-4e56-bd3e-04dc0bf89d6b	2026-04-21 10:52:00.428064+00	App Error	503 Service Unavailable	/api/notifications	Android App	Madinah (Western / North-West)	15	\N	2026-04-24 09:28:16.568003+00
51ba16d7-b894-46b8-9815-4b89e6093074	2026-04-23 02:51:49.564273+00	App Error	Network Error	/api/auth/refresh	Android App	Riyadh (Central)	9	\N	2026-04-24 09:28:16.568003+00
e918db16-994f-40ec-bce3-d35533055e83	2026-04-23 14:44:14.918494+00	Timeout	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Madinah (Western / North-West)	4	\N	2026-04-24 09:28:16.568003+00
deb19d39-e97b-4505-900e-2ce458610ae0	2026-04-18 18:42:39.956318+00	Timeout	Invalid Response Format	/api/medications	Android App	Riyadh (Central)	12	\N	2026-04-24 09:28:16.568003+00
3cecd19d-a9a0-46d9-bb99-f742cf5957a7	2026-04-24 06:48:38.503445+00	Validation Error	Network Error	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-24 09:28:16.568003+00
17dcd47a-8c31-4aa7-be4d-061c3cef761b	2026-04-17 19:19:57.332748+00	Timeout	Request Timeout	/api/auth/refresh	Android App	Madinah (Western / North-West)	12	\N	2026-04-24 09:28:16.568003+00
704d66a4-a270-4361-96d3-f69e30a3df2b	2026-04-21 02:13:54.948391+00	API Failure	Network Error	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-24 09:28:16.568003+00
69208fe9-3aba-46f9-85b5-6d089c14d48b	2026-04-18 04:31:11.661275+00	App Error	Request Timeout	/api/notifications	Android App	Madinah (Western / North-West)	11	\N	2026-04-24 09:28:16.568003+00
606cab0f-7308-4159-9144-88618b1a016d	2026-04-18 19:26:44.104302+00	Auth Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-24 09:28:16.568003+00
483a27f8-1b4e-43fb-9029-b8d4401934a0	2026-04-20 02:54:55.866282+00	Validation Error	400 Bad Request	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-24 09:28:16.568003+00
ca004be4-190a-4069-86b0-418a337fb5ef	2026-04-18 20:51:11.918829+00	Timeout	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Jeddah (Western)	1	\N	2026-04-24 09:28:16.568003+00
0c3e0c5f-3428-4544-a775-d40970c03df1	2026-04-21 10:06:28.806297+00	App Error	500 Internal Server Error	/api/prescriptions	Android App	Riyadh (Central)	16	\N	2026-04-24 09:28:16.568003+00
101417d0-f6ff-4a64-8952-95cf31eb8c15	2026-04-22 03:53:20.393135+00	API Failure	Network Error	/api/lab-results	Android App	Riyadh (Central)	1	\N	2026-04-24 09:28:16.568003+00
615f34a9-5cad-4c05-a6d1-356e93849894	2026-04-23 09:30:35.651989+00	Network Error	400 Bad Request	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-24 09:28:16.568003+00
e1cb653a-59a3-413e-8a2c-8991e50b5950	2026-04-18 00:19:50.496991+00	App Error	Request Timeout	/api/prescriptions	Android App	Riyadh (Central)	10	\N	2026-04-24 09:28:16.568003+00
33ce7d4b-01b4-4839-9c48-690b6c2a7c00	2026-04-17 16:43:16.58222+00	App Error	503 Service Unavailable	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-24 09:28:16.568003+00
0273c200-26c1-4054-941d-c17ecdb03cf8	2026-04-19 08:19:51.334596+00	Timeout	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Riyadh (Central)	5	\N	2026-04-24 09:28:16.568003+00
b2c40d01-5461-4a80-a0d1-04bfc0309604	2026-04-24 06:11:32.615047+00	App Error	503 Service Unavailable	/api/prescriptions	Android App	Jeddah (Western)	6	\N	2026-04-24 09:28:16.568003+00
f041d99b-56f2-4eaf-a62e-1789d19e6fdd	2026-04-18 22:05:25.612986+00	Timeout	Connection Refused	/api/notifications	Android App	Madinah (Western / North-West)	4	\N	2026-04-24 09:28:16.568003+00
5d1f71ad-4887-4c32-a674-367464eb10b1	2026-04-19 09:03:03.266705+00	API Failure	Network Error	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-24 09:28:16.568003+00
42f76781-a127-471b-83e9-35bc60f98651	2026-04-21 12:08:42.126245+00	Timeout	Request Timeout	/api/appointments	Android App	Riyadh (Central)	18	\N	2026-04-24 09:28:16.568003+00
6ceefc02-86a7-4681-9724-32bc1ed49a51	2026-04-21 10:22:56.237855+00	App Error	Request Timeout	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-24 09:28:16.568003+00
69859a40-828b-4ae9-b76f-ed7531bf50ba	2026-04-23 12:25:51.563041+00	Auth Error	Null Reference Exception - Medications	/api/prescriptions	Android App	Jeddah (Western)	2	\N	2026-04-24 09:28:16.568003+00
4e0f37c2-0405-4b17-8736-11d5fa184f9b	2026-04-21 02:12:37.310906+00	Validation Error	503 Service Unavailable	/api/medications	Android App	Madinah (Western / North-West)	20	\N	2026-04-24 09:28:16.568003+00
28b27f24-3ed2-4a66-bffd-08900eb1ad24	2026-04-18 07:20:42.44513+00	Timeout	Invalid Token - /api/auth/refresh	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-24 09:28:16.568003+00
438996b4-4eb7-44a9-ad38-bafa03b9367e	2026-04-22 22:50:41.213759+00	API Failure	500 Internal Server Error	/api/auth/login	Android App	Madinah (Western / North-West)	1	\N	2026-04-24 09:28:16.568003+00
ecffbf8d-287a-4c8e-b183-96f08ebc7d40	2026-04-21 14:26:49.608059+00	Auth Error	Invalid Response Format	/api/notifications	Android App	Riyadh (Central)	6	\N	2026-04-24 09:28:16.568003+00
2f451a80-14ad-46d3-871f-5965e1a3148a	2026-04-20 12:04:23.060028+00	Network Error	Null Reference Exception - Medications	/api/appointments	Android App	Jeddah (Western)	18	\N	2026-04-24 09:28:16.568003+00
a6257d74-7df5-4dcb-a295-3c3d4dddac93	2026-04-23 09:53:12.033963+00	Auth Error	400 Bad Request	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-24 09:28:16.568003+00
3d4c45dc-7910-484a-89c5-ee97482413fc	2026-04-20 11:58:42.149777+00	API Failure	400 Bad Request	/api/lab-results	Android App	Riyadh (Central)	4	\N	2026-04-24 09:28:16.568003+00
561f7690-7705-4ceb-a623-a188e72c85e3	2026-04-23 23:51:47.877408+00	Network Error	Null Reference Exception - Medications	/api/prescriptions	Android App	Riyadh (Central)	11	\N	2026-04-24 09:28:16.568003+00
437b7949-a935-4434-a793-52668e8de7bd	2026-04-20 12:35:25.833012+00	API Failure	Invalid Response Format	/api/lab-results	Android App	Jeddah (Western)	16	\N	2026-04-24 09:28:16.568003+00
f9bb64b0-3542-4133-babe-5726d24e71f4	2026-04-23 03:42:48.67281+00	API Failure	Network Error	/api/prescriptions	Android App	Jeddah (Western)	17	\N	2026-04-24 09:28:16.568003+00
ce73dad8-86ce-4a47-862b-7ef4373d56b9	2026-04-18 14:11:36.595118+00	App Error	Network Error	/api/auth/refresh	Android App	Riyadh (Central)	7	\N	2026-04-24 09:28:16.568003+00
ea7c645b-4c14-4282-bbc8-d36385810362	2026-04-18 23:43:38.107209+00	Validation Error	500 Internal Server Error	/api/auth/login	Android App	Riyadh (Central)	18	\N	2026-04-24 09:28:16.568003+00
2c527e29-d5a6-41ff-af4e-82887dff3693	2026-04-21 04:04:23.391468+00	Validation Error	400 Bad Request	/api/notifications	Android App	Jeddah (Western)	17	\N	2026-04-24 09:28:16.568003+00
3bcc6532-2aa6-465c-8250-da6ffd4df1de	2026-04-22 22:43:13.361184+00	Timeout	Request Timeout	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-24 09:28:16.568003+00
45208947-2c48-45bd-b67e-b5e855b012ed	2026-04-19 14:33:54.712332+00	API Failure	500 Internal Server Error	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-24 09:28:16.568003+00
3e4edf3e-93d8-4438-b9d5-5dfdc0497106	2026-04-20 17:49:36.852873+00	Validation Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Madinah (Western / North-West)	10	\N	2026-04-24 09:28:16.568003+00
102b3e7d-8875-42cc-8f79-ec395eb4538d	2026-04-24 05:06:38.90173+00	API Failure	Invalid Token - /api/auth/refresh	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-24 09:28:16.568003+00
ecaa5958-0594-408c-ac71-ea0c50c524c1	2026-04-22 01:03:29.961089+00	Network Error	Request Timeout	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-24 09:28:16.568003+00
9feb178c-f227-4c86-aabd-65709793ebe6	2026-04-17 22:19:55.036994+00	Validation Error	Null Reference Exception - Medications	/api/prescriptions	Android App	Jeddah (Western)	12	\N	2026-04-24 09:28:16.568003+00
7f3d2a7b-525b-4d50-b4e8-9d4e87fba28f	2026-04-20 20:38:25.761637+00	Timeout	Connection Refused	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-24 09:28:16.568003+00
e340ff16-eaf2-4488-b150-290dba23039c	2026-04-23 02:23:43.242485+00	Auth Error	Invalid Response Format	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-24 09:28:16.568003+00
ffaaac36-c704-44a8-ab77-6d194a386daf	2026-04-18 13:46:58.996569+00	Network Error	503 Service Unavailable	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-24 09:28:16.568003+00
762e17f0-b9c0-4453-b56b-bde1ab4d6e11	2026-04-22 07:18:08.958364+00	App Error	503 Service Unavailable	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-24 09:28:16.568003+00
9a5c6fb0-75a7-41d8-91b1-8cddaf0d19c6	2026-04-21 05:19:00.906978+00	Timeout	Connection Refused	/api/medications	Android App	Jeddah (Western)	10	\N	2026-04-24 09:28:16.568003+00
f0dc1c39-32d5-4f60-b201-776ba6a9d73c	2026-04-22 18:19:40.88891+00	Timeout	Null Reference Exception - Medications	/api/patients	Android App	Riyadh (Central)	6	\N	2026-04-24 09:28:16.568003+00
ce100d77-3573-4f43-a1a2-06b6a615e3bc	2026-04-20 04:40:31.318331+00	App Error	503 Service Unavailable	/api/auth/refresh	Android App	Madinah (Western / North-West)	11	\N	2026-04-24 09:28:16.568003+00
61cc62ef-61ce-4d9d-9287-d5b039064258	2026-04-23 20:55:50.893327+00	App Error	Request Timeout	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-24 09:28:16.568003+00
41f18ea3-3336-4dd3-917d-1503e66e6ba9	2026-04-21 10:40:00.820926+00	Auth Error	400 Bad Request	/api/lab-results	Android App	Madinah (Western / North-West)	4	\N	2026-04-24 09:28:16.568003+00
4e1b1598-6bbe-4869-889c-b4a98a22b4a5	2026-04-19 23:28:36.861332+00	Timeout	503 Service Unavailable	/api/lab-results	Android App	Madinah (Western / North-West)	11	\N	2026-04-24 09:28:16.568003+00
f696d882-3d8f-4bf4-864b-5d99b4b6b99e	2026-04-24 03:58:18.962306+00	App Error	500 Internal Server Error	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-24 09:28:16.568003+00
566cccc7-c8b3-4ca1-baf7-035987b8df76	2026-04-22 05:13:59.51121+00	Timeout	Invalid Response Format	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-24 09:28:16.568003+00
0fcd09df-5505-4524-a265-1c45026bd20b	2026-04-20 01:46:39.164796+00	Auth Error	Connection Refused	/api/lab-results	Android App	Riyadh (Central)	1	\N	2026-04-24 09:28:16.568003+00
9bbeeabc-2405-4dac-97c3-6417b1e1aa3f	2026-04-23 16:58:57.743465+00	Auth Error	500 Internal Server Error	/api/prescriptions	Android App	Jeddah (Western)	19	\N	2026-04-24 09:28:16.568003+00
8ec52b53-d807-4255-a73e-67c6e755e762	2026-04-19 15:55:58.164647+00	Timeout	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Jeddah (Western)	2	\N	2026-04-24 09:28:16.568003+00
f0c6ac43-416f-4351-9f7b-2c6f1e67a909	2026-04-21 01:00:45.266366+00	API Failure	Invalid Token - /api/auth/refresh	/api/patients	Android App	Jeddah (Western)	10	\N	2026-04-24 09:28:16.568003+00
7d2e8c8f-47d3-4c6e-b05c-9125f9be7ce5	2026-04-20 21:15:23.127887+00	Network Error	Network Error	/api/notifications	Android App	Madinah (Western / North-West)	5	\N	2026-04-24 09:28:16.568003+00
ab128db4-28c2-4ca1-a68a-b4a02137e4c6	2026-04-21 18:46:08.665193+00	Auth Error	500 Internal Server Error	/api/prescriptions	Android App	Madinah (Western / North-West)	14	\N	2026-04-24 09:28:16.568003+00
652f3156-8c46-48e3-a4e6-f32a391b5d21	2026-04-20 18:48:55.03638+00	Timeout	Request Timeout	/api/auth/refresh	Android App	Jeddah (Western)	2	\N	2026-04-24 09:28:16.568003+00
82d9e770-83cd-46fe-b813-e4a21d3da156	2026-04-23 21:41:49.141469+00	API Failure	Invalid Response Format	/api/medications	Android App	Madinah (Western / North-West)	10	\N	2026-04-24 09:28:16.568003+00
83b16561-71ff-43d3-bc59-e3efefb58b70	2026-04-23 22:20:23.469938+00	App Error	Request Timeout	/api/prescriptions	Android App	Jeddah (Western)	12	\N	2026-04-24 09:28:16.568003+00
798e91e7-df00-4153-bb13-81d3d406b9a9	2026-04-20 16:40:26.980047+00	API Failure	Invalid Token - /api/auth/refresh	/api/patients	Android App	Riyadh (Central)	15	\N	2026-04-24 09:28:16.568003+00
afaa5c75-223c-444b-8fac-c9733ae17ddf	2026-04-24 00:28:25.336784+00	Validation Error	Connection Refused	/api/prescriptions	Android App	Madinah (Western / North-West)	13	\N	2026-04-24 09:28:16.568003+00
96fe6202-515a-478e-b580-96edad4d79d5	2026-04-19 04:14:32.646008+00	API Failure	Null Reference Exception - Medications	/api/auth/login	Android App	Madinah (Western / North-West)	3	\N	2026-04-24 09:28:16.568003+00
d9c1e017-3c47-41d7-bc55-e7c62590b277	2026-04-24 08:31:42.128791+00	API Failure	Connection Refused	/api/notifications	Android App	Riyadh (Central)	1	\N	2026-04-24 09:28:16.568003+00
49772efc-623e-4be3-8f62-1aedae59e04e	2026-04-17 09:59:44.541929+00	Timeout	Null Reference Exception - Medications	/api/medications	Android App	Riyadh (Central)	13	\N	2026-04-24 09:28:16.568003+00
b3cc7598-c0fc-4997-9369-3933cfeea5f3	2026-04-19 13:17:11.503812+00	Timeout	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Madinah (Western / North-West)	12	\N	2026-04-24 09:28:16.568003+00
5669c8b4-7eb9-461c-9e9e-f8c8506566f2	2026-04-20 15:00:30.693091+00	Timeout	Connection Refused	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-24 09:28:16.568003+00
7bbd46f3-e194-4c41-96fe-4a68db12d53e	2026-04-20 18:35:38.006061+00	Validation Error	400 Bad Request	/api/auth/login	Android App	Madinah (Western / North-West)	3	\N	2026-04-24 09:28:16.568003+00
6a67f41d-5d70-42fe-9d5f-352047d1b606	2026-04-23 12:09:31.722801+00	API Failure	Invalid Response Format	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-24 09:28:16.568003+00
66678a6a-d490-46bd-a984-2317cf3bce55	2026-04-23 04:30:43.475463+00	App Error	Connection Refused	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-24 09:28:16.568003+00
6b639071-4c73-40b3-af35-28b20d5ce3bf	2026-04-21 03:38:01.959316+00	API Failure	Connection Refused	/api/auth/refresh	Android App	Jeddah (Western)	3	\N	2026-04-24 09:28:16.568003+00
01bbf2e9-f055-43c4-9ccc-20ba230ce125	2026-04-20 18:29:15.108571+00	Auth Error	Connection Refused	/api/patients	Android App	Jeddah (Western)	15	\N	2026-04-24 09:28:16.568003+00
c75ea85e-079a-4844-b700-e84c9cba2522	2026-04-22 13:43:20.843569+00	Timeout	Request Timeout	/api/auth/refresh	Android App	Madinah (Western / North-West)	4	\N	2026-04-24 09:28:16.568003+00
82003b9b-2362-43b7-b004-b33b381296c8	2026-04-22 03:36:38.392123+00	Auth Error	Invalid Response Format	/api/lab-results	Android App	Jeddah (Western)	5	\N	2026-04-24 09:28:16.568003+00
15cf4670-50ac-42f7-9915-a6c3223b33a0	2026-04-21 20:15:28.830206+00	Timeout	Connection Refused	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-24 09:28:16.568003+00
59f6914a-bf60-4217-9cfb-468821932617	2026-04-22 04:29:12.766139+00	App Error	503 Service Unavailable	/api/patients	Android App	Madinah (Western / North-West)	16	\N	2026-04-24 09:28:16.568003+00
3d79180d-0b2e-428f-877a-d534e367be65	2026-04-24 05:34:48.488231+00	Timeout	Invalid Token - /api/auth/refresh	/api/patients	Android App	Jeddah (Western)	16	\N	2026-04-24 09:28:16.568003+00
9003748c-269c-48b8-a8b5-016ba7c7a427	2026-04-18 05:27:27.080924+00	Validation Error	500 Internal Server Error	/api/notifications	Android App	Madinah (Western / North-West)	18	\N	2026-04-24 09:28:16.568003+00
ae99f46e-52bd-447f-9329-33fd894ac5dc	2026-04-22 20:16:22.088673+00	Validation Error	503 Service Unavailable	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-24 09:28:16.568003+00
fe977b33-b5aa-4b43-b711-837c25b8f2ec	2026-04-17 15:44:00.530948+00	Validation Error	500 Internal Server Error	/api/appointments	Android App	Riyadh (Central)	8	\N	2026-04-24 09:28:16.568003+00
a0c1c426-dff5-4a7f-a584-04c23e56555f	2026-04-21 23:55:04.033224+00	App Error	Network Error	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-24 09:28:16.568003+00
ec30d487-ec94-4a52-8f2b-52bbafc26a38	2026-04-21 18:58:56.638241+00	API Failure	Invalid Response Format	/api/patients	Android App	Madinah (Western / North-West)	8	\N	2026-04-24 09:28:16.568003+00
a49d699b-a947-40a3-ad51-48a40f74e3b2	2026-04-21 15:06:39.81912+00	App Error	Network Error	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-24 09:28:16.568003+00
f584382a-41e3-4715-bf48-df78d8bcf5f9	2026-04-23 17:34:26.627985+00	Auth Error	Network Error	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-24 09:28:16.568003+00
9589d6d9-089f-471f-93e5-0d0de2256f01	2026-04-23 00:54:11.050837+00	Auth Error	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Madinah (Western / North-West)	11	\N	2026-04-24 09:28:16.568003+00
3a5e6491-7fba-44f5-a834-8d9e0568a2f4	2026-04-20 09:48:01.743977+00	Timeout	Invalid Response Format	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-24 09:28:16.568003+00
756a9fda-b7c6-49d0-ab89-de92c846e1ad	2026-04-19 11:14:50.409683+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Madinah (Western / North-West)	7	\N	2026-04-24 09:28:16.568003+00
2c574c62-d02f-48be-8b12-f3734a0f3776	2026-04-20 00:45:47.094612+00	Network Error	503 Service Unavailable	/api/appointments	Android App	Jeddah (Western)	13	\N	2026-04-24 09:28:16.568003+00
336ae62c-c6aa-409a-a40f-aa1bb83b3ce1	2026-04-24 03:38:31.391618+00	App Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Jeddah (Western)	7	\N	2026-04-24 09:28:16.568003+00
8b0a7a8b-63c6-4948-ae03-0e5d155a0845	2026-04-19 04:56:43.956648+00	Auth Error	Connection Refused	/api/notifications	Android App	Madinah (Western / North-West)	8	\N	2026-04-24 09:28:16.568003+00
e9bbd857-4891-4c15-9fc2-406190117169	2026-04-22 10:54:51.568064+00	App Error	503 Service Unavailable	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-24 09:28:16.568003+00
8d0fe4e6-dca3-472f-8442-e5b2903db2a6	2026-04-21 01:41:32.080965+00	Auth Error	Connection Refused	/api/lab-results	Android App	Madinah (Western / North-West)	19	\N	2026-04-24 09:28:16.568003+00
9fbd5389-430e-4d5e-a41e-9e9c23187297	2026-04-19 04:29:17.0744+00	API Failure	Connection Refused	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-24 09:28:16.568003+00
68c13290-0038-4910-a474-ab6c2717e340	2026-04-19 06:25:01.005515+00	Auth Error	503 Service Unavailable	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-24 09:28:16.568003+00
5e00c264-ef92-48dd-a441-39ab77f354d1	2026-04-18 09:11:19.896289+00	Auth Error	Null Reference Exception - Medications	/api/auth/login	Android App	Jeddah (Western)	7	\N	2026-04-24 09:28:16.568003+00
232c8ed9-156f-448e-9eb5-a6b39ee9be1e	2026-04-20 22:23:22.606263+00	App Error	Null Reference Exception - Medications	/api/lab-results	Android App	Jeddah (Western)	9	\N	2026-04-24 09:28:16.568003+00
78005552-ea86-4900-bcdc-b79814f7d371	2026-04-21 11:14:13.124827+00	Auth Error	Invalid Response Format	/api/notifications	iOS App	Madinah (Western / North-West)	9	\N	2026-04-24 09:28:16.568003+00
1cef6362-62c7-4a63-bc06-a026e19c3563	2026-04-18 05:12:51.888758+00	Network Error	Request Timeout	/api/lab-results	iOS App	Riyadh (Central)	17	\N	2026-04-24 09:28:16.568003+00
8b821760-80b6-4f8c-b3f1-1e6ac070ab90	2026-04-23 00:53:02.575661+00	Validation Error	Network Error	/api/lab-results	iOS App	Madinah (Western / North-West)	3	\N	2026-04-24 09:28:16.568003+00
405c1e2b-939a-40cf-91a4-844f3de83d0d	2026-04-17 12:13:07.465275+00	API Failure	500 Internal Server Error	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-24 09:28:16.568003+00
98541503-f551-4f2d-8870-d1f1cf47dad6	2026-04-23 17:47:32.304708+00	API Failure	500 Internal Server Error	/api/lab-results	iOS App	Madinah (Western / North-West)	19	\N	2026-04-24 09:28:16.568003+00
4d8af0c3-aff3-4c4f-a02c-0cb2f7aa4fe8	2026-04-23 21:10:14.367141+00	API Failure	400 Bad Request	/api/appointments	iOS App	Riyadh (Central)	1	\N	2026-04-24 09:28:16.568003+00
c610ad05-56e8-4e50-b1ea-c156cd0f1573	2026-04-18 17:58:23.547828+00	API Failure	400 Bad Request	/api/auth/refresh	Android App	Madinah (Western / North-West)	2	\N	2026-04-24 09:28:16.568003+00
b7b9d1ca-2827-499d-a1c7-ee525503d4f2	2026-04-21 13:24:30.476987+00	Auth Error	503 Service Unavailable	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-24 09:28:16.568003+00
1c51bf97-8d60-47ef-b5eb-adecf3d8bc59	2026-04-18 05:03:54.447246+00	Auth Error	503 Service Unavailable	/api/patients	Android App	Jeddah (Western)	3	\N	2026-04-24 09:28:16.568003+00
86572a1b-bd05-4324-a445-ef96d92ee06b	2026-04-22 09:46:45.881965+00	Network Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Madinah (Western / North-West)	3	\N	2026-04-24 09:28:16.568003+00
9beef91b-ad8b-48d7-b579-3dfc69ad7f93	2026-04-21 04:10:36.034033+00	Validation Error	400 Bad Request	/api/appointments	Android App	Riyadh (Central)	13	\N	2026-04-24 09:28:16.568003+00
ad229c23-2fad-445c-a6f1-236d5c591856	2026-04-21 17:38:41.996002+00	Network Error	Network Error	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-24 09:28:16.568003+00
b0d28033-762f-4a6a-b1e7-a76223534492	2026-04-20 15:41:55.440008+00	Network Error	500 Internal Server Error	/api/lab-results	Android App	Riyadh (Central)	11	\N	2026-04-24 09:28:16.568003+00
4a9bdc0d-6f46-491a-a75f-6972ebfe0e37	2026-04-21 08:56:05.075319+00	Network Error	Network Error	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-24 09:28:16.568003+00
d3a2cad7-0622-4965-b8cf-406b09f20b7a	2026-04-20 13:26:49.923768+00	App Error	400 Bad Request	/api/patients	Android App	Madinah (Western / North-West)	2	\N	2026-04-24 09:28:16.568003+00
e18675dd-92a9-4856-be8c-dc3b8e4b0512	2026-04-19 01:08:41.692079+00	App Error	500 Internal Server Error	/api/auth/refresh	Android App	Jeddah (Western)	14	\N	2026-04-24 09:28:16.568003+00
8208dc22-5fb4-4e97-b3a4-342adc423216	2026-04-19 15:35:31.847354+00	App Error	Null Reference Exception - Medications	/api/appointments	Android App	Riyadh (Central)	5	\N	2026-04-24 09:28:16.568003+00
cbd33f71-b109-4edc-8d0c-9abf0bcd12c5	2026-04-23 11:28:12.65234+00	Auth Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Jeddah (Western)	20	\N	2026-04-24 09:28:16.568003+00
617dd120-e5cd-4efe-9484-679bc30d7fe6	2026-04-21 13:06:52.065916+00	App Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Jeddah (Western)	17	\N	2026-04-24 09:28:16.568003+00
a9817646-a7ee-4512-ac64-d7b1c1efd2f4	2026-04-19 03:32:09.955439+00	Network Error	Connection Refused	/api/prescriptions	Android App	Jeddah (Western)	5	\N	2026-04-24 09:28:16.568003+00
54406b45-9452-40e7-8f60-ab13629d11e4	2026-04-18 21:59:59.01389+00	Network Error	503 Service Unavailable	/api/patients	Android App	Madinah (Western / North-West)	16	\N	2026-04-24 09:28:16.568003+00
a323e690-1936-4791-8119-796b1e349962	2026-04-21 00:15:17.487658+00	Network Error	503 Service Unavailable	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-24 09:28:16.568003+00
5da4833e-360b-4443-8393-b0292e71e57f	2026-04-20 07:52:25.468498+00	Auth Error	Connection Refused	/api/notifications	Android App	Riyadh (Central)	8	\N	2026-04-24 09:28:16.568003+00
e55aed5a-d1ca-464c-8b57-e4d820fb8444	2026-04-23 00:57:51.475859+00	API Failure	503 Service Unavailable	/api/appointments	Android App	Riyadh (Central)	6	\N	2026-04-24 09:28:16.568003+00
9b6e8604-68ee-41e4-aa4b-ba6422f7a163	2026-04-23 15:49:14.507773+00	Network Error	Network Error	/api/prescriptions	Android App	Madinah (Western / North-West)	9	\N	2026-04-24 09:28:16.568003+00
d4f3e7f5-33f1-4a43-a93e-6aae27cad32e	2026-04-23 23:11:06.309855+00	Network Error	Connection Refused	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-24 09:28:16.568003+00
843ca796-30d5-4e18-831c-5ea4ca3311b6	2026-04-20 18:31:04.639671+00	Auth Error	400 Bad Request	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-24 09:28:16.568003+00
76e5b288-5d7a-4973-8ae6-7fa561d24429	2026-04-23 12:09:14.781524+00	Timeout	503 Service Unavailable	/api/prescriptions	Android App	Riyadh (Central)	1	\N	2026-04-24 09:28:16.568003+00
96ac3881-9e18-4272-9b4a-36b558d9395b	2026-04-17 10:18:12.895364+00	Validation Error	Connection Refused	/api/auth/refresh	Android App	Riyadh (Central)	12	\N	2026-04-24 09:28:16.568003+00
ee771222-df83-4019-98a4-e4f371a6831e	2026-04-19 20:19:06.730613+00	Auth Error	400 Bad Request	/api/prescriptions	Android App	Jeddah (Western)	17	\N	2026-04-24 09:28:16.568003+00
c6c9854f-3b18-4101-bb68-939def2d43ae	2026-04-23 18:57:06.489429+00	Auth Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Jeddah (Western)	7	\N	2026-04-24 09:28:16.568003+00
739f581c-3081-4eef-8ff6-fa8393256904	2026-04-21 00:48:57.400373+00	Auth Error	Network Error	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-24 09:28:16.568003+00
4c11c09d-9de2-4e24-a37b-8aba8f44912f	2026-04-21 04:40:44.384331+00	Timeout	Connection Refused	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-24 09:28:16.568003+00
22fd5bb6-fd55-49af-943d-3d858da27942	2026-04-20 09:08:24.916241+00	App Error	Invalid Response Format	/api/lab-results	Android App	Riyadh (Central)	17	\N	2026-04-24 09:28:16.568003+00
1dedfe79-b933-42e4-aad6-2f9eca53b261	2026-04-26 17:00:31.644+00	Validation Error	503 Service Unavailable	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
c215ccf7-76ed-43f0-873a-5373f39f9abb	2026-04-26 17:29:16.339+00	Network Error	Request Timeout	/api/auth/login	Android App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
cbb7e8c5-592e-4343-9a46-885833bbfb10	2026-04-26 18:41:31.709+00	API Failure	Invalid Response Format	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
617eb197-e226-4402-8b63-864133d0984a	2026-04-26 18:45:27.603+00	Validation Error	500 Internal Server Error	/api/prescriptions	iOS App	Madinah (Western / North-West)	5	\N	2026-05-12 05:00:00+00
744d9848-fc98-461a-9540-5179df6b91b2	2026-04-26 18:46:27.216+00	Auth Error	Invalid Response Format	/api/lab-results	iOS App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
9ed4a426-d33f-4a5f-aa5b-150f8f7496db	2026-04-26 18:50:13.248+00	Network Error	Network Error	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-05-12 05:00:00+00
1f2faeb7-7e9b-42cf-af1f-93b5a15e3792	2026-04-26 19:13:31.26+00	API Failure	Network Error	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-05-12 05:00:00+00
07d64f28-c9ac-4d25-b46a-560be334c10d	2026-04-26 19:40:56.276+00	App Error	Null Reference Exception - Medications	/api/patients	Android App	Jeddah (Western)	19	\N	2026-05-12 05:00:00+00
4eecc22f-c94d-41e8-90dd-8d0bf389998b	2026-04-26 19:43:46.041+00	Network Error	500 Internal Server Error	/api/medications	iOS App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
84eea3e5-2a7b-49f4-9aab-e6adac518966	2026-04-26 20:03:25.629+00	Auth Error	500 Internal Server Error	/api/prescriptions	iOS App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
361ac427-2311-492f-9067-c622d078d87a	2026-04-26 20:30:24.27+00	App Error	Invalid Response Format	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-05-12 05:00:00+00
23713fa4-65c4-497a-934b-e4d5cfed2fe7	2026-04-26 21:01:34.326+00	Network Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
c4a79639-b695-4c88-9a8a-e07170843385	2026-04-26 21:31:32.323+00	Auth Error	Null Reference Exception - Medications	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-05-12 05:00:00+00
03a88c63-4f58-47d3-af8c-2c64b1477d78	2026-04-26 22:02:42.36+00	App Error	Invalid Response Format	/api/auth/refresh	Android App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
41add48a-db58-4c1e-adf6-19e9577344ec	2026-04-26 22:04:16.377+00	Auth Error	Invalid Response Format	/api/auth/login	Android App	Jeddah (Western)	19	\N	2026-05-12 05:00:00+00
ff398325-8344-4a9b-8e0a-a864f5103f88	2026-04-26 22:17:50.733+00	API Failure	503 Service Unavailable	/api/auth/refresh	iOS App	Riyadh (Central)	7	\N	2026-05-12 05:00:00+00
20413852-68f9-47ec-a2ee-f858b4d78cd0	2026-04-26 23:05:04.317+00	App Error	400 Bad Request	/api/notifications	iOS App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
07e24a7d-f14a-4594-92f0-f492bc6e21aa	2026-04-26 23:12:31.447+00	Network Error	500 Internal Server Error	/api/prescriptions	Android App	Riyadh (Central)	13	\N	2026-05-12 05:00:00+00
c2705830-2a53-4f99-940c-9c11b601651c	2026-04-26 23:19:17.851+00	Network Error	Invalid Response Format	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-05-12 05:00:00+00
ac5a20b2-6190-4661-8438-9510ccb6ae55	2026-04-26 23:20:21.969+00	Timeout	Request Timeout	/api/notifications	iOS App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
ee2b589e-0071-4734-bb04-95528c3341f6	2026-04-27 00:13:40.099+00	Timeout	Null Reference Exception - Medications	/api/lab-results	Android App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
689e0c99-9d71-4196-a155-68a9d814dfe4	2026-04-27 00:32:21.291+00	Network Error	Connection Refused	/api/auth/refresh	Android App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
b453f530-79de-4fb1-a8bc-57df71e99ac5	2026-04-27 00:35:40.281+00	App Error	Null Reference Exception - Medications	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-05-12 05:00:00+00
0a4c7b47-d2e4-4e5c-b4a7-ea6f6c8f2f11	2026-04-27 01:02:20.893+00	Auth Error	503 Service Unavailable	/api/patients	Android App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
146b6e0b-2d93-4631-b0e5-54038e536832	2026-04-27 01:29:46.45+00	Network Error	Request Timeout	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-05-12 05:00:00+00
7ba50774-cfd1-41b0-b782-9d6c98563dbe	2026-04-27 01:43:52.772+00	App Error	503 Service Unavailable	/api/auth/login	Android App	Jeddah (Western)	14	\N	2026-05-12 05:00:00+00
68d25b84-da9c-4e49-9cd7-2a5fc3a9c30d	2026-04-27 02:26:58.974+00	Validation Error	Request Timeout	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-05-12 05:00:00+00
05ccd1f2-db4a-462b-952b-2e35d734de22	2026-04-27 04:19:09.423+00	Auth Error	Request Timeout	/api/prescriptions	Android App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
be7102b9-ebb3-4205-98e5-2b1aecbb0098	2026-04-27 04:35:47.875+00	Auth Error	Invalid Response Format	/api/notifications	Android App	Riyadh (Central)	13	\N	2026-05-12 05:00:00+00
5cb2ae74-54c5-4241-b938-0d914d0e57b3	2026-04-27 04:36:08.105+00	Timeout	Network Error	/api/medications	iOS App	Madinah (Western / North-West)	3	\N	2026-05-12 05:00:00+00
dc4036d4-d260-49f2-8839-176dbf090037	2026-04-27 04:39:46.602+00	Auth Error	503 Service Unavailable	/api/lab-results	Android App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
d890a373-c45d-4f66-abaf-03f46014fb95	2026-04-27 04:46:44.75+00	Validation Error	Invalid Response Format	/api/notifications	iOS App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
fec733f8-fdcf-43db-819b-931cddedd7a4	2026-04-27 05:07:33.817+00	Timeout	Invalid Response Format	/api/appointments	iOS App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
4a4ca85b-8050-4c0e-8fb5-2783ab5d0b4b	2026-04-27 05:19:04.22+00	Timeout	Null Reference Exception - Medications	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-05-12 05:00:00+00
8ef31fd4-65a0-420c-8392-9b1cfabcba93	2026-04-27 06:02:40.194+00	Network Error	Request Timeout	/api/auth/login	iOS App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
78597438-aa56-4045-92eb-cb58824b540d	2026-04-27 06:15:32.796+00	API Failure	Null Reference Exception - Medications	/api/prescriptions	iOS App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
dbea03e3-1688-4b6a-88fb-49f46e25904b	2026-04-27 06:32:18.335+00	Network Error	503 Service Unavailable	/api/patients	Android App	Madinah (Western / North-West)	5	\N	2026-05-12 05:00:00+00
16513797-e439-4c1d-94d9-de2d59f38cdc	2026-04-27 06:32:27.117+00	API Failure	503 Service Unavailable	/api/notifications	iOS App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
e2c4dac6-b3c7-4e1a-885e-8e8994d612a7	2026-04-27 06:57:52.124+00	Network Error	500 Internal Server Error	/api/prescriptions	Android App	Riyadh (Central)	4	\N	2026-05-12 05:00:00+00
fb6c3968-7209-45ef-8717-7df28ca58a52	2026-04-27 07:17:48.763+00	Auth Error	500 Internal Server Error	/api/notifications	iOS App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
2a5c729f-6417-43b6-b40c-b9e7d450dbe9	2026-04-27 07:56:21.676+00	Auth Error	Network Error	/api/patients	Android App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
f8b2e6b2-fedc-43c6-ae12-90a56d1c20d6	2026-04-27 07:57:44.792+00	Timeout	503 Service Unavailable	/api/auth/refresh	iOS App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
73481403-1d49-4425-a9f6-a1f33e832269	2026-04-27 08:08:33.249+00	Timeout	500 Internal Server Error	/api/auth/login	iOS App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
0ca4df9d-0a49-4b85-b9fd-6b3e87b554ac	2026-04-27 08:19:10.695+00	App Error	503 Service Unavailable	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
6d1a5c9b-1a2b-4cb1-bb5d-7b71ff08e1e0	2026-04-27 08:22:21.359+00	Network Error	Connection Refused	/api/lab-results	Android App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
e5269b97-6545-4881-b534-a6290e39afc9	2026-04-27 08:24:41.161+00	Auth Error	Network Error	/api/notifications	iOS App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
446d6d2a-55bd-4249-be0f-0ced1940c093	2026-04-27 08:47:57.457+00	Network Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
9b8ccdc8-9604-405b-9399-436dcaf2efa0	2026-04-27 09:07:45.069+00	App Error	Null Reference Exception - Medications	/api/appointments	Android App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
123d8cef-5ba8-4c4d-82d6-210325743442	2026-04-27 09:15:49.692+00	Validation Error	500 Internal Server Error	/api/patients	Android App	Jeddah (Western)	8	\N	2026-05-12 05:00:00+00
ab65d18b-6fb7-4222-ba4a-e879ee8c3f7f	2026-04-27 09:23:57.447+00	API Failure	Request Timeout	/api/prescriptions	Android App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
610cfb94-752f-406a-b922-68cca3d7c366	2026-04-27 09:42:57.157+00	Timeout	Connection Refused	/api/lab-results	Android App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
10f50d0f-5bcd-43a0-9e20-5ba14597b9a3	2026-04-27 09:50:34.545+00	Validation Error	500 Internal Server Error	/api/notifications	iOS App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
325f83db-f1c7-4359-8a25-2468c5cd4a03	2026-04-27 09:52:21.842+00	Validation Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Jeddah (Western)	1	\N	2026-05-12 05:00:00+00
bb0a3f13-60b0-4848-8db1-b65db20dc9f4	2026-04-27 10:26:04.514+00	Auth Error	500 Internal Server Error	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-05-12 05:00:00+00
a023c155-6fe5-4226-a68b-8f7cea22a70c	2026-04-27 10:51:32.961+00	Auth Error	503 Service Unavailable	/api/notifications	iOS App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
65146ca5-7569-4f84-8306-8cccc84131d4	2026-04-27 11:19:36.538+00	Network Error	Invalid Response Format	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-05-12 05:00:00+00
fa4f0bee-569f-48ea-91ef-03ac01db50dc	2026-04-27 11:23:55.888+00	Validation Error	503 Service Unavailable	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
362a9e08-9681-498b-b6a9-8539166839e2	2026-04-27 11:32:16.32+00	Validation Error	Network Error	/api/notifications	iOS App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
7a8ed9a4-6833-4932-b792-b12d94b891de	2026-04-27 11:39:09.113+00	Auth Error	Request Timeout	/api/auth/refresh	iOS App	Madinah (Western / North-West)	13	\N	2026-05-12 05:00:00+00
71a396d1-8c13-403f-aad2-c9ae8ed78221	2026-04-27 11:52:56.019+00	API Failure	Invalid Response Format	/api/notifications	Android App	Jeddah (Western)	14	\N	2026-05-12 05:00:00+00
71ddf588-83a7-43b9-a243-4bdc7fbbaa4e	2026-04-27 11:57:12.035+00	Timeout	Invalid Response Format	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-05-12 05:00:00+00
6d54bcd6-9571-48ae-b11d-a7f5703f8c91	2026-04-27 13:12:05.712+00	Timeout	Request Timeout	/api/patients	iOS App	Riyadh (Central)	1	\N	2026-05-12 05:00:00+00
5909217b-3519-45f1-a72e-f42611ee61da	2026-04-27 13:19:01.513+00	Timeout	503 Service Unavailable	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
3f4924ea-5256-4ff4-87ca-03352d79c023	2026-04-27 13:40:56.621+00	API Failure	400 Bad Request	/api/auth/refresh	iOS App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
a1add1e2-a168-4150-868e-1c22589ed173	2026-04-27 13:42:16.196+00	Timeout	Connection Refused	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
8806bff0-7bf3-402f-8368-4a885a6c60ec	2026-04-27 13:51:00.729+00	API Failure	Invalid Response Format	/api/auth/login	Android App	Madinah (Western / North-West)	3	\N	2026-05-12 05:00:00+00
c57ab181-6f1f-4d3d-a4e5-97918b48450d	2026-04-27 14:06:51.376+00	App Error	Network Error	/api/auth/login	Android App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
e9e952d6-c299-4565-aff9-ad82239ac7fd	2026-04-27 14:11:53.611+00	App Error	503 Service Unavailable	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-05-12 05:00:00+00
09d8477e-6a5a-4341-ba3f-760afc283372	2026-04-27 14:22:12.661+00	Timeout	503 Service Unavailable	/api/medications	Android App	Jeddah (Western)	17	\N	2026-05-12 05:00:00+00
e8a182f5-bbaa-4077-b0a6-e7c3365da4cc	2026-04-27 14:24:23.619+00	API Failure	Invalid Response Format	/api/auth/login	iOS App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
c2fe0484-2c33-44b6-959e-1eeac1651db6	2026-04-27 14:29:03.789+00	App Error	Null Reference Exception - Medications	/api/appointments	Android App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
37148640-471d-4663-afdd-9e03ebb1459b	2026-04-27 14:30:48.37+00	Network Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	iOS App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
b2d86045-39ff-4607-ae0b-81abb26de4f0	2026-04-27 15:01:57.624+00	Timeout	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Jeddah (Western)	14	\N	2026-05-12 05:00:00+00
32005a30-1e25-4c61-9573-f2b2d2037a03	2026-04-27 15:26:33.244+00	Auth Error	Request Timeout	/api/medications	Android App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
d25a5358-a41c-4237-baa8-a813a090f6e3	2026-04-27 15:40:04.429+00	App Error	Connection Refused	/api/prescriptions	iOS App	Jeddah (Western)	20	\N	2026-05-12 05:00:00+00
b84c98a1-d615-4dbb-8ac5-e4fe910af976	2026-04-27 15:52:47.346+00	Validation Error	Connection Refused	/api/patients	Android App	Madinah (Western / North-West)	5	\N	2026-05-12 05:00:00+00
0d4e30cb-bebb-4b20-8e92-01c080d0aa92	2026-04-27 16:10:55.977+00	Validation Error	503 Service Unavailable	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-05-12 05:00:00+00
13156039-f003-44ed-add2-7c4f12e241ae	2026-04-27 16:15:10.376+00	Network Error	Network Error	/api/medications	Android App	Riyadh (Central)	20	\N	2026-05-12 05:00:00+00
e6c12cf8-26b6-42a9-9ae0-2d0b42f97e09	2026-04-27 16:15:24.061+00	App Error	Null Reference Exception - Medications	/api/notifications	iOS App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
61a2f775-46f2-4cda-96c7-5b119e18b229	2026-04-27 16:18:53.694+00	API Failure	Network Error	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
bcbfe1c7-3bce-4a8e-a62b-d72cf2d327b0	2026-04-27 17:02:28.519+00	Timeout	Connection Refused	/api/patients	iOS App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
30f2a99e-cf10-4160-8876-a421d6fe6e17	2026-04-27 17:13:00.679+00	Timeout	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
a9643387-97d5-490b-ac94-71e74fc04cd6	2026-04-27 17:36:52.111+00	API Failure	Null Reference Exception - Medications	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-05-12 05:00:00+00
97557a1b-b863-4747-af48-e897672f0e76	2026-04-27 17:49:14.056+00	Network Error	500 Internal Server Error	/api/auth/refresh	iOS App	Madinah (Western / North-West)	9	\N	2026-05-12 05:00:00+00
872084fe-9071-43ee-8df0-28a94a748aab	2026-04-27 17:56:04.842+00	Timeout	Null Reference Exception - Medications	/api/auth/refresh	Android App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
9cb73c91-0c75-4830-9486-9214ce2010c2	2026-04-27 18:33:25.905+00	App Error	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Jeddah (Western)	10	\N	2026-05-12 05:00:00+00
321f9e0d-b267-4503-8230-103caa16ed8d	2026-04-27 19:03:11.995+00	Network Error	Invalid Response Format	/api/medications	Android App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
25da7cb6-f8ac-470d-adec-6635610f2466	2026-04-27 19:03:18.116+00	App Error	Null Reference Exception - Medications	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-05-12 05:00:00+00
61fa1ece-88fc-4f7d-8ce6-ef890bd0a89e	2026-04-27 19:08:38.396+00	Auth Error	Network Error	/api/appointments	Android App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
d184ce65-0a29-46de-a61f-e0fae9b16183	2026-04-27 19:12:40.415+00	Auth Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
f4e2ce21-4469-4566-89ff-9704133a03a1	2026-04-27 19:25:23.987+00	Network Error	503 Service Unavailable	/api/patients	Android App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
59138dd5-fee9-46e5-91f3-82fc91d880ae	2026-04-27 19:33:10.195+00	Auth Error	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
981e2dfb-d653-4755-b610-b5b91733f66a	2026-04-27 19:38:17.418+00	Network Error	Connection Refused	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
9e4ab550-a026-49db-b321-9049b98a9390	2026-04-27 19:57:03.849+00	Validation Error	Network Error	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
f1f330a6-394b-4363-98b5-d4ae915307fa	2026-04-27 20:36:20.377+00	Auth Error	Invalid Response Format	/api/prescriptions	Android App	Riyadh (Central)	20	\N	2026-05-12 05:00:00+00
7780f075-9cf4-4117-9036-e1dd44009ddd	2026-04-27 20:57:25.369+00	App Error	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
5cb7673f-1571-40a6-8c21-a3c41e26c3d6	2026-04-27 21:19:23.856+00	API Failure	Request Timeout	/api/lab-results	Android App	Riyadh (Central)	1	\N	2026-05-12 05:00:00+00
13d8ba0a-8ce8-4c2d-ab93-4ff8d6743bb3	2026-04-27 21:50:53.685+00	App Error	500 Internal Server Error	/api/medications	iOS App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
043c376b-832f-468d-a467-de782c2fafa0	2026-04-27 21:51:45.583+00	App Error	500 Internal Server Error	/api/notifications	Android App	Riyadh (Central)	13	\N	2026-05-12 05:00:00+00
6976b4c0-51d9-468e-bf22-afa39c4ad95f	2026-04-27 22:52:38.354+00	API Failure	Network Error	/api/patients	iOS App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
20a35d26-de12-4bae-813e-e249d8491f06	2026-04-27 22:58:50.538+00	API Failure	Null Reference Exception - Medications	/api/notifications	iOS App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
49a7142d-a264-4b36-9c98-5032beb49103	2026-04-28 00:00:04.195+00	Network Error	Request Timeout	/api/notifications	Android App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
3b617c6b-54d9-4b6f-b42b-a28bc280354e	2026-04-28 00:07:49.026+00	Validation Error	Connection Refused	/api/patients	Android App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
4c6ee8d5-3d7b-490c-8f7f-81fbe8796938	2026-04-28 00:18:15.476+00	Auth Error	Connection Refused	/api/prescriptions	Android App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
378ed548-b0c6-4761-a0cb-b5a0386a6c40	2026-04-28 00:52:35.903+00	Auth Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Riyadh (Central)	13	\N	2026-05-12 05:00:00+00
b7c5a943-f1f1-4edd-ad0c-c25e24760a68	2026-04-28 00:56:30.873+00	Network Error	Request Timeout	/api/lab-results	Android App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
4d8448a7-93ea-4b1a-9fb6-042ff251fc3a	2026-04-28 01:13:50.32+00	Validation Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Madinah (Western / North-West)	12	\N	2026-05-12 05:00:00+00
46952321-ce60-4f52-b753-c18f4dabb5ae	2026-04-28 01:34:16.311+00	Timeout	Connection Refused	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-05-12 05:00:00+00
af98ad98-8d31-4cec-ae39-0d109e939807	2026-04-28 01:45:19.45+00	API Failure	Request Timeout	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-05-12 05:00:00+00
7bcce20b-ad28-4fd1-ae94-796206c37f88	2026-04-28 03:25:24.42+00	App Error	Request Timeout	/api/appointments	iOS App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
103ed0b5-1aee-41f3-83f0-7603162d1c56	2026-04-28 05:01:52.006+00	Auth Error	400 Bad Request	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-05-12 05:00:00+00
c0897cf0-7d4a-4bfd-bb45-5aea996498a8	2026-04-28 05:28:36.72+00	API Failure	500 Internal Server Error	/api/auth/refresh	Android App	Madinah (Western / North-West)	4	\N	2026-05-12 05:00:00+00
179ed7e6-6ac4-4e73-9b04-e69b1c4760f6	2026-04-28 05:38:08.666+00	Timeout	400 Bad Request	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
1bbd861a-48ab-430e-bde8-cef82f145226	2026-04-28 05:52:17.955+00	App Error	Network Error	/api/lab-results	iOS App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
6b95776e-63bb-45af-94ca-8e0e67a4606d	2026-04-28 06:09:29.571+00	Auth Error	500 Internal Server Error	/api/auth/refresh	Android App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
36250c92-5faf-4f70-adce-e7b3e2a3009d	2026-04-28 06:20:30.866+00	Network Error	Network Error	/api/medications	Android App	Madinah (Western / North-West)	10	\N	2026-05-12 05:00:00+00
78137bf8-348e-4181-bea7-2b1ea2c1311c	2026-04-28 06:44:29.581+00	Validation Error	500 Internal Server Error	/api/lab-results	Android App	Jeddah (Western)	17	\N	2026-05-12 05:00:00+00
adc0c51c-ce40-49a9-9276-e389f55aa89e	2026-04-28 06:51:50.581+00	App Error	Invalid Response Format	/api/notifications	Android App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
9133d4e4-4e7f-4e10-91f0-7636a2fd98e2	2026-04-28 06:59:36.596+00	Validation Error	503 Service Unavailable	/api/auth/refresh	Android App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
6e8c9328-e522-4b65-88e6-355a6287d3e6	2026-04-28 07:15:39.407+00	Validation Error	Request Timeout	/api/prescriptions	Android App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
df5c1440-461f-44d9-a969-449705a744da	2026-04-28 07:32:33.657+00	Network Error	Request Timeout	/api/patients	Android App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
1f74e7f7-f6d2-4614-a41f-d797c17bd2d1	2026-04-28 07:32:35.491+00	Auth Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Riyadh (Central)	19	\N	2026-05-12 05:00:00+00
fd9a0bf7-e91f-4919-b1cc-566bc292c7e7	2026-04-28 07:50:04.678+00	API Failure	Null Reference Exception - Medications	/api/prescriptions	Android App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
8ea9367a-e25c-497a-9f8f-ff02a6019cfd	2026-04-28 07:56:22.088+00	API Failure	Invalid Response Format	/api/lab-results	iOS App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
ea839fbf-ef93-4b86-b0d2-cdb0576e406c	2026-04-28 08:01:32.734+00	API Failure	Invalid Response Format	/api/lab-results	iOS App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
f08f5e5c-775e-4f97-ab98-1b15d949cb20	2026-04-28 08:02:23.166+00	Validation Error	Request Timeout	/api/auth/refresh	iOS App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
2cdefeb9-898e-496e-a158-9976ac32395e	2026-04-28 08:38:57.726+00	Network Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
e96e5508-c9b3-4b5e-8075-135f1bbdd18a	2026-04-28 09:09:41.52+00	Timeout	Invalid Response Format	/api/medications	iOS App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
d67874cb-350c-4ba3-99aa-b5022a652739	2026-04-28 09:22:54.629+00	Timeout	500 Internal Server Error	/api/lab-results	Android App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
4fb2f8c2-517a-4003-849a-1593a52d0d33	2026-04-28 09:35:15.813+00	Auth Error	Null Reference Exception - Medications	/api/notifications	iOS App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
360516a2-c560-4174-88fe-e4b133d756d7	2026-04-28 10:18:25.631+00	Validation Error	Network Error	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
477573a3-a0db-44b5-85c4-ecd87049a0d0	2026-04-28 11:13:25.254+00	Timeout	Invalid Token - /api/auth/refresh	/api/notifications	iOS App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
0aa9f44b-5abb-407c-84ae-071e441fd4d6	2026-04-28 12:05:12.119+00	Validation Error	500 Internal Server Error	/api/patients	iOS App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
3ff68983-4843-4269-842b-b6d1085fed90	2026-04-28 12:22:09.253+00	Timeout	Invalid Response Format	/api/appointments	Android App	Jeddah (Western)	20	\N	2026-05-12 05:00:00+00
ecafa963-bae5-45cc-b1e1-da22171ff7b5	2026-04-28 13:14:54.531+00	API Failure	Connection Refused	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-05-12 05:00:00+00
ba34d86c-61cb-4cb2-b349-4f4da66dbecc	2026-04-28 13:16:45.271+00	Validation Error	500 Internal Server Error	/api/appointments	Android App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
2d714aa4-2e61-47ab-9a5c-812b9d96c311	2026-04-28 13:35:00.25+00	Validation Error	400 Bad Request	/api/auth/refresh	Android App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
b5bc7528-40bb-4b57-b236-4d1984868ba1	2026-04-28 14:01:06.611+00	Validation Error	Request Timeout	/api/auth/refresh	iOS App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
85dec78f-9357-417c-8c28-c5a6da0f9485	2026-04-28 14:21:33.461+00	App Error	Network Error	/api/auth/login	iOS App	Riyadh (Central)	13	\N	2026-05-12 05:00:00+00
03c631b0-32ba-4347-a2dc-2bf6bf129c43	2026-04-28 14:24:09.468+00	Timeout	500 Internal Server Error	/api/notifications	iOS App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
f78790a5-8b5c-46d1-905b-137f4b6e4526	2026-04-28 14:32:11.411+00	App Error	503 Service Unavailable	/api/appointments	iOS App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
f47b7c73-aa62-4dc1-a380-660964cb0cb9	2026-04-28 14:44:26.478+00	API Failure	Network Error	/api/patients	iOS App	Riyadh (Central)	13	\N	2026-05-12 05:00:00+00
a303af6a-d9bf-4b82-b5f2-85355dd9631d	2026-04-28 14:44:59.575+00	Network Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
baf7de35-85af-4988-827e-8136a2b5b0ce	2026-04-28 15:05:23.505+00	Timeout	Null Reference Exception - Medications	/api/patients	Android App	Madinah (Western / North-West)	4	\N	2026-05-12 05:00:00+00
a228c378-ba89-4ae8-ad52-ff8f00a6093b	2026-04-28 15:24:38.35+00	App Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
e44721c7-dba2-4cd9-9bb2-f8b64922e7cc	2026-04-28 15:46:37.388+00	API Failure	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
abca7573-b81a-4082-9eab-999e58fb14dc	2026-04-28 15:56:21.924+00	App Error	500 Internal Server Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-05-12 05:00:00+00
9f5af99c-9b61-4f66-8898-0a93eb348f9d	2026-04-28 16:53:45.14+00	App Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-05-12 05:00:00+00
9b3dd0fe-77df-406b-8041-4c6052ac1206	2026-04-28 18:01:50.157+00	Validation Error	Request Timeout	/api/notifications	Android App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
9e5c0913-4f64-45d9-962d-c42e25d59a29	2026-04-28 18:01:56.345+00	App Error	503 Service Unavailable	/api/appointments	iOS App	Riyadh (Central)	19	\N	2026-05-12 05:00:00+00
18d46927-0dc5-4f27-ba92-be4a0541d84a	2026-04-28 18:03:15.382+00	API Failure	Null Reference Exception - Medications	/api/patients	iOS App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
577d98dd-be88-4844-a0c1-bf037b79629e	2026-04-28 18:22:14.546+00	Network Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
1a0407ea-6eae-4294-a1ea-245cfd0c6ff7	2026-04-28 18:54:07.738+00	App Error	400 Bad Request	/api/lab-results	iOS App	Riyadh (Central)	19	\N	2026-05-12 05:00:00+00
e7082c5a-55e2-42d5-8d33-c5512385d30f	2026-04-28 19:17:39.601+00	Timeout	Connection Refused	/api/prescriptions	iOS App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
f3684190-2b91-4479-87c0-2e0e4cb1cf27	2026-04-28 19:30:59.06+00	Network Error	500 Internal Server Error	/api/appointments	iOS App	Jeddah (Western)	6	\N	2026-05-12 05:00:00+00
10362765-2ca9-45a8-9c6a-763176ed473a	2026-04-28 19:46:15.957+00	API Failure	Request Timeout	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
68eec35c-287a-4862-9894-ef032db3b89b	2026-04-28 20:13:56.422+00	Timeout	500 Internal Server Error	/api/auth/login	iOS App	Riyadh (Central)	7	\N	2026-05-12 05:00:00+00
2b1ba7f2-dcf8-43ef-8acd-3090e1460491	2026-04-28 20:34:12.984+00	Timeout	Connection Refused	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-05-12 05:00:00+00
b8f11f76-38c0-49f7-b9b5-6f3c7d2567df	2026-04-28 20:58:47.975+00	Validation Error	Request Timeout	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
82776802-3d65-445a-971c-c92e1d08710b	2026-04-28 21:13:20.457+00	App Error	503 Service Unavailable	/api/medications	iOS App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
f8a3825f-b324-4937-a745-3564017e1b5c	2026-04-28 22:09:40.583+00	Auth Error	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
a037445c-e4c3-4deb-8a00-af3461d57725	2026-04-28 22:19:17.554+00	Network Error	Invalid Response Format	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-05-12 05:00:00+00
7a3d24fa-e8b6-41a5-a0cb-9d87377a99b6	2026-04-28 22:52:37.382+00	API Failure	Request Timeout	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
b049f43f-15e4-484c-80a0-2f2d72066dce	2026-04-28 23:10:42.191+00	API Failure	Request Timeout	/api/prescriptions	iOS App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
340606e1-a143-468f-aa4b-57ab58a64f72	2026-04-28 23:19:55.005+00	Auth Error	Request Timeout	/api/notifications	Android App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
d8a7ab26-b11f-48b4-897e-75fb3c618d85	2026-04-28 23:48:23.302+00	API Failure	Invalid Response Format	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
cb75931e-d633-4c13-a2e3-77a77918087c	2026-04-29 00:08:56.268+00	Validation Error	Request Timeout	/api/notifications	Android App	Jeddah (Western)	19	\N	2026-05-12 05:00:00+00
f4472f8c-810b-41b1-9cbf-238ea2dd4404	2026-04-29 00:09:32.356+00	Auth Error	Request Timeout	/api/lab-results	Android App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
8e324e4d-3d4e-47a2-b3b7-4d08b6a9ceda	2026-04-29 00:11:24.023+00	Auth Error	Invalid Response Format	/api/lab-results	iOS App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
90853a84-4d68-4c77-be76-5ae020cc8028	2026-04-29 00:48:14.525+00	API Failure	Request Timeout	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-05-12 05:00:00+00
a25dedcb-fcae-4752-a9a6-74da28106b81	2026-04-29 01:03:18.275+00	Auth Error	Network Error	/api/patients	iOS App	Riyadh (Central)	6	\N	2026-05-12 05:00:00+00
393c0382-f03a-4e4c-be21-ed0b99a601a6	2026-04-29 01:15:20.825+00	API Failure	503 Service Unavailable	/api/prescriptions	Android App	Madinah (Western / North-West)	13	\N	2026-05-12 05:00:00+00
38812ed9-d739-4198-9eb7-d72dbab6e97b	2026-04-29 01:25:16.246+00	Timeout	Null Reference Exception - Medications	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-05-12 05:00:00+00
5b44fc34-9663-4bcd-8e41-2be984890ca9	2026-04-29 01:36:54.389+00	Validation Error	Connection Refused	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
563a75ef-b37f-4dc1-9c35-de33ad1bb8e7	2026-04-29 01:49:49.338+00	App Error	400 Bad Request	/api/patients	iOS App	Jeddah (Western)	6	\N	2026-05-12 05:00:00+00
4c1b00c4-840a-479d-8338-3ce6afcfe471	2026-04-29 02:33:10.787+00	Timeout	400 Bad Request	/api/notifications	Android App	Jeddah (Western)	13	\N	2026-05-12 05:00:00+00
ec00e908-d279-4c99-9cf0-3ce42836f05f	2026-04-29 02:47:10.655+00	Validation Error	400 Bad Request	/api/prescriptions	iOS App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
f1ac3835-f385-45a9-9a03-43d003554524	2026-04-29 02:48:43.322+00	API Failure	503 Service Unavailable	/api/notifications	iOS App	Jeddah (Western)	5	\N	2026-05-12 05:00:00+00
cb12c34b-ad4c-4297-83a3-191977433486	2026-04-29 02:51:02.823+00	App Error	Null Reference Exception - Medications	/api/medications	Android App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
7133a5bd-37b3-4edf-a5c1-1aea7c6ef39f	2026-04-29 03:06:15.834+00	API Failure	Null Reference Exception - Medications	/api/patients	Android App	Jeddah (Western)	14	\N	2026-05-12 05:00:00+00
c3499f05-aeee-474c-a6e3-cc293ef52851	2026-04-29 04:02:52.423+00	Auth Error	Network Error	/api/appointments	iOS App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
c072885e-aaaa-4536-83e7-fcf83b3d324a	2026-04-29 04:22:29.388+00	App Error	500 Internal Server Error	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
fcc88ca8-cca5-42b2-835d-8cf75061c18a	2026-04-29 04:31:55.552+00	Timeout	503 Service Unavailable	/api/lab-results	Android App	Madinah (Western / North-West)	19	\N	2026-05-12 05:00:00+00
c1edf767-0381-4c89-a36e-faa03a2c6791	2026-04-29 04:50:31.261+00	Timeout	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
1b1814b4-86a1-4971-a105-78b0b06e2d84	2026-04-29 04:58:41.738+00	Validation Error	Request Timeout	/api/medications	Android App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
75cbcba3-05f2-4965-b80f-84bf1ca743fe	2026-04-29 05:00:47.779+00	Validation Error	400 Bad Request	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-05-12 05:00:00+00
0524ea74-8806-4131-9942-99d461a32ee2	2026-04-29 05:02:16.673+00	Validation Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
37e917f6-8003-4fc5-b449-aa6cdea4bec2	2026-04-29 05:34:07.356+00	Network Error	Request Timeout	/api/auth/login	iOS App	Madinah (Western / North-West)	19	\N	2026-05-12 05:00:00+00
60e7bb52-e6b2-4577-a4c5-67f0f991a185	2026-04-29 06:00:25.23+00	App Error	Network Error	/api/lab-results	Android App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
634a4664-71e0-484c-bf93-86fb391a71b1	2026-04-29 06:05:49.887+00	Validation Error	Connection Refused	/api/lab-results	iOS App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
faab0e6c-d306-420f-b673-ebc5afc2eecd	2026-04-29 06:32:03.586+00	Auth Error	Null Reference Exception - Medications	/api/auth/login	iOS App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
0bcaf28a-d505-4149-8b92-c0bef2f56059	2026-04-29 06:55:06.385+00	Timeout	Null Reference Exception - Medications	/api/patients	iOS App	Madinah (Western / North-West)	10	\N	2026-05-12 05:00:00+00
bc2a302e-e06a-44ca-a8ee-a39ea93b1043	2026-04-29 07:02:19.979+00	Network Error	500 Internal Server Error	/api/medications	iOS App	Jeddah (Western)	8	\N	2026-05-12 05:00:00+00
cd9898a0-e2a8-4348-ba9a-cfd13e4a240b	2026-04-29 07:05:32.006+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
c460f173-95c8-4fb5-903a-e52fb8417df7	2026-04-29 07:24:09.12+00	Timeout	Network Error	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-05-12 05:00:00+00
d1b82e27-a588-489b-b02e-00d7e27eaa17	2026-04-29 07:26:20.181+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
193f144a-7965-4a74-ba1c-b3f327613748	2026-04-29 07:36:39.591+00	App Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
669d7e2d-aedd-4d3d-af21-36cf698f9c8e	2026-04-29 08:24:02.619+00	App Error	400 Bad Request	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-05-12 05:00:00+00
bd9b8ee4-c110-4a5b-a1f0-732c31626829	2026-04-29 08:29:26.466+00	Timeout	Null Reference Exception - Medications	/api/patients	Android App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
8477a819-0ccd-4736-ada0-44b809090b6f	2026-04-29 08:45:57.881+00	Validation Error	400 Bad Request	/api/lab-results	iOS App	Madinah (Western / North-West)	7	\N	2026-05-12 05:00:00+00
43adacb2-63b7-4b3c-850f-48a821807884	2026-04-29 08:53:08.567+00	Network Error	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-05-12 05:00:00+00
d41952c8-deac-4ea1-ac12-d0d0ec8ce5b4	2026-04-29 09:37:16.4+00	API Failure	Null Reference Exception - Medications	/api/lab-results	Android App	Riyadh (Central)	16	\N	2026-05-12 05:00:00+00
19f164ac-575d-4282-bfec-55180f243880	2026-04-29 09:39:34.462+00	Network Error	Invalid Response Format	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-05-12 05:00:00+00
e0bdd4f2-9756-4a40-983a-f1a1a473944a	2026-04-29 09:40:36.082+00	Validation Error	Null Reference Exception - Medications	/api/lab-results	Android App	Riyadh (Central)	6	\N	2026-05-12 05:00:00+00
28c81782-e0ad-4625-845c-9ca3cfc1d957	2026-04-29 09:41:30.287+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
bccd223b-a271-4ad5-93fa-ce8120e6d171	2026-04-29 09:50:16.087+00	App Error	Network Error	/api/medications	iOS App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
a88b9f1b-995c-4c85-be47-38b91b78f2ec	2026-04-29 10:07:09.797+00	Network Error	Null Reference Exception - Medications	/api/medications	iOS App	Jeddah (Western)	6	\N	2026-05-12 05:00:00+00
87425565-ce74-4d78-b3ef-2cc2d7cfccee	2026-04-29 10:24:57.26+00	Network Error	500 Internal Server Error	/api/auth/login	iOS App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
7c1a2901-57fc-4492-ac6d-eb651120eee3	2026-04-29 10:53:47.689+00	API Failure	Connection Refused	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-05-12 05:00:00+00
b94deac3-cfed-4dcc-bafd-85c6680028aa	2026-04-29 11:04:14.046+00	App Error	500 Internal Server Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-05-12 05:00:00+00
8ceb5a18-4d9d-48b2-94ce-9a3159982105	2026-04-29 11:24:20.808+00	API Failure	Invalid Response Format	/api/patients	Android App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
77665bc8-5d56-42e1-8fcb-4b5a592a3a64	2026-04-29 11:40:20.108+00	Network Error	Invalid Response Format	/api/auth/refresh	iOS App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
efcd387f-6d0c-471d-86b9-afe59e22d4ee	2026-04-29 11:40:41.835+00	Validation Error	Connection Refused	/api/auth/refresh	Android App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
f944de4b-984a-4156-b12f-18c36fd8bca6	2026-04-29 11:49:33.282+00	API Failure	Network Error	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-05-12 05:00:00+00
77462bc1-a4b0-44a0-b362-4e1a557a9717	2026-04-29 11:57:11.739+00	Validation Error	Request Timeout	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-05-12 05:00:00+00
2ebf3b3e-54c5-45f0-afea-36e27013cf78	2026-04-29 12:09:36.5+00	Timeout	Invalid Response Format	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-05-12 05:00:00+00
4f73310c-e185-4c65-ad18-f58912e7170a	2026-04-29 12:46:15.354+00	Timeout	Network Error	/api/medications	iOS App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
43bc657f-0960-44f6-b6c7-04a4be1adc38	2026-04-29 23:50:48.168+00	API Failure	Request Timeout	/api/notifications	Android App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
836cf1e5-b452-48e4-b212-5cdf23150da6	2026-04-29 12:51:26.689+00	Validation Error	Null Reference Exception - Medications	/api/prescriptions	Android App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
bb19228d-2e70-4905-9fa8-930907199827	2026-04-29 12:58:32.546+00	Validation Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-05-12 05:00:00+00
f183eea8-523b-45b9-8cfd-f7853f615c9d	2026-04-29 13:18:44.277+00	Network Error	Invalid Response Format	/api/auth/refresh	iOS App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
1d870877-f67a-431e-a17b-40cdd47a019a	2026-04-29 13:51:44.233+00	Auth Error	Null Reference Exception - Medications	/api/prescriptions	Android App	Madinah (Western / North-West)	19	\N	2026-05-12 05:00:00+00
9a1dd69b-6703-461a-80b1-f64122c0b03b	2026-04-29 14:02:42.048+00	Auth Error	400 Bad Request	/api/notifications	Android App	Jeddah (Western)	5	\N	2026-05-12 05:00:00+00
15703a5d-bbe0-484d-bdf8-17ed70f73e38	2026-04-29 14:06:19.477+00	Network Error	Request Timeout	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-05-12 05:00:00+00
2ba9f925-9939-4557-ab52-5c84119eda27	2026-04-29 14:13:59.763+00	Auth Error	503 Service Unavailable	/api/auth/login	Android App	Madinah (Western / North-West)	3	\N	2026-05-12 05:00:00+00
74cce2ff-b93b-4457-8ec1-7949ddf1928d	2026-04-29 14:17:06.832+00	Validation Error	400 Bad Request	/api/lab-results	iOS App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
80c23d5d-7664-465a-b86f-3840138770b9	2026-04-29 14:24:47.466+00	Auth Error	503 Service Unavailable	/api/patients	Android App	Riyadh (Central)	1	\N	2026-05-12 05:00:00+00
21a346b2-ccad-4574-8f68-71adf6a4cc1a	2026-04-29 14:26:42.945+00	Validation Error	400 Bad Request	/api/appointments	Android App	Riyadh (Central)	4	\N	2026-05-12 05:00:00+00
3eaf90e0-95f4-4e5b-82f6-ad0fc76d97c8	2026-04-29 14:35:52.115+00	App Error	Invalid Response Format	/api/auth/refresh	Android App	Riyadh (Central)	15	\N	2026-05-12 05:00:00+00
bd92b983-66e4-473f-ac2a-205a8afd22ae	2026-04-29 14:35:54.397+00	API Failure	Connection Refused	/api/prescriptions	Android App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
722463f4-00cb-4842-aab0-7936a2f3a78b	2026-04-29 15:22:38.564+00	API Failure	503 Service Unavailable	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-05-12 05:00:00+00
2137097b-8dae-4d18-94cb-c840cd1d8c0e	2026-04-29 15:30:06.741+00	Timeout	503 Service Unavailable	/api/auth/refresh	Android App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
d8ce1ded-6c83-4c41-a549-7256702db8c1	2026-04-29 15:33:39.402+00	App Error	Connection Refused	/api/medications	iOS App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
593373e0-364b-4427-a39f-04a057ee567e	2026-04-29 15:53:31.223+00	API Failure	Invalid Response Format	/api/medications	Android App	Riyadh (Central)	15	\N	2026-05-12 05:00:00+00
a268bd51-813f-4026-9671-1d43dd6c9d73	2026-04-29 15:53:56.5+00	Timeout	Null Reference Exception - Medications	/api/appointments	iOS App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
9dfdeaf8-48ed-410d-9203-35ff52ceaa55	2026-04-29 16:07:23.487+00	Network Error	503 Service Unavailable	/api/lab-results	iOS App	Jeddah (Western)	14	\N	2026-05-12 05:00:00+00
e4fc4ad6-c094-4353-b9bb-a0569fa7933c	2026-04-29 16:31:59.246+00	App Error	400 Bad Request	/api/notifications	Android App	Madinah (Western / North-West)	3	\N	2026-05-12 05:00:00+00
2a56bddd-0ab6-4320-b2d4-b281692ef122	2026-04-29 17:01:14.104+00	App Error	Connection Refused	/api/notifications	Android App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
029bda70-7786-4005-9368-1e2da0033153	2026-04-29 17:15:50.593+00	Validation Error	400 Bad Request	/api/auth/refresh	iOS App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
94a1645d-8980-4a59-8ce2-7680fbf8b3b5	2026-04-29 17:33:41.439+00	API Failure	503 Service Unavailable	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
8118ac99-5fea-4659-b299-55609f508186	2026-04-29 18:00:20.72+00	Timeout	400 Bad Request	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-05-12 05:00:00+00
c5b9f1ed-f222-4cc9-b33c-19d3412c0a3d	2026-04-29 18:23:19.784+00	Network Error	500 Internal Server Error	/api/medications	iOS App	Riyadh (Central)	20	\N	2026-05-12 05:00:00+00
5d3673d6-0a9a-4df6-9126-6ce0b2df5462	2026-04-29 19:08:16.55+00	Validation Error	Connection Refused	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-05-12 05:00:00+00
61b44da4-1598-4fe0-a501-610575684104	2026-04-29 19:21:48.757+00	API Failure	Request Timeout	/api/lab-results	Android App	Madinah (Western / North-West)	5	\N	2026-05-12 05:00:00+00
19e11ff7-2f98-4307-be8b-1a221a45c8ec	2026-04-29 19:28:49.803+00	Auth Error	Invalid Response Format	/api/appointments	iOS App	Madinah (Western / North-West)	19	\N	2026-05-12 05:00:00+00
fff1ae11-2a7d-4a22-b597-6d32b9f7176e	2026-04-29 19:48:06.878+00	Validation Error	503 Service Unavailable	/api/auth/login	Android App	Jeddah (Western)	13	\N	2026-05-12 05:00:00+00
4a707fd6-6b49-43b0-bbcf-f118b93d4acd	2026-04-29 20:01:28.981+00	API Failure	500 Internal Server Error	/api/lab-results	Android App	Madinah (Western / North-West)	9	\N	2026-05-12 05:00:00+00
6bd8d581-8c2c-413d-a1c2-34f0f0408eec	2026-04-29 20:03:55.971+00	Validation Error	400 Bad Request	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-05-12 05:00:00+00
be984a71-0c8e-4fcf-876b-26cd2916766a	2026-04-29 20:26:21.369+00	Auth Error	Connection Refused	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-05-12 05:00:00+00
39b444b9-23d4-4f40-afa1-e02cc86bfe2b	2026-04-29 20:56:13.211+00	Timeout	Network Error	/api/auth/login	Android App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
bca6774e-437a-49d7-b2aa-9d864360d6c6	2026-04-29 20:56:56.326+00	App Error	500 Internal Server Error	/api/appointments	Android App	Riyadh (Central)	16	\N	2026-05-12 05:00:00+00
69196b1f-2137-4994-a268-b5103c53760b	2026-04-29 21:04:24.391+00	Validation Error	400 Bad Request	/api/lab-results	Android App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
1a1501a2-1338-491c-806f-21732fa0f773	2026-04-29 21:22:55.092+00	Network Error	500 Internal Server Error	/api/medications	iOS App	Jeddah (Western)	1	\N	2026-05-12 05:00:00+00
0224669f-98b2-4f09-8f81-6fe0b060d55e	2026-04-29 21:33:16.964+00	API Failure	503 Service Unavailable	/api/lab-results	Android App	Jeddah (Western)	16	\N	2026-05-12 05:00:00+00
4e88eed0-5898-4a63-bfe6-85e49c6e6620	2026-04-29 21:45:10.395+00	API Failure	400 Bad Request	/api/lab-results	Android App	Jeddah (Western)	13	\N	2026-05-12 05:00:00+00
02370784-a4ce-4ee9-852e-9e9cbaa41d7d	2026-04-29 21:56:59.103+00	Auth Error	500 Internal Server Error	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
47607c63-2117-49db-b1e1-c78656689d13	2026-04-29 22:10:06.022+00	Timeout	Connection Refused	/api/auth/login	Android App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
f573277f-983f-4a12-937c-f0f5a315442a	2026-04-29 22:41:01.818+00	Network Error	Network Error	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
f2f41b3c-e741-4fac-9f34-4c12a5af5acb	2026-04-29 22:42:05.35+00	Timeout	400 Bad Request	/api/lab-results	iOS App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
a8557ea8-e2d7-4a28-bd56-3d55d6e36350	2026-04-29 22:52:37.523+00	Timeout	Connection Refused	/api/notifications	Android App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
57e51a9a-8385-4a98-b714-daa441348cea	2026-04-29 23:00:03.655+00	App Error	Null Reference Exception - Medications	/api/lab-results	Android App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
20e320ec-f2e2-4a8f-a443-7d793cb4037f	2026-04-29 23:08:42.566+00	API Failure	503 Service Unavailable	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-05-12 05:00:00+00
2c17cf1a-31fa-41d8-9dfc-a4e3f8e5f048	2026-04-29 23:17:31.161+00	Validation Error	Network Error	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-05-12 05:00:00+00
336bbd4e-22bd-4c93-b0f7-156c524f05d4	2026-04-29 23:19:15.728+00	Timeout	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-05-12 05:00:00+00
d24a57ac-a176-4cf7-9c8a-539f510940d0	2026-04-29 23:23:54.67+00	Auth Error	Network Error	/api/auth/login	Android App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
6ba1fd83-a165-4e74-89e3-220bd046413d	2026-04-29 23:37:31.641+00	API Failure	503 Service Unavailable	/api/auth/login	iOS App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
7037b3ba-82ac-4dc0-9157-9d38fee5b2ff	2026-04-29 23:39:28.143+00	Network Error	400 Bad Request	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-05-12 05:00:00+00
f3d84960-89be-472b-9a77-f30a77f19eb2	2026-04-29 23:47:04.21+00	App Error	500 Internal Server Error	/api/prescriptions	Android App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
59ad7ab9-0b2b-4980-a479-db59eee83fee	2026-04-30 00:45:32.242+00	Auth Error	Network Error	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-05-12 05:00:00+00
9cb46c1a-8039-41e5-a51f-131de8983477	2026-04-30 00:59:33.391+00	Timeout	Connection Refused	/api/auth/login	iOS App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
3d9ca064-8bcd-49ed-bd4e-35845d141950	2026-04-30 00:59:44.718+00	Network Error	Connection Refused	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-05-12 05:00:00+00
24768d37-6710-42e3-ba1f-9cc8d358aff5	2026-04-30 00:59:47.429+00	Timeout	Null Reference Exception - Medications	/api/medications	iOS App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
189f19e3-2883-42e3-9af4-fdc2fdd5ca1e	2026-04-30 01:05:22.124+00	Network Error	503 Service Unavailable	/api/medications	iOS App	Madinah (Western / North-West)	13	\N	2026-05-12 05:00:00+00
2f7285ed-42d8-479b-a43b-85cf4db0604e	2026-04-30 02:17:25.781+00	API Failure	Invalid Response Format	/api/appointments	iOS App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
3eff9048-e088-4576-93bf-aa5900a0e38c	2026-04-30 02:19:49.031+00	API Failure	Request Timeout	/api/medications	iOS App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
2e3f5663-a284-49a7-bb9b-53f50c734d17	2026-04-30 02:24:41.242+00	App Error	Invalid Token - /api/auth/refresh	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-05-12 05:00:00+00
2a2bf267-0c09-4fd8-9c3d-efb2fc8f677f	2026-04-30 03:11:59.924+00	Validation Error	Request Timeout	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
0b1068b9-b96a-4f35-b79b-17aae4476b52	2026-04-30 03:21:05.842+00	Validation Error	Connection Refused	/api/auth/refresh	Android App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
4dcad0a4-289c-4a4b-96de-fe4b3a99e83a	2026-04-30 03:28:48.53+00	App Error	Null Reference Exception - Medications	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-05-12 05:00:00+00
dd591c0a-2207-4785-b8b8-0dfa469b4a4c	2026-04-30 03:42:52.827+00	Timeout	Connection Refused	/api/appointments	Android App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
592b347a-54e7-4c97-baf5-a626d6e1840c	2026-04-30 03:46:13.488+00	Network Error	Connection Refused	/api/medications	Android App	Riyadh (Central)	1	\N	2026-05-12 05:00:00+00
df99a1f4-fc2d-475f-8193-f76eeba2f431	2026-04-30 03:51:17.04+00	Network Error	400 Bad Request	/api/auth/refresh	Android App	Jeddah (Western)	13	\N	2026-05-12 05:00:00+00
04e17978-c91a-40cd-a031-929a481223cd	2026-04-30 04:02:33.654+00	App Error	Invalid Response Format	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
8f26fc6c-0bd6-4859-baf7-9f07a33d163e	2026-04-30 04:39:54.355+00	Auth Error	Connection Refused	/api/auth/login	Android App	Jeddah (Western)	1	\N	2026-05-12 05:00:00+00
e80422f2-2128-4bef-b3ab-cf3379a44809	2026-04-30 04:42:50.506+00	API Failure	Invalid Response Format	/api/medications	Android App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
858afc68-981c-4e77-8d67-ebac9f7f066b	2026-04-30 04:54:13.047+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
637e20d3-dfdc-42db-9c57-cfc50140e2b5	2026-04-30 05:01:17.283+00	Validation Error	Invalid Response Format	/api/medications	Android App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
5796eac5-fecb-4d56-90e7-d3fa4b8860e5	2026-04-30 05:35:24.231+00	Auth Error	503 Service Unavailable	/api/lab-results	iOS App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
affa0b57-e86f-45a7-927f-456d41237e31	2026-04-30 05:39:21.214+00	Timeout	Invalid Response Format	/api/notifications	Android App	Riyadh (Central)	1	\N	2026-05-12 05:00:00+00
5c3f45d3-9bd7-46d6-8aa3-f3489583be7e	2026-04-30 05:42:14.546+00	Validation Error	503 Service Unavailable	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-05-12 05:00:00+00
916b49ed-440c-4315-97e0-49afa3f44d14	2026-04-30 05:54:09.536+00	Network Error	Network Error	/api/auth/login	Android App	Jeddah (Western)	17	\N	2026-05-12 05:00:00+00
b439783b-1fc8-4912-81d5-7717c4b05488	2026-04-30 06:00:42.286+00	API Failure	Connection Refused	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
01b8ae78-2f77-44c1-a469-da00161f3dd6	2026-04-30 06:11:17.095+00	Network Error	500 Internal Server Error	/api/prescriptions	Android App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
1ead48de-5888-4830-a3fe-c80e1cfe813a	2026-04-30 06:49:40.243+00	Network Error	503 Service Unavailable	/api/prescriptions	Android App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
d0c62a98-8d99-49b3-b064-e712fdb098c3	2026-04-30 07:03:54.757+00	App Error	500 Internal Server Error	/api/patients	Android App	Jeddah (Western)	7	\N	2026-05-12 05:00:00+00
61301f80-6aff-462a-ba29-0d0031c07955	2026-04-30 07:38:54.277+00	Network Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
1bca6e55-4c9c-473b-b226-6d1394ecb620	2026-04-30 07:54:58.595+00	Network Error	Invalid Response Format	/api/patients	Android App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
60936d08-c31c-40da-bf93-77c801c0cc10	2026-04-30 08:04:41.939+00	App Error	500 Internal Server Error	/api/lab-results	Android App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
afbb1c80-23c3-4a16-87c6-cbae170d9cea	2026-04-30 08:17:50.56+00	App Error	Connection Refused	/api/patients	Android App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
91dcf5e4-b705-48f7-8d00-996c0d3ac0c6	2026-04-30 08:30:32.836+00	Network Error	400 Bad Request	/api/lab-results	Android App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
ba1e0157-5568-45bb-815e-944bc8df7123	2026-04-30 08:31:11.898+00	API Failure	Network Error	/api/prescriptions	Android App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
c46fd58e-7595-4204-8c96-8ccc4fb48d1b	2026-04-30 08:47:10.739+00	Timeout	Connection Refused	/api/prescriptions	Android App	Madinah (Western / North-West)	3	\N	2026-05-12 05:00:00+00
94590455-a6c1-40b8-9e74-38f25a7fddcc	2026-04-30 08:47:16.559+00	API Failure	Invalid Response Format	/api/patients	iOS App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
e23749ef-7576-4f9f-89c8-5402f0dfbdca	2026-04-30 09:02:41.987+00	Timeout	Request Timeout	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
1ee4e817-74a6-408e-b7a9-4ac1693b30ec	2026-04-30 09:06:42.056+00	API Failure	Connection Refused	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
c9882756-39ec-4fe8-851b-d6515be90927	2026-04-30 09:08:14.003+00	API Failure	Invalid Response Format	/api/auth/refresh	Android App	Madinah (Western / North-West)	4	\N	2026-05-12 05:00:00+00
128e53b3-180d-411a-ad7a-107b3220b5a7	2026-04-30 09:32:21.129+00	Validation Error	Network Error	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-05-12 05:00:00+00
6caa8937-e70c-4c29-9b8e-cb608f5d5e8d	2026-04-30 09:33:10.702+00	Validation Error	Invalid Response Format	/api/auth/refresh	iOS App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
70520dd3-e65e-4e25-b5fe-b2342591af00	2026-04-30 09:53:16.378+00	Timeout	Request Timeout	/api/appointments	Android App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
dbff08d5-d0f3-4171-bbfa-a270848c0c23	2026-04-30 09:56:49.091+00	Validation Error	Invalid Response Format	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
e8824dbf-84dc-438e-8b11-00f5d8f4c69c	2026-04-30 10:07:48.569+00	API Failure	Null Reference Exception - Medications	/api/notifications	Android App	Jeddah (Western)	1	\N	2026-05-12 05:00:00+00
378e27e5-ead8-496f-998e-59bc6ca608ed	2026-04-30 10:24:11.6+00	Network Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
2c74cdfb-34ce-4cbf-a7d1-d5865aba8886	2026-04-30 10:25:49.64+00	Auth Error	500 Internal Server Error	/api/prescriptions	iOS App	Riyadh (Central)	1	\N	2026-05-12 05:00:00+00
b77461e3-ee79-40bf-b1f5-617549597db4	2026-04-30 10:28:16.482+00	API Failure	Network Error	/api/auth/login	Android App	Madinah (Western / North-West)	12	\N	2026-05-12 05:00:00+00
24ce7d98-c74d-4dc0-add4-6279951f453b	2026-04-30 10:28:49.223+00	API Failure	500 Internal Server Error	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
fbfadfe3-3e67-4efa-98c6-c36f33de8dea	2026-04-30 11:00:00.903+00	App Error	Request Timeout	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-05-12 05:00:00+00
5a22cacc-4e09-4fde-a5f9-c17dbb101a7b	2026-04-30 11:54:21.81+00	Validation Error	Request Timeout	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-05-12 05:00:00+00
60869a93-db8c-4fb3-a7e6-173c5e348f30	2026-04-30 11:55:42.747+00	Timeout	503 Service Unavailable	/api/medications	iOS App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
13e103f2-5074-4358-94db-1bfc22211d20	2026-04-30 12:29:03.278+00	Timeout	Invalid Response Format	/api/medications	iOS App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
5ad9eec6-e87b-43fd-9f42-6ba986584fae	2026-04-30 12:30:24.626+00	App Error	503 Service Unavailable	/api/auth/refresh	iOS App	Riyadh (Central)	1	\N	2026-05-12 05:00:00+00
c7482e01-13ec-47cf-9852-b2bc4a2938ef	2026-04-30 13:17:16.586+00	Timeout	Request Timeout	/api/auth/refresh	iOS App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
522a015d-d2d9-462c-832e-6e8a0f1301ee	2026-04-30 13:27:53.557+00	API Failure	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-05-12 05:00:00+00
203cb0cd-8160-4305-8398-ce0421971a1c	2026-04-30 14:16:51.584+00	App Error	Connection Refused	/api/auth/login	Android App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
381ec41c-b231-4b0d-9cff-0d6e0e287357	2026-04-30 14:46:43.047+00	API Failure	Invalid Response Format	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-05-12 05:00:00+00
8120305d-7c81-417c-9991-656095a2ab30	2026-04-30 15:16:33.366+00	App Error	500 Internal Server Error	/api/lab-results	iOS App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
fde1fd4f-a00b-4fb3-bf80-2006bab1e4ed	2026-04-30 15:42:48.423+00	App Error	500 Internal Server Error	/api/appointments	Android App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
09587e48-967f-4bf3-9f01-e454d31841c4	2026-04-30 15:43:01.354+00	Validation Error	503 Service Unavailable	/api/notifications	iOS App	Jeddah (Western)	10	\N	2026-05-12 05:00:00+00
7c1e4f04-4dfe-4420-aa6e-d23dcca2ec37	2026-04-30 15:53:58.778+00	Timeout	Connection Refused	/api/appointments	Android App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
b7d44048-1390-4ac6-b910-a297b1191c7d	2026-04-30 16:07:45.822+00	Validation Error	400 Bad Request	/api/medications	Android App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
d9cb8eed-e64b-4094-86ff-87924cf525ab	2026-04-30 16:31:13.145+00	App Error	500 Internal Server Error	/api/patients	Android App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
7c3055d3-b4f3-4202-af60-d10600e0b95e	2026-04-30 16:37:44.602+00	App Error	Invalid Response Format	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-05-12 05:00:00+00
9f339524-b237-4222-9345-f07c2a5e2dc8	2026-04-30 16:53:43.69+00	Validation Error	Invalid Response Format	/api/medications	iOS App	Riyadh (Central)	1	\N	2026-05-12 05:00:00+00
8487a530-1442-4d6a-bc83-e6df55367ea6	2026-04-30 17:08:42.097+00	App Error	Connection Refused	/api/prescriptions	iOS App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
7d43735b-5699-443c-9e0c-ddd1bc7e73ac	2026-04-30 17:26:34.834+00	Timeout	400 Bad Request	/api/auth/refresh	Android App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
0377f0ee-93ee-465e-9dc6-affae4dfcf8b	2026-04-30 17:37:40.628+00	API Failure	503 Service Unavailable	/api/prescriptions	iOS App	Jeddah (Western)	6	\N	2026-05-12 05:00:00+00
40499405-6d65-415c-ad78-eda721cce6c8	2026-04-30 18:41:05.601+00	App Error	400 Bad Request	/api/auth/login	Android App	Madinah (Western / North-West)	5	\N	2026-05-12 05:00:00+00
80cce451-bdba-40a2-88bd-41ef4bc9ed7d	2026-04-30 20:05:58.013+00	Validation Error	Invalid Response Format	/api/auth/login	Android App	Madinah (Western / North-West)	3	\N	2026-05-12 05:00:00+00
613ea2f2-0ae4-43d1-8420-831c2525d807	2026-04-30 20:09:00.641+00	Validation Error	500 Internal Server Error	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-05-12 05:00:00+00
cfd98d94-0be8-488b-9398-0e013b0687f5	2026-04-30 21:22:24.546+00	Timeout	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Madinah (Western / North-West)	1	\N	2026-05-12 05:00:00+00
d6549ee1-06dc-4a8a-bb30-0742f04c6810	2026-04-30 21:45:22.706+00	Network Error	400 Bad Request	/api/patients	Android App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
fe18198c-b2fb-4a32-b1a0-096a845c01d9	2026-04-30 21:46:06.566+00	API Failure	Request Timeout	/api/lab-results	iOS App	Madinah (Western / North-West)	4	\N	2026-05-12 05:00:00+00
b953e5b1-28f8-411f-818d-ed75857b214f	2026-04-30 21:47:40.763+00	API Failure	Network Error	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
e5f67f20-3a86-44ab-8372-0c8ffb4b5d57	2026-04-30 22:52:12.47+00	API Failure	Request Timeout	/api/auth/login	Android App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
34fc4713-0a5f-4a8d-8183-062331f76c1e	2026-04-30 22:56:32.499+00	Auth Error	Connection Refused	/api/notifications	iOS App	Riyadh (Central)	15	\N	2026-05-12 05:00:00+00
7b6dfd05-c792-42ad-a17c-9c7dc5ff0e61	2026-04-30 23:40:35.678+00	App Error	Network Error	/api/lab-results	Android App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
74af1b2b-242f-4b64-80f3-81a13a34d245	2026-04-30 23:44:22.392+00	App Error	Network Error	/api/lab-results	iOS App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
8a531557-4663-4e72-9a94-a0d0fb2737f9	2026-04-30 23:46:33.426+00	App Error	Request Timeout	/api/patients	iOS App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
ecf6d961-b1c2-4194-815e-631130511c0f	2026-05-01 00:19:19.509+00	Validation Error	503 Service Unavailable	/api/auth/login	Android App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
b45e5699-fef5-49aa-b408-1ef6ba90ba79	2026-05-01 00:29:10.79+00	API Failure	Request Timeout	/api/lab-results	Android App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
83e1fd3d-8442-4677-bf3b-facd592ebdbf	2026-05-01 00:39:29.758+00	Auth Error	Null Reference Exception - Medications	/api/lab-results	Android App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
2217c6cb-f83b-4ebb-b312-969718afe7ac	2026-05-01 00:46:37.216+00	Validation Error	503 Service Unavailable	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-05-12 05:00:00+00
0d36316f-8c7c-4f25-84f4-c6752f24cb71	2026-05-01 01:00:04.205+00	Auth Error	400 Bad Request	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-05-12 05:00:00+00
2bbee010-8cc5-435e-bab1-d8eaaf8e2401	2026-05-01 01:27:31.529+00	Timeout	503 Service Unavailable	/api/prescriptions	Android App	Madinah (Western / North-West)	1	\N	2026-05-12 05:00:00+00
f46d87c3-b4a1-4b96-b8d3-5726f11f3133	2026-05-01 01:50:20.04+00	App Error	Request Timeout	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-05-12 05:00:00+00
239e245d-0624-46b0-b0c8-dc356652835c	2026-05-01 01:55:52.874+00	App Error	500 Internal Server Error	/api/medications	iOS App	Madinah (Western / North-West)	9	\N	2026-05-12 05:00:00+00
4118363c-61d9-47b1-885a-8298d089aed2	2026-05-01 01:57:12.857+00	Auth Error	Invalid Response Format	/api/auth/refresh	iOS App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
ec3309fe-f4a0-41e1-81f9-ceeb7368068d	2026-05-01 03:04:59.512+00	Network Error	400 Bad Request	/api/auth/refresh	Android App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
5c7d9fc0-0cfb-41ec-acbc-c991f515f23a	2026-05-01 03:14:57.28+00	Auth Error	Request Timeout	/api/prescriptions	iOS App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
a5c408b0-1b72-4666-8792-cabb84eaed24	2026-05-01 03:16:21.796+00	Auth Error	Null Reference Exception - Medications	/api/medications	Android App	Jeddah (Western)	10	\N	2026-05-12 05:00:00+00
d1644e61-62f7-4367-922a-c79661d4be72	2026-05-01 03:18:29.857+00	Network Error	500 Internal Server Error	/api/appointments	Android App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
2fe00d13-9620-4457-b9d1-dc49e70da136	2026-05-01 03:38:07.639+00	Validation Error	Network Error	/api/notifications	iOS App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
abdbfb05-46ee-40a4-8721-e7a46d743199	2026-05-01 05:12:06.485+00	Validation Error	Connection Refused	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-05-12 05:00:00+00
bdab5a50-a24e-4186-b8f0-6fd9b0b03ce0	2026-05-01 05:36:59.475+00	Network Error	Invalid Response Format	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-05-12 05:00:00+00
bc25635c-8df3-463a-991a-56c058842724	2026-05-01 05:57:31.214+00	Timeout	Connection Refused	/api/patients	iOS App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
51e65d3d-8087-4141-8732-6e67b6d19f36	2026-05-01 06:01:39.412+00	Timeout	400 Bad Request	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-05-12 05:00:00+00
57569aa1-8bda-41d9-a398-a123381be76f	2026-05-01 06:35:19.466+00	Validation Error	Null Reference Exception - Medications	/api/notifications	Android App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
d4c877aa-02fe-4d78-9041-474e5c25617c	2026-05-01 07:19:16.287+00	API Failure	Invalid Response Format	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-05-12 05:00:00+00
1e9bc07d-3e29-437f-a0e1-435cdf17a9f0	2026-05-01 07:19:39.726+00	App Error	400 Bad Request	/api/lab-results	iOS App	Madinah (Western / North-West)	7	\N	2026-05-12 05:00:00+00
ff7935a7-a2c3-4eb6-a159-2eeb36cb0e02	2026-05-01 07:23:07.436+00	Validation Error	Invalid Response Format	/api/auth/login	iOS App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
d6b1074b-7b56-4ca9-8408-09ddbcdda834	2026-05-01 07:40:56.275+00	Validation Error	400 Bad Request	/api/auth/login	iOS App	Jeddah (Western)	7	\N	2026-05-12 05:00:00+00
93b981c9-df63-40cc-80d3-b00c09aa2006	2026-05-01 08:02:51.993+00	Auth Error	503 Service Unavailable	/api/medications	Android App	Jeddah (Western)	8	\N	2026-05-12 05:00:00+00
d3b65f54-57f7-411d-9912-940e33e48615	2026-05-01 08:14:37.283+00	Validation Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-05-12 05:00:00+00
f7866c2d-79e5-4e36-bc48-42553fb4e8d2	2026-05-01 08:28:41.187+00	Network Error	400 Bad Request	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-05-12 05:00:00+00
d9e42016-049d-4ebb-8329-081601c77e9a	2026-05-01 08:56:07.228+00	Validation Error	Network Error	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-05-12 05:00:00+00
2a71af20-fe67-4028-9a44-3bd5807f92eb	2026-05-01 09:13:44.845+00	Network Error	500 Internal Server Error	/api/patients	Android App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
d230d867-8ab3-4a6e-bd20-3a7891266b06	2026-05-01 09:33:39.5+00	App Error	Request Timeout	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-05-12 05:00:00+00
3b69a201-3684-4be6-86b8-56ac3f28add6	2026-05-01 09:39:37.897+00	Validation Error	Network Error	/api/appointments	iOS App	Riyadh (Central)	1	\N	2026-05-12 05:00:00+00
282d53ce-64c8-4e4e-922e-6fa2b2076151	2026-05-01 09:42:25.872+00	Auth Error	Request Timeout	/api/auth/refresh	iOS App	Jeddah (Western)	10	\N	2026-05-12 05:00:00+00
e4b6a391-570d-41f3-a4a0-cee822120341	2026-05-01 10:06:18.673+00	App Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Madinah (Western / North-West)	9	\N	2026-05-12 05:00:00+00
48eaefe7-8b25-406a-816f-326c4909501b	2026-05-01 10:29:09.986+00	Auth Error	Network Error	/api/patients	iOS App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
125b67cf-816a-40b5-8b09-9a2c3d9d389f	2026-05-01 10:49:28.758+00	API Failure	Null Reference Exception - Medications	/api/notifications	iOS App	Madinah (Western / North-West)	3	\N	2026-05-12 05:00:00+00
25e61acc-f5a9-4357-80de-ceb7775b8bfa	2026-05-01 10:53:56.109+00	Auth Error	500 Internal Server Error	/api/medications	iOS App	Jeddah (Western)	7	\N	2026-05-12 05:00:00+00
8b77abd8-3bcf-4d65-bc60-935df85eb9e9	2026-05-01 11:47:27.648+00	API Failure	400 Bad Request	/api/prescriptions	Android App	Jeddah (Western)	1	\N	2026-05-12 05:00:00+00
d1f33afa-0531-40a1-bbab-63f564bb2549	2026-05-01 12:02:41.047+00	Network Error	Network Error	/api/notifications	iOS App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
349f6604-98f2-4f9e-b70e-24e1de394ae3	2026-05-01 12:28:34.116+00	Network Error	500 Internal Server Error	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
82d21b58-d6ae-4add-a446-cca4e29163c3	2026-05-01 12:38:25.844+00	Timeout	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Riyadh (Central)	19	\N	2026-05-12 05:00:00+00
93434834-33fa-4372-bc9a-7fb5b6b51c13	2026-05-01 13:05:10.872+00	API Failure	Connection Refused	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-05-12 05:00:00+00
1f44b8fa-e562-4a74-9c74-7dca6af91e45	2026-05-01 13:24:44.819+00	API Failure	Connection Refused	/api/auth/login	iOS App	Riyadh (Central)	6	\N	2026-05-12 05:00:00+00
ec4f1953-1863-4cbc-a449-1135e0889dff	2026-05-01 13:50:48.367+00	Timeout	Connection Refused	/api/prescriptions	iOS App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
0719f46a-2edc-4142-9565-12cd4728db2c	2026-05-01 14:28:14.307+00	Timeout	Null Reference Exception - Medications	/api/lab-results	Android App	Riyadh (Central)	16	\N	2026-05-12 05:00:00+00
b84144b7-345e-44ee-ad13-9cc6335d1b27	2026-05-01 14:37:50.076+00	Validation Error	Invalid Response Format	/api/auth/refresh	iOS App	Jeddah (Western)	10	\N	2026-05-12 05:00:00+00
52e7b45c-1d84-4aaa-962e-fd7f0c24c72a	2026-05-01 14:53:59.535+00	Validation Error	Invalid Response Format	/api/prescriptions	iOS App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
4390b375-b43e-46f1-b2af-6d6a1839cf13	2026-05-01 14:57:21.844+00	App Error	400 Bad Request	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-05-12 05:00:00+00
e10ddcf4-263a-4b9d-aece-9736a6217f6d	2026-05-01 15:45:05.71+00	Validation Error	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Jeddah (Western)	19	\N	2026-05-12 05:00:00+00
4be16738-7686-4a70-9ec3-95d780223e4f	2026-05-01 15:56:26.534+00	Auth Error	Invalid Response Format	/api/appointments	iOS App	Jeddah (Western)	5	\N	2026-05-12 05:00:00+00
d35c4328-5991-4f0e-8b91-6224406dc26d	2026-05-01 16:17:04.562+00	Network Error	Invalid Response Format	/api/auth/refresh	iOS App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
99a54ba2-ca52-4052-be5c-854b810bbaa0	2026-05-01 17:13:38.725+00	App Error	500 Internal Server Error	/api/notifications	iOS App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
9c4010c9-df39-4dad-964c-ed449bd5380a	2026-05-01 17:19:11.301+00	API Failure	Invalid Response Format	/api/patients	iOS App	Riyadh (Central)	16	\N	2026-05-12 05:00:00+00
f4fa4b0b-9cea-45c7-9492-d688da3a5211	2026-05-01 17:53:12.82+00	Network Error	500 Internal Server Error	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-05-12 05:00:00+00
499f2e97-2455-477d-a9e2-9db687490516	2026-05-01 17:56:14.716+00	Validation Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Madinah (Western / North-West)	7	\N	2026-05-12 05:00:00+00
565160e4-300a-449a-9701-aaa4642ea034	2026-05-01 18:15:31.029+00	Validation Error	Connection Refused	/api/patients	Android App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
f9f5da33-ef70-4378-af66-fe72d728a384	2026-05-01 18:29:22.12+00	Auth Error	Invalid Response Format	/api/auth/login	Android App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
0ddefab5-29b4-4728-9f6f-1dda05502307	2026-05-01 19:21:10.394+00	Timeout	Null Reference Exception - Medications	/api/appointments	iOS App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
b1cc5728-25f2-40cb-88d7-9e71bd831c74	2026-05-01 19:33:49.174+00	Auth Error	Invalid Token - /api/auth/refresh	/api/patients	Android App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
85f5a7e9-9071-46d8-abda-7d0068fa54db	2026-05-01 19:34:08.608+00	App Error	Network Error	/api/auth/refresh	iOS App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
c1aae15e-233d-4927-bf10-1c3c6336a217	2026-05-01 19:43:24.419+00	App Error	503 Service Unavailable	/api/appointments	Android App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
13700b68-5feb-4d86-8491-a1a12e241461	2026-05-01 19:51:44.509+00	Auth Error	Network Error	/api/prescriptions	Android App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
861f8b75-6073-430a-9089-a4f9a863148a	2026-05-01 20:11:56.726+00	Validation Error	503 Service Unavailable	/api/auth/login	iOS App	Jeddah (Western)	7	\N	2026-05-12 05:00:00+00
52b4510c-a440-4482-a852-beb6fb400987	2026-05-01 20:24:21.566+00	App Error	Connection Refused	/api/auth/login	iOS App	Riyadh (Central)	19	\N	2026-05-12 05:00:00+00
a50517d3-4be2-4cff-a2d7-5c5fc63eb4cc	2026-05-01 20:36:10.207+00	App Error	Null Reference Exception - Medications	/api/prescriptions	iOS App	Riyadh (Central)	6	\N	2026-05-12 05:00:00+00
53cf67b4-ad27-4dec-8143-56831e9ccda1	2026-05-01 21:11:08.514+00	Auth Error	400 Bad Request	/api/lab-results	Android App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
51d6556d-f831-42d8-94c0-ccfafd8cb51e	2026-05-01 21:22:28.741+00	API Failure	400 Bad Request	/api/auth/refresh	iOS App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
a7ece8ec-fd67-4368-82da-d95e2a13096e	2026-05-01 21:35:47.303+00	Validation Error	500 Internal Server Error	/api/notifications	iOS App	Riyadh (Central)	6	\N	2026-05-12 05:00:00+00
76cc2054-a412-4e1c-a5ed-7e7e29dc691d	2026-05-01 21:39:25.717+00	Network Error	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-05-12 05:00:00+00
dcb358ed-6ad4-42d7-abd3-197f7b55d0ad	2026-05-01 21:55:55.686+00	Network Error	500 Internal Server Error	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-05-12 05:00:00+00
54026716-8586-4829-8e74-59d9973b5ff0	2026-05-01 22:27:34.391+00	Validation Error	500 Internal Server Error	/api/medications	Android App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
ef20cd01-b237-405f-8b96-caee4d759813	2026-05-01 22:33:52.588+00	Timeout	Network Error	/api/prescriptions	Android App	Jeddah (Western)	13	\N	2026-05-12 05:00:00+00
fc90b0e0-7357-4309-bd5b-7e99efb48bef	2026-05-01 22:42:40.191+00	Timeout	Null Reference Exception - Medications	/api/auth/login	Android App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
12ffef0c-eb3c-4f53-abfb-36f1fdc38ffc	2026-05-01 23:08:58.288+00	API Failure	400 Bad Request	/api/prescriptions	iOS App	Jeddah (Western)	6	\N	2026-05-12 05:00:00+00
121100df-5c57-44d3-af7e-1eaef0b4ee69	2026-05-01 23:38:33.291+00	App Error	Invalid Response Format	/api/medications	Android App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
75c21043-297b-4682-b77e-1d9feb33ef7e	2026-05-01 23:43:52.63+00	Validation Error	Null Reference Exception - Medications	/api/medications	Android App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
c8c4f745-3172-4cc8-a8bd-c52d693de4fa	2026-05-01 23:52:34.572+00	Network Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
9ff67fbb-a27f-410d-bb3f-e4d88accb731	2026-05-02 00:21:52.942+00	Network Error	Request Timeout	/api/appointments	iOS App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
2d823fa9-2d02-46fd-b8bd-882c124eb28f	2026-05-02 00:53:23.695+00	Validation Error	Invalid Token - /api/auth/refresh	/api/patients	Android App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
41728d17-7682-487c-bf38-9572211c061d	2026-05-02 01:19:52.859+00	Network Error	Network Error	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-05-12 05:00:00+00
80f1e159-865b-4a00-b26e-c447d622a3cc	2026-05-02 01:43:45.37+00	App Error	Invalid Response Format	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
42c7db8e-ef0a-48cc-a236-caeec3258776	2026-05-02 01:53:26.102+00	Timeout	Null Reference Exception - Medications	/api/prescriptions	Android App	Riyadh (Central)	6	\N	2026-05-12 05:00:00+00
530661ce-299c-4fbf-abd3-efd7142d4bb0	2026-05-02 02:01:46.235+00	Network Error	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
f4f97368-b127-4a20-83d1-7f9844a80553	2026-05-02 02:03:22.264+00	Timeout	Null Reference Exception - Medications	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
477d99a4-6d49-4e73-b490-7fbeedf20a25	2026-05-02 02:08:23.004+00	Auth Error	500 Internal Server Error	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-05-12 05:00:00+00
a03ac76d-6ef8-494d-a957-a1a0383b7995	2026-05-02 02:31:20.579+00	App Error	Connection Refused	/api/patients	Android App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
45864b7c-a838-4cfc-9c18-91ff407aba0d	2026-05-02 03:04:56.465+00	API Failure	503 Service Unavailable	/api/auth/refresh	iOS App	Jeddah (Western)	17	\N	2026-05-12 05:00:00+00
94938505-9755-417a-ad6d-e1b20a93f6a5	2026-05-02 03:11:15.743+00	App Error	Request Timeout	/api/notifications	Android App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
54675fab-9a60-4a0e-bbbe-ca7c2bb0bead	2026-05-02 03:29:05.55+00	Validation Error	400 Bad Request	/api/auth/login	iOS App	Riyadh (Central)	15	\N	2026-05-12 05:00:00+00
1839767f-12e1-472c-8c77-9ee377f01292	2026-05-02 03:42:32.422+00	Validation Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
4976570b-fd07-4722-82ba-119811e4cd66	2026-05-02 03:53:09.459+00	App Error	Request Timeout	/api/patients	iOS App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
0d577eb2-5db0-4b40-a6a3-a1fe6756c892	2026-05-02 04:00:30.979+00	Timeout	Null Reference Exception - Medications	/api/auth/login	iOS App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
d2444605-5b64-4e28-ab61-292b4b26e6ae	2026-05-02 04:05:10.768+00	App Error	Connection Refused	/api/appointments	Android App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
0bd53672-442b-4cf4-9c5b-dec24af81e17	2026-05-02 04:52:18.044+00	Timeout	Connection Refused	/api/lab-results	iOS App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
9e00b755-6d47-4990-abfd-ee3acbbf0fae	2026-05-02 05:16:00.488+00	Timeout	Invalid Response Format	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-05-12 05:00:00+00
b394f225-f213-4106-9c60-8b68fe68beae	2026-05-02 05:22:56.897+00	App Error	Network Error	/api/patients	Android App	Jeddah (Western)	8	\N	2026-05-12 05:00:00+00
542a5821-67e9-40cd-9ed6-734aaacf77ab	2026-05-02 05:39:47.211+00	Timeout	500 Internal Server Error	/api/medications	Android App	Madinah (Western / North-West)	4	\N	2026-05-12 05:00:00+00
18d3b3ed-4dbc-4e15-aa64-7a9c81dd8e7d	2026-05-02 06:09:43.569+00	Auth Error	Connection Refused	/api/lab-results	Android App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
bd7e0878-198b-4f66-849f-cea741b7b72a	2026-05-02 06:21:29.743+00	App Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
14449c31-3538-4c30-a0a8-9420d1b929cf	2026-05-02 06:28:21.709+00	Validation Error	503 Service Unavailable	/api/prescriptions	Android App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
ebec16ca-b40e-494a-bf76-2de6f4a71721	2026-05-02 06:57:52.502+00	App Error	Null Reference Exception - Medications	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-05-12 05:00:00+00
fb0a8028-fb1f-451d-92aa-d26d8c625987	2026-05-02 07:07:18.498+00	App Error	Invalid Response Format	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-05-12 05:00:00+00
571c395b-4713-467e-9711-df32038ee404	2026-05-02 07:09:53.591+00	Auth Error	400 Bad Request	/api/lab-results	iOS App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
59f9239c-6803-4f34-b7aa-184e958e9113	2026-05-02 07:30:05.418+00	Auth Error	Invalid Response Format	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-05-12 05:00:00+00
d531c4de-2884-4d40-b794-0fab81983d4d	2026-05-02 07:57:16.631+00	Validation Error	Network Error	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-05-12 05:00:00+00
0d15a649-8431-47c3-8dbc-fb5ce2da44c0	2026-05-02 08:04:38.038+00	Network Error	Invalid Response Format	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-05-12 05:00:00+00
ec83313a-d831-4e8a-8b5f-3a8cbdcf2014	2026-05-02 08:22:00.984+00	API Failure	Request Timeout	/api/appointments	Android App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
5ec07f5d-4c4b-4c7e-b2e3-59136dd2f3c6	2026-05-02 08:27:05.077+00	App Error	Connection Refused	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-05-12 05:00:00+00
1f7c3ab5-4a66-477a-bdca-818a6bf67a96	2026-05-02 09:08:10.3+00	Timeout	Null Reference Exception - Medications	/api/patients	iOS App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
1e527b54-bc0c-4f9a-a086-4ca4e90f81ce	2026-05-02 09:14:52.514+00	Network Error	500 Internal Server Error	/api/lab-results	iOS App	Jeddah (Western)	6	\N	2026-05-12 05:00:00+00
51121b01-4d7a-4e5a-a657-0cadd4c4af54	2026-05-02 09:19:08.401+00	Timeout	Network Error	/api/lab-results	Android App	Riyadh (Central)	13	\N	2026-05-12 05:00:00+00
5fb34ff5-8914-4b05-b55e-2cd9225138ef	2026-05-02 10:02:57.262+00	App Error	Network Error	/api/appointments	Android App	Jeddah (Western)	16	\N	2026-05-12 05:00:00+00
0e0a211e-22a0-4207-93f9-01a6be582952	2026-05-02 10:10:00.987+00	Validation Error	503 Service Unavailable	/api/auth/login	iOS App	Jeddah (Western)	20	\N	2026-05-12 05:00:00+00
a73e539d-1630-488c-83e6-bf4a29eca06e	2026-05-02 10:45:43.6+00	Timeout	Null Reference Exception - Medications	/api/appointments	iOS App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
4b7a2661-2ba0-4536-be19-7c1a85b213a0	2026-05-02 10:46:34.361+00	Auth Error	Request Timeout	/api/patients	iOS App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
14bbc532-7e7d-4455-a412-593576249c3d	2026-05-02 11:37:04.234+00	API Failure	400 Bad Request	/api/notifications	iOS App	Jeddah (Western)	5	\N	2026-05-12 05:00:00+00
9b30a025-6833-4bb5-96d1-ad7006a515a6	2026-05-02 11:45:57.323+00	Network Error	400 Bad Request	/api/auth/login	iOS App	Riyadh (Central)	19	\N	2026-05-12 05:00:00+00
743c9801-d3d4-4f49-a4d9-3f26ba2d25b6	2026-05-02 11:51:05.09+00	Network Error	Network Error	/api/medications	Android App	Riyadh (Central)	20	\N	2026-05-12 05:00:00+00
1371a27c-4ef6-40e7-8287-763eb710a577	2026-05-02 11:58:56.01+00	Timeout	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Riyadh (Central)	20	\N	2026-05-12 05:00:00+00
e5bc832c-9981-40fb-97ca-21b6a55697fd	2026-05-02 12:13:34.246+00	Validation Error	500 Internal Server Error	/api/appointments	Android App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
200b7fba-0004-4309-9ea7-74a7df256732	2026-05-02 12:47:38.66+00	App Error	Invalid Response Format	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
f2def432-beaf-4b5a-a3c3-b3070fa1a6ea	2026-05-02 12:58:42.726+00	Timeout	503 Service Unavailable	/api/lab-results	Android App	Riyadh (Central)	20	\N	2026-05-12 05:00:00+00
f8f1b614-f017-4cc3-9142-3075553b8884	2026-05-02 13:19:33.923+00	App Error	503 Service Unavailable	/api/auth/login	iOS App	Jeddah (Western)	5	\N	2026-05-12 05:00:00+00
0a605dcf-8205-4cfb-8170-3d8cacf4202a	2026-05-02 13:31:53.691+00	API Failure	Request Timeout	/api/medications	iOS App	Jeddah (Western)	1	\N	2026-05-12 05:00:00+00
6349f60f-b8f1-4b31-9080-d2c3536e4fff	2026-05-02 13:45:16.237+00	Network Error	Network Error	/api/notifications	iOS App	Riyadh (Central)	7	\N	2026-05-12 05:00:00+00
6d80a91d-db4b-4d6f-ba01-008c665b6d83	2026-05-02 14:35:18.528+00	Validation Error	500 Internal Server Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-05-12 05:00:00+00
01f6505d-e369-4ec9-b97c-fd0b4b2cc8f8	2026-05-02 14:48:19.548+00	Network Error	Network Error	/api/medications	Android App	Riyadh (Central)	13	\N	2026-05-12 05:00:00+00
b08f2d61-3cb2-4a96-aed4-bb74b63ee7b5	2026-05-02 14:51:20.929+00	Auth Error	400 Bad Request	/api/patients	Android App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
9c39569a-165e-4866-9252-4c312f0e3945	2026-05-02 15:25:22.225+00	Timeout	400 Bad Request	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-05-12 05:00:00+00
5d853ebb-ec7c-4745-ba0b-c62812e196df	2026-05-02 15:26:19.292+00	API Failure	503 Service Unavailable	/api/auth/login	iOS App	Jeddah (Western)	5	\N	2026-05-12 05:00:00+00
08071286-eb0e-4e41-96ad-3a360f02f292	2026-05-02 15:31:08.433+00	App Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
b575d8f0-d820-47bc-8c02-ff342dfd40ca	2026-05-02 15:33:10.413+00	Network Error	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-05-12 05:00:00+00
308fb54d-3f74-4b89-b53b-854fd09df0eb	2026-05-02 15:35:13.546+00	Network Error	Invalid Response Format	/api/medications	iOS App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
fcfc1c5c-064b-420b-9d98-acaf1268ea0d	2026-05-02 15:36:37.201+00	Auth Error	Invalid Response Format	/api/auth/login	iOS App	Riyadh (Central)	19	\N	2026-05-12 05:00:00+00
10b315b6-9eda-43b6-a25c-44441c82b853	2026-05-02 16:06:05.802+00	App Error	Request Timeout	/api/lab-results	Android App	Jeddah (Western)	9	\N	2026-05-12 05:00:00+00
4d1efa69-6b68-468a-adfc-cf49ef5dc8a7	2026-05-02 16:06:08.055+00	Network Error	Network Error	/api/medications	Android App	Madinah (Western / North-West)	12	\N	2026-05-12 05:00:00+00
70b56ce2-a761-457b-a619-242111f15131	2026-05-02 16:53:17.275+00	Timeout	500 Internal Server Error	/api/patients	iOS App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
fec31de2-3bb7-4e3e-b522-c9a810b729b0	2026-05-02 17:04:37.414+00	App Error	500 Internal Server Error	/api/appointments	Android App	Jeddah (Western)	5	\N	2026-05-12 05:00:00+00
c3d1e7ef-b2eb-402d-a937-7cde975c36b4	2026-05-02 17:25:20.559+00	Validation Error	500 Internal Server Error	/api/medications	Android App	Jeddah (Western)	6	\N	2026-05-12 05:00:00+00
04305231-f0d9-4e28-85e2-754c897e6438	2026-05-02 17:43:08.604+00	Network Error	500 Internal Server Error	/api/prescriptions	Android App	Madinah (Western / North-West)	4	\N	2026-05-12 05:00:00+00
8aee78c4-d717-44cc-b339-2b01790d2303	2026-05-02 17:43:24.403+00	App Error	Null Reference Exception - Medications	/api/auth/login	Android App	Madinah (Western / North-West)	12	\N	2026-05-12 05:00:00+00
222efaf2-64ef-4d89-aac7-655b7d33744e	2026-05-02 17:52:33.146+00	App Error	Connection Refused	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-05-12 05:00:00+00
cc5f7307-4839-4994-91aa-9d125e3c386d	2026-05-02 17:58:18.552+00	Network Error	400 Bad Request	/api/prescriptions	Android App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
8e71b87f-dcf1-4361-860c-85fec15656da	2026-05-02 18:27:36.854+00	Auth Error	500 Internal Server Error	/api/auth/login	iOS App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
be7ce911-f98b-40af-968f-6024a702cab8	2026-05-02 18:35:52.322+00	API Failure	Network Error	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-05-12 05:00:00+00
3f747822-4783-4f0c-9de3-d90290f0cf59	2026-05-02 19:36:43.331+00	Network Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Madinah (Western / North-West)	13	\N	2026-05-12 05:00:00+00
bca87647-9de4-4a5a-89ca-42720121df69	2026-05-02 19:47:58.387+00	Auth Error	Invalid Response Format	/api/auth/refresh	Android App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
dc1aaf99-26c4-4d65-90aa-b4223390724f	2026-05-02 19:50:54+00	Timeout	Invalid Response Format	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-05-12 05:00:00+00
46b6d741-4130-4fa6-af70-b62d2736dc50	2026-05-02 20:00:12.535+00	Timeout	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Riyadh (Central)	16	\N	2026-05-12 05:00:00+00
8d78a5bb-6331-4be0-9cb5-61d7080fb1d2	2026-05-02 20:48:20.19+00	Network Error	Network Error	/api/auth/refresh	iOS App	Jeddah (Western)	1	\N	2026-05-12 05:00:00+00
21abbbd0-fa0f-48d5-ab68-de3c2999b82b	2026-05-02 21:09:30.584+00	Validation Error	400 Bad Request	/api/patients	Android App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
cd244978-5b12-46a2-8233-e624f5963f01	2026-05-02 21:29:57.326+00	App Error	Connection Refused	/api/notifications	iOS App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
717b4741-0921-4743-a35f-89898ea9788c	2026-05-02 22:02:09.943+00	Auth Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
781062f0-6367-477e-9b04-3f01b48fd24e	2026-05-02 22:25:29.397+00	Validation Error	Network Error	/api/notifications	iOS App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
30955006-ebb3-4d72-8f74-e35a227859f5	2026-05-02 22:29:33.186+00	Timeout	Network Error	/api/auth/login	Android App	Jeddah (Western)	9	\N	2026-05-12 05:00:00+00
eb5ef627-df1b-448f-9a91-8341c0bfcfa9	2026-05-02 22:52:49.165+00	Auth Error	500 Internal Server Error	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-05-12 05:00:00+00
538316bc-eeb7-4215-834e-57ff6f3b9c5d	2026-05-02 23:15:28.254+00	Timeout	Request Timeout	/api/auth/login	Android App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
9a33a70a-2471-4612-bf2a-f55392cd35cb	2026-05-03 00:21:22.405+00	Timeout	503 Service Unavailable	/api/appointments	Android App	Madinah (Western / North-West)	12	\N	2026-05-12 05:00:00+00
0ebb604f-e3b9-4d96-bb14-c9a7d5ba66ac	2026-05-03 00:24:50.359+00	Validation Error	500 Internal Server Error	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-05-12 05:00:00+00
cb41a850-4985-42d3-80f7-b2c4215ab160	2026-05-03 00:43:29.182+00	Network Error	500 Internal Server Error	/api/auth/login	Android App	Madinah (Western / North-West)	4	\N	2026-05-12 05:00:00+00
b6abaa63-f138-449b-b61d-5e3832ca87fa	2026-05-03 01:18:36.819+00	Validation Error	Connection Refused	/api/patients	iOS App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
3bc6e260-d754-4a96-922b-6a8aa4043504	2026-05-03 01:19:08.057+00	Auth Error	400 Bad Request	/api/auth/login	Android App	Madinah (Western / North-West)	7	\N	2026-05-12 05:00:00+00
cc44828d-19c7-48c8-8275-7ce8d3e16510	2026-05-03 01:22:36.889+00	Auth Error	503 Service Unavailable	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-05-12 05:00:00+00
4377f0c9-34b2-4b91-95ce-274a0c1c6162	2026-05-03 02:04:37.406+00	Network Error	Invalid Response Format	/api/auth/login	Android App	Riyadh (Central)	1	\N	2026-05-12 05:00:00+00
7eee63e5-df2b-48ff-a458-b1d32fb5b999	2026-05-03 02:05:30.188+00	Network Error	Connection Refused	/api/medications	Android App	Riyadh (Central)	7	\N	2026-05-12 05:00:00+00
4e619f72-87b1-461e-823e-994c3179cd84	2026-05-03 02:12:04.061+00	Auth Error	500 Internal Server Error	/api/auth/refresh	iOS App	Jeddah (Western)	1	\N	2026-05-12 05:00:00+00
e142b773-2904-4bf0-a801-4214c075eb8e	2026-05-03 02:12:41.029+00	Network Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
a6d1705b-8c53-4663-94df-24824fc2ff95	2026-05-03 03:49:17.876+00	Auth Error	503 Service Unavailable	/api/auth/refresh	iOS App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
0a9d6bae-33f6-4cfa-baec-ba10bf15a9f8	2026-05-03 03:50:41.833+00	Auth Error	Request Timeout	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-05-12 05:00:00+00
ac6edaab-93ec-4ac8-95d6-5a1b8d2d5a3d	2026-05-03 04:02:10.62+00	Validation Error	Invalid Response Format	/api/appointments	iOS App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
fe3635e9-90f0-4fbd-a02b-ff448dd4f16c	2026-05-03 04:19:18.833+00	Network Error	Network Error	/api/medications	Android App	Jeddah (Western)	7	\N	2026-05-12 05:00:00+00
3ff11670-0dc1-4657-b9c1-682cc59fef44	2026-05-03 04:28:34.092+00	Timeout	503 Service Unavailable	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-05-12 05:00:00+00
92273e32-9fbd-4275-bac4-08d7a3489547	2026-05-03 04:35:28.648+00	API Failure	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-05-12 05:00:00+00
80582ad7-092d-40bc-ad5f-5e6cbcf1711f	2026-05-03 04:59:56.755+00	Network Error	500 Internal Server Error	/api/patients	iOS App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
b5328af3-1292-4f3f-85cb-b08d7a967f82	2026-05-03 05:06:18.836+00	API Failure	503 Service Unavailable	/api/auth/login	iOS App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
59425a55-dae1-486b-b000-10f0162c8565	2026-05-03 05:15:03.368+00	API Failure	Request Timeout	/api/prescriptions	iOS App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
5ed4640c-ea55-4ae0-99a1-67e8b2455ff6	2026-05-03 05:19:46.83+00	Auth Error	Invalid Response Format	/api/prescriptions	iOS App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
72e3c87f-79e5-428a-a599-8f2c2de9a711	2026-05-03 05:41:38.795+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Jeddah (Western)	14	\N	2026-05-12 05:00:00+00
859a8f55-b8c1-43bd-b0a7-00437397244f	2026-05-03 05:55:05.561+00	API Failure	Connection Refused	/api/lab-results	Android App	Jeddah (Western)	17	\N	2026-05-12 05:00:00+00
cd44ae7d-4561-43af-9516-ba03061a4249	2026-05-03 06:18:30.33+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
a9c62eb7-1d9d-4890-9300-d0649f8b693d	2026-05-03 06:43:48.555+00	Validation Error	Request Timeout	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-05-12 05:00:00+00
51a44eef-3bce-4ccc-bb37-eacb73a4d9cb	2026-05-03 06:45:54.839+00	Auth Error	Null Reference Exception - Medications	/api/notifications	Android App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
8d337451-24a5-46ee-a36a-39db3962600e	2026-05-03 07:15:49.234+00	Timeout	Network Error	/api/patients	iOS App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
d7b7f948-7250-418f-835c-d9ac917af11b	2026-05-03 07:20:38.804+00	API Failure	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
e8dd339a-d82c-44e3-a191-8f6f7423fa29	2026-05-03 07:29:33.705+00	Network Error	503 Service Unavailable	/api/medications	Android App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
8d952d8b-99c9-47ee-8148-8bc7ecefb942	2026-05-03 07:31:55.571+00	Validation Error	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Riyadh (Central)	13	\N	2026-05-12 05:00:00+00
478144b3-6d83-4ce2-88b9-35cb6f1b013b	2026-05-03 08:43:58.631+00	API Failure	Connection Refused	/api/patients	iOS App	Madinah (Western / North-West)	7	\N	2026-05-12 05:00:00+00
a5d8ae4b-06b1-421c-a5b9-4279eda51d1e	2026-05-03 08:48:45.363+00	Validation Error	Network Error	/api/medications	Android App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
09fea707-14ca-4a2f-97db-5dc1d2636aa7	2026-05-03 08:56:38.66+00	Timeout	Null Reference Exception - Medications	/api/auth/login	iOS App	Jeddah (Western)	8	\N	2026-05-12 05:00:00+00
262e1be2-a406-44f5-a29f-30bca5004e22	2026-05-03 09:02:25.741+00	Timeout	Network Error	/api/appointments	Android App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
a81fa612-20a7-4f3d-a372-39c611f477a8	2026-05-03 09:08:32.368+00	App Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
76846659-9fa0-41d2-808e-52cddc83cd9a	2026-05-03 09:09:55.627+00	Auth Error	Connection Refused	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
1a75524c-8767-496b-a0c3-867ad7e85423	2026-05-03 09:17:56.356+00	Timeout	Invalid Token - /api/auth/refresh	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-05-12 05:00:00+00
a21954a0-e50b-421b-88a0-5582eb753a37	2026-05-03 09:33:19.373+00	API Failure	Network Error	/api/patients	iOS App	Madinah (Western / North-West)	19	\N	2026-05-12 05:00:00+00
1a81b5b8-7095-4178-b762-30dc2de929b4	2026-05-03 09:36:14.193+00	API Failure	Null Reference Exception - Medications	/api/prescriptions	Android App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
2b4cddd1-6eaa-46b5-a7eb-5e9753c540f0	2026-05-03 09:36:37.159+00	Validation Error	Invalid Response Format	/api/auth/login	iOS App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
724b8f5e-5989-4d94-8ae5-7f632cf76771	2026-05-03 09:48:01.751+00	Timeout	503 Service Unavailable	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
cc752ce6-ac53-4ec0-9ea5-98fdf1bb1c09	2026-05-03 10:05:47.911+00	Network Error	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
72e1cc11-67c5-4e4e-bff7-a9f05ecacfb1	2026-05-03 10:10:03.697+00	Auth Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
8399bcab-39cb-40d3-89cd-0a4353b6d325	2026-05-03 10:18:11.672+00	Timeout	Invalid Response Format	/api/prescriptions	iOS App	Jeddah (Western)	8	\N	2026-05-12 05:00:00+00
434084ae-9632-479f-886b-cae875dd0b5b	2026-05-03 10:18:15.994+00	API Failure	Null Reference Exception - Medications	/api/auth/login	iOS App	Jeddah (Western)	10	\N	2026-05-12 05:00:00+00
36270cb3-97a3-483e-aeb4-000ecfe411a7	2026-05-03 10:21:24.151+00	Timeout	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
49376136-90b8-489d-a54f-0f98ae6a397b	2026-05-03 10:27:17.536+00	Network Error	Invalid Response Format	/api/auth/refresh	iOS App	Riyadh (Central)	13	\N	2026-05-12 05:00:00+00
17c397d2-4847-4d88-9cdc-5ab44cb4d3be	2026-05-03 10:32:02.268+00	Network Error	400 Bad Request	/api/prescriptions	iOS App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
168df82e-a55e-4709-8423-e02b975aeb7a	2026-05-03 11:32:57.904+00	Network Error	Connection Refused	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-05-12 05:00:00+00
4c6d4b13-af43-4436-bdf0-7c669ac21ba1	2026-05-03 12:05:15.315+00	Auth Error	400 Bad Request	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-05-12 05:00:00+00
fee240ab-2a17-4a78-9863-bf991b22497e	2026-05-03 12:45:41.364+00	Timeout	Connection Refused	/api/auth/refresh	Android App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
a5c1168d-4c64-48cb-a1b3-4e878a7c9376	2026-05-03 13:02:29.82+00	Validation Error	503 Service Unavailable	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-05-12 05:00:00+00
71b0100b-b57d-477c-a53f-281e71f21311	2026-05-03 13:03:13.281+00	App Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
94cab27a-eb6d-46be-9033-62f2bf98a2e5	2026-05-03 13:09:19.023+00	Auth Error	500 Internal Server Error	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-05-12 05:00:00+00
5d4f1454-1ab3-4a52-bf09-d27a6d12cbf9	2026-05-03 13:22:10.306+00	Network Error	400 Bad Request	/api/auth/refresh	iOS App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
cff1d62b-ce58-4d92-a33f-3d97c104d929	2026-05-03 13:31:15.653+00	Auth Error	500 Internal Server Error	/api/notifications	iOS App	Madinah (Western / North-West)	4	\N	2026-05-12 05:00:00+00
1d5f5139-bca8-4f7a-9390-3f971d56737e	2026-05-03 13:34:06.177+00	API Failure	Invalid Response Format	/api/auth/refresh	iOS App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
c884e417-7b53-4658-ac46-1ed97b684c01	2026-05-03 13:35:11.637+00	Validation Error	Connection Refused	/api/appointments	Android App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
1d95afab-4fd9-4dc7-a4d0-1f9a005b6ec8	2026-05-03 14:11:23.137+00	Validation Error	Null Reference Exception - Medications	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-05-12 05:00:00+00
2bef5ce0-5863-462b-8286-f61aa728654e	2026-05-03 14:35:04.499+00	Validation Error	Request Timeout	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-05-12 05:00:00+00
ac2e0e31-485b-4640-840f-e243eb84d554	2026-05-03 14:48:33.782+00	App Error	Network Error	/api/auth/refresh	Android App	Jeddah (Western)	7	\N	2026-05-12 05:00:00+00
7ec0cbf2-961c-4fe5-90dc-7a942ae4b136	2026-05-03 14:54:49.099+00	Network Error	500 Internal Server Error	/api/prescriptions	iOS App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
c167afe6-8b19-401e-8236-4b8c587a7ea0	2026-05-03 15:16:31.312+00	Auth Error	Request Timeout	/api/prescriptions	iOS App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
3721e2b2-6bc6-40ac-aa28-95ae5b98fd1e	2026-05-03 15:21:12.09+00	Timeout	500 Internal Server Error	/api/patients	iOS App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
edd68ee4-cf3a-4f1c-bcab-a707410badf8	2026-05-03 15:26:19.614+00	API Failure	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-05-12 05:00:00+00
131dbca0-ef91-43cd-86b4-31700407a372	2026-05-03 16:21:48.202+00	API Failure	400 Bad Request	/api/medications	iOS App	Madinah (Western / North-West)	3	\N	2026-05-12 05:00:00+00
51c2ed7b-ec00-4880-b667-cda92fad5954	2026-05-03 16:28:00.879+00	App Error	503 Service Unavailable	/api/prescriptions	iOS App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
b5b7ffec-948d-443c-9360-61da2788f3c7	2026-05-03 16:51:30.156+00	API Failure	Network Error	/api/notifications	Android App	Madinah (Western / North-West)	7	\N	2026-05-12 05:00:00+00
8b8a1c24-db6e-4323-b49f-c874888f0288	2026-05-03 17:41:27.016+00	App Error	Connection Refused	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-05-12 05:00:00+00
9388e097-2676-4c3f-a3fe-4a3979a8da5e	2026-05-03 18:02:29.66+00	API Failure	Network Error	/api/patients	Android App	Jeddah (Western)	14	\N	2026-05-12 05:00:00+00
85f50bbe-ddb3-4f59-b331-dd499d9756ea	2026-05-03 18:19:18.351+00	Auth Error	Connection Refused	/api/patients	Android App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
24d5902d-d8b4-4ecc-8610-0b377cedfc65	2026-05-03 18:27:42.272+00	App Error	503 Service Unavailable	/api/auth/login	Android App	Riyadh (Central)	7	\N	2026-05-12 05:00:00+00
a40b1819-a51a-436d-ae9b-193d1b4406c7	2026-05-03 18:40:25.503+00	Timeout	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
38ce7261-fade-4607-a8f7-2613093a3df5	2026-05-03 18:59:59.979+00	Timeout	Connection Refused	/api/notifications	Android App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
d7ed8e91-7e88-4e3a-bb82-50cb8999bab4	2026-05-03 19:03:20.44+00	Validation Error	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
dd618ac0-5531-4d13-9f83-5567fd6c10b6	2026-05-03 19:17:38.654+00	App Error	Network Error	/api/notifications	Android App	Madinah (Western / North-West)	3	\N	2026-05-12 05:00:00+00
d6612dbb-f34f-4139-a4d6-c5b539646200	2026-05-03 19:31:11.399+00	API Failure	500 Internal Server Error	/api/auth/refresh	iOS App	Jeddah (Western)	8	\N	2026-05-12 05:00:00+00
f4b6126c-d244-4d5b-bc5d-9e9bd34be7f0	2026-05-03 19:38:39.395+00	Timeout	400 Bad Request	/api/auth/login	Android App	Jeddah (Western)	20	\N	2026-05-12 05:00:00+00
91f7b1d9-b418-493b-8a0f-6db4fd614261	2026-05-03 19:46:01.869+00	App Error	503 Service Unavailable	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-05-12 05:00:00+00
6a4b2dd3-a7f7-4199-aea5-a8b0da44aa89	2026-05-03 19:54:58.254+00	App Error	Connection Refused	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-05-12 05:00:00+00
a301a812-659c-4a43-a4f5-a02e837be9a0	2026-05-03 19:58:03.99+00	App Error	400 Bad Request	/api/medications	Android App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
5ab41753-2fe3-4878-8491-9bbb2200db5c	2026-05-03 20:52:23.476+00	Validation Error	Invalid Response Format	/api/medications	Android App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
d9fbd73d-87cc-44b7-9fd5-d0ea128be2b8	2026-05-03 21:52:05.429+00	Auth Error	Network Error	/api/patients	Android App	Madinah (Western / North-West)	4	\N	2026-05-12 05:00:00+00
021e1768-c6ca-4428-9297-8b0a638ce396	2026-05-03 21:59:09.706+00	App Error	Connection Refused	/api/patients	Android App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
595d29bd-733b-4793-8a41-e8f643aeea12	2026-05-03 22:24:28.181+00	API Failure	Request Timeout	/api/notifications	Android App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
9f4788d8-604c-424b-ac15-126bebb81c42	2026-05-03 22:28:11.315+00	Auth Error	Null Reference Exception - Medications	/api/notifications	iOS App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
567c9c71-3041-4fb2-a9ef-81fd07d62482	2026-05-03 22:35:37.318+00	App Error	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Madinah (Western / North-West)	1	\N	2026-05-12 05:00:00+00
0f02fd57-4fed-4d69-9652-cb2def9568bc	2026-05-03 22:50:09.757+00	Validation Error	Request Timeout	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-05-12 05:00:00+00
d16906c2-ea47-446d-b1b9-01faa4a70840	2026-05-03 23:23:26.786+00	Auth Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
062140ed-f2bb-4d47-b6bc-879b4bd74d8d	2026-05-03 23:33:19.841+00	API Failure	Connection Refused	/api/auth/refresh	Android App	Riyadh (Central)	20	\N	2026-05-12 05:00:00+00
19056409-d27d-43af-94b8-cf7164468082	2026-05-03 23:57:33.701+00	App Error	400 Bad Request	/api/notifications	Android App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
be470eb6-d3f7-4ccc-8173-dede4783ddc9	2026-05-03 23:58:48.462+00	API Failure	503 Service Unavailable	/api/medications	Android App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
9226a2a8-905e-48a7-b28f-0b6b40b4f4a0	2026-05-04 00:07:13.184+00	App Error	Null Reference Exception - Medications	/api/lab-results	Android App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
540c019c-aa66-411c-bebe-fba8dd4129e5	2026-05-04 00:47:25.983+00	Timeout	503 Service Unavailable	/api/auth/refresh	iOS App	Jeddah (Western)	16	\N	2026-05-12 05:00:00+00
59046456-bac1-4f53-ae27-1d998f2b6c7e	2026-05-04 01:17:05.671+00	App Error	Connection Refused	/api/notifications	iOS App	Riyadh (Central)	6	\N	2026-05-12 05:00:00+00
347def36-b955-4f9e-b8f0-96e9fcafdc6c	2026-05-04 01:26:09.287+00	Network Error	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Jeddah (Western)	6	\N	2026-05-12 05:00:00+00
347e0f56-4891-4b6b-9a69-6c06c8dc1b52	2026-05-04 01:26:11.161+00	Auth Error	Invalid Response Format	/api/appointments	iOS App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
d229bca8-f9ac-40f5-a794-6df76b4720d2	2026-05-04 01:52:26.688+00	Auth Error	Null Reference Exception - Medications	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-05-12 05:00:00+00
4b470710-bacb-4943-905e-d5d39e4217d4	2026-05-04 02:13:07.289+00	Auth Error	Connection Refused	/api/auth/login	Android App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
9c359508-1eac-4106-bf65-285c84c6b5f9	2026-05-04 02:33:00.904+00	App Error	500 Internal Server Error	/api/auth/refresh	iOS App	Riyadh (Central)	4	\N	2026-05-12 05:00:00+00
32dab838-bd66-447b-a497-f3cc6d985e03	2026-05-04 02:43:35.026+00	App Error	Network Error	/api/medications	iOS App	Madinah (Western / North-West)	1	\N	2026-05-12 05:00:00+00
0ffc67b7-6b61-4e6b-97ea-2b16976eba35	2026-05-04 02:43:47.151+00	Network Error	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Riyadh (Central)	19	\N	2026-05-12 05:00:00+00
5f747502-6914-4bff-a0ac-bdc2887ad615	2026-05-04 03:00:37.293+00	Auth Error	Null Reference Exception - Medications	/api/notifications	Android App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
6ec4fa4f-3ac3-40b9-a259-5897f1fdfe61	2026-05-04 03:34:54.833+00	Validation Error	400 Bad Request	/api/prescriptions	Android App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
74fe51bc-a7e1-4d91-9786-b96d0d879134	2026-05-04 03:55:22.836+00	Timeout	503 Service Unavailable	/api/lab-results	iOS App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
6ba15fca-543c-4131-b9f5-f3afcf573f98	2026-05-04 06:36:47.399+00	App Error	Request Timeout	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
5cf186b4-2901-47ed-bfc6-208de271d3a3	2026-05-04 07:00:25.179+00	Network Error	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Riyadh (Central)	15	\N	2026-05-12 05:00:00+00
c75244a2-c5e3-4328-8e59-1667cff13b43	2026-05-04 07:05:18.792+00	Auth Error	Request Timeout	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-05-12 05:00:00+00
245e2088-81d3-483b-a814-196341c7fadb	2026-05-04 07:18:03.7+00	Validation Error	Request Timeout	/api/patients	iOS App	Madinah (Western / North-West)	5	\N	2026-05-12 05:00:00+00
8ad96143-47a3-4997-b28b-4b2a10dc87e7	2026-05-04 07:29:13.568+00	App Error	503 Service Unavailable	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
9e9573f7-ca6a-4205-83e5-c326b9c7684c	2026-05-04 07:33:48.859+00	Timeout	503 Service Unavailable	/api/notifications	Android App	Jeddah (Western)	10	\N	2026-05-12 05:00:00+00
fe47fbf8-b304-4636-832e-7f988e6aa173	2026-05-04 07:47:57.708+00	Validation Error	Connection Refused	/api/auth/login	iOS App	Riyadh (Central)	15	\N	2026-05-12 05:00:00+00
b90dc68b-6287-4d89-a138-69a955956b11	2026-05-04 08:09:10.358+00	App Error	500 Internal Server Error	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-05-12 05:00:00+00
2e24800d-418d-4a1f-916f-a2b2dbd5fc78	2026-05-04 08:25:42.405+00	Validation Error	503 Service Unavailable	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-05-12 05:00:00+00
a416730c-2e1c-47ef-aa0a-1738e0b4a191	2026-05-04 08:45:16.562+00	Auth Error	Network Error	/api/lab-results	Android App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
fbc792bb-b80d-48be-ba8e-52f7adcd4f4a	2026-05-04 09:04:49.081+00	Validation Error	Request Timeout	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-05-12 05:00:00+00
e85d2080-9166-4142-bca6-f997d6657315	2026-05-04 09:51:26.044+00	Timeout	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
f82cca78-0972-4561-a1d3-973ef0bff354	2026-05-04 10:06:17.528+00	Validation Error	503 Service Unavailable	/api/medications	Android App	Jeddah (Western)	13	\N	2026-05-12 05:00:00+00
cb7640bc-2f11-4174-8432-032959ae98ba	2026-05-04 10:06:25.503+00	API Failure	Connection Refused	/api/lab-results	iOS App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
83cd2609-ca9a-4933-b8cb-418ef72ae378	2026-05-04 10:44:26.794+00	Network Error	400 Bad Request	/api/notifications	Android App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
794f6efc-cd64-4d5c-8c8d-697471aa048a	2026-05-04 10:52:34.782+00	Network Error	Network Error	/api/prescriptions	iOS App	Madinah (Western / North-West)	7	\N	2026-05-12 05:00:00+00
3a2274ed-6330-41e5-a0b7-83e555656695	2026-05-04 10:55:59.452+00	Network Error	503 Service Unavailable	/api/medications	Android App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
136deaa9-8e27-48a6-ba1f-51bc8d6e9b44	2026-05-04 11:31:37.401+00	Timeout	Request Timeout	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-05-12 05:00:00+00
5607f4d6-c5dd-4e82-95c7-a4d8326468d9	2026-05-04 12:07:45.763+00	Validation Error	Network Error	/api/lab-results	iOS App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
242221c1-b617-43f8-a475-d3469c9f6e9b	2026-05-04 12:24:58.025+00	Timeout	Request Timeout	/api/medications	Android App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
d5e0d9f2-2848-4ea7-95fa-fa27a678f227	2026-05-04 12:43:30.396+00	Validation Error	Null Reference Exception - Medications	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-05-12 05:00:00+00
2c0aa2d7-37b6-4ba3-950a-7c890f6ddfb1	2026-05-04 13:08:20.924+00	Validation Error	503 Service Unavailable	/api/auth/login	Android App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
ee93c0cb-51c5-4b12-ba83-795ebfb74044	2026-05-04 13:26:37.938+00	API Failure	503 Service Unavailable	/api/lab-results	Android App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
aa29e5d4-73b0-4beb-ac11-0e667efd2c04	2026-05-04 13:44:58.03+00	Network Error	Request Timeout	/api/auth/login	Android App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
6e439ab9-4629-451e-ae70-dc36cede0406	2026-05-04 14:05:49.898+00	Timeout	Invalid Token - /api/auth/refresh	/api/patients	Android App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
53e7cd8f-f363-4b5b-bb5f-e88b6b83d76d	2026-05-04 14:09:18.556+00	Network Error	Request Timeout	/api/medications	iOS App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
778805cd-4502-4271-b3e1-0d83389b1132	2026-05-04 14:25:21.025+00	API Failure	Null Reference Exception - Medications	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
adbbdb72-ac06-45cd-a240-ef2a817e4f2d	2026-05-04 15:03:52.317+00	Auth Error	Connection Refused	/api/auth/login	iOS App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
b86b30c4-1d36-42e8-a2d1-30df0f88826d	2026-05-04 15:07:44.588+00	App Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Jeddah (Western)	16	\N	2026-05-12 05:00:00+00
be8f6bb9-10e4-4ee6-83f9-982be8c3dff8	2026-05-04 15:11:21.423+00	App Error	500 Internal Server Error	/api/medications	iOS App	Riyadh (Central)	19	\N	2026-05-12 05:00:00+00
f23ec0da-acfb-4d80-a808-7ea3eb0f9a3b	2026-05-04 15:25:24.08+00	API Failure	Connection Refused	/api/auth/login	Android App	Riyadh (Central)	15	\N	2026-05-12 05:00:00+00
be58edfd-e0ab-4d2e-b0c0-199baa874fba	2026-05-04 15:33:01.917+00	Auth Error	Request Timeout	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-05-12 05:00:00+00
ec2b3a81-db80-45b7-8d98-2ebb27a245ed	2026-05-04 16:02:31.066+00	Auth Error	Request Timeout	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-05-12 05:00:00+00
c2202934-c315-4d75-89c6-d5413d5bb703	2026-05-04 16:14:55.665+00	Network Error	Network Error	/api/patients	Android App	Jeddah (Western)	8	\N	2026-05-12 05:00:00+00
fc028aa8-41c6-4025-98c0-29e6b9b64891	2026-05-04 16:45:47.813+00	Validation Error	Network Error	/api/prescriptions	Android App	Riyadh (Central)	19	\N	2026-05-12 05:00:00+00
4ed2fe58-8455-4e9c-b83d-853966ab0436	2026-05-04 17:09:16.554+00	Validation Error	500 Internal Server Error	/api/lab-results	Android App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
eec264d5-989c-4203-8a8f-e9926f659e76	2026-05-04 17:38:14.892+00	Network Error	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
0e1518fa-1b4d-4006-a1c6-6f88986aa44a	2026-05-04 17:40:12.119+00	Auth Error	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
aa8b1212-7cc0-436f-8349-5821434cf41a	2026-05-04 17:57:53.305+00	Auth Error	Invalid Response Format	/api/appointments	iOS App	Jeddah (Western)	6	\N	2026-05-12 05:00:00+00
8b1c3820-0dd6-48a4-9f64-87b02715c9ec	2026-05-04 18:27:43.264+00	Auth Error	400 Bad Request	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-05-12 05:00:00+00
f8ffbd25-86ab-414d-84de-47a781820109	2026-05-04 18:36:19.249+00	App Error	Connection Refused	/api/patients	Android App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
26fad646-3818-4381-b205-f1cbffb65026	2026-05-04 18:54:01.541+00	Network Error	Request Timeout	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-05-12 05:00:00+00
5f1ae0d7-cc3d-40b6-9b36-f6fa453faa35	2026-05-04 19:05:09.371+00	Network Error	Null Reference Exception - Medications	/api/prescriptions	iOS App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
81bc4518-886c-41c8-ba98-442637ed317f	2026-05-04 19:59:34.763+00	Auth Error	503 Service Unavailable	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-05-12 05:00:00+00
0ff16d81-1cde-4f10-aae7-184c699289cf	2026-05-04 20:13:52.007+00	Timeout	Invalid Response Format	/api/auth/refresh	Android App	Jeddah (Western)	5	\N	2026-05-12 05:00:00+00
acbca574-a1c7-4952-9d6b-fab925cbc978	2026-05-04 20:25:20.073+00	Validation Error	503 Service Unavailable	/api/lab-results	Android App	Jeddah (Western)	5	\N	2026-05-12 05:00:00+00
a626130e-14ae-4517-ba6c-80aaba017485	2026-05-04 20:26:07.421+00	Network Error	Null Reference Exception - Medications	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-05-12 05:00:00+00
153d5c11-02ce-4245-b46c-99e6773524fc	2026-05-04 20:31:22.176+00	Validation Error	503 Service Unavailable	/api/auth/refresh	iOS App	Jeddah (Western)	20	\N	2026-05-12 05:00:00+00
003dd833-7254-4db3-a3f1-7a343530fd09	2026-05-04 20:55:24.737+00	App Error	500 Internal Server Error	/api/patients	Android App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
c14d83e0-6394-4e25-a983-cc6648223bb9	2026-05-04 21:28:54.136+00	Network Error	400 Bad Request	/api/lab-results	iOS App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
938c11f4-c791-4c3c-8817-6eda724fa621	2026-05-04 21:56:03+00	Validation Error	Null Reference Exception - Medications	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-05-12 05:00:00+00
620064bf-3380-48eb-b388-36c29ed71c23	2026-05-04 22:02:27.345+00	Validation Error	503 Service Unavailable	/api/prescriptions	iOS App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
669c09ef-fcd2-43f1-9e1d-e3ee4becabf9	2026-05-04 22:11:12.264+00	Auth Error	Connection Refused	/api/patients	iOS App	Jeddah (Western)	7	\N	2026-05-12 05:00:00+00
1d6cf5b7-86b4-4a70-a1e4-640a4338e544	2026-05-04 22:33:08.553+00	Timeout	503 Service Unavailable	/api/prescriptions	Android App	Riyadh (Central)	19	\N	2026-05-12 05:00:00+00
d42f2059-4225-4fd6-81a6-5044e8599ff0	2026-05-04 22:33:49.585+00	Validation Error	Network Error	/api/patients	iOS App	Jeddah (Western)	5	\N	2026-05-12 05:00:00+00
42ad1328-0fff-436a-b3d8-a7460deb71d8	2026-05-04 22:50:54.535+00	App Error	Invalid Response Format	/api/medications	Android App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
9d83d8d5-6c0e-4fb0-8a86-0e84575eacb0	2026-05-04 23:04:22.99+00	Timeout	Connection Refused	/api/patients	Android App	Jeddah (Western)	8	\N	2026-05-12 05:00:00+00
0928517a-fc87-4a72-916b-de94dca988eb	2026-05-04 23:04:57.14+00	Validation Error	400 Bad Request	/api/patients	Android App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
7c47192d-495e-40ef-9e8c-4d94716b4b2b	2026-05-04 23:34:41.261+00	Validation Error	400 Bad Request	/api/patients	iOS App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
59e20455-210a-4f5a-ba8c-83b258849d6f	2026-05-05 00:13:23.053+00	Timeout	Request Timeout	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
efce4821-2fbd-4446-b538-c893ae6ff770	2026-05-05 00:23:53.999+00	Validation Error	Null Reference Exception - Medications	/api/lab-results	Android App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
d54a7355-f049-434d-9ded-e74cf3838404	2026-05-05 00:37:02.517+00	Network Error	Network Error	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-05-12 05:00:00+00
d57d93e8-e3bc-4f56-831a-c0edb0f0af49	2026-05-05 01:09:18.5+00	Validation Error	503 Service Unavailable	/api/patients	iOS App	Madinah (Western / North-West)	5	\N	2026-05-12 05:00:00+00
a71b2eed-0770-4330-942f-fc6b1175131e	2026-05-05 01:53:49.799+00	Network Error	Network Error	/api/appointments	Android App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
e2e0f58a-4c75-4f00-8492-bec8e274ecc9	2026-05-05 02:05:55.036+00	Validation Error	Network Error	/api/auth/refresh	iOS App	Jeddah (Western)	19	\N	2026-05-12 05:00:00+00
4df13e76-e39f-437e-979c-edb739faa5ae	2026-05-05 02:07:06.713+00	Auth Error	Null Reference Exception - Medications	/api/lab-results	Android App	Madinah (Western / North-West)	19	\N	2026-05-12 05:00:00+00
015ac105-4e03-494b-bb23-dba8a5865864	2026-05-05 02:09:21.586+00	Network Error	Network Error	/api/appointments	Android App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
e026716e-a825-4f31-85fc-d4aa61196494	2026-05-05 02:12:52.855+00	App Error	Invalid Response Format	/api/auth/login	iOS App	Jeddah (Western)	20	\N	2026-05-12 05:00:00+00
6246deda-6b42-410c-87d8-ec7e8ba10ac1	2026-05-05 02:23:09.267+00	Validation Error	500 Internal Server Error	/api/patients	iOS App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
80791c78-c9b5-4024-8de5-0ba66c0b14d6	2026-05-05 03:30:21.146+00	Validation Error	Network Error	/api/patients	Android App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
87b7c1cf-98bd-4cca-ad62-ae7eb47d2216	2026-05-05 04:33:53.442+00	Validation Error	400 Bad Request	/api/notifications	Android App	Jeddah (Western)	13	\N	2026-05-12 05:00:00+00
a0fba2cf-0090-4baa-a744-c49322f7075d	2026-05-05 05:21:19.014+00	Validation Error	Invalid Response Format	/api/lab-results	iOS App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
719e063b-b75c-418e-929c-2772f6b3bfec	2026-05-05 06:18:52.257+00	Timeout	503 Service Unavailable	/api/appointments	iOS App	Riyadh (Central)	20	\N	2026-05-12 05:00:00+00
edc68d35-f711-4633-935f-36bb434b0750	2026-05-05 08:17:04.693+00	Validation Error	Connection Refused	/api/notifications	iOS App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
152312b1-5b56-4b6c-b524-605b49dc2468	2026-05-05 09:18:07.547+00	Auth Error	Invalid Response Format	/api/patients	Android App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
574dde92-ddb2-487b-99a0-aa7ea42e0c69	2026-05-05 10:00:09.863+00	Auth Error	400 Bad Request	/api/lab-results	Android App	Madinah (Western / North-West)	5	\N	2026-05-12 05:00:00+00
09f61caa-2b70-485c-922c-f276fd66f938	2026-05-05 10:14:52.588+00	Network Error	Null Reference Exception - Medications	/api/patients	Android App	Jeddah (Western)	13	\N	2026-05-12 05:00:00+00
e703c51c-17dd-4b39-b5a8-436066f344a8	2026-05-05 11:14:51.004+00	App Error	500 Internal Server Error	/api/medications	iOS App	Riyadh (Central)	20	\N	2026-05-12 05:00:00+00
cf4c5419-0e94-4c7d-a9f0-c82dc8985e21	2026-05-05 11:27:55.619+00	Network Error	Request Timeout	/api/medications	Android App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
91659c50-d57c-457c-bd04-29634f78df47	2026-05-05 11:49:41.012+00	Auth Error	Request Timeout	/api/prescriptions	Android App	Riyadh (Central)	4	\N	2026-05-12 05:00:00+00
6ad103a5-8a02-4be6-a4a0-66ba172d5f90	2026-05-05 11:50:41.558+00	Timeout	Connection Refused	/api/patients	iOS App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
0f541288-5cbd-4873-a924-7a58f6467c5b	2026-05-05 12:01:35.743+00	Validation Error	Connection Refused	/api/medications	Android App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
e259ed09-ef9a-440c-82c3-01342ac6b265	2026-05-05 12:41:19.962+00	Validation Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
f8ecd0aa-f98d-4a87-995b-918d986c2571	2026-05-05 13:00:04.676+00	Network Error	Request Timeout	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-05-12 05:00:00+00
0dfb4503-f46c-461d-a23f-6fe07cf1a838	2026-05-05 13:31:55.984+00	Validation Error	Invalid Response Format	/api/lab-results	Android App	Jeddah (Western)	17	\N	2026-05-12 05:00:00+00
405d5551-0ceb-4fc5-8ec5-884c4382bfd4	2026-05-05 13:42:46.086+00	Validation Error	Request Timeout	/api/medications	iOS App	Riyadh (Central)	7	\N	2026-05-12 05:00:00+00
a360a74a-cb4e-4803-b4f5-97dcbfe9a9b6	2026-05-05 14:32:50.434+00	App Error	Request Timeout	/api/prescriptions	Android App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
b97b77e8-91d5-4dfb-ba5c-47b3837293e0	2026-05-05 14:39:55.927+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
771736ca-6bd2-4691-8573-5774135041f9	2026-05-05 15:20:37.652+00	Auth Error	400 Bad Request	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-05-12 05:00:00+00
528b569d-380b-4d7d-9b5e-2ff3ffc08a20	2026-05-05 15:23:18.239+00	API Failure	400 Bad Request	/api/patients	Android App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
1b198d6f-f893-4878-abbc-8dc097330415	2026-05-05 15:29:23.957+00	Auth Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
97d9b2af-415f-4167-9ccf-7f9c037a95f0	2026-05-05 16:11:16.04+00	API Failure	500 Internal Server Error	/api/auth/refresh	Android App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
a364380e-9ee6-4e26-a6f6-ea237cd5ec52	2026-05-05 16:59:03.375+00	Network Error	503 Service Unavailable	/api/patients	Android App	Riyadh (Central)	19	\N	2026-05-12 05:00:00+00
8fab6b89-3890-4bf9-9f1f-24c543aaf30c	2026-05-05 17:06:13.319+00	App Error	503 Service Unavailable	/api/notifications	iOS App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
3cee520d-87e3-4c74-a3b1-9b1ff3c890b9	2026-05-05 17:35:36.177+00	Auth Error	Invalid Response Format	/api/auth/login	Android App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
2c59b736-9007-434a-8431-1614a33708a7	2026-05-05 18:13:13.402+00	Timeout	Request Timeout	/api/auth/login	iOS App	Jeddah (Western)	7	\N	2026-05-12 05:00:00+00
cf1d3857-91d9-4d3e-a1ca-6c558265558e	2026-05-05 18:13:44.708+00	Network Error	Connection Refused	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-05-12 05:00:00+00
dbaa3c75-c204-4190-b270-c7f37f5c7c70	2026-05-05 18:15:49.522+00	API Failure	Connection Refused	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-05-12 05:00:00+00
f726a819-e90a-4d14-9b59-0ede5d7c6f8b	2026-05-05 18:21:13.658+00	Network Error	Request Timeout	/api/auth/refresh	iOS App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
570fc6c1-a0a9-44a1-936b-7d202bedf6eb	2026-05-05 18:24:51.225+00	Network Error	500 Internal Server Error	/api/prescriptions	Android App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
9d563a4f-bd70-407c-bce9-04545164e852	2026-05-05 19:25:32.315+00	API Failure	Null Reference Exception - Medications	/api/patients	iOS App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
de732e7f-e4be-40cb-91fe-cbcc2ae6398d	2026-05-05 19:46:12.655+00	Network Error	503 Service Unavailable	/api/prescriptions	Android App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
3e7e5e71-129f-4e08-a84f-8492eac9ab5a	2026-05-05 19:53:54.782+00	Validation Error	Connection Refused	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
50d2f7f1-a655-4e27-89ba-bd65639d9c5c	2026-05-05 19:54:22.915+00	Timeout	Invalid Response Format	/api/auth/login	iOS App	Madinah (Western / North-West)	13	\N	2026-05-12 05:00:00+00
fef54759-def9-42e8-9708-e602a7c0de20	2026-05-05 20:14:27.419+00	Validation Error	Network Error	/api/prescriptions	iOS App	Jeddah (Western)	19	\N	2026-05-12 05:00:00+00
80fa1327-b10a-4a1a-b5df-c0619ce16b0c	2026-05-05 20:27:55.69+00	API Failure	Invalid Response Format	/api/prescriptions	Android App	Riyadh (Central)	4	\N	2026-05-12 05:00:00+00
3d884487-7ce3-4a63-beb7-bc1fb288896f	2026-05-05 20:30:32.541+00	Timeout	500 Internal Server Error	/api/auth/refresh	iOS App	Riyadh (Central)	4	\N	2026-05-12 05:00:00+00
09d1b667-7a5e-4983-8345-f8b248df7ef1	2026-05-05 21:03:29.496+00	App Error	Invalid Response Format	/api/auth/login	iOS App	Jeddah (Western)	19	\N	2026-05-12 05:00:00+00
baf5debb-db11-4bbf-8dbf-829382d411a1	2026-05-05 21:32:52.201+00	Network Error	503 Service Unavailable	/api/appointments	Android App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
0e285b5c-54d6-47a8-9b97-70332da9c202	2026-05-05 21:34:32.067+00	Auth Error	503 Service Unavailable	/api/auth/login	iOS App	Madinah (Western / North-West)	19	\N	2026-05-12 05:00:00+00
41bd0164-a2c1-4d7d-aaf5-6bcb2b9c7bcd	2026-05-05 21:36:36.041+00	API Failure	Null Reference Exception - Medications	/api/appointments	Android App	Jeddah (Western)	16	\N	2026-05-12 05:00:00+00
053b1af3-4201-4f8b-8ca0-b7214a94b960	2026-05-05 21:58:01.66+00	Auth Error	Network Error	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-05-12 05:00:00+00
6515afd0-7c5a-4b7f-afd9-505cfc4895f3	2026-05-05 22:25:45.613+00	Validation Error	Invalid Token - /api/auth/refresh	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
9dc01bdf-c82b-46bb-bb82-5c5058c120fc	2026-05-05 22:26:22.574+00	Validation Error	500 Internal Server Error	/api/lab-results	Android App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
ccb7c75e-ffab-4ddf-9fc7-6ed29fedaa3c	2026-05-05 23:02:36.551+00	API Failure	Invalid Response Format	/api/prescriptions	iOS App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
ff5494c7-4d37-4074-9ac9-24e00e813518	2026-05-05 23:34:04.463+00	API Failure	500 Internal Server Error	/api/auth/login	iOS App	Jeddah (Western)	7	\N	2026-05-12 05:00:00+00
e6435c98-f1b5-4c83-8731-9572b07f5338	2026-05-06 00:02:43.872+00	API Failure	Request Timeout	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-05-12 05:00:00+00
bc05973c-a243-474c-a08a-117be3add3bb	2026-05-06 00:04:43.713+00	Timeout	Request Timeout	/api/lab-results	iOS App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
32117795-8a64-46af-8a48-0af9b3d72f41	2026-05-06 00:06:09.815+00	Timeout	Request Timeout	/api/patients	iOS App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
26071b6d-2d76-476a-b1f4-076ea47f4db2	2026-05-06 00:06:30.779+00	Auth Error	Invalid Response Format	/api/patients	iOS App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
b1c5c26c-7135-4350-a974-dcc0d4e3a027	2026-05-06 00:08:04.664+00	API Failure	500 Internal Server Error	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-05-12 05:00:00+00
72adb724-4782-4279-b84c-31be4b2134b1	2026-05-06 00:12:47.394+00	Auth Error	Request Timeout	/api/auth/refresh	Android App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
4009216a-b457-458c-8019-cdddf6fff9eb	2026-05-06 00:14:38.838+00	Timeout	503 Service Unavailable	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-05-12 05:00:00+00
45c03c38-c1e1-4782-bfb6-b5fcc830c211	2026-05-06 00:15:19.315+00	Network Error	400 Bad Request	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
d5d8fc3d-20c2-47d6-88b0-4a0e3463b8a3	2026-05-06 00:19:04.227+00	Timeout	Connection Refused	/api/medications	Android App	Madinah (Western / North-West)	7	\N	2026-05-12 05:00:00+00
30035788-5cbb-4a57-86e3-d34e907cef9b	2026-05-06 00:21:14.382+00	App Error	503 Service Unavailable	/api/auth/refresh	iOS App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
86f50053-ee31-43f4-8049-08ebbc8cbca5	2026-05-06 00:44:27.08+00	API Failure	Invalid Response Format	/api/auth/login	iOS App	Jeddah (Western)	14	\N	2026-05-12 05:00:00+00
3c67870b-9090-48ff-823d-d802d8aa9c25	2026-05-06 00:48:15.919+00	Auth Error	Connection Refused	/api/auth/refresh	iOS App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
2442330c-b6c6-46cd-9f5b-cc93f3249b09	2026-05-06 00:49:54.367+00	Auth Error	500 Internal Server Error	/api/auth/login	iOS App	Jeddah (Western)	10	\N	2026-05-12 05:00:00+00
39340758-cc59-4bd7-b50a-53d9344bdfc1	2026-05-06 00:59:07.204+00	Timeout	400 Bad Request	/api/auth/refresh	Android App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
6e434dd7-7cf4-479c-84bd-8a46f8260432	2026-05-06 01:03:40.836+00	API Failure	Null Reference Exception - Medications	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-05-12 05:00:00+00
f8c309c6-3dd6-4ff3-bd1d-e87e60811d85	2026-05-06 01:13:11.404+00	API Failure	Invalid Response Format	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-05-12 05:00:00+00
a0b7d313-0eb9-4d70-bea7-6ee9bc865466	2026-05-06 01:36:28.268+00	Auth Error	Request Timeout	/api/auth/login	Android App	Jeddah (Western)	6	\N	2026-05-12 05:00:00+00
7cbd58f2-8c0c-4141-bb1d-7356db8baa8d	2026-05-06 01:52:15.243+00	Network Error	503 Service Unavailable	/api/notifications	iOS App	Jeddah (Western)	9	\N	2026-05-12 05:00:00+00
55d38721-f896-41aa-8c46-13da72cdbf39	2026-05-06 01:53:27.72+00	API Failure	503 Service Unavailable	/api/patients	Android App	Madinah (Western / North-West)	13	\N	2026-05-12 05:00:00+00
be603862-6ae6-4b6c-b4e5-abb73dbb2c6f	2026-05-06 02:05:06.556+00	Auth Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
2f4e6e40-5dab-4af0-97b9-7efe02604879	2026-05-06 02:35:04.854+00	Auth Error	400 Bad Request	/api/prescriptions	iOS App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
7dfee719-d461-4163-ba9d-5900914cb725	2026-05-06 02:44:01.808+00	Auth Error	Request Timeout	/api/appointments	iOS App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
c10e1035-c99e-4b7b-8b23-9f5a0b7f07cc	2026-05-06 03:16:57.189+00	Validation Error	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Madinah (Western / North-West)	9	\N	2026-05-12 05:00:00+00
22efcbee-63c5-4f5b-8fc7-cf9495abd3e0	2026-05-06 03:33:54.31+00	API Failure	Null Reference Exception - Medications	/api/notifications	iOS App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
ac6f4b7b-b9b2-48a1-a1d9-e00d4743d4c9	2026-05-06 03:47:31.942+00	App Error	Request Timeout	/api/notifications	iOS App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
d82ee7f6-3f3f-4246-ac7a-9bef3b5aba1c	2026-05-06 04:03:01.851+00	Timeout	Null Reference Exception - Medications	/api/auth/login	Android App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
b0ea9fe9-9ebc-4166-a7c6-5daa4994eeef	2026-05-06 04:17:35.1+00	Timeout	400 Bad Request	/api/medications	Android App	Madinah (Western / North-West)	3	\N	2026-05-12 05:00:00+00
85b7e785-8654-4fb7-b2bb-79448f08c842	2026-05-06 04:27:31.854+00	App Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
1d66ebe1-9201-421e-ad24-0b74031113a1	2026-05-06 04:58:49.253+00	Auth Error	400 Bad Request	/api/medications	iOS App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
41ca37db-a53e-4b47-98ca-b84c1c3b9393	2026-05-06 05:49:09.207+00	Auth Error	Connection Refused	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-05-12 05:00:00+00
4916ea94-de1d-4632-b8a7-e45ca15166de	2026-05-06 06:08:25.783+00	Validation Error	Network Error	/api/prescriptions	Android App	Jeddah (Western)	20	\N	2026-05-12 05:00:00+00
3e85abe6-9f36-4c25-9b2a-719fc09914e4	2026-05-06 06:29:27.788+00	Network Error	Connection Refused	/api/notifications	Android App	Jeddah (Western)	6	\N	2026-05-12 05:00:00+00
172e32c8-ae3e-4be7-b855-b8b8c337c219	2026-05-06 06:30:31.167+00	Validation Error	400 Bad Request	/api/prescriptions	iOS App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
9479a306-06fe-40df-9673-8e327b168105	2026-05-06 06:44:47.618+00	Timeout	Connection Refused	/api/medications	iOS App	Jeddah (Western)	17	\N	2026-05-12 05:00:00+00
91a0afb0-67b6-4bcb-be97-38e4ca050950	2026-05-06 07:38:21.472+00	Validation Error	Connection Refused	/api/notifications	iOS App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
0f6e924b-850a-4b2e-a9e5-c791851b514a	2026-05-06 07:52:57.056+00	App Error	500 Internal Server Error	/api/medications	Android App	Madinah (Western / North-West)	1	\N	2026-05-12 05:00:00+00
7d07d0c9-8f85-491b-a8fe-b0531df2ad7c	2026-05-06 08:13:20.753+00	Network Error	Null Reference Exception - Medications	/api/notifications	iOS App	Riyadh (Central)	13	\N	2026-05-12 05:00:00+00
842833fc-8143-4c6e-86dd-4cd348051374	2026-05-06 08:19:45.205+00	App Error	400 Bad Request	/api/auth/login	iOS App	Jeddah (Western)	16	\N	2026-05-12 05:00:00+00
dcb978f3-58d3-4f09-968f-3c996f43c758	2026-05-06 09:08:58.429+00	Validation Error	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-05-12 05:00:00+00
5033ac1f-f09c-4451-9149-cb571a5a8b9e	2026-05-06 09:09:09.721+00	Auth Error	Null Reference Exception - Medications	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
050d7929-106b-484a-b21e-5c1df7263ab0	2026-05-06 09:18:38.476+00	App Error	503 Service Unavailable	/api/notifications	Android App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
ab5e826c-037f-4e4c-bb44-04484fb6cd27	2026-05-06 09:27:28.395+00	Auth Error	503 Service Unavailable	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
9457bac9-1654-4b57-8945-908254e7146d	2026-05-06 09:27:33.188+00	Timeout	Null Reference Exception - Medications	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-05-12 05:00:00+00
0a5b674b-a2b7-4013-8069-4340fc0c541b	2026-05-06 09:34:38.459+00	App Error	Connection Refused	/api/auth/refresh	iOS App	Riyadh (Central)	13	\N	2026-05-12 05:00:00+00
a611c625-e210-4c81-8b7d-d87822e2f9cb	2026-05-06 10:13:27.919+00	Timeout	Network Error	/api/auth/login	iOS App	Madinah (Western / North-West)	9	\N	2026-05-12 05:00:00+00
febe57f3-2770-41ee-ac92-521a19703911	2026-05-06 10:49:43.297+00	API Failure	500 Internal Server Error	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-05-12 05:00:00+00
105e480b-d3b9-4754-9dcc-a9cc0cf2eca9	2026-05-06 11:09:56.992+00	Validation Error	Null Reference Exception - Medications	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-05-12 05:00:00+00
08d67f30-322d-4d71-9496-1ad2a2b0bde6	2026-05-06 12:05:47.346+00	Validation Error	Invalid Response Format	/api/patients	iOS App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
daa8ed14-3558-47ac-ae6f-3ec16bb3b17f	2026-05-06 12:09:37.755+00	Validation Error	503 Service Unavailable	/api/auth/refresh	iOS App	Riyadh (Central)	1	\N	2026-05-12 05:00:00+00
61bb7d92-13c8-455d-af9f-73e9ae8e2011	2026-05-06 12:13:22.895+00	App Error	Invalid Response Format	/api/medications	Android App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
a9b52a0a-9877-4284-9f63-f82549f59e0f	2026-05-06 12:28:18.497+00	App Error	Null Reference Exception - Medications	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-05-12 05:00:00+00
09923446-1a3a-4a9d-9cfb-ac187fb2c576	2026-05-06 12:33:56.182+00	API Failure	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Madinah (Western / North-West)	12	\N	2026-05-12 05:00:00+00
f57a75ee-af06-48fc-9213-174d52a9a061	2026-05-06 13:08:53.599+00	API Failure	503 Service Unavailable	/api/prescriptions	iOS App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
05cc1baa-53a6-4c36-80e6-194ff50d988a	2026-05-06 13:39:16.421+00	Auth Error	Connection Refused	/api/auth/login	iOS App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
316a2544-c95d-428a-9030-13843f7fbcd7	2026-05-06 13:48:42.882+00	Timeout	Request Timeout	/api/patients	Android App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
58c27d28-2b17-4775-b676-d527aea4c82e	2026-05-06 13:54:32.928+00	Validation Error	500 Internal Server Error	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
9bb2a528-6588-44e9-8ac5-863e992c7f08	2026-05-06 14:10:59.786+00	Timeout	Request Timeout	/api/notifications	iOS App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
b9301f15-c48a-4951-9358-edbcd8e138ce	2026-05-06 14:20:03.696+00	API Failure	Network Error	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-05-12 05:00:00+00
c3892849-da32-43a7-aeb4-72ea537cde25	2026-05-06 14:28:27.339+00	Validation Error	Network Error	/api/patients	Android App	Madinah (Western / North-West)	19	\N	2026-05-12 05:00:00+00
147fe7b2-07c4-45d5-a731-526955b52c1e	2026-05-06 15:19:48.033+00	Auth Error	400 Bad Request	/api/auth/refresh	iOS App	Riyadh (Central)	20	\N	2026-05-12 05:00:00+00
353da324-485a-4ee4-b512-05b2ea89d3cf	2026-05-06 15:27:27.593+00	Auth Error	Connection Refused	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-05-12 05:00:00+00
bc760a14-a8bd-4016-a3cc-424f7ede109c	2026-05-06 15:39:02.519+00	Timeout	Request Timeout	/api/medications	Android App	Riyadh (Central)	7	\N	2026-05-12 05:00:00+00
29b87536-0c8a-41c0-829c-05c3ca2b7b1d	2026-05-06 17:06:29.356+00	Auth Error	Connection Refused	/api/medications	iOS App	Riyadh (Central)	19	\N	2026-05-12 05:00:00+00
0a8eba8c-5e4c-43a9-8166-271fbd12c20d	2026-05-06 17:06:30.333+00	API Failure	500 Internal Server Error	/api/notifications	iOS App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
ad66fe09-ef70-45d6-afb1-e6c68a92ac19	2026-05-06 17:18:24.311+00	API Failure	Null Reference Exception - Medications	/api/patients	iOS App	Riyadh (Central)	1	\N	2026-05-12 05:00:00+00
5744136b-8241-44ff-b19b-665d84081ab3	2026-05-06 17:36:12.681+00	Validation Error	Null Reference Exception - Medications	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-05-12 05:00:00+00
1f2a57c6-d35c-46b4-908f-0c0f2101a6cd	2026-05-06 17:57:38.619+00	App Error	503 Service Unavailable	/api/notifications	Android App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
d3fc8893-a779-4d08-8da3-9d0e58df889c	2026-05-06 18:27:27.824+00	API Failure	503 Service Unavailable	/api/auth/login	iOS App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
b1c9cde4-4fb7-4a51-b7a2-73f49317d749	2026-05-06 18:31:25.946+00	Timeout	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Madinah (Western / North-West)	5	\N	2026-05-12 05:00:00+00
80314ede-2d71-471f-9ecd-36e4bd852705	2026-05-06 18:36:29.376+00	Validation Error	Invalid Response Format	/api/medications	Android App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
b9eebb25-1e3f-457f-9262-98687c3f6a66	2026-05-06 19:15:47.958+00	Network Error	Null Reference Exception - Medications	/api/medications	iOS App	Riyadh (Central)	20	\N	2026-05-12 05:00:00+00
e6684da3-ce39-47b2-aa6e-9443b6c02b25	2026-05-06 20:17:11.931+00	API Failure	Network Error	/api/auth/refresh	iOS App	Madinah (Western / North-West)	10	\N	2026-05-12 05:00:00+00
59da9d75-8f69-43c8-a243-96af8da4c128	2026-05-06 21:11:46.181+00	App Error	Network Error	/api/lab-results	Android App	Jeddah (Western)	5	\N	2026-05-12 05:00:00+00
60ec8f7e-0922-4c2c-bb6a-5f37f820c843	2026-05-06 21:35:47.671+00	App Error	Request Timeout	/api/notifications	iOS App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
e3783be7-b805-42dc-805f-173d0ef32205	2026-05-06 22:26:57.58+00	App Error	Request Timeout	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
2f41959f-fe96-4893-a3ed-335f0e365fe8	2026-05-06 22:54:58.842+00	API Failure	Request Timeout	/api/prescriptions	Android App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
1e9e8c62-8274-4251-8c69-4b6e57d2a6b6	2026-05-06 22:59:38.113+00	Timeout	500 Internal Server Error	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-05-12 05:00:00+00
ec464349-3dc1-4042-b09a-469d6f1af960	2026-05-06 23:14:33.981+00	Auth Error	Connection Refused	/api/auth/login	iOS App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
12f56390-a7c5-48c5-a83f-fd2a6204b524	2026-05-06 23:32:39.438+00	Auth Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
1c2166c8-1686-4e51-8a41-e51fe68e4d86	2026-05-06 23:55:07.522+00	API Failure	400 Bad Request	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-05-12 05:00:00+00
db5ca0a2-193e-4b17-a632-d9fdf12e19f2	2026-05-07 00:20:15.392+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
f68d65ed-9669-41aa-8aa9-19ad5ebb1c7b	2026-05-07 00:30:07.357+00	Network Error	500 Internal Server Error	/api/auth/refresh	iOS App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
b5ef9e12-55cb-4a01-b6db-892402277511	2026-05-07 00:50:59.892+00	Auth Error	400 Bad Request	/api/medications	Android App	Jeddah (Western)	20	\N	2026-05-12 05:00:00+00
4cbaed00-2485-4e5e-9519-e86aa4bdf756	2026-05-07 01:15:10.109+00	Timeout	500 Internal Server Error	/api/auth/refresh	Android App	Jeddah (Western)	9	\N	2026-05-12 05:00:00+00
fb28192a-3ce6-4879-a486-4f53baba9c62	2026-05-07 01:28:42.764+00	Validation Error	Network Error	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
61034b63-d593-48dd-a5fc-ac84c974da5a	2026-05-07 01:48:07.279+00	Timeout	503 Service Unavailable	/api/auth/refresh	Android App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
fc38c406-3e42-46ed-8795-6e5f27c7eccf	2026-05-07 01:50:16.715+00	Auth Error	Null Reference Exception - Medications	/api/auth/login	Android App	Jeddah (Western)	20	\N	2026-05-12 05:00:00+00
8bd9fbb9-2337-44d3-9db4-04990f8dc008	2026-05-07 01:57:17.722+00	API Failure	400 Bad Request	/api/auth/login	Android App	Riyadh (Central)	15	\N	2026-05-12 05:00:00+00
f7d0f083-1f6a-4205-bb9d-24f72d1392fc	2026-05-07 02:34:01.418+00	Timeout	503 Service Unavailable	/api/auth/refresh	Android App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
42135d7d-2f3d-4949-a753-76388b1f6427	2026-05-07 02:38:02.863+00	API Failure	503 Service Unavailable	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-05-12 05:00:00+00
833cf020-2d52-4079-8898-57327d23b603	2026-05-07 02:44:19.08+00	Validation Error	Network Error	/api/auth/login	Android App	Riyadh (Central)	1	\N	2026-05-12 05:00:00+00
7a10b245-d11b-4dd8-8c48-58c38d1ac48e	2026-05-07 02:47:30.59+00	API Failure	500 Internal Server Error	/api/patients	Android App	Jeddah (Western)	19	\N	2026-05-12 05:00:00+00
df5f576b-463f-48b6-8c95-58b6484e4610	2026-05-07 02:52:42.152+00	Network Error	500 Internal Server Error	/api/lab-results	iOS App	Jeddah (Western)	9	\N	2026-05-12 05:00:00+00
8b1f4c2c-83c9-464d-8e3d-dad854d13758	2026-05-07 03:13:59.086+00	API Failure	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Jeddah (Western)	19	\N	2026-05-12 05:00:00+00
abe9adc6-9008-4fd8-97ee-2f2bc8346938	2026-05-07 03:16:37.501+00	API Failure	400 Bad Request	/api/patients	Android App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
81adace8-4d44-4dd2-a799-55942b4582a6	2026-05-07 03:20:44.508+00	Validation Error	Invalid Response Format	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-05-12 05:00:00+00
42aefbbe-f08b-432e-89f6-dbfb388d54a9	2026-05-07 03:39:35.88+00	Timeout	Request Timeout	/api/notifications	Android App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
b7cf8d7a-bb5a-4226-9043-8b0d1130947f	2026-05-07 04:10:23.021+00	Network Error	Null Reference Exception - Medications	/api/medications	iOS App	Jeddah (Western)	7	\N	2026-05-12 05:00:00+00
77ed402c-f979-4f90-b569-908552550f29	2026-05-07 04:35:50.415+00	Timeout	Invalid Response Format	/api/lab-results	iOS App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
53ee8cae-4ad1-40cc-bff7-5631d8f91784	2026-05-07 04:57:44.786+00	API Failure	Invalid Response Format	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
e5cfc0b8-4652-49ad-b614-6b613de64ffd	2026-05-07 05:00:55.24+00	Validation Error	Network Error	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
610a4bec-3d4b-4335-b659-8616fac31450	2026-05-07 05:03:11.535+00	API Failure	Network Error	/api/appointments	iOS App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
3e982803-a846-4b1d-a8a4-1d80303b224b	2026-05-07 05:16:45.599+00	Network Error	Null Reference Exception - Medications	/api/appointments	iOS App	Jeddah (Western)	6	\N	2026-05-12 05:00:00+00
ed2447d4-956b-4374-8755-3ecb88dd8e86	2026-05-07 05:17:24.182+00	Timeout	400 Bad Request	/api/auth/login	iOS App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
55d2fb89-621f-45f7-9dda-22aba7896efd	2026-05-07 05:19:44.074+00	Network Error	Null Reference Exception - Medications	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-05-12 05:00:00+00
25e29eb3-3d78-4e5e-80f0-89921469c482	2026-05-07 05:31:52.718+00	Timeout	503 Service Unavailable	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-05-12 05:00:00+00
7148bf47-0dd2-4146-a9db-7073efea58a3	2026-05-07 05:55:55.576+00	Validation Error	500 Internal Server Error	/api/appointments	iOS App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
b125b368-0032-4ecb-b659-59b70d764505	2026-05-07 06:13:51.765+00	Auth Error	400 Bad Request	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-05-12 05:00:00+00
4c33a500-8825-4e84-a8cc-c1310d92816a	2026-05-07 06:49:30.587+00	API Failure	500 Internal Server Error	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-05-12 05:00:00+00
e361eb7b-0ea0-4bc5-b13f-8b13df492533	2026-05-07 07:18:23.475+00	API Failure	Null Reference Exception - Medications	/api/prescriptions	Android App	Riyadh (Central)	7	\N	2026-05-12 05:00:00+00
635d4328-2806-4ef6-8063-ea4363706025	2026-05-07 07:22:34.732+00	API Failure	Request Timeout	/api/auth/login	Android App	Jeddah (Western)	16	\N	2026-05-12 05:00:00+00
1559fcc7-bf4f-4738-96b4-5ad4bf290ea3	2026-05-07 07:23:46.446+00	Timeout	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
8f6c19eb-877f-4c98-bdda-c88fc6659272	2026-05-07 08:13:55.508+00	App Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-05-12 05:00:00+00
6b50758c-de36-455d-a4c8-756f29ba8c08	2026-05-07 08:17:29.173+00	Network Error	Null Reference Exception - Medications	/api/notifications	iOS App	Jeddah (Western)	14	\N	2026-05-12 05:00:00+00
a60d457e-816a-40b2-983c-45807b2c0792	2026-05-07 08:58:49.726+00	App Error	Request Timeout	/api/patients	Android App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
4bf19b5b-f383-44a9-9618-2cd984acbe84	2026-05-07 09:23:20.841+00	Auth Error	503 Service Unavailable	/api/appointments	iOS App	Madinah (Western / North-West)	9	\N	2026-05-12 05:00:00+00
2a8a1cf6-1c26-4155-9b75-6419cb5448be	2026-05-07 09:45:10.584+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Riyadh (Central)	7	\N	2026-05-12 05:00:00+00
10332d77-164d-4770-abf1-701c927b8c0e	2026-05-07 09:54:39.133+00	API Failure	500 Internal Server Error	/api/medications	Android App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
a7a2de8d-27ff-4033-b86b-6af9b66a614b	2026-05-07 10:08:41.798+00	API Failure	Network Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
970c963a-f616-444c-afbc-72f54b72778b	2026-05-07 10:21:04.382+00	App Error	Invalid Response Format	/api/notifications	iOS App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
90a47dbc-3bed-4b8f-a66d-d4e738859b0c	2026-05-07 10:22:13.687+00	Auth Error	Connection Refused	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-05-12 05:00:00+00
12950a6e-2aa8-4657-9d67-93c4597ed61e	2026-05-07 10:49:07.918+00	Auth Error	Invalid Response Format	/api/prescriptions	iOS App	Madinah (Western / North-West)	4	\N	2026-05-12 05:00:00+00
8af3d655-c03a-4702-932b-722160615e72	2026-05-07 11:05:04.411+00	Auth Error	Null Reference Exception - Medications	/api/patients	iOS App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
fe6a23d6-eb54-47be-a007-f0e5e577e3b9	2026-05-07 11:23:02.83+00	Auth Error	Connection Refused	/api/prescriptions	Android App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
c31b67cf-3ab9-40aa-b8f8-022cb6bf61b7	2026-05-07 11:25:45.486+00	Validation Error	500 Internal Server Error	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
dab0d5ce-833b-48d6-b976-bee4bc3c29f4	2026-05-07 11:44:30.753+00	Auth Error	Connection Refused	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-05-12 05:00:00+00
b1c97f92-2423-4b15-a929-9601541d1b94	2026-05-07 11:45:44.145+00	Auth Error	Invalid Response Format	/api/notifications	iOS App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
d4ebe3ec-ca6a-4559-bd85-05465f4fdf48	2026-05-07 12:25:10.929+00	Timeout	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Riyadh (Central)	16	\N	2026-05-12 05:00:00+00
9138e02f-1fb6-4100-ade5-42033959c8cc	2026-05-07 12:45:23.85+00	Validation Error	Request Timeout	/api/patients	Android App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
9aea3d6b-4cdc-4135-b2bc-35e7abcfa2e3	2026-05-07 13:02:50.447+00	Network Error	Request Timeout	/api/auth/refresh	iOS App	Madinah (Western / North-West)	10	\N	2026-05-12 05:00:00+00
ea4371bc-3d49-42ab-b4f9-8cc1c07bc84d	2026-05-07 13:08:46.93+00	Auth Error	503 Service Unavailable	/api/appointments	Android App	Jeddah (Western)	10	\N	2026-05-12 05:00:00+00
ec72cd93-6588-450d-b97b-f8fdc6efdc7a	2026-05-07 13:25:00.894+00	Validation Error	Connection Refused	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
bc0de33b-2224-4354-ad00-dae314e75bba	2026-05-07 13:38:28.523+00	Auth Error	Connection Refused	/api/patients	iOS App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
3091d6bd-6875-4caa-bd47-edf5a6755535	2026-05-07 13:41:20.801+00	Network Error	503 Service Unavailable	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
15736b77-3c87-42aa-b43c-a3e34f3db02c	2026-05-07 13:48:58.509+00	Timeout	Connection Refused	/api/appointments	iOS App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
99e5957c-a569-41b6-a353-0be6d352137a	2026-05-07 13:59:29.121+00	Timeout	500 Internal Server Error	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
e004f978-5c3b-4073-8e1c-e2866af19e66	2026-05-07 14:07:40.502+00	App Error	Network Error	/api/notifications	iOS App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
429a03e2-6b1c-484c-9256-54f3a52517cd	2026-05-07 14:08:11.694+00	Network Error	Connection Refused	/api/prescriptions	Android App	Madinah (Western / North-West)	10	\N	2026-05-12 05:00:00+00
92bc3503-528f-4f11-bf97-5ac1e77dc59c	2026-05-07 14:20:27.504+00	Auth Error	Request Timeout	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-05-12 05:00:00+00
6ad9369d-0b40-451b-bbec-ffb7e3d2f750	2026-05-07 14:41:24.349+00	API Failure	500 Internal Server Error	/api/lab-results	Android App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
4d5a61ee-32c1-48b1-8944-28af3985f41c	2026-05-07 15:56:31.755+00	Auth Error	Request Timeout	/api/appointments	iOS App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
bc7faa65-3fc4-4f23-a61f-389a61cd40df	2026-05-07 16:07:27.393+00	Auth Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Jeddah (Western)	13	\N	2026-05-12 05:00:00+00
4316138a-4a45-4ba4-b18d-05a7af7fb726	2026-05-07 16:28:15.874+00	Timeout	Null Reference Exception - Medications	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
bc81a05e-23ce-4425-b806-8fa3f897472e	2026-05-07 16:40:55.527+00	API Failure	Network Error	/api/appointments	Android App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
9ad031a2-b8aa-4666-9d48-73382da5dc3d	2026-05-07 16:47:18.752+00	App Error	Invalid Response Format	/api/auth/refresh	Android App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
92f10895-9b43-41c1-a3cd-7a13739a086c	2026-05-07 17:22:46.741+00	API Failure	Request Timeout	/api/auth/refresh	Android App	Madinah (Western / North-West)	7	\N	2026-05-12 05:00:00+00
8199ccf9-1036-443c-9382-2abeaf2ea651	2026-05-07 17:27:44.057+00	API Failure	Null Reference Exception - Medications	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-05-12 05:00:00+00
37e17f0c-b03b-4bfe-bafc-e35805ef0e21	2026-05-07 17:29:53.046+00	Timeout	Invalid Token - /api/auth/refresh	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-05-12 05:00:00+00
52a00d2e-6b5e-49a7-b2c3-3e28d4ec1ca1	2026-05-07 17:31:09.994+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Riyadh (Central)	1	\N	2026-05-12 05:00:00+00
17f14f3e-05e8-4ec2-9a67-29c2572090fa	2026-05-07 17:50:19.125+00	Auth Error	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Jeddah (Western)	7	\N	2026-05-12 05:00:00+00
a959f784-f8d3-4d81-b976-a88788543ad6	2026-05-07 18:38:42.638+00	Network Error	Invalid Response Format	/api/patients	Android App	Madinah (Western / North-West)	10	\N	2026-05-12 05:00:00+00
46fd0786-7794-4787-9689-11032412ef27	2026-05-07 18:49:10.061+00	App Error	500 Internal Server Error	/api/notifications	Android App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
4a11d66e-5deb-4556-8a51-a17c8f9fd642	2026-05-07 19:04:50.208+00	API Failure	Network Error	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-05-12 05:00:00+00
16e76e9d-5f62-4b2b-8803-06f6f9797b2c	2026-05-07 19:20:30.139+00	Network Error	400 Bad Request	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-05-12 05:00:00+00
52f16352-5487-4371-8436-710516f683bf	2026-05-07 19:26:03.289+00	Auth Error	503 Service Unavailable	/api/auth/login	Android App	Riyadh (Central)	13	\N	2026-05-12 05:00:00+00
0ad13330-a7f3-48c0-b52d-e8a09f31f9d6	2026-05-07 19:43:18.843+00	Auth Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-05-12 05:00:00+00
f5340076-b425-4936-a0ff-d03e8d6a1496	2026-05-07 20:04:33.125+00	App Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Jeddah (Western)	16	\N	2026-05-12 05:00:00+00
779c7560-ce17-4799-99bc-831b886d3ab4	2026-05-07 20:50:49.348+00	API Failure	Connection Refused	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-05-12 05:00:00+00
ae77f4e2-c2ac-4e4e-9b0c-fb1b0e339bc4	2026-05-07 21:09:50.826+00	Network Error	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Madinah (Western / North-West)	4	\N	2026-05-12 05:00:00+00
2222a63b-508b-4887-901b-6e3508a1365c	2026-05-07 21:20:22.287+00	API Failure	500 Internal Server Error	/api/appointments	iOS App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
f2e8d2d8-548a-4d90-b8e3-51a98abf8c9e	2026-05-07 21:42:35.284+00	API Failure	Null Reference Exception - Medications	/api/patients	Android App	Riyadh (Central)	13	\N	2026-05-12 05:00:00+00
ab46727b-cd96-47ff-9488-26bc51dbc649	2026-05-07 21:42:46.018+00	Auth Error	Network Error	/api/notifications	iOS App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
058790eb-b168-40ab-9a47-728af2c16006	2026-05-07 21:53:19.207+00	Timeout	500 Internal Server Error	/api/patients	Android App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
b2bcdbc2-7aa9-4333-9965-5d798979b5df	2026-05-07 22:12:27.325+00	API Failure	Null Reference Exception - Medications	/api/prescriptions	iOS App	Jeddah (Western)	1	\N	2026-05-12 05:00:00+00
037c71a3-8e28-4eb0-9fbb-acc90b4c1bb9	2026-05-07 22:50:33.378+00	Validation Error	Null Reference Exception - Medications	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-05-12 05:00:00+00
d1456690-eae9-4c53-8db6-28841197273d	2026-05-07 22:59:00.094+00	Network Error	400 Bad Request	/api/lab-results	Android App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
7068a00d-ed2d-4bc8-b2d4-10eade2f757d	2026-05-07 23:04:06.037+00	App Error	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-05-12 05:00:00+00
d5325288-3b23-4150-8131-bfd544c97f68	2026-05-07 23:08:17.683+00	API Failure	Connection Refused	/api/lab-results	iOS App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
4a7f1783-4b40-4474-ad21-ce752b54a5e6	2026-05-07 23:22:46.523+00	App Error	Network Error	/api/notifications	iOS App	Riyadh (Central)	1	\N	2026-05-12 05:00:00+00
35f675bf-d0d2-40d2-845b-169e08df6dc8	2026-05-07 23:35:42.327+00	Timeout	400 Bad Request	/api/notifications	Android App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
c8adef45-5e02-4110-ad57-bbc0f8bba9b8	2026-05-08 00:02:19.998+00	Network Error	Invalid Response Format	/api/appointments	iOS App	Madinah (Western / North-West)	4	\N	2026-05-12 05:00:00+00
c98777ee-d272-470c-86f6-ef493be6a6b6	2026-05-08 00:14:53.013+00	Timeout	Request Timeout	/api/patients	Android App	Jeddah (Western)	10	\N	2026-05-12 05:00:00+00
ba9bcf5b-fca2-41e7-bfbb-11808fde8f68	2026-05-08 00:24:02.378+00	App Error	Network Error	/api/appointments	iOS App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
7edb1eb2-7cd7-457a-9758-12a6d30ab5e0	2026-05-08 00:25:53.696+00	App Error	Request Timeout	/api/patients	Android App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
839ad6a7-eea4-4805-bbbb-b7a9c529b116	2026-05-08 00:28:38.85+00	Timeout	Null Reference Exception - Medications	/api/auth/refresh	Android App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
d0752e36-6e2f-4ba6-8175-619aa751257d	2026-05-08 00:50:07.78+00	Timeout	Null Reference Exception - Medications	/api/patients	Android App	Jeddah (Western)	5	\N	2026-05-12 05:00:00+00
45bdd2cb-bc9f-44a2-9738-3736deaaa437	2026-05-08 00:55:09.014+00	Timeout	Invalid Response Format	/api/appointments	iOS App	Riyadh (Central)	7	\N	2026-05-12 05:00:00+00
4c6de3f2-9ff7-4dae-ad0e-dcc89dae519d	2026-05-08 01:37:03.662+00	Auth Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
c2e805c9-1952-4f9c-87d9-b0c47b73f889	2026-05-08 02:14:07.087+00	Auth Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Madinah (Western / North-West)	5	\N	2026-05-12 05:00:00+00
ca2ca8f6-2b90-47ad-ba5e-f3afd02b019e	2026-05-08 03:24:27.801+00	Timeout	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
9b6ee41b-8cf2-47a7-87d6-8feec3809180	2026-05-08 03:28:40.932+00	Auth Error	Connection Refused	/api/auth/refresh	Android App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
d8ee4ffa-0228-4493-a8b6-bb0f426f1185	2026-05-08 03:59:56.601+00	Validation Error	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-05-12 05:00:00+00
2132fbfc-4fe5-4fb1-adf4-455de72bba56	2026-05-08 05:18:16.786+00	Network Error	Connection Refused	/api/auth/refresh	Android App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
6c6fea00-de50-4522-859e-2a1bbba7ffcb	2026-05-08 05:21:48.093+00	Network Error	Invalid Response Format	/api/lab-results	Android App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
f421169f-373b-4f24-85e1-dffb0903b3e1	2026-05-08 05:44:20.917+00	Timeout	Null Reference Exception - Medications	/api/auth/login	iOS App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
09be2162-612d-41d6-a2ad-b0a347984549	2026-05-08 05:59:16.196+00	Validation Error	503 Service Unavailable	/api/auth/refresh	Android App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
16125518-c87c-48a7-84c4-251310b066bc	2026-05-08 06:05:52.582+00	App Error	Request Timeout	/api/lab-results	iOS App	Madinah (Western / North-West)	3	\N	2026-05-12 05:00:00+00
c15348bf-7a73-459a-a31e-9f4bef615d4e	2026-05-08 06:11:11.921+00	App Error	Connection Refused	/api/prescriptions	Android App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
5e7e15f8-bd33-4f9d-b986-ce5c72fa929d	2026-05-08 06:29:10.743+00	Timeout	Request Timeout	/api/notifications	Android App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
aea5d947-0661-4783-add7-c15a2c0ba284	2026-05-08 06:44:04.583+00	API Failure	503 Service Unavailable	/api/notifications	iOS App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
e5a6e034-8b1e-4aac-9168-e933902c2fcf	2026-05-08 07:06:07.383+00	Auth Error	Network Error	/api/patients	iOS App	Madinah (Western / North-West)	5	\N	2026-05-12 05:00:00+00
df9782c4-c060-41cd-b188-3535246f1322	2026-05-08 07:42:37.349+00	Timeout	Request Timeout	/api/notifications	iOS App	Madinah (Western / North-West)	1	\N	2026-05-12 05:00:00+00
e9c24590-6469-4752-b28b-195fd15d372a	2026-05-08 07:50:26.091+00	App Error	400 Bad Request	/api/prescriptions	iOS App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
c46e9e84-8fbd-4055-9253-862b086b7326	2026-05-08 09:01:40.196+00	Network Error	Network Error	/api/medications	iOS App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
dd367907-d737-4861-babf-5a7dd29aee8e	2026-05-08 09:34:47.265+00	Validation Error	Null Reference Exception - Medications	/api/notifications	iOS App	Riyadh (Central)	4	\N	2026-05-12 05:00:00+00
7425a850-a911-4275-a9c7-e4d8eb14a0c0	2026-05-08 09:42:12.847+00	App Error	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Riyadh (Central)	4	\N	2026-05-12 05:00:00+00
dfdf280f-3580-4c0f-bd41-f0baa1ea87f8	2026-05-08 10:38:11.907+00	Validation Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-05-12 05:00:00+00
ef0ac316-7f15-411a-b41b-9287b5a21fd7	2026-05-08 10:50:11.648+00	Timeout	503 Service Unavailable	/api/auth/refresh	iOS App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
41402e18-e589-485b-a7de-cd2f59e13755	2026-05-08 11:08:04.868+00	API Failure	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Jeddah (Western)	13	\N	2026-05-12 05:00:00+00
a333e5fe-d520-4ce2-9b1f-7c8e10039187	2026-05-08 11:08:13.787+00	Network Error	500 Internal Server Error	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-05-12 05:00:00+00
aaa02235-1a6e-48d2-bd04-2ccd5e8bb48d	2026-05-08 11:10:38.853+00	Validation Error	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Madinah (Western / North-West)	10	\N	2026-05-12 05:00:00+00
87b599ae-c999-4828-9435-472e67a7aaac	2026-05-08 11:48:14.062+00	API Failure	503 Service Unavailable	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-05-12 05:00:00+00
32b4cadc-edf3-42c4-b485-098c6c15617f	2026-05-08 12:12:41.986+00	API Failure	Request Timeout	/api/appointments	Android App	Madinah (Western / North-West)	7	\N	2026-05-12 05:00:00+00
8202228c-edb6-499d-9dda-c4609d264a7b	2026-05-08 12:20:16.305+00	App Error	503 Service Unavailable	/api/patients	Android App	Madinah (Western / North-West)	19	\N	2026-05-12 05:00:00+00
1cdfe02f-b217-4f35-ad74-9e48cd6ff668	2026-05-08 12:26:50.042+00	Network Error	Request Timeout	/api/auth/refresh	iOS App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
b4cc5bdb-e0d4-432d-ac94-fa6651d41008	2026-05-08 12:50:46.379+00	Timeout	Request Timeout	/api/appointments	iOS App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
39c21797-f66b-480a-88bc-94a819a54750	2026-05-08 12:52:22.151+00	API Failure	400 Bad Request	/api/appointments	iOS App	Madinah (Western / North-West)	5	\N	2026-05-12 05:00:00+00
04cda0db-8f9d-4933-872b-bb09af070bf1	2026-05-08 13:14:03.033+00	Validation Error	Connection Refused	/api/notifications	iOS App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
3d14256a-28c8-451c-bb77-e6d8a4b1abc6	2026-05-08 13:31:00.664+00	Timeout	500 Internal Server Error	/api/prescriptions	iOS App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
530002c3-796e-422f-9afe-182d008c8947	2026-05-08 13:33:21.279+00	App Error	Network Error	/api/prescriptions	Android App	Madinah (Western / North-West)	19	\N	2026-05-12 05:00:00+00
eb916e09-7a4a-40e3-8da4-d495b7c31795	2026-05-08 13:41:54.525+00	App Error	Request Timeout	/api/medications	iOS App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
c00abd13-eb2d-4b98-a927-1f0d9a51d9de	2026-05-08 13:55:11.103+00	API Failure	Request Timeout	/api/auth/refresh	iOS App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
79a9e8ea-5e41-400f-9430-73f6d66a6405	2026-05-08 14:00:52.637+00	Validation Error	Invalid Token - /api/auth/refresh	/api/patients	Android App	Riyadh (Central)	6	\N	2026-05-12 05:00:00+00
74b6bf0f-f646-418c-aab4-8f74dcd06425	2026-05-08 14:09:42.651+00	API Failure	Request Timeout	/api/patients	Android App	Madinah (Western / North-West)	5	\N	2026-05-12 05:00:00+00
9277d06b-212f-4036-97c2-d41cb90131e2	2026-05-08 14:22:47.98+00	Auth Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-05-12 05:00:00+00
76edb77f-dd0f-477a-872b-08cb0e4f0424	2026-05-08 14:24:54.13+00	API Failure	Request Timeout	/api/lab-results	iOS App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
a9557093-f3c6-4d23-90b5-cc26ed3dff64	2026-05-08 14:34:49.288+00	Network Error	Connection Refused	/api/auth/login	Android App	Riyadh (Central)	13	\N	2026-05-12 05:00:00+00
4ffa1421-e3a4-4d17-99ba-9b97c9e250f3	2026-05-08 14:47:33.813+00	Validation Error	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Madinah (Western / North-West)	1	\N	2026-05-12 05:00:00+00
5b582760-eb23-4634-9971-e570d2a59494	2026-05-08 14:50:09.966+00	Network Error	Invalid Response Format	/api/notifications	Android App	Jeddah (Western)	6	\N	2026-05-12 05:00:00+00
d48f6fc3-3aea-4d1c-b470-5665cc052d10	2026-05-08 15:17:02.431+00	Timeout	Connection Refused	/api/prescriptions	Android App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
004dd0ac-8cfc-4d1e-b1a5-6990e63f2b89	2026-05-08 15:35:33.083+00	Validation Error	Invalid Response Format	/api/appointments	Android App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
85784a0f-5d08-4614-98cb-50b55904e24e	2026-05-08 15:39:30.606+00	Auth Error	500 Internal Server Error	/api/auth/refresh	Android App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
7d1c77a3-49de-45f2-a267-68b3631a6aff	2026-05-08 15:41:49.046+00	Validation Error	Request Timeout	/api/auth/refresh	iOS App	Madinah (Western / North-West)	1	\N	2026-05-12 05:00:00+00
82a94183-50d3-4c03-ae5c-4cea1861d9e5	2026-05-08 15:43:39.59+00	Network Error	Null Reference Exception - Medications	/api/medications	Android App	Riyadh (Central)	4	\N	2026-05-12 05:00:00+00
45df4718-3a61-4644-ad62-7e10331c31d7	2026-05-08 16:27:40.229+00	API Failure	Network Error	/api/notifications	Android App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
26746d25-13a9-4962-ab31-d37f1a9287a3	2026-05-08 16:35:33.731+00	Validation Error	Null Reference Exception - Medications	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
0e221ebd-da50-41be-a99a-6c36e75afc2e	2026-05-08 16:49:32.645+00	Validation Error	Network Error	/api/auth/login	iOS App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
74513084-3faf-4ace-b115-b214b1e67007	2026-05-08 16:51:13.688+00	Timeout	400 Bad Request	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-05-12 05:00:00+00
04dfdbb2-104f-43ce-8220-720b7e0c5f20	2026-05-08 16:51:52.317+00	App Error	Request Timeout	/api/notifications	Android App	Jeddah (Western)	20	\N	2026-05-12 05:00:00+00
0afce120-831a-4927-a793-7650ea5dae41	2026-05-08 16:59:10.323+00	App Error	Invalid Response Format	/api/auth/refresh	Android App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
225f06ed-ff42-48a4-b4da-ddf17bc7774b	2026-05-08 17:06:03.454+00	Network Error	Null Reference Exception - Medications	/api/notifications	Android App	Riyadh (Central)	16	\N	2026-05-12 05:00:00+00
35d8ef5e-b065-46b4-ba16-d94e0d34e946	2026-05-08 17:12:12.197+00	Auth Error	Request Timeout	/api/auth/login	iOS App	Jeddah (Western)	14	\N	2026-05-12 05:00:00+00
055a2066-2b73-46d3-be18-890dd3681766	2026-05-08 17:24:51.131+00	Validation Error	Invalid Response Format	/api/lab-results	Android App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
66c3d09e-00af-4f2e-b032-44debb0661c1	2026-05-08 17:28:03.431+00	Network Error	Network Error	/api/auth/refresh	iOS App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
8b91b99e-41e0-4b7b-a049-3ad65c5645e4	2026-05-08 18:09:54.487+00	Network Error	503 Service Unavailable	/api/lab-results	Android App	Jeddah (Western)	13	\N	2026-05-12 05:00:00+00
a6593c9e-c9d6-4461-8819-ee22211907cf	2026-05-08 18:22:20.984+00	Auth Error	Connection Refused	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-05-12 05:00:00+00
385668db-b3ff-4e08-aab3-fda641c5ea44	2026-05-08 18:31:07.832+00	App Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
6833e1f4-0785-4e25-ac06-dfbbaab42b24	2026-05-08 18:43:56.807+00	App Error	Request Timeout	/api/notifications	Android App	Madinah (Western / North-West)	10	\N	2026-05-12 05:00:00+00
62f945cd-5f61-493c-a74e-af6c5f647b75	2026-05-08 19:20:12.689+00	Validation Error	503 Service Unavailable	/api/notifications	Android App	Jeddah (Western)	9	\N	2026-05-12 05:00:00+00
9fc32481-42d7-4b0a-9452-4f6cfdfbba5a	2026-05-08 19:43:20.804+00	Timeout	Network Error	/api/prescriptions	Android App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
9ea29ab3-f13e-41fc-a885-4fb568d773c6	2026-05-08 19:57:58.958+00	App Error	Connection Refused	/api/appointments	Android App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
3311d3cc-07a5-4e3b-9133-f01d645ffe4f	2026-05-08 20:50:46.581+00	Network Error	Connection Refused	/api/lab-results	Android App	Jeddah (Western)	13	\N	2026-05-12 05:00:00+00
910cd463-fa74-49e1-91c6-abdb9d6e433c	2026-05-08 20:53:59.183+00	API Failure	500 Internal Server Error	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
7f2576f1-f38e-42f8-a3f2-b5f912302653	2026-05-08 20:58:21.074+00	Validation Error	Request Timeout	/api/prescriptions	Android App	Jeddah (Western)	7	\N	2026-05-12 05:00:00+00
d99c427c-9c24-4be0-8f6e-963bfcfb6852	2026-05-08 21:05:34.568+00	Network Error	Connection Refused	/api/auth/refresh	Android App	Madinah (Western / North-West)	19	\N	2026-05-12 05:00:00+00
976eeb60-b140-49b1-a862-8f17f9a4ab77	2026-05-08 21:05:45.383+00	Timeout	Connection Refused	/api/auth/refresh	iOS App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
8b33c0f2-d62d-424a-8cd5-9a8e1a995bf6	2026-05-08 21:40:54.781+00	App Error	500 Internal Server Error	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-05-12 05:00:00+00
ece22081-3f7e-4887-9a02-de8b6eeacf96	2026-05-08 21:44:19.856+00	Validation Error	Null Reference Exception - Medications	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-05-12 05:00:00+00
ce9dd0f8-2a91-49f5-8884-1f35a6392196	2026-05-08 21:54:02.301+00	API Failure	400 Bad Request	/api/auth/login	Android App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
e59415fb-f1dc-4870-bc50-b375eda20f85	2026-05-08 21:54:30.612+00	Network Error	503 Service Unavailable	/api/prescriptions	iOS App	Madinah (Western / North-West)	12	\N	2026-05-12 05:00:00+00
3b1ea363-ca45-415e-a189-313957aa44da	2026-05-08 21:56:20.644+00	Auth Error	Connection Refused	/api/patients	iOS App	Riyadh (Central)	16	\N	2026-05-12 05:00:00+00
823a930f-4e65-4939-ab15-9cbd6fc93486	2026-05-08 22:12:08.13+00	Auth Error	400 Bad Request	/api/notifications	Android App	Madinah (Western / North-West)	5	\N	2026-05-12 05:00:00+00
28156403-8108-40cd-9389-10c9e166e31d	2026-05-08 23:44:19.012+00	App Error	Invalid Response Format	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-05-12 05:00:00+00
34a508dc-fc5d-4d6b-a0fe-f3eaef7ac45c	2026-05-09 00:01:55.132+00	App Error	400 Bad Request	/api/patients	iOS App	Jeddah (Western)	7	\N	2026-05-12 05:00:00+00
94df2ff6-954d-4796-8e87-f0872fdb41ce	2026-05-09 00:19:03.073+00	Auth Error	503 Service Unavailable	/api/medications	Android App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
d34d9d53-009c-4107-919b-ad3b3671cc75	2026-05-09 00:31:12.547+00	Validation Error	400 Bad Request	/api/lab-results	iOS App	Riyadh (Central)	9	\N	2026-05-12 05:00:00+00
6f82edb9-391f-4f08-b312-91cb81e7c338	2026-05-09 00:43:50.891+00	Timeout	Network Error	/api/prescriptions	Android App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
7b9f4512-0dc8-4907-bc31-0d692e5177eb	2026-05-09 01:11:42.456+00	Network Error	400 Bad Request	/api/medications	Android App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
99cfbc53-8088-4ac1-a4eb-da0e42dddeab	2026-05-09 01:26:06.886+00	API Failure	500 Internal Server Error	/api/medications	iOS App	Jeddah (Western)	8	\N	2026-05-12 05:00:00+00
aeb67359-a5b0-40ce-849e-4d9fc9f7b11e	2026-05-09 01:35:19.451+00	Auth Error	Connection Refused	/api/medications	iOS App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
b76fa7be-3e60-4849-a3ce-653619e83193	2026-05-09 01:45:00.28+00	Validation Error	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
8a270079-40de-42be-a8df-92bf1774234c	2026-05-09 01:54:30.107+00	API Failure	503 Service Unavailable	/api/patients	iOS App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
2965c3dd-f3ab-4aa5-8243-1d2e723bc9c9	2026-05-09 02:14:20.963+00	App Error	400 Bad Request	/api/auth/login	iOS App	Madinah (Western / North-West)	5	\N	2026-05-12 05:00:00+00
b2f70cbd-13e8-4d1f-b361-70da0cd94cf3	2026-05-09 02:24:38.863+00	Auth Error	Invalid Response Format	/api/appointments	iOS App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
6753fe32-d8c4-443d-b4ab-4382b51360f7	2026-05-09 02:28:03.032+00	Validation Error	Request Timeout	/api/appointments	iOS App	Madinah (Western / North-West)	3	\N	2026-05-12 05:00:00+00
069d111d-f463-4edc-b40d-b1d2ddad7298	2026-05-09 02:50:21.439+00	Validation Error	400 Bad Request	/api/medications	Android App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
042cf1ce-a384-435c-b52e-03e7d1a3e7a0	2026-05-09 02:54:16.196+00	App Error	400 Bad Request	/api/notifications	Android App	Jeddah (Western)	8	\N	2026-05-12 05:00:00+00
de6c92db-3355-40ad-927d-d3dd11b9dc8a	2026-05-09 02:59:45.696+00	Validation Error	Invalid Response Format	/api/medications	iOS App	Madinah (Western / North-West)	6	\N	2026-05-12 05:00:00+00
510907e7-ffa5-42e9-842d-c613b4799942	2026-05-09 03:10:05.168+00	Auth Error	Network Error	/api/auth/login	iOS App	Riyadh (Central)	16	\N	2026-05-12 05:00:00+00
730f0fc0-4431-42fe-8632-94131a828eda	2026-05-09 03:26:05.971+00	API Failure	Invalid Response Format	/api/prescriptions	iOS App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
9a4df14d-91a5-49db-aedd-b99044e0c41a	2026-05-09 03:28:31.409+00	Timeout	503 Service Unavailable	/api/notifications	iOS App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
d3883c2f-ff3c-45f6-a55c-7e7129fc3882	2026-05-09 04:23:02.477+00	App Error	500 Internal Server Error	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-05-12 05:00:00+00
6ed1cc1d-10c4-4482-a720-3b695a9ab810	2026-05-09 04:32:01.405+00	Timeout	Network Error	/api/prescriptions	Android App	Madinah (Western / North-West)	12	\N	2026-05-12 05:00:00+00
2c49e492-5b75-4137-bb79-fa71041c850e	2026-05-09 04:40:42.981+00	Auth Error	503 Service Unavailable	/api/notifications	iOS App	Riyadh (Central)	20	\N	2026-05-12 05:00:00+00
757d276d-5818-4c23-8758-737d2fcb0ad1	2026-05-09 04:41:05.204+00	Network Error	503 Service Unavailable	/api/prescriptions	iOS App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
a409a73c-c7eb-4316-88f4-7aa3feb8e3c5	2026-05-09 05:06:11.309+00	Validation Error	Network Error	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-05-12 05:00:00+00
16ffeeba-5cf3-476e-a099-d29038cc4fed	2026-05-09 05:16:01.563+00	Network Error	Connection Refused	/api/auth/login	Android App	Jeddah (Western)	17	\N	2026-05-12 05:00:00+00
bfea0488-e4fd-46e2-ba2f-a5c3f78d7727	2026-05-09 05:32:20.736+00	Timeout	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Madinah (Western / North-West)	1	\N	2026-05-12 05:00:00+00
779e73cb-09f0-425e-b564-da5d3f799b43	2026-05-09 06:09:47.861+00	Timeout	Connection Refused	/api/appointments	iOS App	Madinah (Western / North-West)	10	\N	2026-05-12 05:00:00+00
ab67dd62-0f5d-47f9-8899-add5aefb4971	2026-05-09 06:43:23.862+00	App Error	Null Reference Exception - Medications	/api/auth/login	Android App	Madinah (Western / North-West)	4	\N	2026-05-12 05:00:00+00
988a0bcd-1f59-4387-8adf-c7c59adae7a9	2026-05-09 06:54:12.288+00	Auth Error	400 Bad Request	/api/prescriptions	iOS App	Jeddah (Western)	17	\N	2026-05-12 05:00:00+00
56799814-063e-4c20-9646-3fa25aa49cd3	2026-05-09 06:58:34.625+00	Validation Error	400 Bad Request	/api/auth/login	iOS App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
45b4fd14-542b-4928-9175-21cbfad1161b	2026-05-09 07:52:11.419+00	API Failure	Connection Refused	/api/auth/refresh	iOS App	Riyadh (Central)	15	\N	2026-05-12 05:00:00+00
70f45d6b-df29-41e3-8f4a-cf5b04594eff	2026-05-09 07:58:21.583+00	API Failure	Network Error	/api/auth/login	iOS App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
63ef53f7-d45c-4779-9973-f36fb4bd402f	2026-05-09 08:11:10.083+00	App Error	503 Service Unavailable	/api/medications	Android App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
53eba544-7198-4ac7-b327-257ab3bbbaea	2026-05-09 08:19:12.958+00	Timeout	Network Error	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-05-12 05:00:00+00
1b547dc9-d379-4562-9c54-ae150b261c89	2026-05-09 08:22:21.23+00	API Failure	400 Bad Request	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-05-12 05:00:00+00
364de0d0-dc62-4883-9992-7c11624095c0	2026-05-09 08:31:04.2+00	Timeout	500 Internal Server Error	/api/auth/login	Android App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
875b3f82-9f04-4d69-a576-67ebdada6b94	2026-05-09 08:48:01.235+00	App Error	503 Service Unavailable	/api/patients	Android App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
f96f7611-394e-4ad1-8025-50d6d6629678	2026-05-09 09:06:14.044+00	Network Error	500 Internal Server Error	/api/medications	Android App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
5811692e-ce23-47ca-9edd-b677a85fa461	2026-05-09 09:25:19.53+00	Network Error	Connection Refused	/api/notifications	Android App	Jeddah (Western)	6	\N	2026-05-12 05:00:00+00
fc53fec8-9e69-49e9-8dd7-f0a6e871bbfd	2026-05-09 09:44:25.32+00	Validation Error	Invalid Response Format	/api/lab-results	iOS App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
b5a24bc9-60f2-4bea-b652-3e0054ff52c6	2026-05-09 10:00:18.932+00	Validation Error	Connection Refused	/api/auth/login	Android App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
3b02de1e-acb8-43ec-b076-8fc27380a9d4	2026-05-09 10:02:59.29+00	Timeout	500 Internal Server Error	/api/auth/refresh	iOS App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
1e2d7c14-089e-44ed-98ac-f6b360b5d8a9	2026-05-09 10:14:20.627+00	Timeout	400 Bad Request	/api/medications	iOS App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
320a0c2c-bbe6-4d52-96ff-48c005960ad0	2026-05-09 10:26:32.038+00	Network Error	Network Error	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-05-12 05:00:00+00
8e00be3a-ca17-4de5-a695-895c9e759782	2026-05-09 10:58:27.78+00	App Error	Invalid Response Format	/api/notifications	iOS App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
a4adbdd0-4a89-4e8f-b446-dcc0769296c4	2026-05-09 11:19:42.492+00	Validation Error	Request Timeout	/api/lab-results	iOS App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
4994fd2d-3da7-495e-a763-bb46ad79bdb1	2026-05-09 11:43:36.827+00	Network Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	iOS App	Riyadh (Central)	16	\N	2026-05-12 05:00:00+00
27ee114e-d48f-435f-b353-d4149f64f25b	2026-05-09 12:50:46.589+00	Network Error	Invalid Response Format	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
0614404f-058b-40bf-98e4-cca280cef348	2026-05-09 12:54:12.183+00	Auth Error	Invalid Token - /api/auth/refresh	/api/patients	Android App	Jeddah (Western)	9	\N	2026-05-12 05:00:00+00
eac75cb4-a06f-48ca-a50e-94ec2b3448a6	2026-05-09 13:01:03.614+00	Validation Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
c79167f2-a0a6-4e0b-8ff2-4f7168a781fe	2026-05-09 13:01:22.442+00	API Failure	Invalid Token - /api/auth/refresh	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-05-12 05:00:00+00
0176e104-6419-482a-8c47-b821d2da003b	2026-05-09 13:05:41.316+00	App Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
af2697c4-27ff-42d3-876f-446093af4d41	2026-05-09 13:38:58.472+00	Network Error	Invalid Response Format	/api/medications	Android App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
838b726b-f539-44fa-b6d8-5b99481c33b0	2026-05-09 14:46:50.601+00	App Error	Request Timeout	/api/patients	Android App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
d0523a92-7c9d-4753-998c-6f7bb53febd8	2026-05-09 16:56:18.961+00	Auth Error	500 Internal Server Error	/api/patients	Android App	Madinah (Western / North-West)	1	\N	2026-05-12 05:00:00+00
bfd51498-2b63-4a99-8cf4-653458199036	2026-05-09 17:09:37.41+00	Validation Error	503 Service Unavailable	/api/medications	iOS App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
d6515a73-1c8e-4230-a9ef-541685f1ccbd	2026-05-09 17:21:05.673+00	Validation Error	Connection Refused	/api/appointments	iOS App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
095af886-e4cb-402c-819a-bf3095705f2c	2026-05-09 18:23:14.066+00	Timeout	Null Reference Exception - Medications	/api/prescriptions	Android App	Jeddah (Western)	17	\N	2026-05-12 05:00:00+00
cac0be2c-be00-40c9-ac7d-e5d4431f536b	2026-05-09 18:33:27.449+00	Network Error	Request Timeout	/api/auth/login	iOS App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
2ccd50a4-102f-4144-9daf-8fe55aec5efd	2026-05-09 18:43:09.01+00	API Failure	400 Bad Request	/api/patients	Android App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
02f1cc2e-5e1a-4bc3-b8da-88e32c3a3ec6	2026-05-09 19:41:57.96+00	Validation Error	503 Service Unavailable	/api/patients	Android App	Madinah (Western / North-West)	4	\N	2026-05-12 05:00:00+00
cbb4267e-53b7-4cce-9cc8-9acf166218a2	2026-05-09 20:36:19.648+00	Auth Error	503 Service Unavailable	/api/notifications	Android App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
860eaaa2-4584-4e01-91a4-051c23e8b10d	2026-05-09 23:07:13.386+00	Network Error	Network Error	/api/auth/login	Android App	Riyadh (Central)	19	\N	2026-05-12 05:00:00+00
91517de1-6d93-4c31-a97b-6cabe47dece1	2026-05-09 23:10:15.308+00	Validation Error	Null Reference Exception - Medications	/api/patients	iOS App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
e7684e2c-2639-4188-9e4b-f9b094f4dbf6	2026-05-09 23:14:08.111+00	Validation Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Madinah (Western / North-West)	13	\N	2026-05-12 05:00:00+00
c8f818a9-4dc0-4f62-8e70-2735ff8bb0b4	2026-05-09 23:50:24.445+00	Validation Error	503 Service Unavailable	/api/lab-results	Android App	Jeddah (Western)	9	\N	2026-05-12 05:00:00+00
bcb70302-9ded-497b-b6bb-3c7a33504cfe	2026-05-10 00:03:19.091+00	Auth Error	500 Internal Server Error	/api/auth/login	Android App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
a4766fb5-eb66-4479-8928-3ee552b8078a	2026-05-10 00:15:00.789+00	Network Error	400 Bad Request	/api/prescriptions	iOS App	Madinah (Western / North-West)	14	\N	2026-05-12 05:00:00+00
e681fc0f-ac65-4b20-933d-e56db9caa020	2026-05-10 00:58:31.732+00	API Failure	500 Internal Server Error	/api/lab-results	iOS App	Riyadh (Central)	1	\N	2026-05-12 05:00:00+00
9884e281-0d4b-414c-b98c-78bcad821a2b	2026-05-10 01:03:21.026+00	App Error	Invalid Response Format	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-05-12 05:00:00+00
d634849b-9ca2-4193-995b-6dd83b19bf3f	2026-05-10 02:02:14.849+00	API Failure	Network Error	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-05-12 05:00:00+00
853e418e-da12-49aa-a980-ee2dc08b4fcc	2026-05-10 02:47:11.72+00	Timeout	500 Internal Server Error	/api/patients	iOS App	Riyadh (Central)	15	\N	2026-05-12 05:00:00+00
676cfdb3-13fa-4965-9b60-f064d5a3df85	2026-05-10 03:29:36.552+00	Network Error	500 Internal Server Error	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-05-12 05:00:00+00
283f314f-5c87-48cf-8254-d62fb1a3cbb0	2026-05-10 04:01:25.736+00	Auth Error	Request Timeout	/api/auth/login	iOS App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
45c05cfd-5180-482f-ad45-9a953102b495	2026-05-10 04:32:53.489+00	API Failure	Invalid Response Format	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-05-12 05:00:00+00
130ae773-7797-4639-afec-994fc328bdab	2026-05-10 04:49:25.489+00	Network Error	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-05-12 05:00:00+00
47483000-ca24-44c4-82fc-606417f1272f	2026-05-10 05:26:33.923+00	API Failure	Request Timeout	/api/auth/login	iOS App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
17d6a087-cc05-4393-8575-02d1546fb351	2026-05-10 05:53:53.883+00	API Failure	Invalid Response Format	/api/notifications	Android App	Jeddah (Western)	6	\N	2026-05-12 05:00:00+00
ee2e6f6f-5031-4357-ba29-2a73384d2e34	2026-05-10 06:47:57.206+00	Timeout	400 Bad Request	/api/medications	iOS App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
a0c8ea5b-e444-49be-8b9e-dca454521051	2026-05-10 07:13:03.006+00	Timeout	Request Timeout	/api/appointments	iOS App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
8832c14c-dc9a-4bb2-88fe-f77f9186d9af	2026-05-10 07:46:24.177+00	Network Error	400 Bad Request	/api/notifications	iOS App	Jeddah (Western)	7	\N	2026-05-12 05:00:00+00
900f0005-13df-4690-a6bb-941cdb49b288	2026-05-10 08:07:00.892+00	Timeout	Invalid Response Format	/api/notifications	Android App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
956eb761-d745-417c-bec3-b5c5142db2b5	2026-05-10 09:29:59.698+00	Auth Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Jeddah (Western)	13	\N	2026-05-12 05:00:00+00
45aa2f61-a749-48a8-bc6b-0afd321a907e	2026-05-10 09:35:08.393+00	API Failure	Network Error	/api/auth/login	Android App	Riyadh (Central)	4	\N	2026-05-12 05:00:00+00
5bf09000-c847-419f-90cf-ccb6a478c74b	2026-05-10 09:42:55.06+00	Auth Error	Connection Refused	/api/medications	iOS App	Riyadh (Central)	6	\N	2026-05-12 05:00:00+00
cbbb5589-17f2-48bc-8eab-816d173e50a2	2026-05-10 09:50:32.59+00	Validation Error	503 Service Unavailable	/api/auth/refresh	iOS App	Madinah (Western / North-West)	13	\N	2026-05-12 05:00:00+00
5ed32080-e104-4303-866e-6a77eb19867b	2026-05-10 09:53:13.437+00	Network Error	Network Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-05-12 05:00:00+00
3978560b-eca9-458b-bb79-4b8f2b868ea9	2026-05-10 10:00:39.954+00	App Error	Connection Refused	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-05-12 05:00:00+00
5846843d-4e49-419d-9e59-37d0d57183a5	2026-05-10 10:00:44.3+00	App Error	500 Internal Server Error	/api/lab-results	iOS App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
8dec3194-1c9d-4b6e-8e83-5db97717c914	2026-05-10 10:23:01.961+00	API Failure	Invalid Response Format	/api/medications	iOS App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
0456b764-2137-4d9e-8edc-8b75a04afacb	2026-05-10 10:58:03.308+00	App Error	Request Timeout	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
46c25786-f2d0-41f5-b3f6-46c75d2eec12	2026-05-10 11:06:20.663+00	Auth Error	503 Service Unavailable	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-05-12 05:00:00+00
bfdd941c-bde4-47ba-a2da-57c4eb8ca4a9	2026-05-10 11:08:04.524+00	Network Error	Invalid Token - /api/auth/refresh	/api/notifications	iOS App	Madinah (Western / North-West)	18	\N	2026-05-12 05:00:00+00
bd30cd61-f43e-4bbc-b609-e5689442435d	2026-05-10 11:22:49.694+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
d12ee3dd-eb09-4193-9df7-947397a49f77	2026-05-10 11:25:35.327+00	Auth Error	Connection Refused	/api/medications	iOS App	Jeddah (Western)	1	\N	2026-05-12 05:00:00+00
e2bb39ca-ba2b-4f87-bb02-87f9a885e560	2026-05-10 11:26:16.18+00	App Error	500 Internal Server Error	/api/auth/refresh	Android App	Jeddah (Western)	7	\N	2026-05-12 05:00:00+00
ae5be14b-5154-48e5-853f-71474c29f9ba	2026-05-10 11:36:04.775+00	Timeout	Invalid Response Format	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
ce67bb03-8b43-44e4-9360-69b39507926f	2026-05-10 11:54:33.827+00	Timeout	500 Internal Server Error	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
efb7f1a3-1a67-45de-8d53-f2483eae316b	2026-05-10 12:06:21.644+00	Network Error	Invalid Response Format	/api/patients	iOS App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
3e19565d-7742-4c6d-9902-67d0d867bba6	2026-05-10 12:09:20.756+00	Auth Error	Connection Refused	/api/auth/refresh	Android App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
0f32b918-d9b5-4b77-a145-1d79d09cdf39	2026-05-10 12:34:59.966+00	Validation Error	Connection Refused	/api/auth/refresh	iOS App	Madinah (Western / North-West)	1	\N	2026-05-12 05:00:00+00
b9bbc5ad-39b1-4498-8a43-b218aeadbb65	2026-05-10 12:35:40.15+00	App Error	Network Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-05-12 05:00:00+00
ad9c5de6-e525-41a5-bee0-4c436360a991	2026-05-10 12:42:12.225+00	Network Error	Network Error	/api/notifications	iOS App	Riyadh (Central)	7	\N	2026-05-12 05:00:00+00
dfb9c8cd-6909-4ff5-9019-62f3936705ed	2026-05-10 12:52:51.313+00	API Failure	Network Error	/api/prescriptions	Android App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
9f9763e3-9e4d-4556-8f81-303962f742a3	2026-05-10 13:08:17.451+00	API Failure	Null Reference Exception - Medications	/api/prescriptions	iOS App	Jeddah (Western)	1	\N	2026-05-12 05:00:00+00
b76d96d2-4870-44b7-b3f9-d2f5c31a51f6	2026-05-10 13:33:13.069+00	Auth Error	503 Service Unavailable	/api/patients	Android App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
12b3177e-d296-4da8-9952-d71e1c1e489f	2026-05-10 13:33:18.678+00	App Error	500 Internal Server Error	/api/medications	iOS App	Madinah (Western / North-West)	3	\N	2026-05-12 05:00:00+00
d6503499-20f4-4832-8df8-c7412c6135c8	2026-05-10 13:38:29.409+00	Validation Error	Invalid Response Format	/api/notifications	Android App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
a1941cff-16ad-45db-aa6f-76eb3255289e	2026-05-10 13:44:58.744+00	API Failure	Network Error	/api/lab-results	iOS App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
1cbbf5d3-70e5-4afd-9945-8b316ad78e69	2026-05-10 14:13:47.747+00	Validation Error	Invalid Token - /api/auth/refresh	/api/patients	Android App	Jeddah (Western)	13	\N	2026-05-12 05:00:00+00
64d67469-7d1d-48db-bd23-dc6bd5f3e323	2026-05-10 14:17:27.705+00	Network Error	Network Error	/api/patients	iOS App	Jeddah (Western)	10	\N	2026-05-12 05:00:00+00
7328e45b-5908-4ff0-af4c-ef98dbc564c3	2026-05-10 14:28:29.08+00	API Failure	Request Timeout	/api/auth/refresh	iOS App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
28171e71-5946-4f27-a9c1-b8262b6a7f7a	2026-05-10 14:33:15.726+00	API Failure	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Jeddah (Western)	8	\N	2026-05-12 05:00:00+00
46e756c4-33d9-402f-9a76-6a734d71d185	2026-05-10 14:56:07.985+00	Auth Error	Request Timeout	/api/patients	Android App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
0871f2da-42e6-42e0-b4bf-e5ab65853b4a	2026-05-10 15:06:47.426+00	Validation Error	Network Error	/api/prescriptions	iOS App	Madinah (Western / North-West)	12	\N	2026-05-12 05:00:00+00
6d316e01-4f6d-45dc-8599-490d1959f2fe	2026-05-10 15:35:55.872+00	API Failure	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Madinah (Western / North-West)	16	\N	2026-05-12 05:00:00+00
89300013-5413-48f3-a380-7c309f77ac2f	2026-05-10 16:38:49.833+00	Timeout	Connection Refused	/api/medications	iOS App	Madinah (Western / North-West)	7	\N	2026-05-12 05:00:00+00
9b1ec793-6bd2-48e4-a2cd-4482551dae92	2026-05-10 17:12:22.808+00	Network Error	Invalid Response Format	/api/medications	iOS App	Jeddah (Western)	20	\N	2026-05-12 05:00:00+00
24356a97-aa59-4671-bbc5-460508595d6b	2026-05-10 17:23:20.721+00	Network Error	500 Internal Server Error	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-05-12 05:00:00+00
98acc828-c0fc-4c43-8b15-b63ab4ffced2	2026-05-10 17:50:25.332+00	Validation Error	400 Bad Request	/api/lab-results	Android App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
217768cd-3c98-4791-b998-11884454f3e0	2026-05-10 18:14:19.058+00	Auth Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Jeddah (Western)	13	\N	2026-05-12 05:00:00+00
17ebb63c-39bd-4832-83cc-466ec4588f1f	2026-05-10 18:30:48.702+00	Validation Error	Request Timeout	/api/prescriptions	iOS App	Riyadh (Central)	11	\N	2026-05-12 05:00:00+00
38e20158-782a-4690-9921-eb6471686585	2026-05-10 19:05:47.144+00	Timeout	Connection Refused	/api/auth/login	iOS App	Madinah (Western / North-West)	8	\N	2026-05-12 05:00:00+00
68dee8f0-14a2-46b0-85c0-777d13202099	2026-05-10 20:11:15.358+00	Validation Error	Connection Refused	/api/prescriptions	Android App	Riyadh (Central)	4	\N	2026-05-12 05:00:00+00
de120e4c-d643-455e-9565-0addee102bc9	2026-05-10 20:15:05.159+00	Validation Error	Network Error	/api/medications	Android App	Jeddah (Western)	12	\N	2026-05-12 05:00:00+00
f3bf76d9-8634-499d-a427-557a6f81eec9	2026-05-10 20:17:32.444+00	API Failure	Network Error	/api/auth/refresh	Android App	Riyadh (Central)	14	\N	2026-05-12 05:00:00+00
1142e7c9-4310-447c-bb15-558cfc44c2f3	2026-05-10 20:19:21.9+00	App Error	Request Timeout	/api/auth/refresh	Android App	Madinah (Western / North-West)	10	\N	2026-05-12 05:00:00+00
5a5885a0-f814-46fc-9a2f-34993ee8f777	2026-05-10 20:29:48.785+00	Validation Error	500 Internal Server Error	/api/appointments	Android App	Jeddah (Western)	20	\N	2026-05-12 05:00:00+00
4c63e4e0-5bf0-4fce-b18c-bcfdc878d12e	2026-05-10 21:23:48.28+00	Timeout	Connection Refused	/api/prescriptions	iOS App	Madinah (Western / North-West)	3	\N	2026-05-12 05:00:00+00
d2b05fe6-3853-4a44-b6b2-7184433362be	2026-05-10 21:25:23.654+00	Timeout	Network Error	/api/lab-results	Android App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
ea0a74b5-a3d0-4a38-a6bc-e10b6d694528	2026-05-10 21:51:18.389+00	API Failure	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
d1a0cee3-1041-4fdc-8ecd-8bd9593a4d27	2026-05-10 23:00:31.124+00	API Failure	Null Reference Exception - Medications	/api/medications	iOS App	Jeddah (Western)	9	\N	2026-05-12 05:00:00+00
358b1da7-77e7-4a94-8388-e99f3f4eacf1	2026-05-10 23:04:50.127+00	App Error	Network Error	/api/notifications	iOS App	Jeddah (Western)	1	\N	2026-05-12 05:00:00+00
c955c019-6a62-4739-9a1e-6298b2e0688a	2026-05-10 23:26:33.813+00	App Error	Connection Refused	/api/prescriptions	Android App	Jeddah (Western)	10	\N	2026-05-12 05:00:00+00
47c8d5eb-7039-4163-adca-a03293c168c1	2026-05-10 23:29:49.364+00	API Failure	Connection Refused	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-05-12 05:00:00+00
cce9be2a-716b-4c24-bf1f-92f494865e05	2026-05-10 23:36:24.918+00	Network Error	Connection Refused	/api/notifications	Android App	Madinah (Western / North-West)	12	\N	2026-05-12 05:00:00+00
6b8dfd26-2d08-4d02-b4f6-e02713af246b	2026-05-10 23:59:42.98+00	Network Error	503 Service Unavailable	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-05-12 05:00:00+00
086c66c1-1575-4802-96f6-4cdf586a0db5	2026-05-11 00:00:16.7+00	App Error	400 Bad Request	/api/auth/login	Android App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
c40538c0-298c-4f85-9f03-f8031c94a532	2026-05-11 00:28:47.04+00	Timeout	500 Internal Server Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-05-12 05:00:00+00
a1a0e5f9-c05e-4fc4-b345-9a776e8ab12a	2026-05-11 01:50:12.682+00	Timeout	Request Timeout	/api/auth/refresh	iOS App	Jeddah (Western)	16	\N	2026-05-12 05:00:00+00
0ca4ad38-1e6a-4dd4-b414-0bd7f872da12	2026-05-11 01:53:31.143+00	Auth Error	400 Bad Request	/api/appointments	Android App	Madinah (Western / North-West)	4	\N	2026-05-12 05:00:00+00
15f8598b-54b5-4f76-b42c-2a2ba86ee828	2026-05-11 02:37:02.041+00	Network Error	503 Service Unavailable	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
6ed2b9b8-6a4b-4ed1-8e9c-79f8f66fd2ef	2026-05-11 02:54:06.291+00	Network Error	Connection Refused	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-05-12 05:00:00+00
679aa35b-a482-4097-896b-795e1159c03a	2026-05-11 02:55:27.932+00	Validation Error	503 Service Unavailable	/api/prescriptions	Android App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
5116c764-cb40-4ab4-9d8d-2decca1837dc	2026-05-11 02:58:47.428+00	App Error	Network Error	/api/notifications	Android App	Jeddah (Western)	4	\N	2026-05-12 05:00:00+00
4121b1d2-f94d-4696-be72-5cc10d98531a	2026-05-11 03:38:41.547+00	Network Error	503 Service Unavailable	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
1d3512d4-ea87-423a-bb31-6ef3990ce424	2026-05-11 04:19:44.312+00	Validation Error	Invalid Response Format	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-05-12 05:00:00+00
7de1c7c6-380f-41df-852d-6b35fe0467c8	2026-05-11 04:37:57.037+00	Timeout	Connection Refused	/api/auth/refresh	iOS App	Madinah (Western / North-West)	20	\N	2026-05-12 05:00:00+00
ad44aa0b-3b40-4124-b636-152ee010b591	2026-05-11 05:01:12.632+00	Timeout	Null Reference Exception - Medications	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
9dcf1eb7-987a-4317-8853-5cad272f8c9a	2026-05-11 05:02:30.307+00	Network Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Madinah (Western / North-West)	19	\N	2026-05-12 05:00:00+00
6e4e258b-10e4-42a4-9b15-037f961f55b1	2026-05-11 05:15:15.692+00	API Failure	Connection Refused	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-05-12 05:00:00+00
d57e8c02-b45e-403d-86f2-16dd067ead80	2026-05-11 05:35:41.717+00	Timeout	400 Bad Request	/api/medications	Android App	Riyadh (Central)	17	\N	2026-05-12 05:00:00+00
5b3d69ad-c92c-4c54-9f38-05e6487d6c70	2026-05-11 05:46:34.565+00	Network Error	Connection Refused	/api/medications	iOS App	Madinah (Western / North-West)	10	\N	2026-05-12 05:00:00+00
1b969ad8-c967-456c-ba1b-2be25791a1b1	2026-05-11 05:48:10.372+00	Auth Error	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-05-12 05:00:00+00
6230a9e2-cba1-4b0a-91b7-a70598566779	2026-05-11 06:01:13.647+00	Validation Error	Request Timeout	/api/notifications	iOS App	Riyadh (Central)	4	\N	2026-05-12 05:00:00+00
36722773-a11c-4131-9ce6-e3d9594ea57e	2026-05-11 06:12:01.93+00	App Error	Invalid Response Format	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-05-12 05:00:00+00
d3a2d622-9975-41ef-a0f9-9795f2f6f9d1	2026-05-11 06:16:50.713+00	Timeout	Null Reference Exception - Medications	/api/prescriptions	iOS App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
4a80b7a5-ee50-46a0-a875-b30c5fd41a93	2026-05-11 06:24:27.567+00	API Failure	503 Service Unavailable	/api/prescriptions	iOS App	Jeddah (Western)	16	\N	2026-05-12 05:00:00+00
10e5f271-33fe-4cf4-8fa7-4825b9510ac6	2026-05-11 06:32:45.046+00	App Error	503 Service Unavailable	/api/medications	Android App	Jeddah (Western)	18	\N	2026-05-12 05:00:00+00
d20f9d7d-c22a-4141-96bc-9609a5836ce4	2026-05-11 06:53:33.494+00	Auth Error	Network Error	/api/medications	iOS App	Jeddah (Western)	7	\N	2026-05-12 05:00:00+00
32a8143c-8c94-44f8-92a5-73e414f1a75d	2026-05-11 06:53:47.373+00	API Failure	Connection Refused	/api/auth/refresh	iOS App	Jeddah (Western)	15	\N	2026-05-12 05:00:00+00
94184c0c-97e5-4e49-a7f5-30056b9cafaf	2026-05-11 07:05:53.951+00	Validation Error	Null Reference Exception - Medications	/api/appointments	Android App	Jeddah (Western)	2	\N	2026-05-12 05:00:00+00
2170f17a-4fa5-4c2c-8875-dae1a3bf9a20	2026-05-11 07:09:40.602+00	API Failure	Invalid Response Format	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-05-12 05:00:00+00
abd5150e-19e3-4cb2-a866-9af96cb37a27	2026-05-11 08:08:34.796+00	Auth Error	Connection Refused	/api/medications	Android App	Riyadh (Central)	4	\N	2026-05-12 05:00:00+00
17ec0cd4-4a0b-4089-af55-ed347160e573	2026-05-11 08:53:19.817+00	API Failure	Null Reference Exception - Medications	/api/auth/refresh	Android App	Jeddah (Western)	17	\N	2026-05-12 05:00:00+00
037cd1d8-2a65-46ec-ab83-f7716e631f33	2026-05-11 08:57:08.006+00	App Error	Request Timeout	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
dae92fd9-d777-4b8a-9d4a-578e302c21c1	2026-05-11 09:07:40.759+00	Auth Error	Null Reference Exception - Medications	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-05-12 05:00:00+00
dadd7bf0-8f6d-44ae-9659-1a173797f057	2026-05-11 09:14:15.342+00	Auth Error	Invalid Response Format	/api/auth/login	iOS App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
8f41263c-8f0e-47fa-b118-2ab5e5dfb6b7	2026-05-11 09:21:50.859+00	Timeout	Null Reference Exception - Medications	/api/notifications	iOS App	Jeddah (Western)	16	\N	2026-05-12 05:00:00+00
5a201de2-3db3-4e90-b88e-7e3c8f37920d	2026-05-11 09:32:57.577+00	Validation Error	Null Reference Exception - Medications	/api/lab-results	Android App	Madinah (Western / North-West)	11	\N	2026-05-12 05:00:00+00
1c0d64bf-48a2-4a01-9030-7be52146f3d0	2026-05-11 09:43:54.992+00	Timeout	400 Bad Request	/api/auth/login	iOS App	Madinah (Western / North-West)	17	\N	2026-05-12 05:00:00+00
3ed07907-c57d-45f3-bf08-85f1d23a34e1	2026-05-11 09:48:08.174+00	Auth Error	Invalid Response Format	/api/notifications	iOS App	Riyadh (Central)	10	\N	2026-05-12 05:00:00+00
828682bb-b64d-4639-a634-6a1dc862ee60	2026-05-11 10:20:15.569+00	App Error	Null Reference Exception - Medications	/api/patients	iOS App	Riyadh (Central)	7	\N	2026-05-12 05:00:00+00
728204a8-fb91-4f09-971e-5b39ac22f421	2026-05-11 10:26:29.5+00	Auth Error	Connection Refused	/api/prescriptions	iOS App	Jeddah (Western)	13	\N	2026-05-12 05:00:00+00
10fecb1c-7532-4a16-a7c1-10affea4354e	2026-05-11 11:30:46.49+00	Network Error	Null Reference Exception - Medications	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-05-12 05:00:00+00
21a8aace-6916-4ca8-a00c-4b505941c8be	2026-05-11 11:41:06.503+00	Timeout	Invalid Response Format	/api/lab-results	Android App	Riyadh (Central)	16	\N	2026-05-12 05:00:00+00
545dbb41-1799-454e-b11d-7fec8cd000d5	2026-05-11 11:47:16.388+00	Network Error	500 Internal Server Error	/api/auth/login	Android App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
b6175407-f33e-4f45-bdaa-3713cf4abba0	2026-05-11 11:47:41.993+00	Timeout	400 Bad Request	/api/medications	iOS App	Riyadh (Central)	8	\N	2026-05-12 05:00:00+00
16b00641-663e-43da-a4f4-973381b7c300	2026-05-11 11:52:43.069+00	API Failure	400 Bad Request	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-05-12 05:00:00+00
b46f6705-4606-4d3a-ae63-201730ba929c	2026-05-11 13:33:54.298+00	Timeout	500 Internal Server Error	/api/medications	iOS App	Riyadh (Central)	12	\N	2026-05-12 05:00:00+00
2026c420-ecde-4ebc-97d7-16b4bda9b25e	2026-05-11 13:51:23.711+00	Auth Error	Null Reference Exception - Medications	/api/notifications	iOS App	Riyadh (Central)	2	\N	2026-05-12 05:00:00+00
13f8532c-576d-4a8d-a22a-06115980b654	2026-05-11 14:41:43.994+00	Network Error	Connection Refused	/api/patients	Android App	Jeddah (Western)	13	\N	2026-05-12 05:00:00+00
81304b88-5d1f-45c6-8219-e279de3d39b5	2026-05-11 14:41:54.73+00	Timeout	Connection Refused	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-05-12 05:00:00+00
93e471ef-52d0-4396-a505-2def39eed8cf	2026-05-11 14:45:03.701+00	Validation Error	Null Reference Exception - Medications	/api/auth/login	Android App	Riyadh (Central)	20	\N	2026-05-12 05:00:00+00
66f7be5e-e971-4fe0-9380-43a91f201230	2026-05-11 15:21:28.564+00	App Error	400 Bad Request	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-05-12 05:00:00+00
6c145bd6-6778-4951-b275-3528d979e9f7	2026-05-11 15:59:54.27+00	Validation Error	Connection Refused	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-05-12 05:00:00+00
e361e91e-d6c7-4f1a-ba57-6874bbf88c0a	2026-05-11 16:01:09.261+00	Auth Error	400 Bad Request	/api/lab-results	Android App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
1cebe3c6-7960-4b82-a847-83f99c685193	2026-05-11 16:01:45.507+00	Validation Error	Connection Refused	/api/notifications	Android App	Jeddah (Western)	5	\N	2026-05-12 05:00:00+00
5e77df95-9928-4b05-b526-20daf3b79b25	2026-05-11 16:06:01.221+00	App Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	iOS App	Jeddah (Western)	3	\N	2026-05-12 05:00:00+00
08b0b101-b40e-4634-a23a-e69977408543	2026-05-11 16:48:17.128+00	Network Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Jeddah (Western)	1	\N	2026-05-12 05:00:00+00
d168375f-36bd-42c7-9829-10e33c070b60	2026-05-11 16:57:35.104+00	Validation Error	Connection Refused	/api/prescriptions	Android App	Madinah (Western / North-West)	2	\N	2026-05-12 05:00:00+00
2e228647-882c-4bba-b92a-921c1084ef3f	2026-05-11 17:07:52.886+00	Network Error	Network Error	/api/patients	iOS App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
eadb9e21-8c58-4283-8bdb-23c5fa94907e	2026-05-11 17:16:28.393+00	Network Error	Invalid Response Format	/api/lab-results	iOS App	Riyadh (Central)	19	\N	2026-05-12 05:00:00+00
d09df515-878e-4c2c-872e-20f8dfa30f8e	2026-05-11 18:06:29.278+00	Timeout	Connection Refused	/api/appointments	iOS App	Madinah (Western / North-West)	19	\N	2026-05-12 05:00:00+00
e88024f4-94dc-48a5-a676-06c65cffc348	2026-05-11 18:10:48.043+00	App Error	Request Timeout	/api/lab-results	iOS App	Madinah (Western / North-West)	3	\N	2026-05-12 05:00:00+00
2ccdf23e-d84e-4d94-990c-d48483fe879e	2026-05-11 18:14:58.185+00	Timeout	Connection Refused	/api/medications	iOS App	Madinah (Western / North-West)	13	\N	2026-05-12 05:00:00+00
efa54b47-4d39-421d-b471-7e09bcbe7960	2026-05-11 18:32:14.351+00	Auth Error	Request Timeout	/api/medications	iOS App	Riyadh (Central)	5	\N	2026-05-12 05:00:00+00
05febfc3-e91d-45dd-8333-5f8058059d10	2026-05-11 19:06:28.081+00	Network Error	500 Internal Server Error	/api/auth/login	iOS App	Riyadh (Central)	3	\N	2026-05-12 05:00:00+00
ef264764-1fe4-417a-ad74-527863ed8289	2026-05-11 19:16:20.997+00	Auth Error	500 Internal Server Error	/api/prescriptions	Android App	Madinah (Western / North-West)	15	\N	2026-05-12 05:00:00+00
c8c54314-7331-463b-98b2-71a3436fb93a	2026-05-11 19:49:27.837+00	Timeout	500 Internal Server Error	/api/patients	iOS App	Riyadh (Central)	18	\N	2026-05-12 05:00:00+00
3f0a2f9a-5289-41c6-86a3-8ddb9b4d4b05	2026-05-11 19:58:41.919+00	Network Error	Connection Refused	/api/lab-results	iOS App	Jeddah (Western)	11	\N	2026-05-12 05:00:00+00
03695efd-4bcf-412b-ba00-6b2deb61d04d	2026-03-31 20:02:20.343+00	API Failure	Invalid Response Format	/api/patients	Android App	Madinah (Western / North-West)	8	\N	2026-04-16 05:00:00+00
7ccd57cd-3f88-4032-8ce4-099694d8a9ef	2026-03-31 20:31:08.072+00	Validation Error	Network Error	/api/prescriptions	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
72091207-5ac9-4ece-9240-80abaa964e41	2026-03-31 20:49:17.963+00	API Failure	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Jeddah (Western)	2	\N	2026-04-16 05:00:00+00
2a2295ab-f51b-43b8-afd6-531b1f0dae8b	2026-03-31 20:50:27.21+00	App Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
3fcfddba-bb49-4b31-894b-9e31ab05f8ea	2026-03-31 22:06:42.931+00	App Error	500 Internal Server Error	/api/appointments	iOS App	Jeddah (Western)	14	\N	2026-04-16 05:00:00+00
86330a41-adc9-4ad6-9b5a-ec3f442a431d	2026-03-31 22:12:32.748+00	Validation Error	Network Error	/api/patients	Android App	Jeddah (Western)	12	\N	2026-04-16 05:00:00+00
7dda2538-89c6-4214-8f0f-78fae66bee67	2026-03-31 22:20:26.115+00	Timeout	Invalid Response Format	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-16 05:00:00+00
3ab4b6f1-ee35-4d5d-8af9-ef2c9188490c	2026-03-31 22:24:17.763+00	Validation Error	Request Timeout	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
8babc333-1ffa-4680-b842-f6de686a23e8	2026-03-31 22:32:36.246+00	Network Error	Null Reference Exception - Medications	/api/prescriptions	iOS App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
693b777e-55b7-40bb-a1da-6878283ab347	2026-03-31 22:56:01.17+00	API Failure	400 Bad Request	/api/auth/refresh	iOS App	Jeddah (Western)	18	\N	2026-04-16 05:00:00+00
3e5bf6eb-deaf-474c-821a-ddbee98c530d	2026-03-31 22:58:48.588+00	Auth Error	Null Reference Exception - Medications	/api/patients	Android App	Jeddah (Western)	10	\N	2026-04-16 05:00:00+00
761b6070-b164-4359-afe5-1f8bebebe419	2026-03-31 23:09:30.82+00	Validation Error	400 Bad Request	/api/patients	Android App	Riyadh (Central)	6	\N	2026-04-16 05:00:00+00
c74039f3-dd6c-4bfe-9936-ef105978a108	2026-03-31 23:52:10.674+00	Validation Error	400 Bad Request	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-16 05:00:00+00
a114706c-88c8-4edf-bab5-665743eaae78	2026-04-01 00:11:59.869+00	API Failure	Request Timeout	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
6c24eb6d-c438-4bd1-9f06-663f3ecaec1b	2026-04-01 00:59:34.426+00	Network Error	400 Bad Request	/api/patients	Android App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
e3e48e94-f7ce-4932-8fb6-765803827c06	2026-04-01 01:04:11.444+00	Timeout	500 Internal Server Error	/api/appointments	Android App	Madinah (Western / North-West)	10	\N	2026-04-16 05:00:00+00
60430e99-3f38-40b8-872d-8f5ed16deced	2026-04-01 01:14:49.104+00	Validation Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Madinah (Western / North-West)	17	\N	2026-04-16 05:00:00+00
b98b8863-6011-42af-86e3-1f8c9a34e8a2	2026-04-01 01:29:32.404+00	Validation Error	503 Service Unavailable	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-16 05:00:00+00
68c4c2f2-daad-4e59-8509-430914565eb4	2026-04-01 01:30:26.549+00	Network Error	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Madinah (Western / North-West)	20	\N	2026-04-16 05:00:00+00
687b612e-392e-4e2d-ad26-d6627e853954	2026-04-01 01:40:35.561+00	App Error	Connection Refused	/api/appointments	iOS App	Riyadh (Central)	17	\N	2026-04-16 05:00:00+00
68756df7-ea20-41fc-8492-f30b4bf76778	2026-04-01 01:52:41.268+00	Network Error	Connection Refused	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
28eaa5c3-1153-49ad-9a3a-625f98438bc6	2026-04-01 01:55:37.683+00	Timeout	Connection Refused	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-16 05:00:00+00
bf4d44ac-47c9-4285-9aa9-8c9b8920fc04	2026-04-01 02:11:22.13+00	Network Error	Connection Refused	/api/patients	iOS App	Jeddah (Western)	12	\N	2026-04-16 05:00:00+00
66358237-dbcc-4499-a948-6a349533e8ba	2026-04-01 02:24:57.154+00	Timeout	500 Internal Server Error	/api/appointments	Android App	Madinah (Western / North-West)	9	\N	2026-04-16 05:00:00+00
563178d4-0c55-4b40-ac81-1d601171b960	2026-04-01 02:36:36.276+00	Timeout	400 Bad Request	/api/auth/refresh	Android App	Madinah (Western / North-West)	18	\N	2026-04-16 05:00:00+00
5081b14b-3bb5-4c95-a147-b579a82bfbf7	2026-04-01 02:44:54.161+00	Auth Error	Request Timeout	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
55fa481e-e336-4da8-9574-34f4861709f6	2026-04-01 03:03:01.709+00	App Error	Invalid Token - /api/auth/refresh	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
33de5d91-8489-4eeb-89e1-caee78ccae45	2026-04-01 03:07:36.365+00	Auth Error	Invalid Response Format	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
e28a2ae3-caad-47e9-b7f9-85f8d4618215	2026-04-01 03:28:18.236+00	Validation Error	Request Timeout	/api/patients	Android App	Riyadh (Central)	16	\N	2026-04-16 05:00:00+00
adaef571-40d8-473d-a6dc-f5a01cb9cb33	2026-04-01 03:29:43.296+00	API Failure	Null Reference Exception - Medications	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-16 05:00:00+00
2dc1dcd7-60de-4980-b7d6-bd75cf419e68	2026-04-01 03:56:40.786+00	Auth Error	Connection Refused	/api/medications	Android App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
fedace75-3009-403f-8b07-2bc026224cee	2026-04-01 04:01:36.104+00	Timeout	Request Timeout	/api/medications	Android App	Madinah (Western / North-West)	16	\N	2026-04-16 05:00:00+00
219f1a87-bc36-4686-98f2-6342c67d5345	2026-04-01 04:21:29.35+00	Timeout	Connection Refused	/api/prescriptions	Android App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
29388af1-a389-4935-944a-987974e8865a	2026-04-01 04:54:14.501+00	Auth Error	503 Service Unavailable	/api/patients	iOS App	Riyadh (Central)	17	\N	2026-04-16 05:00:00+00
3e362bff-9525-4f4f-9c1e-d7503a5a9e75	2026-04-01 05:07:06.037+00	Network Error	503 Service Unavailable	/api/medications	Android App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
bb96404a-1f31-43f2-ad99-9a56c4bb07c3	2026-04-01 05:12:55.904+00	Timeout	Request Timeout	/api/medications	iOS App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
2c14f24e-a3c2-4ddf-99f5-61e80f747635	2026-04-01 05:30:24.53+00	Auth Error	Connection Refused	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
607c2de2-14ee-43b0-a192-bcba66eb60e8	2026-04-01 06:08:13.723+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
863e5f1d-9a31-486c-b9a7-efacc0fc013f	2026-04-01 06:15:53.004+00	Timeout	400 Bad Request	/api/notifications	Android App	Madinah (Western / North-West)	17	\N	2026-04-16 05:00:00+00
ed2f28b1-a327-45b3-a8bd-529d8e8d6df5	2026-04-01 06:20:47.741+00	App Error	Connection Refused	/api/appointments	Android App	Madinah (Western / North-West)	17	\N	2026-04-16 05:00:00+00
f241ed25-3c08-4802-846a-96f31569ba41	2026-04-01 06:23:46.475+00	API Failure	Request Timeout	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
a95f30d8-b86c-4b82-af43-3583afe8d3f9	2026-04-01 06:27:39.785+00	Network Error	500 Internal Server Error	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-16 05:00:00+00
fc92d6ee-72ed-4a4a-b567-93d5373d3d1e	2026-04-01 07:13:53.573+00	Validation Error	Connection Refused	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-16 05:00:00+00
361e9076-75d4-4609-af00-c3690dd4d95e	2026-04-01 08:20:53.566+00	API Failure	Network Error	/api/lab-results	iOS App	Madinah (Western / North-West)	4	\N	2026-04-16 05:00:00+00
2ba77a44-934d-4d91-9b47-6ad2d3c1e144	2026-04-01 08:52:51.919+00	API Failure	Null Reference Exception - Medications	/api/prescriptions	iOS App	Madinah (Western / North-West)	17	\N	2026-04-16 05:00:00+00
a9d5e932-c711-4928-9493-7b3220be1edc	2026-04-01 09:41:53.152+00	Validation Error	Network Error	/api/notifications	Android App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
44b2c5ba-9523-43d2-8b1f-13618d7790b3	2026-04-01 09:52:02.891+00	App Error	Network Error	/api/medications	Android App	Riyadh (Central)	15	\N	2026-04-16 05:00:00+00
569f6693-4d6b-493b-8ca7-b27ee8699417	2026-04-01 10:08:46.801+00	Validation Error	500 Internal Server Error	/api/patients	iOS App	Jeddah (Western)	11	\N	2026-04-16 05:00:00+00
585910c8-37ae-41fa-a8bd-41cca41afc20	2026-04-01 10:20:58.106+00	API Failure	400 Bad Request	/api/appointments	iOS App	Riyadh (Central)	7	\N	2026-04-16 05:00:00+00
81cc3fb3-28af-416e-8cf6-3964547d2671	2026-04-01 11:29:07.916+00	Network Error	Network Error	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
6b0ce509-d0af-4cca-8c64-fb7da0519caf	2026-04-01 11:35:43.074+00	Timeout	Network Error	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
5b0a077a-7b21-4957-9eb6-7663da842730	2026-04-01 12:02:33.166+00	Network Error	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Riyadh (Central)	19	\N	2026-04-16 05:00:00+00
5a169de7-1107-40a5-9f10-8a1bb91d9820	2026-04-01 12:27:47.575+00	Network Error	Invalid Response Format	/api/patients	Android App	Madinah (Western / North-West)	9	\N	2026-04-16 05:00:00+00
3e45cc81-790e-40b0-a1f1-2758e7855ce9	2026-04-01 12:28:09.52+00	App Error	Request Timeout	/api/medications	Android App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
d2a816bf-fae0-48dc-8230-346d1e04da05	2026-04-01 12:41:58.451+00	Validation Error	503 Service Unavailable	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
071d98e4-7063-4e73-aa49-32ee9c6db38c	2026-04-01 12:57:07.599+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/refresh	iOS App	Madinah (Western / North-West)	8	\N	2026-04-16 05:00:00+00
922a7e71-cb9b-4429-be3c-7e9d0dddbfb5	2026-04-01 13:14:21.633+00	Validation Error	Invalid Response Format	/api/appointments	Android App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
e71c8262-a3c2-4ca8-8827-090dfa00380b	2026-04-01 13:41:14.275+00	Validation Error	Invalid Response Format	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
0bd90d75-de40-4b5c-b19a-bc49c998c824	2026-04-01 13:48:09.431+00	Network Error	Invalid Response Format	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-16 05:00:00+00
89fba760-138d-448b-8bdd-fd37c25d7534	2026-04-01 13:56:29.364+00	Validation Error	503 Service Unavailable	/api/appointments	Android App	Jeddah (Western)	9	\N	2026-04-16 05:00:00+00
2f5001e3-26ed-4626-bee8-34174b74c5de	2026-04-01 14:05:00.593+00	API Failure	Invalid Response Format	/api/auth/login	Android App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
fdbb85b1-3804-4dcd-a9bb-1e707b2f3938	2026-04-01 14:14:48.246+00	App Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
e29af96f-8fa1-4f4a-9cac-e1f5deee7223	2026-04-01 14:21:48.582+00	Network Error	500 Internal Server Error	/api/auth/login	iOS App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
a128dc71-9ef3-47b0-a5e1-97de913ccd0b	2026-04-01 14:22:36.794+00	Network Error	Invalid Response Format	/api/auth/refresh	iOS App	Madinah (Western / North-West)	13	\N	2026-04-16 05:00:00+00
a19c091c-1033-4f8a-bb3f-30c5c5356479	2026-04-01 14:35:18.019+00	API Failure	Connection Refused	/api/appointments	iOS App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
22593089-b298-46f7-bf61-10a56c9f3bcc	2026-04-01 14:44:33.584+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Riyadh (Central)	6	\N	2026-04-16 05:00:00+00
366b2377-c8c8-4628-b1ad-66c5d77e5341	2026-04-01 15:55:06.331+00	Timeout	503 Service Unavailable	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-16 05:00:00+00
4635ab6d-a8d1-4e8c-9910-a453cf5e1996	2026-04-01 15:56:33.729+00	Network Error	503 Service Unavailable	/api/medications	Android App	Jeddah (Western)	11	\N	2026-04-16 05:00:00+00
e52b5905-f871-45c8-a295-3e129b212d50	2026-04-01 16:16:03.879+00	Timeout	Network Error	/api/prescriptions	iOS App	Riyadh (Central)	19	\N	2026-04-16 05:00:00+00
12c78504-2182-42f1-9af6-57cc23a67f02	2026-04-01 16:23:59.058+00	Timeout	500 Internal Server Error	/api/auth/refresh	iOS App	Riyadh (Central)	17	\N	2026-04-16 05:00:00+00
c151c960-6da8-4348-beb3-f407d2f23465	2026-04-01 17:19:13.98+00	App Error	Connection Refused	/api/prescriptions	Android App	Jeddah (Western)	5	\N	2026-04-16 05:00:00+00
1051990f-2b76-42fa-91a3-d26111d71c1d	2026-04-01 17:21:53.042+00	API Failure	503 Service Unavailable	/api/auth/refresh	Android App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
c1a21a25-784d-4499-ad4c-f0959759d77c	2026-04-01 18:08:35.876+00	Timeout	Invalid Response Format	/api/auth/refresh	iOS App	Jeddah (Western)	1	\N	2026-04-16 05:00:00+00
20de1886-d299-4993-b469-404beb8eed6c	2026-04-01 18:10:17.074+00	Network Error	Null Reference Exception - Medications	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
b8d7fe43-79b4-46d4-89c2-e19e5cf65868	2026-04-01 18:19:37.83+00	Timeout	500 Internal Server Error	/api/prescriptions	iOS App	Madinah (Western / North-West)	17	\N	2026-04-16 05:00:00+00
41f1af86-27f0-4989-ac3e-01689bf1c284	2026-04-01 18:29:09.67+00	Validation Error	503 Service Unavailable	/api/patients	Android App	Jeddah (Western)	13	\N	2026-04-16 05:00:00+00
f0c54c6d-1104-4329-8cdf-a4f2cfe13cdd	2026-04-01 18:43:17.921+00	App Error	503 Service Unavailable	/api/patients	Android App	Riyadh (Central)	4	\N	2026-04-16 05:00:00+00
625993ae-c180-488d-b43a-9e509e11581c	2026-04-01 18:57:37.642+00	App Error	503 Service Unavailable	/api/prescriptions	iOS App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
5335a3f0-ec45-4250-812f-a9cc64538b16	2026-04-01 19:11:48.369+00	Network Error	400 Bad Request	/api/patients	iOS App	Riyadh (Central)	18	\N	2026-04-16 05:00:00+00
4a0ff64e-3f20-44f1-8ddf-bb3709055c52	2026-04-01 19:43:17.761+00	Validation Error	Network Error	/api/lab-results	iOS App	Jeddah (Western)	2	\N	2026-04-16 05:00:00+00
a5371f81-8bc5-4c98-8459-8d0d9fbb3ece	2026-04-01 20:09:48.486+00	Timeout	Request Timeout	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
a5718018-1061-4f5b-b557-6a48058fc9f2	2026-04-01 20:14:45.816+00	Auth Error	Null Reference Exception - Medications	/api/auth/login	iOS App	Jeddah (Western)	7	\N	2026-04-16 05:00:00+00
7ef99b55-7699-4422-a69c-1899ec57cd9b	2026-04-01 20:19:01.821+00	Validation Error	Network Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
07bdcc2d-e47b-472f-8827-7c08a099e370	2026-04-01 20:38:14.296+00	API Failure	Invalid Response Format	/api/patients	Android App	Jeddah (Western)	7	\N	2026-04-16 05:00:00+00
59ddb550-ab9b-455b-8dc5-714098366f5b	2026-04-01 21:10:26.435+00	Validation Error	Request Timeout	/api/patients	iOS App	Riyadh (Central)	13	\N	2026-04-16 05:00:00+00
4ad58986-f97c-4b42-ace2-d520465395c0	2026-04-01 21:28:48.384+00	Network Error	Request Timeout	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-16 05:00:00+00
a36786f2-0ccc-44c1-a905-2240ea7c3d6e	2026-04-01 21:29:46.905+00	App Error	503 Service Unavailable	/api/notifications	iOS App	Jeddah (Western)	20	\N	2026-04-16 05:00:00+00
21956d59-6b5c-4fec-b1d4-cd40fdfcf3e1	2026-04-01 21:35:12.268+00	Validation Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Riyadh (Central)	20	\N	2026-04-16 05:00:00+00
6d73c16b-0c3b-426c-860c-388860af35c4	2026-04-01 21:45:29.303+00	App Error	Network Error	/api/auth/refresh	Android App	Riyadh (Central)	2	\N	2026-04-16 05:00:00+00
332f163f-1d7f-4bf5-abf6-e7ccf880fd59	2026-04-01 21:56:35.622+00	Validation Error	400 Bad Request	/api/auth/login	iOS App	Madinah (Western / North-West)	20	\N	2026-04-16 05:00:00+00
12c00600-4d25-4af2-9a62-09d2b5b38080	2026-04-01 22:03:14.971+00	App Error	Connection Refused	/api/prescriptions	iOS App	Madinah (Western / North-West)	1	\N	2026-04-16 05:00:00+00
2a3dfe81-ea89-4583-aab3-5ad5746ad41d	2026-04-01 22:15:34.51+00	Auth Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Riyadh (Central)	9	\N	2026-04-16 05:00:00+00
cd8d5272-b0c4-42b2-97a3-18b797547133	2026-04-01 22:17:18.92+00	App Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-16 05:00:00+00
de8c1382-9152-4cdc-90c4-4e40393272fe	2026-04-01 23:49:51.073+00	Auth Error	Invalid Response Format	/api/medications	iOS App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
249282de-0f75-46f5-a44d-7cdec53cb19e	2026-04-01 23:58:07.974+00	App Error	Request Timeout	/api/lab-results	iOS App	Jeddah (Western)	14	\N	2026-04-16 05:00:00+00
4f96bc35-4fb4-499a-974b-96750049c0a6	2026-04-02 00:20:25.051+00	Timeout	500 Internal Server Error	/api/auth/login	Android App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
7d31ca8e-e8dc-47f0-949b-2abda27b6d20	2026-04-02 00:24:07.86+00	Auth Error	503 Service Unavailable	/api/notifications	Android App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
6189d31b-8990-4e30-b59d-d829c74bf0f5	2026-04-02 00:24:41.798+00	Auth Error	Network Error	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-16 05:00:00+00
36643125-abb3-4c85-9f73-fc628eecba12	2026-04-02 00:34:29.238+00	App Error	503 Service Unavailable	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
89437007-5baa-4a3d-83bb-b78690508300	2026-04-02 01:02:42.659+00	Auth Error	Request Timeout	/api/appointments	iOS App	Madinah (Western / North-West)	16	\N	2026-04-16 05:00:00+00
d28c26b1-58a4-4db0-bf3f-04bcbcfeb241	2026-04-02 01:19:22.368+00	Auth Error	Invalid Response Format	/api/patients	iOS App	Madinah (Western / North-West)	20	\N	2026-04-16 05:00:00+00
ccbaf479-8b7f-4537-85f7-3a351e408ea7	2026-04-02 01:32:11.534+00	Validation Error	Invalid Response Format	/api/patients	iOS App	Riyadh (Central)	1	\N	2026-04-16 05:00:00+00
2b322216-ed78-4244-babc-267d3b3eb91f	2026-04-02 02:00:41.702+00	Validation Error	500 Internal Server Error	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-16 05:00:00+00
bf09ca5a-2e75-4dcb-8585-175977146df0	2026-04-02 03:07:36.73+00	Network Error	Network Error	/api/auth/refresh	Android App	Riyadh (Central)	13	\N	2026-04-16 05:00:00+00
b8dbfc59-d007-496c-b1b6-f8f59bf27777	2026-04-02 03:14:35.186+00	API Failure	Connection Refused	/api/auth/refresh	Android App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
de766d64-c536-4981-a8ea-f22c46b30a58	2026-04-02 03:24:55.964+00	Network Error	400 Bad Request	/api/lab-results	Android App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
e2a32d71-4128-4f22-a76c-d2fed122495f	2026-04-02 03:34:06.512+00	API Failure	Null Reference Exception - Medications	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
ff38378c-750a-4c1d-a52c-f1fda63b723f	2026-04-02 03:40:18.076+00	App Error	Invalid Response Format	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
2140fe84-ceb1-42f6-89cc-421854aa82b9	2026-04-02 04:04:10.152+00	Auth Error	400 Bad Request	/api/prescriptions	Android App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
475175e6-94d2-45f1-a92b-2bb826c58e85	2026-04-02 04:57:17.519+00	App Error	500 Internal Server Error	/api/auth/login	Android App	Riyadh (Central)	4	\N	2026-04-16 05:00:00+00
90ca2346-2cd7-4a20-a7e7-575c7822226e	2026-04-02 04:59:42.029+00	API Failure	Network Error	/api/appointments	iOS App	Madinah (Western / North-West)	16	\N	2026-04-16 05:00:00+00
c8c6219f-efa0-4c96-a3ad-67e0b8de7f04	2026-04-02 05:02:45.393+00	API Failure	Request Timeout	/api/prescriptions	Android App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
c9844e58-d106-4dd7-a8aa-c2a585087b60	2026-04-02 05:28:42.203+00	API Failure	500 Internal Server Error	/api/lab-results	iOS App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
115e89ce-4dce-47f6-87b2-8067d489290d	2026-04-02 05:37:27.117+00	App Error	503 Service Unavailable	/api/notifications	Android App	Riyadh (Central)	9	\N	2026-04-16 05:00:00+00
1700016f-33bd-436e-8e30-576c1b12c031	2026-04-02 05:52:22.419+00	Auth Error	Network Error	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-16 05:00:00+00
e3b9542d-0744-4976-becc-a331401986d7	2026-04-02 06:13:03.104+00	Network Error	Network Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-16 05:00:00+00
43f5c70c-5692-4abf-9d58-ce70d0ba2e6b	2026-04-02 06:14:37.905+00	App Error	500 Internal Server Error	/api/notifications	iOS App	Jeddah (Western)	9	\N	2026-04-16 05:00:00+00
653e3ec9-5686-471e-8001-0ae37542fb15	2026-04-02 06:57:11.494+00	App Error	400 Bad Request	/api/auth/login	iOS App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
c1edebef-b284-4563-a920-bb7421961e4a	2026-04-02 06:58:40.471+00	Auth Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Madinah (Western / North-West)	18	\N	2026-04-16 05:00:00+00
a30a579c-7248-4ef2-9fb3-be657944ce19	2026-04-02 07:20:57.784+00	Timeout	500 Internal Server Error	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
0a465a8b-9fcb-4c5d-97fa-3e612abb067b	2026-04-02 07:26:22.75+00	Network Error	Invalid Response Format	/api/lab-results	Android App	Madinah (Western / North-West)	6	\N	2026-04-16 05:00:00+00
96e7a1ef-df25-49c4-bab5-21390a7d3f23	2026-04-02 07:46:16.372+00	Validation Error	Request Timeout	/api/appointments	Android App	Madinah (Western / North-West)	13	\N	2026-04-16 05:00:00+00
fec41ddd-1c3c-4795-91fa-71ec4dbb2718	2026-04-02 07:47:26.918+00	App Error	Network Error	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
fb37505f-506f-46f3-9588-1981e2dc83f9	2026-04-02 08:04:36.453+00	Timeout	Invalid Response Format	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
259441b8-2bf6-4b57-81bb-84a9ce819f5b	2026-04-02 08:40:05.29+00	Timeout	Null Reference Exception - Medications	/api/lab-results	iOS App	Riyadh (Central)	13	\N	2026-04-16 05:00:00+00
a88837f4-ebb9-4970-aaf8-c6473978bea3	2026-04-02 08:47:47.43+00	Network Error	Null Reference Exception - Medications	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
dcd27151-ea74-40d7-9beb-96880cb08d82	2026-04-02 09:00:16.424+00	API Failure	503 Service Unavailable	/api/notifications	iOS App	Jeddah (Western)	13	\N	2026-04-16 05:00:00+00
7c55016c-0daf-49d7-8c7f-e411cbd2bbfb	2026-04-02 09:25:27.348+00	Timeout	503 Service Unavailable	/api/medications	Android App	Riyadh (Central)	20	\N	2026-04-16 05:00:00+00
00b01b75-96ab-4a68-a345-0d604900506f	2026-04-02 10:04:21.808+00	Auth Error	400 Bad Request	/api/patients	iOS App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
d3091c22-d6e8-494c-861a-fd132af9032f	2026-04-02 10:10:14.674+00	Auth Error	Request Timeout	/api/patients	iOS App	Riyadh (Central)	1	\N	2026-04-16 05:00:00+00
86db3db6-84ba-4234-bc2b-68af4872a1f7	2026-04-02 10:12:19.89+00	App Error	Invalid Response Format	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-16 05:00:00+00
b75afbcb-5289-497e-8e18-a2894366502f	2026-04-02 10:34:33.109+00	Network Error	Connection Refused	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
8eb6c8db-16ba-4938-b966-90d51d8a0a7d	2026-04-02 10:43:36.629+00	Timeout	Request Timeout	/api/lab-results	iOS App	Riyadh (Central)	13	\N	2026-04-16 05:00:00+00
52fea4d6-5ba8-4357-86f2-d6bda83532dd	2026-04-02 10:47:23.591+00	Auth Error	Request Timeout	/api/lab-results	iOS App	Riyadh (Central)	2	\N	2026-04-16 05:00:00+00
c3fac08b-4def-483c-bb6a-a388d0b1bbb4	2026-04-02 10:50:45.066+00	Validation Error	503 Service Unavailable	/api/patients	Android App	Madinah (Western / North-West)	14	\N	2026-04-16 05:00:00+00
d0fe321c-32bb-4b54-80da-6e07a8c29472	2026-04-02 10:51:39.103+00	API Failure	Null Reference Exception - Medications	/api/lab-results	iOS App	Madinah (Western / North-West)	13	\N	2026-04-16 05:00:00+00
b2210dc2-9ea0-44a8-a5b6-512bca147d34	2026-04-02 11:01:44.392+00	API Failure	Null Reference Exception - Medications	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
28cd54a8-f41f-4633-b6bc-5b3c03ecca0b	2026-04-02 11:06:17.351+00	Auth Error	Network Error	/api/auth/refresh	Android App	Jeddah (Western)	8	\N	2026-04-16 05:00:00+00
b1b93fa3-a09b-4ad4-9cc3-aeb1e6717d9a	2026-04-02 11:33:43.142+00	App Error	500 Internal Server Error	/api/medications	iOS App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
cf17b03e-acb1-4d0e-bad2-20c516d30269	2026-04-02 11:44:41.089+00	Network Error	Request Timeout	/api/medications	Android App	Jeddah (Western)	7	\N	2026-04-16 05:00:00+00
089db97b-a0e0-4265-8dbd-65a74e9d4f40	2026-04-02 12:05:29.516+00	App Error	503 Service Unavailable	/api/appointments	iOS App	Riyadh (Central)	11	\N	2026-04-16 05:00:00+00
d425bbc3-7a5f-44c7-befe-a12b7df7b22c	2026-04-02 12:16:24.177+00	Timeout	Connection Refused	/api/prescriptions	Android App	Madinah (Western / North-West)	18	\N	2026-04-16 05:00:00+00
34720824-3a41-4885-a866-a8f839f7182c	2026-04-02 12:24:42.415+00	Auth Error	Connection Refused	/api/prescriptions	Android App	Jeddah (Western)	11	\N	2026-04-16 05:00:00+00
fab0a96b-b3c8-4115-be4b-0c1ab658f19e	2026-04-02 12:35:33.563+00	Validation Error	Network Error	/api/prescriptions	Android App	Madinah (Western / North-West)	14	\N	2026-04-16 05:00:00+00
deaa4767-1348-4099-ac7d-568a42346824	2026-04-02 12:46:35.37+00	App Error	Invalid Response Format	/api/medications	Android App	Madinah (Western / North-West)	8	\N	2026-04-16 05:00:00+00
3f15fc71-9214-4a8f-8d97-5303b1cea600	2026-04-02 13:28:48.213+00	App Error	Network Error	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-16 05:00:00+00
92426df3-de68-4627-81df-dcd54f60e278	2026-04-02 13:46:54.232+00	App Error	503 Service Unavailable	/api/appointments	iOS App	Riyadh (Central)	19	\N	2026-04-16 05:00:00+00
f30051ae-da2f-4fb9-a0dd-e857273774d0	2026-04-02 13:51:32.771+00	Timeout	Network Error	/api/lab-results	iOS App	Jeddah (Western)	11	\N	2026-04-16 05:00:00+00
f73d063d-5620-49c1-845a-847363ee83fc	2026-04-02 13:56:51.034+00	Validation Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Jeddah (Western)	7	\N	2026-04-16 05:00:00+00
5412ead0-78b9-4c2b-a3bd-3369166241fa	2026-04-02 14:07:39.919+00	API Failure	400 Bad Request	/api/appointments	iOS App	Riyadh (Central)	16	\N	2026-04-16 05:00:00+00
d5ebf063-a835-402f-97aa-4409db147426	2026-04-02 14:36:12.323+00	Timeout	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Jeddah (Western)	18	\N	2026-04-16 05:00:00+00
e422d154-7112-46ab-8771-eb53f5d77ecc	2026-04-02 14:37:20.081+00	Network Error	Null Reference Exception - Medications	/api/prescriptions	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
56cd1131-e3da-4cd1-a32d-7bb000ab4965	2026-04-02 14:51:21.16+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Madinah (Western / North-West)	7	\N	2026-04-16 05:00:00+00
891cd143-f82b-4465-b599-ea939f905456	2026-04-02 15:13:07.875+00	API Failure	Request Timeout	/api/medications	iOS App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
7cc56ccb-9f49-406e-af50-cc8647646362	2026-04-02 15:30:15.644+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-16 05:00:00+00
fb41d66b-f328-404b-8a4c-770b90305b31	2026-04-02 15:59:48.208+00	Validation Error	Invalid Response Format	/api/appointments	Android App	Jeddah (Western)	20	\N	2026-04-16 05:00:00+00
2d3187e8-f003-4062-aaac-697fcd1ff39c	2026-04-02 16:04:52.145+00	Validation Error	400 Bad Request	/api/auth/login	Android App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
28ddb375-797e-4333-8a6e-77af07817ea9	2026-04-02 16:14:19.093+00	Auth Error	500 Internal Server Error	/api/notifications	Android App	Madinah (Western / North-West)	1	\N	2026-04-16 05:00:00+00
be8d9a1f-b4c5-4ebe-ac98-ed7244661744	2026-04-02 17:13:20.196+00	API Failure	Network Error	/api/medications	iOS App	Riyadh (Central)	18	\N	2026-04-16 05:00:00+00
77c01423-dc40-4884-9260-3f0fc1b73312	2026-04-02 17:42:15.145+00	API Failure	503 Service Unavailable	/api/appointments	iOS App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
f48c5036-309f-4b8d-a644-a219700cfc05	2026-04-02 17:57:21.266+00	Validation Error	503 Service Unavailable	/api/auth/login	Android App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
3103fad6-28f6-4490-9eb8-454e767871b0	2026-04-02 17:58:04.839+00	Validation Error	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
9bbf6a68-d07c-4bd3-8c49-159ba8f71d0e	2026-04-02 18:21:34.749+00	Validation Error	Invalid Response Format	/api/medications	iOS App	Jeddah (Western)	10	\N	2026-04-16 05:00:00+00
ca0eb80d-4a76-468c-ab9a-74d0845e3a52	2026-04-02 18:31:59.501+00	API Failure	500 Internal Server Error	/api/patients	Android App	Madinah (Western / North-West)	16	\N	2026-04-16 05:00:00+00
b75a8dba-429b-4591-9c2f-1e5e0c810dc6	2026-04-02 18:36:37.319+00	Network Error	500 Internal Server Error	/api/appointments	Android App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
879dd666-ffe9-4503-90ef-99656589fc3f	2026-04-02 19:04:57.969+00	Network Error	503 Service Unavailable	/api/medications	iOS App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
8cbafa6f-ab77-469f-9fd0-56eb6c057d53	2026-04-02 19:09:59.447+00	Validation Error	Invalid Response Format	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
e40d5a34-c1f0-4e26-96d4-feac7d723889	2026-04-02 19:33:45.43+00	Network Error	Network Error	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
25205bfa-10f3-4dbe-a36d-02af0935b270	2026-04-02 19:43:32.935+00	Timeout	503 Service Unavailable	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-16 05:00:00+00
c5742c13-c508-4a3f-941d-f7d00448b1ad	2026-04-02 19:45:20.958+00	App Error	Request Timeout	/api/appointments	Android App	Jeddah (Western)	12	\N	2026-04-16 05:00:00+00
f800b8c0-7413-49a3-bd8b-3fe0296d1d16	2026-04-02 20:13:34.047+00	Timeout	Request Timeout	/api/appointments	Android App	Madinah (Western / North-West)	20	\N	2026-04-16 05:00:00+00
8fa11a5a-691b-46f5-8bb6-2d6d33d17b4c	2026-04-02 20:25:06.057+00	Validation Error	Null Reference Exception - Medications	/api/notifications	Android App	Jeddah (Western)	8	\N	2026-04-16 05:00:00+00
45268315-5077-4b8b-92bc-7fa4a9aa50f6	2026-04-02 20:27:33.408+00	API Failure	500 Internal Server Error	/api/auth/refresh	Android App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
921c66a1-7aff-45b7-b4bf-0ebe9f6c8162	2026-04-02 21:09:50.011+00	Network Error	503 Service Unavailable	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
a06113a0-61d9-462f-a367-c5636fd50ccc	2026-04-02 21:14:02.218+00	Validation Error	400 Bad Request	/api/lab-results	Android App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
5e9d7af5-dff3-4710-b282-83e3a476c24b	2026-04-02 21:30:59.141+00	Validation Error	503 Service Unavailable	/api/auth/login	iOS App	Riyadh (Central)	19	\N	2026-04-16 05:00:00+00
c1c4b78d-8fb6-4198-8057-bf1a616831ff	2026-04-02 21:57:53.004+00	Auth Error	Request Timeout	/api/auth/login	Android App	Madinah (Western / North-West)	16	\N	2026-04-16 05:00:00+00
26882511-b310-4e3c-bf28-519f436f9122	2026-04-02 22:04:39.087+00	App Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Riyadh (Central)	1	\N	2026-04-16 05:00:00+00
ad4011b6-36fd-4fe2-a63f-cb2478187b6b	2026-04-02 22:55:48.759+00	Validation Error	Request Timeout	/api/lab-results	iOS App	Riyadh (Central)	9	\N	2026-04-16 05:00:00+00
da33b5b6-bb9e-43c5-bae7-7e2c8eff3d1b	2026-04-02 23:01:19.217+00	Network Error	Request Timeout	/api/lab-results	iOS App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
0495d754-0624-4e56-b790-cddfa9258caa	2026-04-02 23:27:51.41+00	API Failure	Invalid Response Format	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-16 05:00:00+00
621262aa-3c6b-406f-8fb9-967e289420eb	2026-04-02 23:52:23.039+00	Auth Error	Null Reference Exception - Medications	/api/medications	iOS App	Madinah (Western / North-West)	17	\N	2026-04-16 05:00:00+00
3d9f062d-d219-4e33-844c-e17c7481d134	2026-04-02 23:58:43.653+00	Network Error	Network Error	/api/medications	Android App	Jeddah (Western)	2	\N	2026-04-16 05:00:00+00
64b489d3-8bcb-47d4-9966-733acfddfa3b	2026-04-03 00:04:26.109+00	App Error	Connection Refused	/api/notifications	iOS App	Riyadh (Central)	1	\N	2026-04-16 05:00:00+00
0d1adb4d-792b-4c38-b02c-5386d2ba28d1	2026-04-03 00:25:47.989+00	Network Error	500 Internal Server Error	/api/auth/login	iOS App	Jeddah (Western)	1	\N	2026-04-16 05:00:00+00
578dfc03-69cc-45a9-a823-af770d442cf4	2026-04-03 00:27:22.746+00	App Error	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-16 05:00:00+00
75ac8639-5d6c-4379-a848-68bf25a1b340	2026-04-03 00:37:10.544+00	App Error	503 Service Unavailable	/api/notifications	Android App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
d8360cc5-beb7-4cae-8c58-c4b501a6c204	2026-04-03 00:49:47.1+00	Validation Error	500 Internal Server Error	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-16 05:00:00+00
5c8c33fc-8ba4-4e82-b46c-4b8ca64bd218	2026-04-03 00:52:07.209+00	Auth Error	Request Timeout	/api/lab-results	iOS App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
6f5fb350-b98e-400b-bf41-aeb3b6ebfb70	2026-04-03 01:15:29.717+00	API Failure	500 Internal Server Error	/api/patients	iOS App	Riyadh (Central)	6	\N	2026-04-16 05:00:00+00
82d26047-9d92-4165-9fdf-c2925410f86f	2026-04-03 01:16:19.747+00	Network Error	Network Error	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-16 05:00:00+00
53843615-f4b1-4569-bc29-9c5acdac662e	2026-04-03 01:26:10.461+00	Network Error	Invalid Response Format	/api/lab-results	Android App	Jeddah (Western)	9	\N	2026-04-16 05:00:00+00
50a8daae-fe9e-4e44-8006-6c69f17f0bca	2026-04-03 02:00:39.925+00	Network Error	503 Service Unavailable	/api/appointments	iOS App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
1b2b622f-254c-45b8-b782-ac81cad9e1cb	2026-04-03 02:06:48.624+00	Validation Error	Invalid Response Format	/api/auth/refresh	iOS App	Jeddah (Western)	7	\N	2026-04-16 05:00:00+00
5a94ea70-9f3d-4d46-b761-3b65b8ca8dcf	2026-04-03 02:45:35.794+00	API Failure	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Jeddah (Western)	18	\N	2026-04-16 05:00:00+00
5a4a6143-59b9-41af-8b7b-98b026f600b4	2026-04-03 02:59:17.901+00	API Failure	Invalid Token - /api/auth/refresh	/api/medications	Android App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
e4601a84-20c1-40a9-b502-6516ec308792	2026-04-03 03:15:51.53+00	App Error	Null Reference Exception - Medications	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
497cc2df-98b3-41ec-b28d-71ecb2807d79	2026-04-03 03:23:48.114+00	Network Error	503 Service Unavailable	/api/auth/login	Android App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
df978ba7-3fee-4e8c-9f02-f389016beba6	2026-04-03 03:38:12.974+00	Network Error	Network Error	/api/auth/refresh	iOS App	Madinah (Western / North-West)	8	\N	2026-04-16 05:00:00+00
24bc7e71-f2c0-470b-a221-1b05bfaebfac	2026-04-03 03:43:08.168+00	Timeout	Invalid Response Format	/api/medications	Android App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
e9861e4c-0bcc-40c0-948b-89d98290a84c	2026-04-03 04:24:40.129+00	Auth Error	Request Timeout	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
6a9ab04c-c3be-4ac5-b927-c84323e12fee	2026-04-03 04:27:27.659+00	Network Error	Invalid Response Format	/api/notifications	Android App	Riyadh (Central)	9	\N	2026-04-16 05:00:00+00
924f79ae-0013-4597-9954-d13ebfb74d20	2026-04-03 04:31:33.846+00	Timeout	Request Timeout	/api/patients	iOS App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
5752efa0-272b-4c92-a253-b9721ed3d7a4	2026-04-03 04:36:00.335+00	Timeout	Network Error	/api/auth/login	iOS App	Riyadh (Central)	7	\N	2026-04-16 05:00:00+00
6f309d1d-6fa9-423b-b899-927a73fa8713	2026-04-03 04:39:11.163+00	Network Error	Invalid Response Format	/api/appointments	iOS App	Madinah (Western / North-West)	14	\N	2026-04-16 05:00:00+00
76ffc192-6d94-49b2-9cdd-e4cb4384dc39	2026-04-03 05:21:53.618+00	Validation Error	400 Bad Request	/api/appointments	iOS App	Jeddah (Western)	19	\N	2026-04-16 05:00:00+00
7e692c9b-a8c8-453f-b77e-842532921a4a	2026-04-03 05:23:36.883+00	Auth Error	Connection Refused	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-16 05:00:00+00
6b81d698-2458-47ab-b1c3-5f8b5e51ac20	2026-04-03 05:30:30.021+00	Auth Error	Network Error	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
3468a733-9cb6-4f2e-aae4-d1a8a2ee379b	2026-04-03 05:39:14.111+00	Timeout	Network Error	/api/prescriptions	iOS App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
3aec342f-966d-434e-8862-48a2fcb281a0	2026-04-03 06:01:43.736+00	App Error	500 Internal Server Error	/api/patients	iOS App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
936b002a-1a8e-45fc-bd65-9bfa8a2799a1	2026-04-03 06:55:56.64+00	Network Error	Request Timeout	/api/appointments	Android App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
5734a67c-a2a2-4c69-8092-77c4c10ee4e3	2026-04-03 07:02:13.269+00	API Failure	Null Reference Exception - Medications	/api/lab-results	Android App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
df194367-25dc-4025-8b84-b134b940dbc6	2026-04-03 07:03:31.108+00	App Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-16 05:00:00+00
8a2f4f6c-4e05-4e15-b2c8-db7d7f096d8c	2026-04-03 07:40:32.479+00	Validation Error	Request Timeout	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-16 05:00:00+00
8da15913-ca88-4c91-9580-5c6103ee035c	2026-04-03 08:02:51.196+00	Auth Error	Network Error	/api/lab-results	iOS App	Riyadh (Central)	13	\N	2026-04-16 05:00:00+00
a7abf355-a518-4c73-8b40-368ea62dcead	2026-04-03 08:25:36.485+00	App Error	Null Reference Exception - Medications	/api/medications	Android App	Jeddah (Western)	11	\N	2026-04-16 05:00:00+00
d45a6b1b-ffb1-439d-8ada-8beefeb1edf8	2026-04-03 08:40:40.103+00	App Error	Request Timeout	/api/medications	Android App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
8aa3a874-1527-4c8c-bd7b-364224c2b2fb	2026-04-03 08:51:25.682+00	Validation Error	400 Bad Request	/api/patients	Android App	Madinah (Western / North-West)	16	\N	2026-04-16 05:00:00+00
9878da59-5a94-4110-874e-fce1fb81f046	2026-04-03 08:54:57.802+00	Timeout	Network Error	/api/prescriptions	Android App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
1cc4a2c7-36a6-422b-8fd4-116c0df8d068	2026-04-03 09:13:52.204+00	App Error	Invalid Response Format	/api/prescriptions	iOS App	Madinah (Western / North-West)	7	\N	2026-04-16 05:00:00+00
c335cf37-b5d5-4833-8371-d61455885d4d	2026-04-03 09:59:22.154+00	Timeout	Network Error	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-16 05:00:00+00
3cec8821-3dfc-431d-b89e-e9d9018d928b	2026-04-03 10:15:22.637+00	App Error	Invalid Response Format	/api/lab-results	iOS App	Riyadh (Central)	1	\N	2026-04-16 05:00:00+00
bcd8bc42-c672-45a3-824a-95de6dc8e76a	2026-04-03 10:33:07.062+00	Network Error	Invalid Response Format	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-16 05:00:00+00
bbcceb9b-7c15-4213-b365-eaef76e09683	2026-04-03 10:41:57.341+00	App Error	Network Error	/api/notifications	iOS App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
74a4aeeb-b7c2-4120-8b37-7d541c7a0828	2026-04-03 10:54:13.53+00	Validation Error	Connection Refused	/api/notifications	iOS App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
22839d58-e4a1-4a89-9b30-70aca6d389fb	2026-04-03 11:14:55.983+00	Validation Error	Invalid Response Format	/api/lab-results	Android App	Riyadh (Central)	1	\N	2026-04-16 05:00:00+00
e523bfe2-096d-4f26-86e4-854f0e069631	2026-04-03 11:20:56.793+00	Network Error	503 Service Unavailable	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
6138d128-c170-4b58-9ce5-503d0bba6d0c	2026-04-03 11:22:43.257+00	App Error	503 Service Unavailable	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-16 05:00:00+00
83229fa7-4aa3-4c0e-962a-10724d719f9b	2026-04-03 11:40:49.579+00	Validation Error	503 Service Unavailable	/api/patients	iOS App	Riyadh (Central)	14	\N	2026-04-16 05:00:00+00
8b2e2781-4804-4490-ac5e-25abeada351c	2026-04-03 12:31:33.442+00	Auth Error	Network Error	/api/auth/login	Android App	Madinah (Western / North-West)	13	\N	2026-04-16 05:00:00+00
c3d6f417-d9db-4bb0-86b3-e50d273c9d18	2026-04-03 13:27:35.496+00	API Failure	Invalid Response Format	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-16 05:00:00+00
4d6290b4-9302-4351-9d7d-20762509d2e0	2026-04-03 13:32:00.002+00	Validation Error	Network Error	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
39fccb9f-a64a-42be-80dd-7a488940ec02	2026-04-03 14:08:35.169+00	Network Error	Invalid Response Format	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-16 05:00:00+00
d9af13fa-071c-4533-b69d-2421ddf48c6a	2026-04-03 14:28:29.015+00	Timeout	Network Error	/api/medications	iOS App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
d66f3863-052b-4174-b9ac-52b02ab6fa4a	2026-04-03 14:52:56.791+00	Network Error	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
d44136b2-478e-486f-b9a5-0e78d0f10d2b	2026-04-03 14:59:38.351+00	API Failure	Request Timeout	/api/medications	iOS App	Jeddah (Western)	17	\N	2026-04-16 05:00:00+00
62c7ca45-5489-4a45-ae2f-dc48724dbb5d	2026-04-03 15:19:09.714+00	Network Error	503 Service Unavailable	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-16 05:00:00+00
f6275b64-fc95-4dde-b723-4ef8bd0719c9	2026-04-03 15:19:32.08+00	Validation Error	Request Timeout	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-16 05:00:00+00
aaa94a64-079d-47e3-aa6f-3cccd7cdb92b	2026-04-03 16:09:39.759+00	Auth Error	Connection Refused	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-16 05:00:00+00
2758f3a9-7a27-44a0-a29c-d215c7596d5d	2026-04-03 16:10:52.906+00	API Failure	Null Reference Exception - Medications	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-16 05:00:00+00
99aa85b7-4ee1-4099-b4a2-c19096724769	2026-04-03 16:55:06.839+00	Auth Error	Connection Refused	/api/prescriptions	iOS App	Madinah (Western / North-West)	10	\N	2026-04-16 05:00:00+00
3ff99123-fa71-453d-b338-6fd245862801	2026-04-03 16:56:48.712+00	API Failure	Request Timeout	/api/auth/login	iOS App	Jeddah (Western)	20	\N	2026-04-16 05:00:00+00
887ccc4a-95f9-43d3-ba33-c6d2ed67e489	2026-04-03 17:23:15.767+00	Validation Error	400 Bad Request	/api/medications	iOS App	Madinah (Western / North-West)	4	\N	2026-04-16 05:00:00+00
5c0c38be-9c02-4c01-a97a-4afdd5f74eab	2026-04-03 17:33:10.96+00	Validation Error	Connection Refused	/api/patients	Android App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
d5d36a47-7b15-4eeb-a3f8-5b6a50aec37a	2026-04-03 17:34:27.355+00	App Error	Network Error	/api/lab-results	Android App	Madinah (Western / North-West)	8	\N	2026-04-16 05:00:00+00
f27e3329-3ed8-4f52-8a9b-d7e80bd596ff	2026-04-03 17:50:58.169+00	API Failure	503 Service Unavailable	/api/notifications	Android App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
b289a2ed-3e98-4d3d-b397-befc6a770d0d	2026-04-03 17:55:06.515+00	API Failure	Network Error	/api/appointments	Android App	Riyadh (Central)	14	\N	2026-04-16 05:00:00+00
26e2d086-4e00-4e71-bf58-b19de4482bdd	2026-04-03 18:11:51.046+00	Validation Error	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Jeddah (Western)	5	\N	2026-04-16 05:00:00+00
ea496479-f877-454a-a86d-a708d30bafa6	2026-04-03 18:28:34.158+00	Validation Error	Connection Refused	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-16 05:00:00+00
4d5973b8-3684-40d5-828f-a3d16e835bab	2026-04-03 18:55:24.16+00	Auth Error	400 Bad Request	/api/patients	Android App	Riyadh (Central)	20	\N	2026-04-16 05:00:00+00
562e4b12-97ca-434b-ba02-d16d4b93a690	2026-04-03 19:09:04.567+00	Validation Error	400 Bad Request	/api/auth/refresh	Android App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
4cf97fc3-91e4-44ec-bd88-e75087f5804b	2026-04-03 19:27:56.483+00	Timeout	Connection Refused	/api/appointments	Android App	Riyadh (Central)	1	\N	2026-04-16 05:00:00+00
099793b4-b3ca-4f24-b2ca-428739b8fea4	2026-04-03 20:20:28.81+00	API Failure	Request Timeout	/api/auth/login	Android App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
8976f4cb-0956-41ac-868d-53aa3e671c06	2026-04-03 20:45:29.23+00	Timeout	400 Bad Request	/api/prescriptions	Android App	Riyadh (Central)	2	\N	2026-04-16 05:00:00+00
737238b5-73e5-4976-b7be-d18d0f6099f1	2026-04-03 21:05:41.019+00	Network Error	500 Internal Server Error	/api/auth/refresh	iOS App	Jeddah (Western)	17	\N	2026-04-16 05:00:00+00
02ea441e-0685-4a3f-8e51-24f4cd2a6a6e	2026-04-03 21:15:05.886+00	Validation Error	Network Error	/api/auth/refresh	iOS App	Riyadh (Central)	9	\N	2026-04-16 05:00:00+00
0dd62157-1fef-4cf0-bdc0-1d1bbd00eb2d	2026-04-03 21:18:40.16+00	Timeout	Invalid Response Format	/api/notifications	iOS App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
7bb33467-70d4-4288-bb40-3be366f8ed00	2026-04-03 22:09:29.924+00	App Error	503 Service Unavailable	/api/appointments	Android App	Jeddah (Western)	2	\N	2026-04-16 05:00:00+00
836ff99b-d47f-4319-8298-cda14d149b9b	2026-04-03 22:53:09.848+00	Network Error	Request Timeout	/api/auth/refresh	iOS App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
f2e78419-c5df-468b-8613-9e56e3718288	2026-04-03 23:17:19.015+00	API Failure	Request Timeout	/api/lab-results	Android App	Madinah (Western / North-West)	6	\N	2026-04-16 05:00:00+00
3ff34185-ff2e-44ff-8f76-a2a63e1d635a	2026-04-03 23:40:45.148+00	Auth Error	503 Service Unavailable	/api/medications	Android App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
2267b0e9-0de6-4085-a6b0-7281c1cdff9c	2026-04-03 23:58:10.543+00	Timeout	Invalid Response Format	/api/notifications	Android App	Madinah (Western / North-West)	17	\N	2026-04-16 05:00:00+00
5f238b31-d776-4ea2-9917-50928fc3b6b9	2026-04-04 00:25:51.532+00	Network Error	400 Bad Request	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-16 05:00:00+00
603986aa-1921-4805-b8c4-0760469cd55b	2026-04-04 01:16:33.989+00	Network Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Jeddah (Western)	13	\N	2026-04-16 05:00:00+00
852c5f80-8528-443d-b98b-08350ecdfa08	2026-04-04 01:35:02.525+00	Network Error	500 Internal Server Error	/api/patients	Android App	Riyadh (Central)	9	\N	2026-04-16 05:00:00+00
bc6ccf9c-6b7e-48c7-869b-6944ba454ef4	2026-04-04 01:54:32.882+00	Timeout	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
759d1dcd-a09e-45f9-b174-69004471210a	2026-04-04 02:06:33.266+00	API Failure	Invalid Response Format	/api/notifications	Android App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
d77ceb9e-e81b-4681-89a1-65483a29c89b	2026-04-04 02:33:44.73+00	API Failure	Null Reference Exception - Medications	/api/lab-results	Android App	Madinah (Western / North-West)	9	\N	2026-04-16 05:00:00+00
db3a6161-e697-4c6f-83b3-5e390217396e	2026-04-04 02:34:49.387+00	Network Error	503 Service Unavailable	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
794cd078-5d15-4be4-bacf-1a7f47d57829	2026-04-04 03:20:26.993+00	Auth Error	400 Bad Request	/api/auth/refresh	iOS App	Madinah (Western / North-West)	4	\N	2026-04-16 05:00:00+00
ba496c49-4343-41bb-9b76-6edec1c88172	2026-04-04 03:22:21.631+00	App Error	Network Error	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
df1afa6d-5a58-4047-99f1-9f2a5f43ae11	2026-04-04 03:44:38.196+00	Network Error	Connection Refused	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-16 05:00:00+00
f4a03ad3-b983-477d-b832-eb188174465a	2026-04-04 03:52:10.302+00	Network Error	503 Service Unavailable	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
7c5c7e38-11a9-46a6-b407-749bad19634f	2026-04-04 04:08:40.633+00	Timeout	Connection Refused	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
2184230c-2505-405b-8805-9675aef08939	2026-04-04 04:11:53.982+00	Validation Error	Connection Refused	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
0dfde47e-8d04-4338-abce-4335ffa1b8ba	2026-04-04 04:40:43.719+00	API Failure	Invalid Response Format	/api/notifications	iOS App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
19c4b33a-02fd-4a10-ab3e-f5446164a753	2026-04-04 04:45:06.858+00	Auth Error	400 Bad Request	/api/notifications	Android App	Riyadh (Central)	11	\N	2026-04-16 05:00:00+00
900be323-f1ee-415a-a062-4e69e0ae1bce	2026-04-04 05:56:24.126+00	API Failure	Request Timeout	/api/auth/refresh	iOS App	Riyadh (Central)	4	\N	2026-04-16 05:00:00+00
8f3741e5-d825-4a89-bfab-96f8fbfe9fb3	2026-04-04 06:12:51.531+00	App Error	503 Service Unavailable	/api/auth/login	iOS App	Madinah (Western / North-West)	19	\N	2026-04-16 05:00:00+00
46f45151-dedc-4057-9131-ea3caa077ffb	2026-04-04 06:18:53.705+00	Network Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
2135b378-b888-43c9-9090-22212a14ca0a	2026-04-04 06:25:38.19+00	Auth Error	400 Bad Request	/api/appointments	Android App	Madinah (Western / North-West)	9	\N	2026-04-16 05:00:00+00
c2fdb304-4b84-4f35-8e9f-d76ab93d086d	2026-04-04 07:07:10.355+00	Validation Error	Connection Refused	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
2ce4ad16-b640-4dd8-99c1-d0529c894dc6	2026-04-04 07:16:02.621+00	Network Error	400 Bad Request	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-16 05:00:00+00
a8b454bc-33b6-44d9-86f9-8fbccfa075bb	2026-04-04 07:41:11.797+00	Validation Error	400 Bad Request	/api/appointments	Android App	Riyadh (Central)	16	\N	2026-04-16 05:00:00+00
0780a682-60e5-4488-8172-a9e76502cf42	2026-04-04 08:08:54.226+00	Timeout	Null Reference Exception - Medications	/api/prescriptions	Android App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
b304e9b8-7a5c-40f8-a91f-0f72678c6c2e	2026-04-04 09:30:16.988+00	Timeout	500 Internal Server Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-16 05:00:00+00
c5ec6d8b-842c-4829-b9e3-6cb0553bc22f	2026-04-04 09:31:55.647+00	API Failure	Invalid Response Format	/api/lab-results	Android App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
c501e273-4fda-44a1-a8ad-8848c7818d64	2026-04-04 09:49:20.172+00	API Failure	500 Internal Server Error	/api/lab-results	iOS App	Jeddah (Western)	7	\N	2026-04-16 05:00:00+00
c7d32641-5af9-49e1-876c-12ef625e8291	2026-04-04 10:01:13.862+00	Network Error	Invalid Response Format	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
8506d74c-af0d-4dfd-9da6-891703843789	2026-04-04 10:12:17.296+00	API Failure	Connection Refused	/api/appointments	Android App	Madinah (Western / North-West)	1	\N	2026-04-16 05:00:00+00
62432d65-6ef7-4603-ba11-baf25dd10ef2	2026-04-04 10:29:51.593+00	App Error	Network Error	/api/notifications	Android App	Madinah (Western / North-West)	7	\N	2026-04-16 05:00:00+00
a16a3f20-4977-4db2-9af3-9b402bfa28c7	2026-04-04 10:46:09.905+00	Timeout	Null Reference Exception - Medications	/api/medications	iOS App	Madinah (Western / North-West)	19	\N	2026-04-16 05:00:00+00
30b09180-b30e-46f8-b6a8-230d74b0b78a	2026-04-04 10:48:06.591+00	Auth Error	Network Error	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
48027860-2a14-48e5-b019-1c015f13897d	2026-04-04 11:02:17.891+00	Network Error	503 Service Unavailable	/api/prescriptions	iOS App	Jeddah (Western)	13	\N	2026-04-16 05:00:00+00
d0083cbe-3fc8-442b-959a-dd2349e05eb9	2026-04-04 11:13:42.421+00	Timeout	Connection Refused	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
824e8361-0d15-4c95-87e4-2d4d2cddeb22	2026-04-04 11:36:12.999+00	Timeout	400 Bad Request	/api/prescriptions	Android App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
4c0aef93-b174-4eb4-a404-d84fd0bbcd3b	2026-04-04 12:05:48.826+00	App Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Riyadh (Central)	17	\N	2026-04-16 05:00:00+00
2c1412ff-eb92-47eb-951d-83b1747ec2ea	2026-04-04 12:15:15.525+00	Network Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
d0ec0d22-449c-45b4-bc59-570465056163	2026-04-04 12:16:11.785+00	App Error	Connection Refused	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-16 05:00:00+00
b3ff1be3-f3ec-42b6-af0e-0a9edf3621eb	2026-04-04 12:29:03.967+00	Auth Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Riyadh (Central)	20	\N	2026-04-16 05:00:00+00
0f1782e3-3093-415f-9228-9f56283b7280	2026-04-04 12:49:22.764+00	API Failure	Connection Refused	/api/appointments	Android App	Jeddah (Western)	20	\N	2026-04-16 05:00:00+00
98e98fe4-8304-46eb-93af-656468b03c6e	2026-04-04 12:58:54.604+00	App Error	Connection Refused	/api/patients	iOS App	Madinah (Western / North-West)	10	\N	2026-04-16 05:00:00+00
bc24eb41-9ad7-454b-98d2-3983bd1cc8f9	2026-04-04 13:08:18.331+00	Auth Error	Network Error	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-16 05:00:00+00
009b1485-7eaf-46ce-ad2d-e41db21b142a	2026-04-04 13:23:11.118+00	Validation Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
5ff00ad3-a987-4f5e-8ca8-04f4101e834c	2026-04-04 13:42:22.6+00	App Error	500 Internal Server Error	/api/auth/refresh	Android App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
d850bb84-80fe-4c4e-84a4-4434226d814b	2026-04-04 13:43:30.969+00	Network Error	400 Bad Request	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
3ae159ea-3a31-487a-90d6-a63fa307b9ad	2026-04-04 14:12:12.355+00	App Error	Invalid Response Format	/api/patients	Android App	Madinah (Western / North-West)	8	\N	2026-04-16 05:00:00+00
f33921c4-e5bb-44dc-b93c-26e87e8bee79	2026-04-04 14:49:52.877+00	Timeout	500 Internal Server Error	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-16 05:00:00+00
d3574b04-cc63-490b-952c-fd4d9132e506	2026-04-04 14:50:13.15+00	Validation Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
1371e588-839d-4975-bbab-8c5cc52e5b81	2026-04-04 14:55:00.417+00	Validation Error	503 Service Unavailable	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-16 05:00:00+00
6c037382-c978-40aa-bb79-4c6d71639ded	2026-04-04 14:55:34.954+00	API Failure	Null Reference Exception - Medications	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
1aec5556-673f-4b5b-845f-f9b682e27c17	2026-04-04 15:57:11.31+00	App Error	Request Timeout	/api/patients	Android App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
e0a919ac-1331-4979-b9b9-40073010cfbe	2026-04-04 16:30:10.851+00	Auth Error	503 Service Unavailable	/api/lab-results	Android App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
e43b5373-e4b3-4145-b401-b227a597eabe	2026-04-04 16:33:07.238+00	Validation Error	Invalid Response Format	/api/prescriptions	iOS App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
38bbdc2f-9d6a-4885-9577-30b4d6b25c78	2026-04-04 16:48:06.185+00	Timeout	Connection Refused	/api/medications	iOS App	Madinah (Western / North-West)	20	\N	2026-04-16 05:00:00+00
3f84e08f-ce6c-4b1d-bc71-33eb3d0512da	2026-04-04 16:49:27.153+00	API Failure	Network Error	/api/auth/login	Android App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
42287593-c3bc-4ee9-b0de-4bc09b6e335b	2026-04-04 17:21:32.942+00	Network Error	Network Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
6df429dd-9644-4e1f-bdeb-22a5e2d1a99a	2026-04-04 17:56:48.538+00	Network Error	400 Bad Request	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-16 05:00:00+00
ed5f4bea-80cc-47af-9ea5-54ca30a75d83	2026-04-04 18:12:27.711+00	App Error	500 Internal Server Error	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
f1d69c81-7eb2-47b8-993f-99630ad94ddf	2026-04-04 18:17:52.685+00	Validation Error	500 Internal Server Error	/api/auth/refresh	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
d4f03648-9bd2-4c89-87ce-4efa1da3c5b0	2026-04-04 19:42:00.72+00	App Error	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-16 05:00:00+00
a679029d-e517-4b81-91cb-149b467d8ac3	2026-04-04 19:56:48.063+00	App Error	400 Bad Request	/api/patients	Android App	Riyadh (Central)	17	\N	2026-04-16 05:00:00+00
95956186-8382-4d63-810d-3a690d5dab2e	2026-04-04 20:06:04.314+00	Validation Error	Null Reference Exception - Medications	/api/appointments	Android App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
317e647c-9c88-4db2-8282-b1e9a3b4c897	2026-04-04 20:13:27.92+00	API Failure	Network Error	/api/prescriptions	Android App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
146adf35-6be3-46ec-830e-842de397d945	2026-04-04 20:19:13.682+00	Timeout	Connection Refused	/api/prescriptions	Android App	Riyadh (Central)	15	\N	2026-04-16 05:00:00+00
a2ee52f0-becc-4848-b2cd-3feb5194f3f7	2026-04-04 20:23:37.479+00	API Failure	Invalid Response Format	/api/notifications	Android App	Riyadh (Central)	16	\N	2026-04-16 05:00:00+00
9d6241bc-309a-4dd0-bb81-44966632c873	2026-04-04 20:48:59.811+00	Timeout	Invalid Response Format	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-16 05:00:00+00
32ceda49-392d-43dc-87ae-0354681b7057	2026-04-04 20:55:15.793+00	API Failure	Connection Refused	/api/auth/refresh	Android App	Madinah (Western / North-West)	17	\N	2026-04-16 05:00:00+00
a8cdbcad-145d-4f1f-80ac-f3d2dd75e606	2026-04-04 21:16:16.285+00	Validation Error	503 Service Unavailable	/api/notifications	iOS App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
f4dd9def-b22a-4774-836b-54d71ac68d94	2026-04-04 21:30:07.109+00	App Error	400 Bad Request	/api/appointments	iOS App	Jeddah (Western)	14	\N	2026-04-16 05:00:00+00
95784f3f-9e88-4ca5-90d4-8afc0d82bc91	2026-04-04 21:35:26.975+00	Validation Error	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Madinah (Western / North-West)	8	\N	2026-04-16 05:00:00+00
0154a5fb-ddcd-4ac0-a6bf-f150309733c6	2026-04-04 21:58:37.692+00	Validation Error	500 Internal Server Error	/api/prescriptions	iOS App	Jeddah (Western)	7	\N	2026-04-16 05:00:00+00
3cd2a5c3-1599-4e35-a7ae-f9fff2c465ce	2026-04-04 22:05:43.414+00	Timeout	503 Service Unavailable	/api/notifications	iOS App	Riyadh (Central)	20	\N	2026-04-16 05:00:00+00
5dd2559a-2a8e-43a6-9ece-a462339a9b29	2026-04-04 23:22:09.206+00	Validation Error	Network Error	/api/lab-results	iOS App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
5d355bba-266f-44f5-8558-b79c7b11a513	2026-04-04 23:22:21.201+00	Auth Error	Null Reference Exception - Medications	/api/lab-results	Android App	Jeddah (Western)	8	\N	2026-04-16 05:00:00+00
9f3d8557-38c4-433e-870f-ea0bf2ec46bd	2026-04-05 00:05:15.226+00	Auth Error	Invalid Response Format	/api/medications	Android App	Jeddah (Western)	8	\N	2026-04-16 05:00:00+00
c2824950-cccf-4f4e-ac6a-c7593215060b	2026-04-05 00:25:25.148+00	Timeout	Null Reference Exception - Medications	/api/auth/login	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
19ad7767-19d3-46cf-96f5-08bb279137d5	2026-04-05 00:28:14.694+00	App Error	Invalid Response Format	/api/auth/refresh	Android App	Riyadh (Central)	19	\N	2026-04-16 05:00:00+00
eb3de335-51e0-4a06-addf-14f7f403691b	2026-04-05 00:51:24.905+00	Validation Error	Connection Refused	/api/medications	Android App	Riyadh (Central)	18	\N	2026-04-16 05:00:00+00
f587cd76-e0ee-4451-bbb9-e990e1f8d52c	2026-04-05 01:02:07.453+00	Validation Error	400 Bad Request	/api/auth/login	iOS App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
17c30aad-2a7e-4e99-a928-28440e3b30ef	2026-04-05 01:16:54.318+00	Network Error	400 Bad Request	/api/auth/login	iOS App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
ee2f4f3b-7cec-4425-80dc-0327d264b4f3	2026-04-05 01:20:56.676+00	App Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Madinah (Western / North-West)	19	\N	2026-04-16 05:00:00+00
ab251d15-e6f6-4702-b534-56333e06f985	2026-04-05 01:47:49.376+00	Auth Error	500 Internal Server Error	/api/prescriptions	Android App	Madinah (Western / North-West)	10	\N	2026-04-16 05:00:00+00
69db9d6a-b697-40d8-8270-5eeae559a1fa	2026-04-05 02:08:00.104+00	Validation Error	Network Error	/api/notifications	Android App	Madinah (Western / North-West)	12	\N	2026-04-16 05:00:00+00
308a7707-5657-414b-9d27-e50076edba37	2026-04-05 02:12:32.97+00	App Error	Request Timeout	/api/patients	Android App	Riyadh (Central)	1	\N	2026-04-16 05:00:00+00
6790069a-95cf-4932-bbb0-f6b1ef53c17b	2026-04-05 02:38:28.061+00	Validation Error	Invalid Response Format	/api/notifications	iOS App	Jeddah (Western)	1	\N	2026-04-16 05:00:00+00
466272f3-344e-4792-9e06-c1e670c099a1	2026-04-05 02:47:31.007+00	Auth Error	400 Bad Request	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
86007ae3-fb5b-495d-8527-fec87bf3dd66	2026-04-05 02:51:22.678+00	Network Error	Invalid Response Format	/api/notifications	Android App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
694e14d4-eafe-44b8-9ab4-49cc774a8a2b	2026-04-05 02:56:50.223+00	Validation Error	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Jeddah (Western)	5	\N	2026-04-16 05:00:00+00
c3f35690-33f5-42a9-b343-90a95f372cb5	2026-04-05 03:26:19.995+00	API Failure	503 Service Unavailable	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-16 05:00:00+00
7db09b0d-8aa8-4b38-9963-607376f76c64	2026-04-05 03:39:03.795+00	Auth Error	Invalid Response Format	/api/prescriptions	Android App	Madinah (Western / North-West)	9	\N	2026-04-16 05:00:00+00
1d28428b-d416-439a-b209-e683131b8093	2026-04-05 03:45:35.47+00	Auth Error	Invalid Response Format	/api/lab-results	Android App	Riyadh (Central)	20	\N	2026-04-16 05:00:00+00
97d2f672-bfd2-4d28-bb45-2ac54ec80d60	2026-04-05 04:20:51.101+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Madinah (Western / North-West)	14	\N	2026-04-16 05:00:00+00
5e400721-2ffe-4648-9348-dc03248931a1	2026-04-05 04:39:38.722+00	Timeout	503 Service Unavailable	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
22db4d81-efa9-42f6-bd30-2fa2765e1e92	2026-04-05 04:50:41.693+00	API Failure	500 Internal Server Error	/api/prescriptions	Android App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
22ca236f-415f-4b6f-924d-2a9bd4c777b7	2026-04-05 04:55:04.396+00	Timeout	Request Timeout	/api/auth/refresh	Android App	Madinah (Western / North-West)	14	\N	2026-04-16 05:00:00+00
00ebf119-aa76-4fcc-a8c7-306f08ef3c52	2026-04-05 05:42:25.643+00	Network Error	Invalid Response Format	/api/notifications	iOS App	Jeddah (Western)	20	\N	2026-04-16 05:00:00+00
14a5e814-3408-40f9-94b1-2e55b4fc127a	2026-04-05 06:18:47.073+00	Validation Error	503 Service Unavailable	/api/prescriptions	Android App	Riyadh (Central)	15	\N	2026-04-16 05:00:00+00
52c5ae02-fc85-41c9-a79b-63bd825df8d3	2026-04-05 06:32:04.012+00	Auth Error	Request Timeout	/api/medications	iOS App	Riyadh (Central)	9	\N	2026-04-16 05:00:00+00
12fdda3d-3170-4ca8-ae6d-942e1e8f4dce	2026-04-05 07:03:53.201+00	Network Error	Network Error	/api/patients	iOS App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
5e9b9bf9-a9e1-4301-a44f-e13b78b80d35	2026-04-05 07:19:59.09+00	Timeout	Network Error	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-16 05:00:00+00
4d3bbcf3-07a9-4462-afdc-eba6df009bb4	2026-04-05 07:39:23.235+00	Auth Error	Connection Refused	/api/notifications	Android App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
a7641a56-2d17-40b2-a86d-bc5768da49a7	2026-04-05 08:30:11.543+00	Validation Error	503 Service Unavailable	/api/medications	iOS App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
3d892bad-da9e-42c7-bcb8-08d8d1cc287b	2026-04-05 08:47:42.918+00	API Failure	503 Service Unavailable	/api/patients	iOS App	Jeddah (Western)	12	\N	2026-04-16 05:00:00+00
d4d4b5eb-9000-4e35-8798-c37163bbc9a5	2026-04-05 08:50:18.299+00	Auth Error	400 Bad Request	/api/prescriptions	Android App	Riyadh (Central)	16	\N	2026-04-16 05:00:00+00
928e82b3-475d-4d89-8807-41df4417a6d5	2026-04-05 09:01:26.041+00	App Error	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Riyadh (Central)	17	\N	2026-04-16 05:00:00+00
309ad0ee-a5a9-4d6e-9aca-e17eadb1cb41	2026-04-05 09:20:58.076+00	Auth Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
dd98e1b3-59a1-4c6f-96fc-f797f09e9371	2026-04-05 09:43:34.595+00	Timeout	Invalid Response Format	/api/notifications	Android App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
c98e92fc-a8f7-4fff-865f-9554d583d23f	2026-04-05 09:51:35.454+00	Auth Error	Connection Refused	/api/auth/refresh	iOS App	Jeddah (Western)	19	\N	2026-04-16 05:00:00+00
51a638ac-f7cf-4bef-854e-c53f91aa0d7c	2026-04-05 09:51:44.756+00	Network Error	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Madinah (Western / North-West)	19	\N	2026-04-16 05:00:00+00
3a6db71c-7d05-4f9d-89ac-c13077f11eb3	2026-04-05 10:02:21.343+00	API Failure	Invalid Response Format	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
91aadd01-4bd8-4f19-8e67-0c6a449bb870	2026-04-05 10:02:28.02+00	Network Error	500 Internal Server Error	/api/prescriptions	iOS App	Jeddah (Western)	2	\N	2026-04-16 05:00:00+00
107711e1-fb92-400a-bb7d-f85f539e45ec	2026-04-05 10:41:11.864+00	API Failure	Connection Refused	/api/auth/refresh	iOS App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
98f9da4a-050b-498c-8fe7-65fcf7a38a3a	2026-04-05 10:43:59.04+00	App Error	Connection Refused	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
66f98dbe-0a5b-4ecb-b9df-51fed145c99b	2026-04-05 11:27:37.778+00	Timeout	Connection Refused	/api/patients	Android App	Madinah (Western / North-West)	4	\N	2026-04-16 05:00:00+00
a4e41984-a982-4ad8-a3c8-21bb547b6af2	2026-04-05 11:48:36.5+00	Timeout	Null Reference Exception - Medications	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
da6f55c3-f7f4-4e23-858d-d2466a4ed643	2026-04-05 12:00:09.137+00	App Error	Null Reference Exception - Medications	/api/auth/login	iOS App	Jeddah (Western)	13	\N	2026-04-16 05:00:00+00
c698a53a-cb21-4af7-8721-24a679409037	2026-04-05 12:01:57.601+00	Auth Error	Null Reference Exception - Medications	/api/medications	Android App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
48980c64-c5e8-4df1-8b67-64847516fade	2026-04-05 12:04:10.405+00	Auth Error	Invalid Response Format	/api/medications	iOS App	Madinah (Western / North-West)	18	\N	2026-04-16 05:00:00+00
e132d719-f789-4c09-8ba3-1f0823740b5d	2026-04-05 12:12:16.479+00	App Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	iOS App	Riyadh (Central)	2	\N	2026-04-16 05:00:00+00
8256a12b-fb9a-465f-bdad-d1797cf82557	2026-04-05 12:45:55.438+00	App Error	Connection Refused	/api/prescriptions	iOS App	Riyadh (Central)	11	\N	2026-04-16 05:00:00+00
d278e559-2089-4f23-a9c1-268e2398deb1	2026-04-05 13:19:44.516+00	Timeout	500 Internal Server Error	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-16 05:00:00+00
46b7bd72-8b5f-42a7-aeb0-0adfa7e7afb7	2026-04-05 13:43:14.411+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
b3d9a831-f622-4a45-aa0b-6f4cff816a7d	2026-04-05 14:06:27.307+00	App Error	Network Error	/api/prescriptions	Android App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
2942574a-f9f4-4126-b0eb-59f61246c8ce	2026-04-05 14:07:39.733+00	App Error	Network Error	/api/prescriptions	Android App	Riyadh (Central)	4	\N	2026-04-16 05:00:00+00
d6a73ba4-49ba-4e00-84c5-1586c09dcb16	2026-04-05 14:11:14.748+00	Timeout	Network Error	/api/auth/login	iOS App	Madinah (Western / North-West)	6	\N	2026-04-16 05:00:00+00
f5b51b1a-e088-42a1-bf2d-9472446f1b7f	2026-04-05 14:31:39.909+00	API Failure	Connection Refused	/api/auth/refresh	iOS App	Madinah (Western / North-West)	14	\N	2026-04-16 05:00:00+00
2ce3ed21-7b1c-411a-8b35-f9bc522d2f99	2026-04-05 15:11:57.092+00	Auth Error	400 Bad Request	/api/patients	Android App	Jeddah (Western)	17	\N	2026-04-16 05:00:00+00
8f3143db-4070-465e-89da-7766cb6cda75	2026-04-05 15:48:14.266+00	Timeout	503 Service Unavailable	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-16 05:00:00+00
8f1eade8-b040-4a8e-8ced-a52af774afd7	2026-04-05 15:49:02.175+00	Timeout	Request Timeout	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-16 05:00:00+00
3649201c-2926-4686-b18e-1d2d3a29674a	2026-04-05 16:10:16.469+00	Timeout	Null Reference Exception - Medications	/api/auth/login	iOS App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
f13d3e08-0f05-4803-b600-acf0687e1ef3	2026-04-05 16:30:42.691+00	Auth Error	500 Internal Server Error	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
0007f934-d30d-429f-9e7b-3dd0faa2d1b7	2026-04-05 16:38:41.272+00	Validation Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Jeddah (Western)	20	\N	2026-04-16 05:00:00+00
d864716d-6487-4886-87c6-e9ddcf7e5427	2026-04-05 17:04:30.33+00	Timeout	500 Internal Server Error	/api/notifications	Android App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
ad5f543e-c567-4e4b-8202-4c4d665cbc49	2026-04-05 17:20:34.015+00	Validation Error	503 Service Unavailable	/api/medications	iOS App	Jeddah (Western)	18	\N	2026-04-16 05:00:00+00
8b55bcd2-60a5-4b52-9fa0-c2a2225d5899	2026-04-05 18:10:42.674+00	Auth Error	400 Bad Request	/api/notifications	Android App	Madinah (Western / North-West)	10	\N	2026-04-16 05:00:00+00
31dce794-cf99-4e8d-a149-247463e5648a	2026-04-05 18:34:47.244+00	Timeout	500 Internal Server Error	/api/appointments	iOS App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
67e3e8a2-4342-4fb0-921f-8535cb203902	2026-04-05 18:53:41.1+00	Timeout	Network Error	/api/auth/login	Android App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
cee7e32f-8618-4753-aa1d-82e0ee568ce6	2026-04-05 19:27:56.292+00	Validation Error	Network Error	/api/medications	iOS App	Madinah (Western / North-West)	1	\N	2026-04-16 05:00:00+00
5dcb1f79-c103-486a-9595-f546072d970b	2026-04-05 19:51:47.293+00	Network Error	503 Service Unavailable	/api/medications	iOS App	Riyadh (Central)	11	\N	2026-04-16 05:00:00+00
f0bd9185-ab3b-4ce9-94ca-8420d9ba1c5d	2026-04-05 20:08:35.497+00	Timeout	Connection Refused	/api/notifications	Android App	Madinah (Western / North-West)	19	\N	2026-04-16 05:00:00+00
aa154461-8099-40ce-aa2b-9605263c0c1e	2026-04-05 20:43:32.049+00	Auth Error	Invalid Response Format	/api/auth/login	iOS App	Jeddah (Western)	5	\N	2026-04-16 05:00:00+00
8a7d1d94-43ba-46dd-ba8e-33a3ea2d12b2	2026-04-05 20:50:24.776+00	Timeout	Network Error	/api/medications	iOS App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
208c050b-2c49-4943-9e7b-e530b4bcaeef	2026-04-05 21:01:03.639+00	Timeout	Invalid Response Format	/api/appointments	iOS App	Madinah (Western / North-West)	9	\N	2026-04-16 05:00:00+00
46a7108a-8723-4728-a86e-c3c6f9229222	2026-04-05 21:30:27.668+00	API Failure	Null Reference Exception - Medications	/api/auth/refresh	Android App	Jeddah (Western)	9	\N	2026-04-16 05:00:00+00
3355a81c-d355-4473-bc87-267c9927c3fe	2026-04-05 21:39:08.646+00	Timeout	Connection Refused	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
281410f7-7730-4979-8468-85bccf54d70d	2026-04-05 21:53:52.904+00	Timeout	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Madinah (Western / North-West)	14	\N	2026-04-16 05:00:00+00
0138ee56-e919-476a-8285-4adb518fcbaa	2026-04-05 22:05:29.884+00	API Failure	503 Service Unavailable	/api/auth/login	Android App	Jeddah (Western)	20	\N	2026-04-16 05:00:00+00
2eb4266b-3024-45cf-99ed-b608396afad7	2026-04-05 22:11:02.233+00	App Error	400 Bad Request	/api/prescriptions	Android App	Madinah (Western / North-West)	1	\N	2026-04-16 05:00:00+00
01442203-1ba9-4a55-bd50-3ecb3cc2f641	2026-04-05 22:12:03.721+00	Auth Error	Invalid Token - /api/auth/refresh	/api/patients	Android App	Madinah (Western / North-West)	8	\N	2026-04-16 05:00:00+00
c9c9f092-8763-4e39-9662-3790a659b040	2026-04-05 22:27:59.858+00	API Failure	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
8569f377-4340-4b57-96a7-fc18f8b7fae7	2026-04-05 22:37:21.311+00	Auth Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Jeddah (Western)	11	\N	2026-04-16 05:00:00+00
b6dfdda9-64a7-417b-851c-9eef093512f6	2026-04-05 22:54:49.598+00	Timeout	Network Error	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-16 05:00:00+00
dd2a302a-60c6-4803-bba5-6cb9db3ab90a	2026-04-05 23:17:06.424+00	Auth Error	400 Bad Request	/api/notifications	iOS App	Madinah (Western / North-West)	7	\N	2026-04-16 05:00:00+00
1c93a463-1b1e-4ad2-8f39-2292bb04d966	2026-04-06 00:28:46.419+00	Timeout	Network Error	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-16 05:00:00+00
b26727b6-b7c7-4edb-9df6-cb6bf6cef10b	2026-04-06 00:41:50.615+00	Network Error	Invalid Response Format	/api/auth/login	Android App	Madinah (Western / North-West)	1	\N	2026-04-16 05:00:00+00
8fcb435a-13a1-4a3c-b583-0d89a7424d1e	2026-04-06 00:45:07.375+00	API Failure	Null Reference Exception - Medications	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-16 05:00:00+00
157473d1-d569-4e18-8f7e-b5e90b503a15	2026-04-06 01:05:23.958+00	Auth Error	503 Service Unavailable	/api/auth/login	iOS App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
f62e2da6-db53-4e6c-bd81-69e64240e889	2026-04-06 01:15:06.602+00	Auth Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Riyadh (Central)	1	\N	2026-04-16 05:00:00+00
ce833c9c-5371-46d8-b3d5-b6f31d622e49	2026-04-06 01:42:22.488+00	Auth Error	Connection Refused	/api/auth/refresh	Android App	Riyadh (Central)	11	\N	2026-04-16 05:00:00+00
9a8b11b8-c157-4c90-a664-5f8169df0a54	2026-04-06 02:28:13.655+00	Validation Error	503 Service Unavailable	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-16 05:00:00+00
c020b52a-6d69-4a86-a329-00fd0eb5be30	2026-04-06 02:29:47.313+00	Validation Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
0a7b58d9-18db-487f-b846-b313d3d08e53	2026-04-06 02:38:12.635+00	Validation Error	400 Bad Request	/api/patients	iOS App	Jeddah (Western)	13	\N	2026-04-16 05:00:00+00
45a3715f-d6a9-4506-8bb9-1351308daac4	2026-04-06 02:51:04.277+00	App Error	503 Service Unavailable	/api/notifications	iOS App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
a98eeef3-ae1b-4efb-b364-bc94ff163a4d	2026-04-06 03:09:08.52+00	Network Error	400 Bad Request	/api/notifications	Android App	Riyadh (Central)	11	\N	2026-04-16 05:00:00+00
a9c52d35-05eb-495c-998a-a3d873deae9f	2026-04-06 03:27:28.54+00	Timeout	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
cc470b47-f0bf-451f-82c6-82218d7d052d	2026-04-06 03:39:48.146+00	App Error	Invalid Response Format	/api/notifications	Android App	Jeddah (Western)	12	\N	2026-04-16 05:00:00+00
98476727-6fb4-4cdc-b5b4-5d5faf637aff	2026-04-06 03:52:32.318+00	Timeout	503 Service Unavailable	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
11a6d902-3a6b-4268-91dc-10a61627b5c8	2026-04-06 04:07:43.946+00	App Error	Network Error	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
b018b440-fc7f-4f2f-93a6-f3272855e0e0	2026-04-06 04:20:42.893+00	App Error	Null Reference Exception - Medications	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
4b5f5b03-66d2-40f8-a7f5-c5a971ee8f63	2026-04-06 04:49:56.452+00	API Failure	500 Internal Server Error	/api/notifications	Android App	Jeddah (Western)	7	\N	2026-04-16 05:00:00+00
428f0162-faea-4104-ba1d-bc2ddc739ad5	2026-04-06 05:10:20.021+00	Auth Error	400 Bad Request	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-16 05:00:00+00
471e8d76-b264-44db-9928-e1d5926e5a4e	2026-04-06 05:10:45.744+00	App Error	Null Reference Exception - Medications	/api/notifications	iOS App	Madinah (Western / North-West)	19	\N	2026-04-16 05:00:00+00
fe75eacc-e1a8-4e87-96b8-996e3372efcc	2026-04-06 05:12:23.018+00	App Error	500 Internal Server Error	/api/appointments	Android App	Riyadh (Central)	19	\N	2026-04-16 05:00:00+00
8cdaca25-3d1d-477e-90ce-37aae4b4f275	2026-04-06 05:16:11.362+00	Timeout	Request Timeout	/api/appointments	Android App	Riyadh (Central)	1	\N	2026-04-16 05:00:00+00
dab0f584-ea14-4620-8acf-a63c4232a169	2026-04-06 05:18:24.125+00	Timeout	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Riyadh (Central)	20	\N	2026-04-16 05:00:00+00
56521082-7739-44e5-b25a-24b84c18f304	2026-04-06 05:23:14.832+00	Validation Error	Request Timeout	/api/appointments	Android App	Jeddah (Western)	18	\N	2026-04-16 05:00:00+00
843101a2-f7c7-409f-98c4-94b7b0692d7d	2026-04-06 05:39:47.854+00	API Failure	Invalid Response Format	/api/patients	iOS App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
302e8a73-3215-4b9c-91d6-874923bfa621	2026-04-06 05:56:19.72+00	Timeout	503 Service Unavailable	/api/auth/refresh	Android App	Riyadh (Central)	2	\N	2026-04-16 05:00:00+00
1f3490a4-9beb-4c95-9990-d3e525bbf3a3	2026-04-06 06:07:52.37+00	App Error	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-16 05:00:00+00
5ca72124-37ae-4d68-ad5d-4f91bd2e60cf	2026-04-06 07:01:16.154+00	App Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Jeddah (Western)	13	\N	2026-04-16 05:00:00+00
b21ee38d-2286-43d0-9299-8ffb7ae013eb	2026-04-06 07:47:25.808+00	Network Error	Invalid Response Format	/api/appointments	iOS App	Jeddah (Western)	12	\N	2026-04-16 05:00:00+00
422ecf4e-7bcb-4b0b-8ab3-ff9a23a45feb	2026-04-06 07:52:15.777+00	API Failure	Network Error	/api/auth/refresh	Android App	Madinah (Western / North-West)	19	\N	2026-04-16 05:00:00+00
22352b2d-e9a3-48ca-a405-179400197c00	2026-04-06 07:53:47.888+00	Validation Error	503 Service Unavailable	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-16 05:00:00+00
2d4591b6-4ea8-405e-827c-905c82fa78a1	2026-04-06 08:03:53.59+00	API Failure	400 Bad Request	/api/notifications	Android App	Riyadh (Central)	11	\N	2026-04-16 05:00:00+00
bdf6e47e-d23c-4f8f-b59f-7171d2463d93	2026-04-06 08:27:54.154+00	API Failure	Null Reference Exception - Medications	/api/patients	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
2ac8295a-974d-4c1c-b80a-64fd20227b54	2026-04-06 08:42:55.154+00	Timeout	500 Internal Server Error	/api/appointments	Android App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
b03ab3d1-7507-4910-9ba9-56aa5fb5c5c7	2026-04-06 08:52:06.102+00	Auth Error	Null Reference Exception - Medications	/api/notifications	iOS App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
fdc6aebc-771e-4752-8f8c-5c800f0e38df	2026-04-06 08:52:23.859+00	API Failure	Invalid Response Format	/api/notifications	iOS App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
ae420eff-bbd8-4fd0-bb40-1546f9443c6e	2026-04-06 08:55:57.729+00	Network Error	400 Bad Request	/api/auth/refresh	Android App	Riyadh (Central)	18	\N	2026-04-16 05:00:00+00
6b4595b4-c057-45b9-bad2-06a525e2416d	2026-04-06 09:43:29.246+00	Timeout	Invalid Response Format	/api/auth/login	iOS App	Riyadh (Central)	13	\N	2026-04-16 05:00:00+00
09254c06-55f4-4da6-a2ad-b749c72e07cc	2026-04-06 10:01:57.902+00	API Failure	Connection Refused	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-16 05:00:00+00
130f51e9-1cf5-466f-9897-a5b7896e1450	2026-04-06 10:25:14.582+00	Auth Error	Connection Refused	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
da8aa450-ecc7-4b9e-85f9-192084bcf06b	2026-04-06 10:32:14.432+00	Auth Error	Null Reference Exception - Medications	/api/prescriptions	Android App	Madinah (Western / North-West)	13	\N	2026-04-16 05:00:00+00
d134c325-3795-4762-a9a6-60217da11465	2026-04-06 10:32:50.263+00	API Failure	503 Service Unavailable	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-16 05:00:00+00
ca1fb1be-554f-4acb-9f1f-73b2a15e4c8c	2026-04-06 10:32:52.458+00	Timeout	Network Error	/api/auth/login	iOS App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
46ff3d2c-292d-416d-b727-ca6808fb4465	2026-04-06 11:06:52.628+00	Validation Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
113e5793-5492-4bb1-a541-bc19a77c3186	2026-04-06 11:31:09.648+00	App Error	Invalid Response Format	/api/notifications	Android App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
00df5f37-7566-4254-b6d4-b2a53b2e83f0	2026-04-06 12:14:44.711+00	Network Error	Request Timeout	/api/patients	iOS App	Madinah (Western / North-West)	1	\N	2026-04-16 05:00:00+00
a0077ce4-3f60-4d12-a2ca-7212f8104bf1	2026-04-06 13:46:09.113+00	Network Error	Network Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-16 05:00:00+00
452962bc-0b2d-4e5b-8e41-d2c6565866e9	2026-04-06 14:12:16.268+00	Auth Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Riyadh (Central)	7	\N	2026-04-16 05:00:00+00
281c446e-4e40-45b4-a491-ffdc0a36257b	2026-04-06 15:01:36.533+00	Auth Error	Request Timeout	/api/auth/login	Android App	Jeddah (Western)	10	\N	2026-04-16 05:00:00+00
04a7b397-45c6-45ae-8174-3b452256f6f4	2026-04-06 15:07:47.438+00	Network Error	Connection Refused	/api/medications	iOS App	Riyadh (Central)	17	\N	2026-04-16 05:00:00+00
06715886-dcad-4d62-aefa-ee98ab78bb83	2026-04-06 15:36:43.696+00	App Error	Null Reference Exception - Medications	/api/lab-results	Android App	Madinah (Western / North-West)	20	\N	2026-04-16 05:00:00+00
2d57d935-f3a5-4239-94b5-cea4f98d968f	2026-04-06 16:19:15.487+00	Network Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
18b182aa-68af-4bba-801c-0826adda2d60	2026-04-06 16:20:06.332+00	Validation Error	Request Timeout	/api/notifications	Android App	Riyadh (Central)	16	\N	2026-04-16 05:00:00+00
a3848b38-a66f-4446-bed8-24a9ae6bd52a	2026-04-06 16:29:48.117+00	Validation Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-16 05:00:00+00
af87adc9-bf1a-4209-a330-c24f5d906a66	2026-04-06 17:05:11.495+00	Auth Error	500 Internal Server Error	/api/appointments	iOS App	Jeddah (Western)	20	\N	2026-04-16 05:00:00+00
3388d0e2-a2ad-4dc5-ab1c-d1c7655eca3f	2026-04-06 17:27:45.488+00	App Error	500 Internal Server Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
b170fcb5-9404-45d4-8c88-ce48610d490d	2026-04-06 18:03:59.374+00	Validation Error	Connection Refused	/api/lab-results	iOS App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
38a1a05e-6202-41bd-87e9-f49344a51183	2026-04-06 18:50:27.706+00	Network Error	503 Service Unavailable	/api/lab-results	iOS App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
14d72945-d43e-4b1f-8611-092985cdc590	2026-04-06 19:34:06.873+00	API Failure	Null Reference Exception - Medications	/api/notifications	Android App	Madinah (Western / North-West)	13	\N	2026-04-16 05:00:00+00
fbb41b21-fab1-40dd-a16c-ec9029e731cb	2026-04-06 20:15:26.975+00	Auth Error	Connection Refused	/api/medications	iOS App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
244ff852-09c8-4352-ac33-1b9a752885ff	2026-04-06 20:20:46.686+00	Timeout	500 Internal Server Error	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
c440c0e5-37c7-4b8d-a3c6-067ad05b9d15	2026-04-06 20:25:39.042+00	App Error	Network Error	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
89f8ae84-6983-4773-aaf1-3432d46acda3	2026-04-06 20:38:49.768+00	API Failure	Invalid Response Format	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
e4c06678-92ff-42c3-a738-166c13e57118	2026-04-06 20:39:18.058+00	Validation Error	Invalid Response Format	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
00394259-000a-4644-923c-f30554efdd76	2026-04-06 21:07:32.434+00	API Failure	Null Reference Exception - Medications	/api/auth/login	Android App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
f0557f5e-57d7-4928-9399-ee3588862819	2026-04-06 21:18:25.034+00	Network Error	Null Reference Exception - Medications	/api/auth/login	Android App	Madinah (Western / North-West)	14	\N	2026-04-16 05:00:00+00
dffe104c-dfc1-4790-b3b8-d2a8ce16d561	2026-04-06 21:53:49.212+00	App Error	Invalid Token - /api/auth/refresh	/api/patients	Android App	Madinah (Western / North-West)	12	\N	2026-04-16 05:00:00+00
1ec68bcd-e0bc-4d2a-b3be-45a3fe8e609e	2026-04-06 22:27:45.418+00	App Error	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
860985d7-120b-42dc-94ad-0ddf47397cca	2026-04-06 22:32:37.896+00	App Error	Invalid Response Format	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-16 05:00:00+00
f7ac166d-8625-4261-afc2-4706c9cbcd56	2026-04-06 22:34:37.081+00	API Failure	400 Bad Request	/api/prescriptions	Android App	Jeddah (Western)	1	\N	2026-04-16 05:00:00+00
1ebceaca-e903-49da-bd69-d268b29a6dfe	2026-04-06 23:12:20.807+00	Timeout	Connection Refused	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
ca94627c-ff2a-4885-9f0c-ba1895cb05a5	2026-04-06 23:16:41.339+00	Network Error	Request Timeout	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-16 05:00:00+00
be649856-9bac-4a67-bcc3-4ef49c35cb0a	2026-04-06 23:52:43.9+00	Timeout	Invalid Response Format	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
71db7724-798c-4086-bd4f-17124b1a94c3	2026-04-06 23:55:30.607+00	App Error	Request Timeout	/api/patients	Android App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
738a3257-e04f-4c15-b0f2-e3fb70789a88	2026-04-07 00:51:46.218+00	Auth Error	Invalid Response Format	/api/prescriptions	iOS App	Riyadh (Central)	19	\N	2026-04-16 05:00:00+00
94c125a6-3e92-4d60-95c8-9d30d3ab676b	2026-04-07 01:18:34.343+00	App Error	500 Internal Server Error	/api/auth/login	Android App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
4e0554b0-ccf1-4bde-826c-5129c094126b	2026-04-07 01:25:19.745+00	Timeout	400 Bad Request	/api/notifications	Android App	Riyadh (Central)	2	\N	2026-04-16 05:00:00+00
b232db27-f471-4551-a661-e760f0468a2e	2026-04-07 01:32:31.672+00	Auth Error	503 Service Unavailable	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
618d96d1-f956-4418-976d-27cdc9e1e7b9	2026-04-07 01:32:41.746+00	App Error	Request Timeout	/api/appointments	Android App	Jeddah (Western)	5	\N	2026-04-16 05:00:00+00
e5eea1da-66e3-4838-bcf3-8e162d120cac	2026-04-07 01:53:37.853+00	App Error	Request Timeout	/api/appointments	Android App	Madinah (Western / North-West)	7	\N	2026-04-16 05:00:00+00
0dad5cb1-af41-4a01-afe7-3c1999fbc83f	2026-04-07 02:24:58.911+00	Network Error	Request Timeout	/api/prescriptions	Android App	Madinah (Western / North-West)	17	\N	2026-04-16 05:00:00+00
5dbe756c-1a30-4ef1-8ef3-2d4d2d7089bf	2026-04-07 02:42:11.399+00	Auth Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Madinah (Western / North-West)	8	\N	2026-04-16 05:00:00+00
0e5d0e17-7232-4c1a-aa6c-262f715ae3c7	2026-04-07 03:11:07.635+00	Auth Error	Request Timeout	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-16 05:00:00+00
80e27288-2620-490d-acb5-39f74a86afd7	2026-04-07 03:20:27.803+00	Network Error	503 Service Unavailable	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
e52dec69-bef5-4f2d-b509-597bd8a05a78	2026-04-07 03:23:55.059+00	Timeout	400 Bad Request	/api/auth/login	iOS App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
6e5ce9ee-3910-4144-94cc-51150034ca6f	2026-04-07 03:25:04.202+00	Timeout	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Jeddah (Western)	2	\N	2026-04-16 05:00:00+00
5909a6c9-5cce-49ea-af6f-a878a35c7572	2026-04-07 03:40:59.547+00	Timeout	Connection Refused	/api/medications	iOS App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
6940f4bb-a6a1-44c7-90b6-4928853f8835	2026-04-07 03:45:29.925+00	Timeout	Network Error	/api/auth/login	Android App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
1571a702-1185-4c2b-a91e-03d2e53ea1b6	2026-04-07 04:05:21.687+00	Timeout	Null Reference Exception - Medications	/api/auth/login	Android App	Riyadh (Central)	13	\N	2026-04-16 05:00:00+00
3e4cfad9-9075-4be9-b369-fb148753677f	2026-04-07 04:16:16.592+00	Auth Error	503 Service Unavailable	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-16 05:00:00+00
e0deaf25-7c41-491c-95b2-4dc61f2da681	2026-04-07 04:27:00.245+00	Timeout	Request Timeout	/api/medications	Android App	Riyadh (Central)	13	\N	2026-04-16 05:00:00+00
36333ba7-6138-4165-9595-0b9b6605603e	2026-04-07 04:28:16.895+00	App Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
2555d545-c024-4fb7-a809-f48ae7af9666	2026-04-07 04:34:33.591+00	API Failure	400 Bad Request	/api/medications	Android App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
50ba358f-bc6d-4d70-b60d-cc1b6b7595c6	2026-04-07 04:57:07.465+00	App Error	Network Error	/api/notifications	iOS App	Jeddah (Western)	5	\N	2026-04-16 05:00:00+00
eb57d809-4d16-498b-9163-6c3085742219	2026-04-07 05:13:25.682+00	API Failure	Invalid Response Format	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
2ac17fe4-e306-4c26-84d5-27c43be9cc8d	2026-04-07 05:19:44.375+00	Timeout	Network Error	/api/prescriptions	iOS App	Madinah (Western / North-West)	8	\N	2026-04-16 05:00:00+00
3146b224-f370-4567-9eb6-c5a40e87e62e	2026-04-07 05:26:27.848+00	Validation Error	Network Error	/api/appointments	Android App	Madinah (Western / North-West)	14	\N	2026-04-16 05:00:00+00
efcbe20b-62d3-4c4a-af69-27adcf41fdf2	2026-04-07 06:28:01.134+00	Validation Error	400 Bad Request	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-16 05:00:00+00
e9080dce-17ff-48b9-ab1b-9b72119a07b9	2026-04-07 06:34:30.632+00	Auth Error	503 Service Unavailable	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-16 05:00:00+00
e458411b-a919-4695-acd4-406ebf49fda8	2026-04-07 06:36:51.205+00	Validation Error	500 Internal Server Error	/api/patients	Android App	Jeddah (Western)	7	\N	2026-04-16 05:00:00+00
11d4377a-2639-41b2-9362-320eb055df09	2026-04-07 06:44:58.993+00	API Failure	400 Bad Request	/api/auth/refresh	Android App	Madinah (Western / North-West)	13	\N	2026-04-16 05:00:00+00
ac630493-1999-496e-ba35-b24281c01eb7	2026-04-07 07:05:10.254+00	API Failure	400 Bad Request	/api/auth/refresh	Android App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
99fa1c17-d263-4c15-a869-25622437746a	2026-04-07 07:23:50.392+00	Auth Error	Network Error	/api/prescriptions	Android App	Riyadh (Central)	10	\N	2026-04-16 05:00:00+00
bed1771e-f0c2-4fd7-ae67-b54f1d9f9109	2026-04-07 08:01:13.787+00	API Failure	Request Timeout	/api/auth/login	iOS App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
4b7d6727-be2d-432f-9ef9-6266fe6cf11d	2026-04-07 08:10:22.194+00	App Error	503 Service Unavailable	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
aa535854-edfa-4ed7-bfdd-402cea558599	2026-04-07 08:16:49.1+00	Network Error	500 Internal Server Error	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
5d1f0153-851a-475a-97cd-4cea9b12926e	2026-04-07 08:26:34.205+00	API Failure	Null Reference Exception - Medications	/api/appointments	Android App	Riyadh (Central)	18	\N	2026-04-16 05:00:00+00
4f753e7b-cf86-4d0c-b2a7-31d4c82110ef	2026-04-07 08:47:58.911+00	App Error	400 Bad Request	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
3951e82e-b9af-4269-bcd5-6d5e1248c660	2026-04-07 08:48:33.125+00	Validation Error	500 Internal Server Error	/api/auth/login	Android App	Jeddah (Western)	12	\N	2026-04-16 05:00:00+00
2b4d7075-ad0f-43f6-ba3f-7084a3af76e4	2026-04-07 09:10:24.312+00	Validation Error	400 Bad Request	/api/appointments	Android App	Jeddah (Western)	12	\N	2026-04-16 05:00:00+00
2a2cf07c-3b39-4237-9ede-9667e61f1950	2026-04-07 09:12:25.734+00	API Failure	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
695e107f-bf24-4263-8858-dc215035f5d4	2026-04-07 09:50:04.159+00	Validation Error	Network Error	/api/medications	iOS App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
fdd4e3c2-d8c9-4c75-ac9e-949adddc2bcd	2026-04-07 10:02:50.844+00	Validation Error	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Riyadh (Central)	9	\N	2026-04-16 05:00:00+00
13a2595e-5e4e-42d5-98fc-5984e67c2794	2026-04-07 10:17:34.511+00	Auth Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Jeddah (Western)	10	\N	2026-04-16 05:00:00+00
837d6247-74cb-4a9e-9103-8f774e1b87de	2026-04-07 10:20:38.327+00	API Failure	Request Timeout	/api/auth/refresh	iOS App	Madinah (Western / North-West)	20	\N	2026-04-16 05:00:00+00
c21dd9a2-790a-4f3e-a9c5-f6efba9a4611	2026-04-07 10:22:29.812+00	Validation Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
a551a2df-f8f9-4689-a113-5d5b606e8ace	2026-04-07 10:50:04.676+00	App Error	500 Internal Server Error	/api/auth/login	iOS App	Riyadh (Central)	13	\N	2026-04-16 05:00:00+00
d2106f0b-0330-4624-8605-0c96b2ff33ef	2026-04-07 10:50:20.664+00	Network Error	400 Bad Request	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
26ecca37-7b2c-44c0-adf2-bcbeda1e766d	2026-04-07 10:58:36.094+00	Validation Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Jeddah (Western)	5	\N	2026-04-16 05:00:00+00
6fbfeec4-3fa0-4752-b7fd-f4d350241c2c	2026-04-07 11:12:58.863+00	App Error	Connection Refused	/api/prescriptions	iOS App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
58671563-1d13-4909-96fc-46356081f058	2026-04-07 11:27:30.158+00	Network Error	Connection Refused	/api/appointments	iOS App	Jeddah (Western)	10	\N	2026-04-16 05:00:00+00
a55d3fb9-d4fc-453d-9eae-6cb61e2613d5	2026-04-07 12:23:33.513+00	API Failure	Connection Refused	/api/notifications	iOS App	Madinah (Western / North-West)	9	\N	2026-04-16 05:00:00+00
acbc72ac-be72-44d9-8adb-e81c064664fe	2026-04-07 12:32:23.056+00	Validation Error	500 Internal Server Error	/api/notifications	Android App	Riyadh (Central)	18	\N	2026-04-16 05:00:00+00
7af33b71-d20a-4953-a012-6f1113894dde	2026-04-07 12:48:47.606+00	Timeout	503 Service Unavailable	/api/notifications	Android App	Jeddah (Western)	2	\N	2026-04-16 05:00:00+00
a48d6ab0-c8df-4c28-98d2-c8f7574f23f3	2026-04-07 13:30:50.253+00	Auth Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
3878d85a-aaa2-4586-8578-bd3776e1af81	2026-04-07 14:06:25.538+00	Auth Error	Invalid Response Format	/api/auth/login	iOS App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
f418df34-e246-4ff3-b893-7fa52d2de3fb	2026-04-07 14:47:12.826+00	Network Error	Connection Refused	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-16 05:00:00+00
00dc68be-a003-45a7-ae75-2f514eae6063	2026-04-07 15:28:16.513+00	Timeout	Invalid Response Format	/api/appointments	iOS App	Riyadh (Central)	16	\N	2026-04-16 05:00:00+00
313cea18-0c6a-4cab-9fcf-5e24ff4eb0a8	2026-04-07 15:30:12.481+00	Validation Error	Null Reference Exception - Medications	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-16 05:00:00+00
947e75b0-e3bd-401b-b99d-e382e8ca8981	2026-04-07 15:41:55.12+00	Auth Error	Request Timeout	/api/medications	iOS App	Riyadh (Central)	17	\N	2026-04-16 05:00:00+00
e16852a8-f0ef-477a-b2e1-750f1d2c9020	2026-04-07 15:58:43.861+00	Timeout	Connection Refused	/api/medications	Android App	Riyadh (Central)	11	\N	2026-04-16 05:00:00+00
6cd36679-c44c-4e5c-8830-d184a9644c5a	2026-04-07 16:21:32.465+00	Network Error	Null Reference Exception - Medications	/api/auth/login	iOS App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
9883a0f7-f8db-4294-972f-96bfcc7b846d	2026-04-07 16:46:04.215+00	Validation Error	500 Internal Server Error	/api/auth/login	iOS App	Madinah (Western / North-West)	9	\N	2026-04-16 05:00:00+00
3c5f03de-b843-4aa4-809c-3640ad9d6964	2026-04-07 16:47:25.837+00	Network Error	Invalid Response Format	/api/patients	iOS App	Madinah (Western / North-West)	19	\N	2026-04-16 05:00:00+00
b5e0304a-92fa-499f-8306-fd85b8d9c2b4	2026-04-07 17:02:38.857+00	Auth Error	Invalid Response Format	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-16 05:00:00+00
87390268-e86a-4e03-bace-118ec17972f7	2026-04-07 17:03:47.222+00	Timeout	500 Internal Server Error	/api/appointments	iOS App	Riyadh (Central)	20	\N	2026-04-16 05:00:00+00
6afa0fe3-654d-4adb-bbf9-134fccd9620e	2026-04-07 17:04:11.132+00	App Error	500 Internal Server Error	/api/notifications	iOS App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
7c2e0e3d-98d0-4127-9670-5d20803f6244	2026-04-07 17:22:55.304+00	API Failure	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-16 05:00:00+00
f0267bf7-c981-4bbb-a268-c6c703d234df	2026-04-07 17:27:56.656+00	Auth Error	500 Internal Server Error	/api/auth/refresh	iOS App	Jeddah (Western)	18	\N	2026-04-16 05:00:00+00
3a9c4a4e-b176-49a2-9f5a-584ebd41d06e	2026-04-07 17:42:36.509+00	Timeout	503 Service Unavailable	/api/lab-results	Android App	Madinah (Western / North-West)	10	\N	2026-04-16 05:00:00+00
663de45a-0bcc-4073-b869-b8fa53d707f5	2026-04-07 17:45:51.597+00	App Error	Invalid Response Format	/api/medications	iOS App	Jeddah (Western)	9	\N	2026-04-16 05:00:00+00
1aff0512-4056-4c2c-98c3-ab4c0b06c6e6	2026-04-07 17:59:05.016+00	Network Error	Request Timeout	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
051a17c3-4b0e-40a7-aa7b-94b6d406ecb5	2026-04-07 18:05:06.193+00	Timeout	400 Bad Request	/api/appointments	iOS App	Madinah (Western / North-West)	4	\N	2026-04-16 05:00:00+00
88a29de4-d445-421f-b492-e9ec28f577d2	2026-04-07 18:32:49.033+00	Auth Error	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
984e8549-1479-421c-86e1-07b6f3ff746d	2026-04-07 19:28:31.18+00	Validation Error	Invalid Response Format	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-16 05:00:00+00
3224f99e-b7fa-41ad-86d1-8b74cb964a12	2026-04-07 19:45:21.688+00	Auth Error	400 Bad Request	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-16 05:00:00+00
77d27cac-2981-4e9f-b429-c1320fa9fc63	2026-04-07 20:02:03.038+00	API Failure	503 Service Unavailable	/api/prescriptions	iOS App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
603f5125-d153-408b-a3d5-b7c399418f2d	2026-04-07 20:16:28.051+00	Network Error	400 Bad Request	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-16 05:00:00+00
8c2aa027-7341-4368-ad68-eb0ecf9c74dc	2026-04-07 20:19:55.832+00	Network Error	Request Timeout	/api/appointments	iOS App	Riyadh (Central)	11	\N	2026-04-16 05:00:00+00
0258b9c9-2690-4972-ad18-302ef91c68f5	2026-04-07 20:39:48.49+00	Network Error	Invalid Response Format	/api/lab-results	iOS App	Madinah (Western / North-West)	20	\N	2026-04-16 05:00:00+00
dda81bc1-dc0e-4343-921c-5910d6d925c5	2026-04-07 20:47:06.857+00	Network Error	503 Service Unavailable	/api/lab-results	Android App	Riyadh (Central)	6	\N	2026-04-16 05:00:00+00
757cf0b1-9bff-4868-a16d-d569e6473656	2026-04-07 22:21:33.302+00	Network Error	Network Error	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
4e13b080-9fc4-4a3a-8890-151d7fd393dd	2026-04-07 23:15:33.598+00	Network Error	400 Bad Request	/api/prescriptions	Android App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
c4e2ec77-b77f-467e-9b5f-54b52b5902fc	2026-04-08 00:03:30.893+00	Timeout	Connection Refused	/api/auth/refresh	Android App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
d262318c-f01c-40db-a95e-21c83d44f33f	2026-04-08 00:40:18.87+00	Network Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Madinah (Western / North-West)	12	\N	2026-04-16 05:00:00+00
0335c65c-2b56-4d39-98dd-1d74c64723b7	2026-04-08 00:52:09.441+00	API Failure	Request Timeout	/api/medications	Android App	Madinah (Western / North-West)	4	\N	2026-04-16 05:00:00+00
f3b863e7-5e07-4dc4-a4b1-1c537919a6ff	2026-04-08 01:45:14.801+00	Validation Error	Network Error	/api/auth/refresh	iOS App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
4d559ea7-000a-4399-ba34-544a767f0160	2026-04-08 02:18:00.029+00	App Error	Network Error	/api/prescriptions	Android App	Riyadh (Central)	9	\N	2026-04-16 05:00:00+00
fd540ae9-95d3-43bc-9fab-877d2e983067	2026-04-08 02:25:11.141+00	Auth Error	Network Error	/api/notifications	Android App	Madinah (Western / North-West)	17	\N	2026-04-16 05:00:00+00
5b32d811-a51c-4bba-b9f4-3dc3278a7fc2	2026-04-08 03:09:46.791+00	Auth Error	500 Internal Server Error	/api/auth/refresh	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
ebedbf29-fd15-4648-8f7e-4c83a8969487	2026-04-08 03:26:36.927+00	Auth Error	400 Bad Request	/api/auth/login	iOS App	Madinah (Western / North-West)	7	\N	2026-04-16 05:00:00+00
486026b4-06f0-4254-983e-57beedcda54a	2026-04-08 03:42:02.543+00	Network Error	Null Reference Exception - Medications	/api/medications	Android App	Riyadh (Central)	7	\N	2026-04-16 05:00:00+00
270964ca-30c3-4182-ab54-fb1477e87d34	2026-04-08 03:56:21.294+00	Network Error	Network Error	/api/prescriptions	iOS App	Madinah (Western / North-West)	20	\N	2026-04-16 05:00:00+00
b2f2487a-eddc-4444-b1d6-f60c527d2b41	2026-04-08 05:10:22.672+00	Network Error	500 Internal Server Error	/api/auth/refresh	Android App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
1482989f-049e-4826-9f40-867dd784b42b	2026-04-08 05:21:42.983+00	Network Error	Invalid Response Format	/api/medications	Android App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
9a6c72e2-1a5b-4404-be08-c73de35c4ab6	2026-04-08 07:02:16.404+00	API Failure	Connection Refused	/api/patients	iOS App	Jeddah (Western)	11	\N	2026-04-16 05:00:00+00
0c4621d7-2b82-4971-90e5-fd50c7b3ba18	2026-04-08 07:44:55.852+00	Timeout	503 Service Unavailable	/api/prescriptions	iOS App	Riyadh (Central)	7	\N	2026-04-16 05:00:00+00
c668681f-7663-4b95-b792-c674d8988836	2026-04-08 08:19:21.639+00	App Error	Request Timeout	/api/patients	iOS App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
716729b6-421b-471b-81f2-a102da6e6035	2026-04-08 08:28:28.813+00	Network Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Riyadh (Central)	11	\N	2026-04-16 05:00:00+00
dcb6a774-7dbb-46ac-ad71-597502c9809e	2026-04-08 08:41:16.029+00	Auth Error	400 Bad Request	/api/auth/login	iOS App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
d802bae1-6080-4851-8079-0da78946a068	2026-04-08 08:46:13.686+00	Auth Error	Network Error	/api/appointments	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
f6025afe-ec3b-4731-8fe8-444ab6a00707	2026-04-08 08:53:07.21+00	API Failure	503 Service Unavailable	/api/auth/refresh	Android App	Madinah (Western / North-West)	19	\N	2026-04-16 05:00:00+00
c13ee5d5-25f3-42b6-b2f2-c1d9f60643cb	2026-04-08 09:14:54.796+00	API Failure	Request Timeout	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-16 05:00:00+00
1cdb825a-d644-4c34-8446-f70b22b87ff2	2026-04-08 09:23:00.28+00	Auth Error	Network Error	/api/auth/refresh	iOS App	Jeddah (Western)	20	\N	2026-04-16 05:00:00+00
ccd262d2-e8c5-4cfa-8b6b-a28689d8bdb9	2026-04-08 09:31:13.984+00	App Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	iOS App	Jeddah (Western)	19	\N	2026-04-16 05:00:00+00
9d9ea8ab-36f2-49ce-96a8-3eee6efe51fa	2026-04-08 10:27:10.686+00	Network Error	Null Reference Exception - Medications	/api/medications	iOS App	Madinah (Western / North-West)	17	\N	2026-04-16 05:00:00+00
c5688030-34fe-4599-bc77-0ec771d567f4	2026-04-08 10:34:17.667+00	Validation Error	500 Internal Server Error	/api/patients	Android App	Madinah (Western / North-West)	4	\N	2026-04-16 05:00:00+00
f04e1108-4729-4bb0-8c31-c85999ddc868	2026-04-08 10:40:05.169+00	Auth Error	500 Internal Server Error	/api/auth/login	iOS App	Jeddah (Western)	7	\N	2026-04-16 05:00:00+00
34772564-3d35-44ac-9a43-1b4d79cecfe6	2026-04-08 10:44:03.12+00	API Failure	Request Timeout	/api/lab-results	iOS App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
b358974c-597d-475a-b033-843b3680e475	2026-04-08 11:19:43.92+00	Network Error	Request Timeout	/api/auth/login	Android App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
16bd57a5-f20d-4947-a2d1-2a7b658cdcb2	2026-04-08 11:28:25.642+00	Auth Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
7698913d-97f1-4d3e-94eb-705c3fff2af0	2026-04-08 11:53:56.137+00	Timeout	503 Service Unavailable	/api/auth/login	iOS App	Jeddah (Western)	1	\N	2026-04-16 05:00:00+00
43e53348-f5fb-4a4c-aa3c-83b6b19244b1	2026-04-08 11:56:48.629+00	Validation Error	Connection Refused	/api/auth/refresh	Android App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
5ae541a3-ee7c-4d44-a356-a549853743f7	2026-04-08 12:01:16.467+00	App Error	Request Timeout	/api/auth/login	iOS App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
82ad8b07-a5c8-4f33-b06f-25ade4ada3b0	2026-04-08 12:16:12.281+00	App Error	503 Service Unavailable	/api/patients	iOS App	Riyadh (Central)	18	\N	2026-04-16 05:00:00+00
6428fb3d-ede6-4ce2-af01-f7c4fc3b0e11	2026-04-08 12:40:29.213+00	Network Error	500 Internal Server Error	/api/prescriptions	iOS App	Riyadh (Central)	18	\N	2026-04-16 05:00:00+00
cf3dd987-1aae-47ab-b709-cb90a9bca7bc	2026-04-08 13:01:27.113+00	API Failure	500 Internal Server Error	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
46a59eae-8594-4298-98ff-32af887db7d1	2026-04-08 13:12:23.448+00	API Failure	Invalid Response Format	/api/auth/login	Android App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
80a26b7d-ee44-4cfd-8099-d38eccf46204	2026-04-08 13:31:36.099+00	Network Error	400 Bad Request	/api/auth/refresh	iOS App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
a854bfa3-491b-4f2a-b693-6a233d765b49	2026-04-08 14:07:50.613+00	API Failure	Invalid Response Format	/api/medications	iOS App	Riyadh (Central)	13	\N	2026-04-16 05:00:00+00
b59413c4-9cbf-4f90-b507-efa0ad9d1113	2026-04-08 14:38:45.331+00	Network Error	Null Reference Exception - Medications	/api/prescriptions	iOS App	Riyadh (Central)	1	\N	2026-04-16 05:00:00+00
ec42e4ef-e543-4abc-9314-367e229a030f	2026-04-08 14:49:59.073+00	Network Error	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Jeddah (Western)	5	\N	2026-04-16 05:00:00+00
b013019d-1c56-49eb-b9b7-92012268473d	2026-04-08 14:55:14.36+00	Validation Error	Invalid Response Format	/api/auth/login	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
03c6d6ec-4667-4dc4-8605-b023dfc43ac2	2026-04-08 15:30:12.014+00	Network Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Riyadh (Central)	16	\N	2026-04-16 05:00:00+00
30109600-00a6-4f1f-a05b-73ea1620dbfa	2026-04-08 15:34:55.021+00	Auth Error	500 Internal Server Error	/api/notifications	Android App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
52b6a415-848d-437f-8e00-ec76ec6f2d4c	2026-04-08 16:14:22.663+00	Network Error	Null Reference Exception - Medications	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
315fd2aa-5022-46fd-88eb-0b6bd4a419c1	2026-04-08 16:15:00.653+00	App Error	400 Bad Request	/api/auth/refresh	iOS App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
327536a8-63db-4391-8915-3a615992eda7	2026-04-08 16:36:37.806+00	Validation Error	500 Internal Server Error	/api/appointments	iOS App	Riyadh (Central)	7	\N	2026-04-16 05:00:00+00
20a2da38-c57d-4c9c-a787-0667873ee161	2026-04-08 16:41:48.235+00	Timeout	Null Reference Exception - Medications	/api/medications	Android App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
3b8c002f-f977-448b-a332-01137052e490	2026-04-08 16:58:48.342+00	Timeout	503 Service Unavailable	/api/auth/login	iOS App	Riyadh (Central)	4	\N	2026-04-16 05:00:00+00
8070c890-2145-4352-bea6-8687c5b1c687	2026-04-08 17:46:02.069+00	Validation Error	400 Bad Request	/api/auth/refresh	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
7684a78b-1b98-4ba3-963b-5bf1b3a9c156	2026-04-08 17:48:01.219+00	App Error	400 Bad Request	/api/patients	Android App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
68659378-fcb9-4373-9b4c-7bfc6f81bb3c	2026-04-08 18:31:36.965+00	Auth Error	Request Timeout	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
7dc59012-c612-463b-a663-c086ad7019bc	2026-04-08 19:01:07.323+00	Auth Error	Network Error	/api/auth/login	iOS App	Madinah (Western / North-West)	12	\N	2026-04-16 05:00:00+00
9e2d793b-6db0-4f30-b482-6942ca22aba2	2026-04-08 19:36:27.992+00	App Error	Network Error	/api/patients	iOS App	Riyadh (Central)	9	\N	2026-04-16 05:00:00+00
0013499a-5f60-4c41-a075-45decf665940	2026-04-08 19:36:54.198+00	Timeout	400 Bad Request	/api/notifications	iOS App	Jeddah (Western)	9	\N	2026-04-16 05:00:00+00
8e8a07d9-7d84-40a2-a92a-315fa0a33bf4	2026-04-08 19:48:43.671+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/refresh	iOS App	Riyadh (Central)	14	\N	2026-04-16 05:00:00+00
b23bd296-8d09-4cb0-ba0d-8e4a4aa73359	2026-04-08 20:10:22.857+00	Timeout	Invalid Response Format	/api/medications	iOS App	Madinah (Western / North-West)	8	\N	2026-04-16 05:00:00+00
c228a204-68c3-4450-ab69-53dc8aa5e19c	2026-04-08 20:20:59.455+00	API Failure	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
aeb2f0fb-2346-4e47-837f-5d7c3739cd2f	2026-04-08 20:36:19.234+00	Auth Error	Invalid Response Format	/api/patients	iOS App	Riyadh (Central)	19	\N	2026-04-16 05:00:00+00
8e3eb27d-0b07-4e53-90bd-d633f4b5bae5	2026-04-08 21:31:12.877+00	Auth Error	Connection Refused	/api/medications	iOS App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
099bfe5e-bc2f-4856-8129-d9dfbcb0c359	2026-04-08 21:39:40.203+00	Network Error	Null Reference Exception - Medications	/api/prescriptions	Android App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
ebde034b-9a39-489e-9a27-314b1661293c	2026-04-08 22:15:29.231+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
c211e9ac-1624-4a7d-b613-999b96f04a4c	2026-04-08 22:55:15.599+00	API Failure	400 Bad Request	/api/auth/refresh	iOS App	Madinah (Western / North-West)	9	\N	2026-04-16 05:00:00+00
e04527a0-3fe4-4169-8d8c-adff0bdca8bc	2026-04-08 23:03:20.27+00	Timeout	Network Error	/api/auth/login	iOS App	Riyadh (Central)	9	\N	2026-04-16 05:00:00+00
1934c8a1-c601-41c7-98d2-51bfcb02944e	2026-04-08 23:13:18.993+00	Timeout	Connection Refused	/api/patients	Android App	Riyadh (Central)	17	\N	2026-04-16 05:00:00+00
3ea6329b-8f8b-4f9a-a18b-69559c069158	2026-04-08 23:52:01.674+00	Network Error	400 Bad Request	/api/prescriptions	Android App	Riyadh (Central)	9	\N	2026-04-16 05:00:00+00
0782f8ab-9ec2-4665-a055-fa066a322bea	2026-04-08 23:52:45.716+00	Network Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Madinah (Western / North-West)	8	\N	2026-04-16 05:00:00+00
3aee82b3-82ea-46dd-8162-b05de1144081	2026-04-09 00:18:27.195+00	Network Error	Network Error	/api/notifications	Android App	Jeddah (Western)	8	\N	2026-04-16 05:00:00+00
284d8354-a893-49ae-9876-7132f77eeab8	2026-04-09 00:47:50.81+00	Validation Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Madinah (Western / North-West)	7	\N	2026-04-16 05:00:00+00
5e282d32-4d51-4493-97a0-abb87117d446	2026-04-09 00:55:29.595+00	Auth Error	503 Service Unavailable	/api/lab-results	iOS App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
d864e63d-8b77-4826-a127-11b33dfcc45f	2026-04-09 01:32:35.195+00	Validation Error	Request Timeout	/api/patients	iOS App	Riyadh (Central)	16	\N	2026-04-16 05:00:00+00
c536e3a2-af21-41a3-ab3f-4169d576b325	2026-04-09 01:38:11.622+00	Auth Error	Request Timeout	/api/patients	Android App	Madinah (Western / North-West)	9	\N	2026-04-16 05:00:00+00
a3d45019-6d1f-4496-87cb-ab5ec37d6053	2026-04-09 01:51:34.403+00	Auth Error	Invalid Response Format	/api/auth/refresh	iOS App	Madinah (Western / North-West)	19	\N	2026-04-16 05:00:00+00
75759926-0ac9-46a5-ac7e-8afd075c5775	2026-04-09 02:19:25.396+00	API Failure	Invalid Token - /api/auth/refresh	/api/notifications	iOS App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
7411fe47-ce53-4255-aad7-527ef1be9a5c	2026-04-09 02:21:16.271+00	Validation Error	500 Internal Server Error	/api/appointments	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
03263e50-293b-4afb-b098-5a4ea7f27644	2026-04-09 03:00:09.923+00	Timeout	500 Internal Server Error	/api/auth/refresh	Android App	Madinah (Western / North-West)	6	\N	2026-04-16 05:00:00+00
f780f66f-4e22-44ca-8ce1-eae14e1dfdf6	2026-04-09 03:08:49.378+00	Auth Error	Network Error	/api/lab-results	iOS App	Jeddah (Western)	19	\N	2026-04-16 05:00:00+00
3f1c0376-7280-4754-a484-86c0ea6260d9	2026-04-09 03:28:33.287+00	Validation Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
1b1bc57c-07dc-4ea2-8200-64b710883bbd	2026-04-09 04:06:12.655+00	Timeout	Network Error	/api/auth/login	iOS App	Madinah (Western / North-West)	13	\N	2026-04-16 05:00:00+00
cb423303-e41c-4382-abad-1e2a5af874ea	2026-04-09 04:19:47.741+00	Network Error	500 Internal Server Error	/api/auth/refresh	iOS App	Jeddah (Western)	20	\N	2026-04-16 05:00:00+00
17b672c7-ff94-4024-9e06-e4e5c7a23a9d	2026-04-09 04:45:14.575+00	Network Error	Network Error	/api/prescriptions	iOS App	Madinah (Western / North-West)	17	\N	2026-04-16 05:00:00+00
963adc1b-2d7e-43d7-84a2-95e82c81453e	2026-04-09 04:46:18.768+00	Auth Error	Null Reference Exception - Medications	/api/prescriptions	Android App	Riyadh (Central)	1	\N	2026-04-16 05:00:00+00
d047aa59-5eb2-450a-8b89-13e94595cf45	2026-04-09 05:13:26.584+00	API Failure	Connection Refused	/api/auth/refresh	iOS App	Jeddah (Western)	12	\N	2026-04-16 05:00:00+00
a45a449e-1244-4c16-bccc-7255fcade8d4	2026-04-09 05:22:07.184+00	App Error	503 Service Unavailable	/api/appointments	Android App	Riyadh (Central)	18	\N	2026-04-16 05:00:00+00
f826a72d-e314-4940-872c-32ae32af4be8	2026-04-09 05:39:33.479+00	API Failure	Connection Refused	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-16 05:00:00+00
cbc348af-7b04-46ba-a910-966682fb8853	2026-04-09 06:31:15.771+00	Timeout	Connection Refused	/api/prescriptions	iOS App	Jeddah (Western)	10	\N	2026-04-16 05:00:00+00
2c497aac-b578-4038-9f0a-541c18f9f25c	2026-04-09 07:09:18.056+00	App Error	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Riyadh (Central)	11	\N	2026-04-16 05:00:00+00
c292e084-ccbb-4176-a568-34792bee3432	2026-04-09 07:25:59.597+00	Timeout	Invalid Response Format	/api/prescriptions	iOS App	Madinah (Western / North-West)	1	\N	2026-04-16 05:00:00+00
00dd545e-bf73-4cc0-bc48-dfe1d4c76ef0	2026-04-09 07:40:19.122+00	App Error	Null Reference Exception - Medications	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
f48de4a8-fd1f-4a4a-a59f-07d36adbda70	2026-04-09 08:19:34.568+00	Network Error	Invalid Response Format	/api/medications	Android App	Madinah (Western / North-West)	19	\N	2026-04-16 05:00:00+00
6d8da6d9-bc4e-47f5-8df5-5b556e2418ba	2026-04-09 08:42:15.327+00	Auth Error	400 Bad Request	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-16 05:00:00+00
bc548cca-a784-4e66-a2f9-7bf6ddc5c7a8	2026-04-09 09:06:15.971+00	API Failure	500 Internal Server Error	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
cf7510f5-4d89-4afd-b1e2-cfaf247bd5a5	2026-04-09 09:30:02.752+00	Validation Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
d625c7a1-e8f4-44c3-a843-518ae9d9e64b	2026-04-09 10:20:24.714+00	Network Error	503 Service Unavailable	/api/appointments	Android App	Madinah (Western / North-West)	17	\N	2026-04-16 05:00:00+00
3c00a029-c4b2-422a-b67e-e12a054c3456	2026-04-09 10:50:44.097+00	Network Error	400 Bad Request	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
31ccbdac-bff9-4e93-b6af-6d2114a3d97b	2026-04-09 11:02:20.684+00	Validation Error	503 Service Unavailable	/api/notifications	iOS App	Madinah (Western / North-West)	1	\N	2026-04-16 05:00:00+00
eea81548-d906-44b5-9b35-9fbd25c3afe1	2026-04-09 11:40:44.091+00	Timeout	Null Reference Exception - Medications	/api/prescriptions	Android App	Madinah (Western / North-West)	8	\N	2026-04-16 05:00:00+00
d78f0d11-0782-483f-b889-f020d02ceaa9	2026-04-09 12:16:08.798+00	Validation Error	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
db237acc-fb8a-4d45-90d0-a253014aaa25	2026-04-09 12:21:41.222+00	Network Error	Network Error	/api/patients	iOS App	Madinah (Western / North-West)	10	\N	2026-04-16 05:00:00+00
fe8dae4c-590f-4299-80bf-d9d4f890b573	2026-04-09 12:37:24.277+00	Timeout	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
44f711ae-a4db-47c6-897b-b0295039cae3	2026-04-09 13:05:00.833+00	Validation Error	Connection Refused	/api/notifications	Android App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
31e2fc22-8e0c-449b-9711-8351aecc9a77	2026-04-09 13:52:42.109+00	App Error	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
52afedf8-c006-4104-a9a5-c51b486e136f	2026-04-09 13:55:00.688+00	Timeout	500 Internal Server Error	/api/medications	Android App	Madinah (Western / North-West)	10	\N	2026-04-16 05:00:00+00
615b0d68-4cef-45ce-875d-c44da46b0825	2026-04-09 14:41:52.227+00	API Failure	Invalid Token - /api/auth/refresh	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
01cc6355-ff18-4f82-a663-1cd9f746d0aa	2026-04-09 14:42:17.242+00	Timeout	Connection Refused	/api/medications	Android App	Riyadh (Central)	7	\N	2026-04-16 05:00:00+00
19106e00-d60e-451f-9161-f81ee2f406dd	2026-04-09 14:59:19.174+00	App Error	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Riyadh (Central)	16	\N	2026-04-16 05:00:00+00
d7c6c865-e7a8-4ffc-83f0-3388a9a8a9ad	2026-04-09 15:04:23.263+00	Validation Error	Invalid Response Format	/api/appointments	Android App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
427fddd4-e954-412b-be45-099adb2b1c34	2026-04-09 15:46:02.364+00	Auth Error	400 Bad Request	/api/notifications	iOS App	Jeddah (Western)	1	\N	2026-04-16 05:00:00+00
8d67240d-5c53-4b76-816d-e5fa063b8deb	2026-04-09 16:05:42.119+00	Network Error	Network Error	/api/prescriptions	Android App	Madinah (Western / North-West)	6	\N	2026-04-16 05:00:00+00
95134d9c-59aa-48cd-a45f-ee660d8910ad	2026-04-09 16:34:19.445+00	Timeout	503 Service Unavailable	/api/medications	iOS App	Riyadh (Central)	15	\N	2026-04-16 05:00:00+00
96002f9d-58ac-4d12-a012-5d512ba92e7c	2026-04-09 17:20:46.696+00	Auth Error	Null Reference Exception - Medications	/api/medications	Android App	Riyadh (Central)	19	\N	2026-04-16 05:00:00+00
e3404a69-2afb-498a-b69a-bd91786f0742	2026-04-09 17:59:34.83+00	Auth Error	Request Timeout	/api/prescriptions	iOS App	Madinah (Western / North-West)	7	\N	2026-04-16 05:00:00+00
90f3f2e1-dd04-4918-9d89-e6282ade6fb9	2026-04-09 18:02:01.951+00	App Error	503 Service Unavailable	/api/lab-results	Android App	Jeddah (Western)	10	\N	2026-04-16 05:00:00+00
c3b9783a-a6b3-4093-b43b-4b3f36d3682e	2026-04-09 18:15:03.891+00	API Failure	Invalid Response Format	/api/appointments	Android App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
0733621b-f229-4bb4-8107-d69d532a904e	2026-04-09 18:25:38.43+00	Validation Error	Invalid Response Format	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-16 05:00:00+00
bdcf5c78-0620-44cb-b466-f2a8ab3bb145	2026-04-09 18:32:58.035+00	Auth Error	Invalid Response Format	/api/notifications	Android App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
809d8654-a9a9-4be9-8288-17213c345a53	2026-04-09 19:11:07.944+00	Auth Error	Connection Refused	/api/appointments	iOS App	Riyadh (Central)	15	\N	2026-04-16 05:00:00+00
e3eaafce-f03e-4456-acee-a31b4ed368fb	2026-04-09 19:36:30.239+00	API Failure	Connection Refused	/api/notifications	iOS App	Jeddah (Western)	11	\N	2026-04-16 05:00:00+00
1344dc41-0ed6-4269-bd0b-4ae416d6b01a	2026-04-09 19:47:24.722+00	App Error	Invalid Response Format	/api/patients	iOS App	Jeddah (Western)	17	\N	2026-04-16 05:00:00+00
a6a742bb-0c50-4061-8a0b-bdef3cdfacef	2026-04-09 20:25:47.901+00	Validation Error	500 Internal Server Error	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
9023bd62-5a82-43a1-a5c5-8324ab782b0c	2026-04-09 21:25:13.022+00	Auth Error	Connection Refused	/api/auth/login	Android App	Madinah (Western / North-West)	4	\N	2026-04-16 05:00:00+00
5c3a5b76-de2a-4738-b5e2-95f870b61135	2026-04-09 21:25:58.92+00	Network Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-16 05:00:00+00
d912914e-3419-4ac3-9959-1f841e5ae87b	2026-04-09 22:09:55.754+00	Timeout	Connection Refused	/api/auth/refresh	iOS App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
06f9b0a6-ec47-4a92-87ff-03c091a87879	2026-04-09 22:12:03.762+00	API Failure	500 Internal Server Error	/api/patients	Android App	Madinah (Western / North-West)	9	\N	2026-04-16 05:00:00+00
a7d1ddda-4f53-4636-89e8-0f9f3624e540	2026-04-09 22:40:06.36+00	Validation Error	400 Bad Request	/api/auth/login	Android App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
9656d4ef-67bc-4136-9b5d-c7690655ec4b	2026-04-09 22:58:40.871+00	Network Error	500 Internal Server Error	/api/patients	Android App	Riyadh (Central)	10	\N	2026-04-16 05:00:00+00
76ee4d76-9f7e-4ce6-bc73-98ba87107940	2026-04-09 23:21:45.792+00	Network Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
f56af23f-e0bf-41ad-b58e-90235059a058	2026-04-09 23:39:19.121+00	Auth Error	503 Service Unavailable	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
d17e82b9-bb83-40c3-b2db-fe0e49a47915	2026-04-10 00:46:09.439+00	Network Error	Connection Refused	/api/auth/refresh	Android App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
f25096d8-67ea-44d0-ab84-5c218eaf8c59	2026-04-10 01:03:50.877+00	Validation Error	Null Reference Exception - Medications	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-16 05:00:00+00
4bea1078-9db5-4cdb-9a30-f42e3b75c2cc	2026-04-10 01:50:36.533+00	Validation Error	Invalid Response Format	/api/notifications	Android App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
f2b7adb6-215d-4240-90db-9afedf4ffdcb	2026-04-10 01:58:24.187+00	Network Error	Null Reference Exception - Medications	/api/auth/login	Android App	Riyadh (Central)	2	\N	2026-04-16 05:00:00+00
466c4631-9012-460a-ace0-9fb3c81fe42d	2026-04-10 02:14:51.654+00	Timeout	Null Reference Exception - Medications	/api/notifications	Android App	Madinah (Western / North-West)	7	\N	2026-04-16 05:00:00+00
0bee16e4-7c1e-469b-8d06-8801b75ea329	2026-04-10 02:22:23.704+00	API Failure	Connection Refused	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-16 05:00:00+00
36369bb3-5792-4e19-aa64-a4c6e929e42b	2026-04-10 02:22:30.169+00	Timeout	Connection Refused	/api/notifications	iOS App	Jeddah (Western)	17	\N	2026-04-16 05:00:00+00
3c4e3e0a-cf9f-4c5b-bd40-c8e5aa5fa3c5	2026-04-10 02:35:14.202+00	App Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Riyadh (Central)	14	\N	2026-04-16 05:00:00+00
5ef1e48b-b068-4304-9bce-8d440de9adcd	2026-04-10 02:52:59.583+00	API Failure	400 Bad Request	/api/notifications	Android App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
51bcaa13-3e14-4d24-954f-bbc9ec587609	2026-04-10 03:01:28.04+00	Validation Error	Request Timeout	/api/prescriptions	Android App	Riyadh (Central)	6	\N	2026-04-16 05:00:00+00
9369b3fb-9d1d-4694-b040-3efab1ba4456	2026-04-10 03:33:03.517+00	Network Error	Null Reference Exception - Medications	/api/medications	Android App	Madinah (Western / North-West)	18	\N	2026-04-16 05:00:00+00
f84ee4cb-3cfc-4853-b219-20a44434bbd5	2026-04-10 03:46:08.147+00	Timeout	Request Timeout	/api/appointments	Android App	Madinah (Western / North-West)	20	\N	2026-04-16 05:00:00+00
3a95722f-39b4-4b37-89eb-314d2ce5b53a	2026-04-10 04:16:12.012+00	Validation Error	400 Bad Request	/api/medications	iOS App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
de2c73c2-2516-4372-9c53-8795eddb5049	2026-04-10 04:17:22.165+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-16 05:00:00+00
bd86eed7-0d6b-4e11-8b52-c4916a8843e2	2026-04-10 04:43:51.552+00	Validation Error	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
ea9ae80a-141f-40fa-b948-34bbf88f9a1a	2026-04-10 05:26:06.618+00	Auth Error	500 Internal Server Error	/api/prescriptions	iOS App	Jeddah (Western)	2	\N	2026-04-16 05:00:00+00
7469ad1e-4c3d-40d8-830b-959d3d776d50	2026-04-10 05:27:01.934+00	Network Error	500 Internal Server Error	/api/lab-results	Android App	Riyadh (Central)	13	\N	2026-04-16 05:00:00+00
db2f7852-a93c-4834-98db-3a517160a387	2026-04-10 05:27:21.834+00	App Error	503 Service Unavailable	/api/patients	Android App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
d0742e97-30aa-43c1-ab89-c6263e2761a9	2026-04-10 05:28:35.344+00	Timeout	Connection Refused	/api/medications	Android App	Madinah (Western / North-West)	9	\N	2026-04-16 05:00:00+00
878988d3-c815-4bf2-b49a-5df821413750	2026-04-10 05:32:58.82+00	App Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
53d344bf-ffa0-4e4f-9671-cc905f1da23a	2026-04-10 06:00:02.372+00	App Error	503 Service Unavailable	/api/notifications	Android App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
f4b5f2f5-12d6-449c-916d-1b01ac8cc7b5	2026-04-10 06:04:19.897+00	Network Error	400 Bad Request	/api/patients	Android App	Riyadh (Central)	15	\N	2026-04-16 05:00:00+00
873bb9e9-dc3a-4685-89a9-fbb49e13fea6	2026-04-10 06:05:18.482+00	App Error	500 Internal Server Error	/api/patients	iOS App	Madinah (Western / North-West)	8	\N	2026-04-16 05:00:00+00
896c4d35-82fd-48cb-ace0-67af1baf831f	2026-04-10 06:24:01.118+00	Timeout	503 Service Unavailable	/api/notifications	Android App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
d2c6b74a-c564-4e92-a909-d8bb72fd82ee	2026-04-10 06:44:48.054+00	App Error	Null Reference Exception - Medications	/api/lab-results	Android App	Jeddah (Western)	8	\N	2026-04-16 05:00:00+00
c31dea3f-e8d4-4b2a-aa06-fc4883bc9fd3	2026-04-10 06:58:47.383+00	App Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-16 05:00:00+00
abc364f9-1f3b-4d1c-a247-f954b53e42c1	2026-04-10 07:10:11.259+00	App Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
f4e4e149-bb6c-44a1-b39b-c62df1f0c660	2026-04-10 07:50:36.4+00	API Failure	Network Error	/api/patients	iOS App	Jeddah (Western)	1	\N	2026-04-16 05:00:00+00
1282d890-8307-45ce-a7f1-e39b1f284bcc	2026-04-10 07:57:36.166+00	Auth Error	Invalid Response Format	/api/notifications	Android App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
487a9c67-5219-4cf6-9242-73a0690ce6cc	2026-04-10 08:06:37.26+00	API Failure	Network Error	/api/appointments	Android App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
dfcb8017-942c-4abd-9955-120dcf5dedbd	2026-04-10 08:29:47.86+00	App Error	Connection Refused	/api/lab-results	iOS App	Madinah (Western / North-West)	17	\N	2026-04-16 05:00:00+00
67fed9a3-745a-44b0-a9b0-6bd41098dd14	2026-04-10 08:49:32.587+00	Network Error	Null Reference Exception - Medications	/api/auth/login	Android App	Jeddah (Western)	14	\N	2026-04-16 05:00:00+00
d4921e3f-932b-41ae-9cdd-db7be5b8a713	2026-04-10 09:12:40.829+00	Validation Error	Null Reference Exception - Medications	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
ac27af7c-b477-49dc-8b1a-19a35b1ec649	2026-04-10 09:13:35.949+00	Validation Error	Invalid Response Format	/api/appointments	Android App	Jeddah (Western)	1	\N	2026-04-16 05:00:00+00
d4c76e32-af54-4f60-b083-1199458e6ced	2026-04-10 09:42:41.195+00	Auth Error	500 Internal Server Error	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
cf91707e-acc9-40a8-9630-81145a4f4161	2026-04-10 11:14:03.057+00	Network Error	500 Internal Server Error	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-16 05:00:00+00
e86001cb-0592-4a3a-99d8-d0a15f80e143	2026-04-10 11:28:47.343+00	Auth Error	400 Bad Request	/api/lab-results	Android App	Riyadh (Central)	2	\N	2026-04-16 05:00:00+00
684eabce-ebe6-4669-8af4-0c3df4d31c11	2026-04-10 11:53:49.27+00	Network Error	Invalid Response Format	/api/lab-results	iOS App	Madinah (Western / North-West)	14	\N	2026-04-16 05:00:00+00
9d4357ee-552e-48d4-ad30-906d32dc6025	2026-04-10 12:06:55.89+00	Network Error	Invalid Response Format	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
bab516d6-fb6c-411e-8daf-28da6ad2d77c	2026-04-10 12:48:47.801+00	Validation Error	500 Internal Server Error	/api/notifications	Android App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
65b3aa32-e84c-4d1e-831c-9efc9fe12e57	2026-04-10 13:07:20.48+00	API Failure	Network Error	/api/notifications	iOS App	Jeddah (Western)	19	\N	2026-04-16 05:00:00+00
ae4e7c01-f5f3-42c1-8f05-30c79650971a	2026-04-10 13:21:15.976+00	API Failure	Network Error	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
78854c4b-8dcb-444e-9c5f-e4c6df8c042e	2026-04-10 13:21:35.362+00	App Error	400 Bad Request	/api/prescriptions	Android App	Madinah (Western / North-West)	18	\N	2026-04-16 05:00:00+00
b79129e1-fa53-48ef-9594-b9edaf6fd8d3	2026-04-10 13:54:52.952+00	Network Error	Connection Refused	/api/prescriptions	iOS App	Jeddah (Western)	10	\N	2026-04-16 05:00:00+00
5ea391cd-1c3b-4905-a51f-b94b4587fa43	2026-04-10 14:01:25.164+00	Validation Error	400 Bad Request	/api/appointments	iOS App	Madinah (Western / North-West)	7	\N	2026-04-16 05:00:00+00
5a34653b-6a99-4007-abd8-43aa45d2286c	2026-04-10 14:22:13.303+00	Timeout	400 Bad Request	/api/patients	Android App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
cc3f2d78-0593-433c-9b84-7e005afbcdf5	2026-04-10 14:46:12.749+00	Timeout	Request Timeout	/api/appointments	iOS App	Jeddah (Western)	18	\N	2026-04-16 05:00:00+00
139a5b8f-61e6-45c4-8fce-a32143f0e506	2026-04-10 14:48:42.841+00	Timeout	500 Internal Server Error	/api/lab-results	iOS App	Riyadh (Central)	15	\N	2026-04-16 05:00:00+00
cc79216e-bfc4-4e98-91d7-5cf200695d5a	2026-04-10 15:24:15.639+00	API Failure	500 Internal Server Error	/api/auth/login	Android App	Jeddah (Western)	11	\N	2026-04-16 05:00:00+00
503f41da-31e0-45f2-8aca-10c468b3e628	2026-04-10 17:21:16.519+00	API Failure	503 Service Unavailable	/api/auth/login	iOS App	Riyadh (Central)	13	\N	2026-04-16 05:00:00+00
f4b1cec9-d338-4018-8232-e7bf058d3d68	2026-04-10 17:28:55.585+00	Validation Error	500 Internal Server Error	/api/notifications	iOS App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
0b00449b-fbb4-42e9-9621-a2598109ecd3	2026-04-10 17:37:59.727+00	Timeout	Network Error	/api/prescriptions	iOS App	Jeddah (Western)	1	\N	2026-04-16 05:00:00+00
76da6d55-c016-4ee5-82c1-8c62e08ba354	2026-04-10 17:44:08.129+00	Auth Error	503 Service Unavailable	/api/auth/login	iOS App	Madinah (Western / North-West)	4	\N	2026-04-16 05:00:00+00
11451fbe-00b5-485c-a5b6-b24b1b6a89df	2026-04-10 17:52:55.648+00	Auth Error	400 Bad Request	/api/lab-results	iOS App	Madinah (Western / North-West)	16	\N	2026-04-16 05:00:00+00
e5ab80a1-3b84-45d4-a979-14e7baf6b53f	2026-04-10 17:58:59.82+00	Network Error	500 Internal Server Error	/api/notifications	Android App	Madinah (Western / North-West)	13	\N	2026-04-16 05:00:00+00
da61bc1e-2fe6-4c12-a3ae-2f65537b0a7c	2026-04-10 18:23:37.069+00	API Failure	503 Service Unavailable	/api/medications	Android App	Jeddah (Western)	10	\N	2026-04-16 05:00:00+00
4e3f3063-8a54-4af6-98fd-5d07df0170ac	2026-04-10 18:39:13.697+00	Network Error	Request Timeout	/api/appointments	Android App	Jeddah (Western)	1	\N	2026-04-16 05:00:00+00
8725880f-11e3-411a-b81a-b79373b1d14f	2026-04-10 19:07:10.223+00	API Failure	Invalid Response Format	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-16 05:00:00+00
3b779998-42e4-4d18-bce3-df0e660c1ea4	2026-04-10 19:11:25.726+00	Network Error	400 Bad Request	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
cca40559-c94f-42c2-a740-becf70313ca0	2026-04-10 19:24:48.884+00	Auth Error	400 Bad Request	/api/patients	iOS App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
25337a4d-5ad0-4db8-adce-080ce6ec8f2d	2026-04-10 19:37:11.377+00	Network Error	503 Service Unavailable	/api/patients	Android App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
71f93c26-4c59-42b8-8053-7823f15d8bfc	2026-04-10 19:45:10.678+00	Validation Error	503 Service Unavailable	/api/lab-results	Android App	Jeddah (Western)	11	\N	2026-04-16 05:00:00+00
5d510b5e-aa5c-40ed-88d8-b0614ac730dd	2026-04-10 19:49:22.264+00	Auth Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
41001b5c-7fc3-4da4-a2d0-5fc84769e860	2026-04-10 20:04:09.893+00	Auth Error	Network Error	/api/lab-results	iOS App	Madinah (Western / North-West)	10	\N	2026-04-16 05:00:00+00
4ebb8369-831c-42a5-8f82-260de58498ce	2026-04-10 20:12:33.247+00	Auth Error	500 Internal Server Error	/api/auth/login	Android App	Jeddah (Western)	14	\N	2026-04-16 05:00:00+00
6212119b-463d-4528-9cb9-3223dca704bd	2026-04-10 20:56:52.134+00	Auth Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Riyadh (Central)	20	\N	2026-04-16 05:00:00+00
dfbdea2c-d1b1-4780-ad48-72955c7fba82	2026-04-10 21:09:33.838+00	Auth Error	Request Timeout	/api/notifications	iOS App	Jeddah (Western)	12	\N	2026-04-16 05:00:00+00
8ecf5482-6cc1-43aa-ab29-a33d435ba5f5	2026-04-10 21:16:36.639+00	Validation Error	500 Internal Server Error	/api/medications	iOS App	Madinah (Western / North-West)	10	\N	2026-04-16 05:00:00+00
049216a4-7e86-488c-a117-76961c6172e3	2026-04-10 21:19:30.585+00	Auth Error	Null Reference Exception - Medications	/api/auth/login	Android App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
fbf71cca-aa04-49ad-b9a6-0974b07a3698	2026-04-10 21:57:26.226+00	App Error	Network Error	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-16 05:00:00+00
392cd5d1-74aa-49cc-b1fc-77778a2df2fc	2026-04-10 22:04:11.556+00	Timeout	Network Error	/api/auth/login	Android App	Jeddah (Western)	9	\N	2026-04-16 05:00:00+00
ef95f9c4-929a-4bec-85d7-be1e9d9dc2e4	2026-04-10 22:12:58.349+00	Auth Error	400 Bad Request	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
bacf3500-3809-4d53-ab11-50f165e9a747	2026-04-10 22:26:58.61+00	Validation Error	400 Bad Request	/api/auth/login	Android App	Madinah (Western / North-West)	14	\N	2026-04-16 05:00:00+00
13b50e39-ab03-474d-8b7f-6ee2de4ca24b	2026-04-10 23:03:57.895+00	Auth Error	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
02740b50-7049-4608-b1b1-6b3cb8b5ac86	2026-04-10 23:04:29.632+00	Validation Error	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
8776dac0-5ec7-49c3-a1ab-8a397a9103db	2026-04-10 23:14:05.346+00	Validation Error	Invalid Response Format	/api/prescriptions	Android App	Riyadh (Central)	17	\N	2026-04-16 05:00:00+00
21b96f1b-76a5-43a8-b802-6b70bb282de9	2026-04-10 23:28:55.805+00	Validation Error	400 Bad Request	/api/patients	Android App	Jeddah (Western)	7	\N	2026-04-16 05:00:00+00
40adf706-6a06-4d28-a633-79431f6fe7d2	2026-04-10 23:34:47.204+00	Validation Error	500 Internal Server Error	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-16 05:00:00+00
bf0a3026-16b1-4874-a895-0f42e1c83483	2026-04-10 23:40:00.197+00	Validation Error	503 Service Unavailable	/api/auth/refresh	iOS App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
1fe8287b-41e5-4bc8-85eb-5c6bc4d0f764	2026-04-10 23:40:01.159+00	API Failure	Connection Refused	/api/lab-results	Android App	Madinah (Western / North-West)	14	\N	2026-04-16 05:00:00+00
c631c561-7f0e-413c-b6b6-6085c03bff19	2026-04-10 23:43:49.533+00	Validation Error	500 Internal Server Error	/api/prescriptions	iOS App	Madinah (Western / North-West)	7	\N	2026-04-16 05:00:00+00
1c142915-dafe-40bd-bcde-c60b567b71df	2026-04-10 23:51:55.723+00	App Error	400 Bad Request	/api/lab-results	iOS App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
6bef3524-430c-484b-8b98-e6666e221b06	2026-04-11 00:01:09.602+00	Network Error	Connection Refused	/api/auth/refresh	iOS App	Jeddah (Western)	14	\N	2026-04-16 05:00:00+00
ab7af3cb-5001-45a2-b0a8-260e586ca62c	2026-04-11 00:03:04.137+00	Auth Error	Network Error	/api/auth/refresh	iOS App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
7b00a50e-7d3f-48ed-abe1-d18d9ebf6d09	2026-04-11 00:23:54.051+00	Timeout	Network Error	/api/auth/refresh	Android App	Riyadh (Central)	7	\N	2026-04-16 05:00:00+00
57060ce7-8093-40fc-9000-93ac03d0a6b5	2026-04-11 02:14:57.674+00	App Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	iOS App	Jeddah (Western)	20	\N	2026-04-16 05:00:00+00
1691206f-e21d-4c5d-a33d-b60d7af226b7	2026-04-11 02:27:05.927+00	App Error	503 Service Unavailable	/api/appointments	iOS App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
0a8ef497-b225-44b2-b8e0-3f78e3073978	2026-04-11 02:43:47.592+00	Validation Error	503 Service Unavailable	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
cfa4b71b-f102-4d58-845e-4879906a5e0d	2026-04-11 03:03:50.101+00	Validation Error	Request Timeout	/api/patients	Android App	Riyadh (Central)	19	\N	2026-04-16 05:00:00+00
880cfab9-52ef-4de7-896d-767e7ffea527	2026-04-11 03:10:26.276+00	API Failure	503 Service Unavailable	/api/lab-results	Android App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
9f830559-f755-4da2-9259-60d3d3d1809d	2026-04-11 03:26:00.494+00	Validation Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
dc568cd1-564b-41e5-bf1a-d7ffa70e7c0b	2026-04-11 03:26:53.469+00	Network Error	Network Error	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-16 05:00:00+00
f09020a1-1a9b-4b9b-8326-5d641149f944	2026-04-11 03:44:53.451+00	Auth Error	400 Bad Request	/api/notifications	iOS App	Madinah (Western / North-West)	4	\N	2026-04-16 05:00:00+00
40cb2646-bae0-4581-929b-5f0eaf051d85	2026-04-11 03:54:38.45+00	Auth Error	Request Timeout	/api/notifications	Android App	Riyadh (Central)	20	\N	2026-04-16 05:00:00+00
09fe6fe5-cefb-4e9f-be6a-7c0baa73b82f	2026-04-11 04:05:31.411+00	Network Error	Connection Refused	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-16 05:00:00+00
3f971e7e-e89e-4430-9e78-eda2a24f6800	2026-04-11 04:06:33.677+00	API Failure	Invalid Response Format	/api/medications	Android App	Riyadh (Central)	18	\N	2026-04-16 05:00:00+00
e86f01fb-a341-4a6d-bf8b-6623ec953166	2026-04-11 05:01:17.136+00	Validation Error	Network Error	/api/prescriptions	iOS App	Madinah (Western / North-West)	4	\N	2026-04-16 05:00:00+00
0610f5f4-c839-4123-985a-3528bc3e721e	2026-04-11 05:24:24.238+00	Timeout	Request Timeout	/api/lab-results	Android App	Riyadh (Central)	1	\N	2026-04-16 05:00:00+00
c5bcd0c5-9d9e-4b0b-a37b-41ccfee061c2	2026-04-11 06:04:57.165+00	API Failure	Request Timeout	/api/lab-results	iOS App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
a82472ac-2782-4fe5-84b5-5fa01ae02ef2	2026-04-11 06:12:44.32+00	App Error	503 Service Unavailable	/api/prescriptions	Android App	Madinah (Western / North-West)	1	\N	2026-04-16 05:00:00+00
0162f42d-9644-4d19-a805-19e962d4bbd0	2026-04-11 06:13:42.062+00	Validation Error	500 Internal Server Error	/api/notifications	iOS App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
ee83e8b4-4641-4c63-8aa1-91190139980d	2026-04-11 06:28:27.373+00	Auth Error	500 Internal Server Error	/api/auth/refresh	Android App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
85cad06d-0d59-4dd8-8cc3-1a32c8297764	2026-04-11 06:30:23.431+00	Timeout	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Madinah (Western / North-West)	12	\N	2026-04-16 05:00:00+00
37f45adc-d083-4350-9f49-b8c9266cc667	2026-04-11 06:40:13.992+00	Validation Error	500 Internal Server Error	/api/auth/login	Android App	Riyadh (Central)	7	\N	2026-04-16 05:00:00+00
b6db61ea-323a-4b06-976d-760fe71e490b	2026-04-11 07:09:19.465+00	Auth Error	Invalid Response Format	/api/notifications	iOS App	Madinah (Western / North-West)	14	\N	2026-04-16 05:00:00+00
4ca38c96-607a-40e7-ab8b-d06cfddd8b22	2026-04-11 07:12:36.093+00	Validation Error	Null Reference Exception - Medications	/api/patients	iOS App	Jeddah (Western)	18	\N	2026-04-16 05:00:00+00
6310b32b-2c9d-41dc-9b25-684e5c702d6d	2026-04-11 07:18:39.472+00	Timeout	503 Service Unavailable	/api/auth/login	iOS App	Riyadh (Central)	6	\N	2026-04-16 05:00:00+00
677ab6ab-beb8-409c-b5e4-c4f1d9048fe3	2026-04-11 07:38:30.58+00	Timeout	Invalid Token - /api/auth/refresh	/api/patients	Android App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
bc78269e-c18f-45eb-8a09-ce16f05cdcd0	2026-04-11 07:57:28.69+00	Network Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
5115cf72-f83f-406c-b01b-fd9fc8cf3262	2026-04-11 08:05:06.409+00	Timeout	400 Bad Request	/api/medications	Android App	Madinah (Western / North-West)	13	\N	2026-04-16 05:00:00+00
1b73cdeb-4c34-4814-828a-b778ac1706f0	2026-04-11 08:12:57.487+00	Network Error	500 Internal Server Error	/api/appointments	Android App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
fb8d25c3-e8c6-425a-83bc-185b08705261	2026-04-11 08:23:36.345+00	API Failure	Invalid Response Format	/api/lab-results	Android App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
c1d074f2-a84c-4558-ab79-e789988f8497	2026-04-11 08:59:44.41+00	Timeout	Connection Refused	/api/notifications	Android App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
c3c98727-043b-49d7-84c3-822033181346	2026-04-11 09:15:39.891+00	Validation Error	503 Service Unavailable	/api/appointments	iOS App	Jeddah (Western)	20	\N	2026-04-16 05:00:00+00
4811b0a9-3eec-4cee-ad3f-45d1f2220bb1	2026-04-11 09:24:51.73+00	Timeout	Invalid Response Format	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
4d435c41-79ca-41df-9078-ec7365b1af09	2026-04-11 09:25:56.004+00	API Failure	400 Bad Request	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
3e6ba766-2306-43c5-a9c3-92f0c3c85778	2026-04-11 09:28:25.261+00	App Error	Connection Refused	/api/lab-results	iOS App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
7fcb4cf2-cb87-4029-93c2-f68274dfc9e7	2026-04-11 09:39:11.529+00	API Failure	500 Internal Server Error	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-16 05:00:00+00
41afe0c9-8af8-44c4-937f-69b7e67ad91f	2026-04-11 09:42:47.224+00	Auth Error	400 Bad Request	/api/appointments	Android App	Jeddah (Western)	7	\N	2026-04-16 05:00:00+00
1f221a92-144a-4850-bab3-ac65406917ec	2026-04-11 09:48:33.8+00	Network Error	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
1a69a5fc-0534-43f1-ab24-b4859385ab02	2026-04-11 09:51:24.094+00	Validation Error	500 Internal Server Error	/api/appointments	iOS App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
a898e3a3-5d26-4ce4-85d2-1ac0c3f98dcd	2026-04-11 10:07:34.284+00	Timeout	Invalid Response Format	/api/lab-results	iOS App	Madinah (Western / North-West)	16	\N	2026-04-16 05:00:00+00
d311f040-b1f1-458f-94e6-4d114792870f	2026-04-11 10:35:27.426+00	Validation Error	400 Bad Request	/api/auth/login	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
2dcb001b-1932-47c1-b9f6-7b323def44f8	2026-04-11 11:33:16.434+00	Timeout	Connection Refused	/api/notifications	iOS App	Riyadh (Central)	9	\N	2026-04-16 05:00:00+00
fafdfba3-787b-41be-abbc-541eb1087d3a	2026-04-11 11:46:33.265+00	Validation Error	Request Timeout	/api/auth/login	iOS App	Jeddah (Western)	1	\N	2026-04-16 05:00:00+00
928cf3cc-9a3b-4cda-bda6-d6dd2ca7aae2	2026-04-11 12:00:10.522+00	API Failure	Network Error	/api/appointments	Android App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
077816bc-4dbb-4937-b0ae-a78a1109b660	2026-04-11 12:01:36.617+00	Auth Error	Null Reference Exception - Medications	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
9edcf813-ce8b-414c-a217-c3dfbcfafb1a	2026-04-11 12:16:16.25+00	Validation Error	Connection Refused	/api/lab-results	Android App	Jeddah (Western)	11	\N	2026-04-16 05:00:00+00
725c8e40-22bb-452f-96c8-11fa09bb122c	2026-04-11 12:31:36.545+00	Timeout	Connection Refused	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-16 05:00:00+00
25318cda-7347-4941-afa4-88923c615cba	2026-04-11 12:52:09.556+00	Network Error	503 Service Unavailable	/api/medications	Android App	Madinah (Western / North-West)	8	\N	2026-04-16 05:00:00+00
9b7c6c9d-96ce-49d3-a253-ed73880a55ff	2026-04-11 12:53:37.385+00	API Failure	500 Internal Server Error	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
29ff7d97-e95d-4219-a29e-b30410c08177	2026-04-11 13:01:55.013+00	Network Error	400 Bad Request	/api/patients	iOS App	Madinah (Western / North-West)	20	\N	2026-04-16 05:00:00+00
c4ab42a8-09f6-452f-9881-ea7034fb52ac	2026-04-11 13:05:39.561+00	API Failure	Connection Refused	/api/auth/login	Android App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
155706f6-8327-49b8-b377-8675dcfbdd2c	2026-04-11 13:14:24.129+00	Timeout	Invalid Response Format	/api/patients	Android App	Madinah (Western / North-West)	1	\N	2026-04-16 05:00:00+00
008d0b3b-c2f7-4d33-aaec-bcfedea0636c	2026-04-11 15:06:06.782+00	Timeout	400 Bad Request	/api/lab-results	Android App	Madinah (Western / North-West)	7	\N	2026-04-16 05:00:00+00
25e6ae84-0626-43f9-af5f-8fca36fd753b	2026-04-11 15:20:44.669+00	API Failure	Connection Refused	/api/notifications	Android App	Madinah (Western / North-West)	12	\N	2026-04-16 05:00:00+00
7692eaa2-3be1-4bf8-9d6d-f3f1ac85893b	2026-04-11 15:41:58.214+00	Timeout	400 Bad Request	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
310cbfe0-f6fa-4859-bf24-4184b5f048d5	2026-04-11 15:43:05.177+00	Network Error	Connection Refused	/api/lab-results	Android App	Madinah (Western / North-West)	20	\N	2026-04-16 05:00:00+00
6846d7a4-2fb3-4402-83fe-bc4ba1058b4e	2026-04-11 15:48:09.743+00	API Failure	500 Internal Server Error	/api/lab-results	Android App	Riyadh (Central)	4	\N	2026-04-16 05:00:00+00
2615622f-e28a-4739-8580-4b41cb7f9757	2026-04-11 16:08:23.072+00	Timeout	Null Reference Exception - Medications	/api/auth/login	iOS App	Riyadh (Central)	10	\N	2026-04-16 05:00:00+00
45ad9b1f-fc67-4836-84e3-998b5b56a498	2026-04-11 16:21:22.602+00	Timeout	Network Error	/api/lab-results	iOS App	Jeddah (Western)	14	\N	2026-04-16 05:00:00+00
1bb42f37-d631-432a-bf92-7ee2886b317c	2026-04-11 16:51:56.207+00	Timeout	500 Internal Server Error	/api/auth/login	iOS App	Riyadh (Central)	9	\N	2026-04-16 05:00:00+00
1fdf37bf-ebaa-406e-908f-dd9988672919	2026-04-11 17:12:01.289+00	Auth Error	400 Bad Request	/api/lab-results	Android App	Riyadh (Central)	11	\N	2026-04-16 05:00:00+00
852f922b-ed13-4742-880a-adb6243c98ba	2026-04-11 17:18:59.901+00	Validation Error	Null Reference Exception - Medications	/api/notifications	Android App	Jeddah (Western)	1	\N	2026-04-16 05:00:00+00
03048de1-e4a6-43ee-a744-4bb1a085326a	2026-04-11 17:20:58.55+00	Timeout	Request Timeout	/api/patients	iOS App	Riyadh (Central)	7	\N	2026-04-16 05:00:00+00
43df5f84-ed77-45a7-af12-715fe9a5856f	2026-04-11 17:45:54.189+00	Network Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Riyadh (Central)	15	\N	2026-04-16 05:00:00+00
9d6d9687-00cd-47ba-86b2-2d5ebe642106	2026-04-11 17:59:32.947+00	Timeout	500 Internal Server Error	/api/auth/login	Android App	Riyadh (Central)	11	\N	2026-04-16 05:00:00+00
5c98cf60-2844-4436-85c9-b1b5cc589584	2026-04-11 19:04:17.038+00	App Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
d0ee5187-e8f4-41dd-a069-6070575b0e33	2026-04-11 19:05:02.202+00	App Error	Connection Refused	/api/notifications	iOS App	Madinah (Western / North-West)	10	\N	2026-04-16 05:00:00+00
f33d5178-2332-4654-8326-07b017d3f7dc	2026-04-11 19:08:30.124+00	API Failure	Network Error	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-16 05:00:00+00
c125f4ee-66a6-4256-947a-f98eefa51f1f	2026-04-11 19:35:38.76+00	Timeout	503 Service Unavailable	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-16 05:00:00+00
14216241-67c8-492d-9bc9-3564786fe466	2026-04-11 19:46:06.957+00	Network Error	Invalid Response Format	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
6c88e2b3-0e3d-4b8b-972a-61875a572102	2026-04-11 19:47:59.739+00	Timeout	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-16 05:00:00+00
540a2e18-ffd3-42f3-b501-aec7361cd035	2026-04-11 19:49:58.752+00	Validation Error	Network Error	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
45bded31-439e-4057-9953-7553bbc0bfbc	2026-04-11 20:29:01.265+00	Validation Error	Request Timeout	/api/lab-results	iOS App	Jeddah (Western)	5	\N	2026-04-16 05:00:00+00
beb910a6-6944-4421-90d4-4b8e59f92f9e	2026-04-11 20:30:24.151+00	Auth Error	503 Service Unavailable	/api/medications	iOS App	Madinah (Western / North-West)	9	\N	2026-04-16 05:00:00+00
1ff17401-8a72-460e-b774-1130b1f53990	2026-04-11 20:45:56.643+00	Validation Error	Request Timeout	/api/lab-results	Android App	Madinah (Western / North-West)	18	\N	2026-04-16 05:00:00+00
864404dd-37d9-43f1-a661-0be3a4f261e3	2026-04-11 20:47:50.391+00	API Failure	Invalid Token - /api/auth/refresh	/api/medications	Android App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
eaf68578-7147-461d-a7b8-44aedb77a6d8	2026-04-11 20:50:24.23+00	Timeout	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Jeddah (Western)	14	\N	2026-04-16 05:00:00+00
80cec67b-b381-43d3-b9dd-0b6f3b47440d	2026-04-11 21:13:57.628+00	API Failure	Network Error	/api/patients	iOS App	Riyadh (Central)	4	\N	2026-04-16 05:00:00+00
c8924251-8a4b-4eae-8a68-d466722060da	2026-04-11 21:23:41.91+00	Validation Error	Invalid Response Format	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-16 05:00:00+00
6843130c-ef38-47df-bd32-d1eec79fe6f0	2026-04-11 21:41:38.646+00	Timeout	503 Service Unavailable	/api/lab-results	Android App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
2376b131-c029-44cc-b8e3-b0d520be3c2b	2026-04-11 21:46:01.686+00	Network Error	Network Error	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
c754be83-24c2-4e4b-a1ff-a5414262f275	2026-04-11 21:58:29.888+00	Auth Error	Invalid Response Format	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
513fc3e2-577f-4c91-b402-9569330cb0f3	2026-04-11 22:22:30.658+00	Timeout	Network Error	/api/lab-results	Android App	Riyadh (Central)	2	\N	2026-04-16 05:00:00+00
da52d012-7b97-4727-8842-7a6d9f2b8cfe	2026-04-11 22:59:26.273+00	Timeout	400 Bad Request	/api/appointments	Android App	Madinah (Western / North-West)	13	\N	2026-04-16 05:00:00+00
7053ecd7-2b59-448d-bf2c-60e18cd18ad9	2026-04-11 23:13:48.016+00	Network Error	Connection Refused	/api/medications	iOS App	Riyadh (Central)	18	\N	2026-04-16 05:00:00+00
ccd22cad-25b0-45b3-bcb3-13ca93e4022d	2026-04-12 00:14:57.031+00	API Failure	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Jeddah (Western)	12	\N	2026-04-16 05:00:00+00
1ffee202-da66-4892-978a-bdd8c5911b8a	2026-04-12 00:26:12.206+00	Auth Error	503 Service Unavailable	/api/auth/refresh	Android App	Riyadh (Central)	10	\N	2026-04-16 05:00:00+00
d8588cca-5037-4d9f-9cda-f54c20ecbb09	2026-04-12 00:56:31.214+00	API Failure	Invalid Token - /api/auth/refresh	/api/medications	Android App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
c5207efd-d7c7-4e8d-a565-8465383214ab	2026-04-12 01:02:02.798+00	Network Error	400 Bad Request	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-16 05:00:00+00
ab46a82a-f1c7-40da-aa21-40be43da9278	2026-04-12 01:12:44.498+00	Network Error	500 Internal Server Error	/api/lab-results	Android App	Madinah (Western / North-West)	1	\N	2026-04-16 05:00:00+00
110e472a-ea59-4396-aa71-36bef55aaa11	2026-04-12 01:24:47.961+00	Auth Error	500 Internal Server Error	/api/auth/login	iOS App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
33978a6a-6e98-4a4b-a17a-d113477bde26	2026-04-12 01:40:04.913+00	App Error	Null Reference Exception - Medications	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-16 05:00:00+00
4812662c-9fbf-4a58-9b85-1db052b64cfb	2026-04-12 01:40:20.388+00	Timeout	Network Error	/api/appointments	iOS App	Jeddah (Western)	17	\N	2026-04-16 05:00:00+00
df661741-1e84-465b-a97e-467c431f33ee	2026-04-12 01:54:43.118+00	Network Error	Invalid Response Format	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-16 05:00:00+00
5e2a72fe-8e93-4613-aac1-f365132748d1	2026-04-12 01:56:27.858+00	Network Error	400 Bad Request	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
6da93a74-b317-4b6b-9c1a-3e5f24e86e11	2026-04-12 02:44:26.321+00	Validation Error	400 Bad Request	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-16 05:00:00+00
e7e73249-4562-4d76-aa56-8f0e7de16bc1	2026-04-12 03:04:50.618+00	App Error	Invalid Response Format	/api/lab-results	Android App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
39a227d3-6793-4499-ac69-9fe067fa7418	2026-04-12 04:08:09.884+00	Network Error	Invalid Response Format	/api/notifications	iOS App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
4e0f14c4-08df-4ff9-a69c-d68403dbbc30	2026-04-12 04:18:38.962+00	App Error	Connection Refused	/api/notifications	Android App	Riyadh (Central)	16	\N	2026-04-16 05:00:00+00
dd742991-1a6d-452b-b9dc-f9b6d026336e	2026-04-12 04:40:07.75+00	API Failure	500 Internal Server Error	/api/notifications	iOS App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
3e6e2638-69c3-4980-b7eb-1760f458084b	2026-04-12 04:45:43.699+00	Validation Error	Invalid Response Format	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
e429c850-a67f-4838-b08c-726967469867	2026-04-12 04:55:27.57+00	App Error	Invalid Response Format	/api/auth/login	Android App	Jeddah (Western)	1	\N	2026-04-16 05:00:00+00
2ae4d632-51bd-4cbf-9b6c-4f6e92d7d3fd	2026-04-12 05:10:14.6+00	Timeout	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Jeddah (Western)	10	\N	2026-04-16 05:00:00+00
954fd852-eeac-4e65-8b0b-35620240f9c8	2026-04-12 05:11:58.853+00	Network Error	Network Error	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-16 05:00:00+00
032d1bfe-b7cd-40c5-93e3-45869032faf8	2026-04-12 05:12:39.246+00	Network Error	Invalid Response Format	/api/patients	Android App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
2ee12912-ca23-4800-a422-b34dfec99c01	2026-04-12 05:21:49.968+00	App Error	500 Internal Server Error	/api/lab-results	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
3c186cdb-ad0c-4ef8-802b-4391cf448eca	2026-04-12 05:22:11.884+00	Validation Error	Connection Refused	/api/notifications	Android App	Madinah (Western / North-West)	13	\N	2026-04-16 05:00:00+00
03534f20-e902-4908-86a8-33bee592b3e1	2026-04-12 05:58:45.959+00	API Failure	Null Reference Exception - Medications	/api/patients	Android App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
7403b837-acaf-48b3-90b8-e3929f9f1078	2026-04-12 06:06:53.693+00	API Failure	Network Error	/api/lab-results	Android App	Riyadh (Central)	10	\N	2026-04-16 05:00:00+00
f7d9f75c-164b-47d2-9b5b-9b0df67cc361	2026-04-12 06:16:27.298+00	Validation Error	Invalid Response Format	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
36ce6a90-669e-4839-b5a2-b3d65a93d248	2026-04-12 06:16:56.192+00	Validation Error	Request Timeout	/api/auth/refresh	Android App	Riyadh (Central)	4	\N	2026-04-16 05:00:00+00
19e48df2-dd67-48e8-86b2-89f326526b8d	2026-04-12 06:31:06.957+00	Auth Error	503 Service Unavailable	/api/auth/refresh	Android App	Riyadh (Central)	4	\N	2026-04-16 05:00:00+00
1319a1fb-4ca7-422b-a5b2-dfa268a8efbf	2026-04-12 06:55:37.939+00	API Failure	500 Internal Server Error	/api/notifications	iOS App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
83d2f96f-9ac5-4058-8afd-e0ef367731f3	2026-04-12 06:55:51.444+00	Validation Error	500 Internal Server Error	/api/lab-results	Android App	Riyadh (Central)	10	\N	2026-04-16 05:00:00+00
eeedc15c-ec38-4322-af7b-4538855f7ed3	2026-04-12 07:29:27.012+00	API Failure	Network Error	/api/prescriptions	iOS App	Jeddah (Western)	18	\N	2026-04-16 05:00:00+00
73b43b73-538a-46f5-9f58-66a9bb0800ca	2026-04-12 09:36:43.253+00	API Failure	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
f4cec099-e6d6-43e1-a8df-50ab94441a19	2026-04-12 09:50:16.992+00	Timeout	Invalid Token - /api/auth/refresh	/api/patients	Android App	Jeddah (Western)	17	\N	2026-04-16 05:00:00+00
ddcc725e-2d45-45dd-b5a2-7c086b5cfd73	2026-04-12 10:23:01.105+00	Timeout	Null Reference Exception - Medications	/api/lab-results	Android App	Madinah (Western / North-West)	1	\N	2026-04-16 05:00:00+00
5b718fa4-6aba-474b-9de1-c5a11dcb9670	2026-04-12 10:24:27.192+00	API Failure	Connection Refused	/api/notifications	Android App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
eb4529e4-d921-4476-afcb-73e95d6f8355	2026-04-12 10:36:30.085+00	Timeout	500 Internal Server Error	/api/patients	iOS App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
72ac694c-070f-4eae-92cf-1b45963c6775	2026-04-12 10:38:06.9+00	Timeout	Connection Refused	/api/medications	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
b1a14ea1-6795-47a7-a6ca-959102f67be4	2026-04-12 10:44:54.308+00	App Error	503 Service Unavailable	/api/prescriptions	Android App	Madinah (Western / North-West)	16	\N	2026-04-16 05:00:00+00
e1fd76a2-a869-4fc7-a47e-3366f2466080	2026-04-12 10:47:36.927+00	API Failure	500 Internal Server Error	/api/appointments	iOS App	Jeddah (Western)	19	\N	2026-04-16 05:00:00+00
522d9648-ceda-41da-8dab-f49a55cf1f81	2026-04-12 11:08:12.404+00	Network Error	Null Reference Exception - Medications	/api/appointments	Android App	Riyadh (Central)	20	\N	2026-04-16 05:00:00+00
060172fc-57b2-4e5b-8455-d9f014865de5	2026-04-12 11:23:47.879+00	API Failure	Request Timeout	/api/notifications	iOS App	Jeddah (Western)	19	\N	2026-04-16 05:00:00+00
cd918734-5b2f-4a1a-b0f4-db9c91365fa7	2026-04-12 11:28:03.2+00	Auth Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Jeddah (Western)	17	\N	2026-04-16 05:00:00+00
728bf6c5-fcb6-4346-9326-ec3fc3be698d	2026-04-12 11:41:53.207+00	Timeout	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Riyadh (Central)	2	\N	2026-04-16 05:00:00+00
016aca51-c5f7-4495-817e-e8c4a8a71e9d	2026-04-12 11:44:15.819+00	App Error	503 Service Unavailable	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-16 05:00:00+00
d4cd84d9-a2da-4424-a0d1-62749fbef192	2026-04-12 11:59:45.528+00	API Failure	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Madinah (Western / North-West)	18	\N	2026-04-16 05:00:00+00
60f2766b-34fb-42cb-9907-d33007e5e92e	2026-04-12 12:02:14.399+00	App Error	Network Error	/api/notifications	iOS App	Madinah (Western / North-West)	14	\N	2026-04-16 05:00:00+00
95e03512-292c-4c90-9bce-989b36cb112e	2026-04-12 12:19:33.293+00	Timeout	503 Service Unavailable	/api/notifications	iOS App	Riyadh (Central)	19	\N	2026-04-16 05:00:00+00
2c6b3d87-db25-4255-af16-4c2b4fdf2b59	2026-04-12 12:22:16.064+00	App Error	Request Timeout	/api/prescriptions	Android App	Jeddah (Western)	9	\N	2026-04-16 05:00:00+00
0af365e5-69b3-4f7f-9b8a-c9b206c49b7f	2026-04-12 12:28:36.031+00	Network Error	Request Timeout	/api/prescriptions	iOS App	Jeddah (Western)	8	\N	2026-04-16 05:00:00+00
8314807f-f4bf-4db0-b734-2c536323eee9	2026-04-12 12:31:24.544+00	Auth Error	Connection Refused	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-16 05:00:00+00
4b676c7d-89ff-414a-95b6-968a85927c64	2026-04-12 12:36:58.599+00	Auth Error	Network Error	/api/auth/refresh	iOS App	Riyadh (Central)	17	\N	2026-04-16 05:00:00+00
5974efab-74c0-4fae-8a9d-ead74a077c54	2026-04-12 12:50:27.178+00	Validation Error	Invalid Response Format	/api/auth/refresh	iOS App	Madinah (Western / North-West)	16	\N	2026-04-16 05:00:00+00
f3551f4c-21c7-4ef5-8ffb-ecbc83d1f007	2026-04-12 12:51:05.272+00	Auth Error	400 Bad Request	/api/lab-results	iOS App	Riyadh (Central)	19	\N	2026-04-16 05:00:00+00
c60b56bf-6765-4a88-a4e5-c1972fbcd48e	2026-04-12 12:53:34.307+00	API Failure	Request Timeout	/api/prescriptions	iOS App	Jeddah (Western)	8	\N	2026-04-16 05:00:00+00
b62db175-11f4-4d24-a08c-5a0460d3f213	2026-04-12 12:58:44.012+00	API Failure	400 Bad Request	/api/appointments	iOS App	Madinah (Western / North-West)	13	\N	2026-04-16 05:00:00+00
6f03694a-81b1-4fb4-b9bd-fd7983147c92	2026-04-12 12:59:31.825+00	App Error	Connection Refused	/api/patients	iOS App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
3a32ef58-c76d-4afc-a620-cba9179786e9	2026-04-12 13:18:19.34+00	Auth Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
672b03c8-8d60-4b7a-82f9-30b2159063ca	2026-04-12 13:31:10.901+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Riyadh (Central)	13	\N	2026-04-16 05:00:00+00
6dccaf28-60a3-4fe3-8be6-ed6a917a917e	2026-04-12 14:02:59.348+00	Timeout	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
accc06bf-491c-4600-b59b-329098e0d28c	2026-04-12 14:14:19.38+00	App Error	Invalid Response Format	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-16 05:00:00+00
b905b445-73e3-49a8-951c-aad310b96e5a	2026-04-12 15:06:02.158+00	Timeout	Null Reference Exception - Medications	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
086107cd-bf25-4476-a0ac-266911f1e996	2026-04-12 15:11:14.384+00	Network Error	Request Timeout	/api/auth/login	Android App	Riyadh (Central)	16	\N	2026-04-16 05:00:00+00
4108f23b-58e3-4fa1-9153-f715d328c650	2026-04-12 15:46:15.24+00	App Error	400 Bad Request	/api/appointments	Android App	Jeddah (Western)	18	\N	2026-04-16 05:00:00+00
f5668486-d3bc-4377-a0c3-100f118e065d	2026-04-12 16:14:58.285+00	Network Error	503 Service Unavailable	/api/patients	Android App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
e3558a8f-f652-497f-8468-facdcb736108	2026-04-12 16:37:48.325+00	Network Error	Connection Refused	/api/auth/login	iOS App	Madinah (Western / North-West)	7	\N	2026-04-16 05:00:00+00
41c24eec-e095-4e31-a08d-6c01eb837215	2026-04-12 16:50:44.891+00	Network Error	500 Internal Server Error	/api/medications	iOS App	Riyadh (Central)	9	\N	2026-04-16 05:00:00+00
65676ba1-ba94-4cca-918c-08fbb8c8f83b	2026-04-12 17:00:24.479+00	API Failure	Invalid Response Format	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
bd01499f-00e1-4aba-93bf-4dc3fe70a74c	2026-04-12 17:45:34.059+00	Network Error	Invalid Response Format	/api/prescriptions	iOS App	Madinah (Western / North-West)	19	\N	2026-04-16 05:00:00+00
81c323d2-f77e-40aa-a7f4-382eff0401ad	2026-04-12 18:01:18.555+00	Timeout	Connection Refused	/api/notifications	iOS App	Madinah (Western / North-West)	1	\N	2026-04-16 05:00:00+00
ccdc6773-1ecd-4035-9391-19106dcd96f5	2026-04-12 18:03:03.899+00	API Failure	Network Error	/api/appointments	Android App	Madinah (Western / North-West)	12	\N	2026-04-16 05:00:00+00
54d26e72-a699-4259-bfcb-1235172f33fb	2026-04-12 18:26:02.404+00	Validation Error	Null Reference Exception - Medications	/api/prescriptions	iOS App	Riyadh (Central)	17	\N	2026-04-16 05:00:00+00
59f7a9e0-5984-4e38-b6e4-2acc947936ef	2026-04-12 18:31:37.97+00	App Error	Request Timeout	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-16 05:00:00+00
7e451778-c306-4848-a3e6-70f05a0cd331	2026-04-12 18:52:23.343+00	App Error	400 Bad Request	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-16 05:00:00+00
7f719541-b378-4674-9fa1-ea47dd71b3a9	2026-04-12 19:06:04.744+00	App Error	Connection Refused	/api/patients	Android App	Riyadh (Central)	10	\N	2026-04-16 05:00:00+00
7e757fc5-0046-4463-a9e9-892b044bff21	2026-04-12 19:22:29.665+00	App Error	400 Bad Request	/api/appointments	iOS App	Jeddah (Western)	13	\N	2026-04-16 05:00:00+00
efebd801-4f04-4e79-8dc9-65f61ea0b69e	2026-04-12 19:42:57.953+00	App Error	400 Bad Request	/api/medications	Android App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
4501f3ab-cd85-4dba-ba7c-82885362ccdb	2026-04-12 20:15:44.505+00	App Error	400 Bad Request	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-16 05:00:00+00
c1a9f50f-a0d0-4941-8420-92b57e0e51a2	2026-04-12 20:29:36.525+00	Auth Error	Connection Refused	/api/medications	Android App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
70c17aac-acdc-47c0-ac27-11da6259474f	2026-04-12 20:34:38.423+00	Validation Error	503 Service Unavailable	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-16 05:00:00+00
38fede24-9074-4f9b-a9cb-daa1486c56dd	2026-04-12 21:03:50.42+00	App Error	Network Error	/api/appointments	Android App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
829e5ed9-8ff4-4336-a274-4b6f6f35b629	2026-04-12 21:35:45.62+00	Timeout	503 Service Unavailable	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-16 05:00:00+00
cd5ca302-2c09-4622-a181-c6506b49a322	2026-04-12 21:38:35.728+00	Auth Error	503 Service Unavailable	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-16 05:00:00+00
54d38a6e-1420-4a86-b151-8d8d458329cb	2026-04-12 22:07:27.93+00	Timeout	500 Internal Server Error	/api/patients	Android App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
ad7d7179-196e-418c-8f58-496041080792	2026-04-12 23:05:41.244+00	Network Error	Request Timeout	/api/notifications	iOS App	Madinah (Western / North-West)	17	\N	2026-04-16 05:00:00+00
10648cc1-e2cc-44b6-bff6-c446deddd16d	2026-04-12 23:43:36.195+00	App Error	Invalid Token - /api/auth/refresh	/api/notifications	iOS App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
c2b837a7-a999-477e-b6e7-f1a7ce565466	2026-04-12 23:48:01.51+00	App Error	503 Service Unavailable	/api/prescriptions	iOS App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
6b888492-e4e8-4ed5-b9ed-b27b3f8c0b88	2026-04-13 00:09:09.404+00	API Failure	Request Timeout	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-16 05:00:00+00
bd61e148-bc79-4c5c-b60e-84f2f360f577	2026-04-13 00:16:15.741+00	Validation Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-16 05:00:00+00
f7c6d7fa-1ae1-4c44-8e54-2745061b68f7	2026-04-13 00:30:49.048+00	API Failure	Connection Refused	/api/appointments	iOS App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
483c728e-89a2-4f9e-b7af-682aea144288	2026-04-13 00:36:29.31+00	Timeout	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Jeddah (Western)	11	\N	2026-04-16 05:00:00+00
efd64a23-1b6c-4fff-914f-07226b54f698	2026-04-13 01:09:23.566+00	Auth Error	400 Bad Request	/api/medications	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
2b2f30bc-7620-47af-ad30-ca6080ab9bb6	2026-04-13 01:47:42.057+00	Auth Error	Network Error	/api/auth/login	iOS App	Madinah (Western / North-West)	16	\N	2026-04-16 05:00:00+00
d36978ce-51c2-45a0-a88d-d01fc15d43b1	2026-04-13 02:22:11.148+00	App Error	400 Bad Request	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-16 05:00:00+00
832c8737-0940-43d6-a8d3-69888417ef23	2026-04-13 03:10:27.717+00	App Error	500 Internal Server Error	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-16 05:00:00+00
0de343f6-801e-40b2-b4eb-5895e47a9f76	2026-04-13 03:13:32.816+00	API Failure	Network Error	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
83fc8640-dbae-4c45-8400-dfb39d47f0f0	2026-04-13 03:26:11.879+00	Auth Error	400 Bad Request	/api/medications	iOS App	Riyadh (Central)	17	\N	2026-04-16 05:00:00+00
42b24bb9-30b6-4472-9ece-11fb2f5a0672	2026-04-13 03:30:00.291+00	App Error	Request Timeout	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-16 05:00:00+00
76ea3e5a-7c46-4cf8-92a2-d621fad812c2	2026-04-13 03:32:28.705+00	Network Error	400 Bad Request	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
6e5a3e42-52ae-4e1d-9722-565bd0fd285d	2026-04-13 03:32:40.757+00	Timeout	500 Internal Server Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
9e451f22-36cc-40d6-94f1-570efb67a603	2026-04-13 03:50:06.14+00	Network Error	Invalid Response Format	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
f8b2421b-1eb8-4d31-9bab-4115e025bbbb	2026-04-13 04:27:28.586+00	Validation Error	500 Internal Server Error	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
7ecf7695-d333-4c1e-9a3b-dc084819ab1d	2026-04-13 04:42:30.578+00	Network Error	Connection Refused	/api/appointments	Android App	Jeddah (Western)	11	\N	2026-04-16 05:00:00+00
6e5a98f5-3630-4b0e-ae84-c6c9f3893a4f	2026-04-13 04:43:58.961+00	Validation Error	Null Reference Exception - Medications	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-16 05:00:00+00
e54afdf9-1a75-4c04-a5ca-5a3986e49c83	2026-04-13 05:05:12.515+00	Validation Error	Invalid Response Format	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-16 05:00:00+00
20799847-901f-4d06-a6d8-3bb70c196900	2026-04-13 05:09:54.778+00	App Error	400 Bad Request	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
fe66b2cf-aed7-4e00-b03a-49cb1f45b719	2026-04-13 05:23:38.622+00	Validation Error	Invalid Response Format	/api/medications	iOS App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
c3cecf50-4b5c-4943-b79e-b988a50e8e50	2026-04-13 05:32:44.575+00	Timeout	Request Timeout	/api/patients	Android App	Madinah (Western / North-West)	8	\N	2026-04-16 05:00:00+00
26028ec6-2f75-46cb-aa63-3444805dd1ed	2026-04-13 05:43:15.19+00	API Failure	Connection Refused	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
84e210e0-a5a2-42a1-8226-97dfb9d09eef	2026-04-13 05:57:24.545+00	Timeout	Invalid Response Format	/api/notifications	Android App	Madinah (Western / North-West)	20	\N	2026-04-16 05:00:00+00
fb8f4e43-85bc-4387-85d3-aa1fd9bec56b	2026-04-13 06:28:34.934+00	App Error	Request Timeout	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
9a717b56-cfd2-4416-98ca-f8a065524a25	2026-04-13 06:52:29.452+00	App Error	400 Bad Request	/api/auth/login	iOS App	Riyadh (Central)	6	\N	2026-04-16 05:00:00+00
c64dfdb5-3fa9-4554-bc18-9f9a18dc0ef9	2026-04-13 06:57:52.834+00	App Error	503 Service Unavailable	/api/medications	Android App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
d6f8096a-5432-4607-90ee-a5cfeaa0dd76	2026-04-13 07:12:12.42+00	App Error	Connection Refused	/api/auth/refresh	Android App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
afd1ad56-b2c4-4484-8106-eaca452f9d30	2026-04-13 07:13:56.531+00	Network Error	Request Timeout	/api/prescriptions	Android App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
06bbf1d4-d7d7-46f6-bcdb-847ecae0966a	2026-04-13 07:29:01.505+00	Validation Error	Request Timeout	/api/appointments	Android App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
20374c91-4e9d-44c6-9e4f-4070367f3a6f	2026-04-13 07:36:42.013+00	Network Error	Request Timeout	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-16 05:00:00+00
e7077dd1-f1c0-4588-8519-9ac861d813dd	2026-04-13 08:27:43.122+00	App Error	Connection Refused	/api/prescriptions	Android App	Riyadh (Central)	19	\N	2026-04-16 05:00:00+00
d6d9c627-c363-47a6-9fa3-a397ec7262fb	2026-04-13 08:29:13.022+00	Network Error	Network Error	/api/notifications	iOS App	Madinah (Western / North-West)	6	\N	2026-04-16 05:00:00+00
7151b17e-350d-465f-a600-985fc5de6db4	2026-04-13 08:30:37.261+00	Validation Error	503 Service Unavailable	/api/medications	Android App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
bb9256c4-3844-43f1-a65d-acf8282e046e	2026-04-13 09:35:51.681+00	Network Error	500 Internal Server Error	/api/medications	Android App	Jeddah (Western)	7	\N	2026-04-16 05:00:00+00
27cc3f94-ac91-4f0e-8c9a-435e5b96b511	2026-04-13 10:06:24.119+00	Timeout	Connection Refused	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-16 05:00:00+00
d9130ae5-eb84-4046-aabe-401c4d86dd43	2026-04-13 10:29:24.212+00	Auth Error	503 Service Unavailable	/api/patients	Android App	Madinah (Western / North-West)	7	\N	2026-04-16 05:00:00+00
bf64faa6-28e7-48ad-85aa-a75fd0a7ba1b	2026-04-13 11:04:14.749+00	Auth Error	Invalid Response Format	/api/notifications	iOS App	Riyadh (Central)	10	\N	2026-04-16 05:00:00+00
8a7b4c61-567a-4862-8b4a-5e76f7c308b0	2026-04-13 11:32:27.267+00	Auth Error	Network Error	/api/auth/login	Android App	Riyadh (Central)	11	\N	2026-04-16 05:00:00+00
ac5a4457-cebc-4dc8-adb8-30b6c8d18b23	2026-04-13 11:32:54.77+00	Network Error	Request Timeout	/api/prescriptions	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
6dfde92f-662b-40db-ad77-53b6a98d55c4	2026-04-13 12:14:41.51+00	Auth Error	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Jeddah (Western)	20	\N	2026-04-16 05:00:00+00
245db698-026f-46a1-90b1-ad67a448ce63	2026-04-13 12:32:36.648+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
470bfc8a-7449-4bd4-8e67-3e0bab5db005	2026-04-13 12:43:12.936+00	Timeout	503 Service Unavailable	/api/prescriptions	iOS App	Riyadh (Central)	15	\N	2026-04-16 05:00:00+00
242bcd90-b19a-49c6-872c-0daa0fb3e474	2026-04-13 13:10:42.796+00	Network Error	Network Error	/api/auth/refresh	iOS App	Jeddah (Western)	20	\N	2026-04-16 05:00:00+00
9416ecc1-e86a-409e-b6c7-a4e7f63f8a8f	2026-04-13 13:23:28.586+00	Auth Error	400 Bad Request	/api/auth/login	iOS App	Riyadh (Central)	19	\N	2026-04-16 05:00:00+00
05be8f22-8179-4c69-bb24-8b21790e0435	2026-04-13 13:40:22.152+00	App Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Madinah (Western / North-West)	13	\N	2026-04-16 05:00:00+00
11dc7327-9aea-4e0f-a635-db32f738f380	2026-04-13 13:43:15.423+00	Auth Error	503 Service Unavailable	/api/prescriptions	Android App	Riyadh (Central)	17	\N	2026-04-16 05:00:00+00
9ffa05e7-ac09-4715-af59-b4b812441a14	2026-04-13 13:44:04.332+00	Network Error	400 Bad Request	/api/auth/refresh	Android App	Jeddah (Western)	8	\N	2026-04-16 05:00:00+00
69a755d1-f373-4b1f-a8b3-e9424d8c60a5	2026-04-13 15:41:27.044+00	Auth Error	400 Bad Request	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
ba18dae7-4c8e-4e57-869c-1a568bf252d2	2026-04-13 15:51:09.709+00	API Failure	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Jeddah (Western)	18	\N	2026-04-16 05:00:00+00
7ef1ed47-96d8-4a9c-bbae-105c7765b578	2026-04-13 15:52:18.514+00	Network Error	Request Timeout	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
82ee16fe-2436-4d35-aaba-058d8a221c17	2026-04-13 16:12:04.697+00	App Error	Request Timeout	/api/patients	iOS App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
8fb84bce-0372-43e7-9102-14f0966035d3	2026-04-13 16:13:41.844+00	Timeout	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
02a93ac1-23d0-4654-8946-0b260e522a7e	2026-04-13 16:51:34.914+00	Auth Error	Invalid Response Format	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
aa5cd150-5ef3-4b27-9b4f-61d2fab2e9e6	2026-04-13 17:06:57.484+00	App Error	Connection Refused	/api/auth/login	iOS App	Jeddah (Western)	14	\N	2026-04-16 05:00:00+00
f294d20b-1112-44b9-9416-a777c735379e	2026-04-13 17:41:37.731+00	Validation Error	400 Bad Request	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-16 05:00:00+00
c4581df4-3a3d-4d64-b629-6bcdf9d39163	2026-04-13 17:46:28.773+00	Timeout	Request Timeout	/api/appointments	Android App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
fcf9ad43-5789-4e28-8aeb-cee5c5d0a891	2026-04-13 18:52:29.431+00	Network Error	400 Bad Request	/api/medications	Android App	Jeddah (Western)	5	\N	2026-04-16 05:00:00+00
5aa3fcaf-9b7a-411a-8684-27f0c1d9f2ef	2026-04-13 19:11:24.226+00	Auth Error	400 Bad Request	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-16 05:00:00+00
8efe1e49-4890-4f80-8b49-ed24a6acc2ed	2026-04-13 19:53:45.714+00	Validation Error	500 Internal Server Error	/api/prescriptions	Android App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
90918974-0c36-49ae-9058-b147fbe2f6d3	2026-04-13 20:03:17.412+00	Network Error	503 Service Unavailable	/api/prescriptions	iOS App	Riyadh (Central)	17	\N	2026-04-16 05:00:00+00
4dc40b00-1f9b-47f3-aae4-d5f1d19f780a	2026-04-13 20:06:22.698+00	Network Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
0a4012e1-79f4-4cf5-b820-69a275198733	2026-04-13 20:40:28.061+00	API Failure	Network Error	/api/medications	iOS App	Riyadh (Central)	15	\N	2026-04-16 05:00:00+00
b65b41de-c404-4ef9-b380-01f5a1e275e8	2026-04-13 20:53:33.966+00	Auth Error	Network Error	/api/appointments	Android App	Riyadh (Central)	19	\N	2026-04-16 05:00:00+00
41649be0-4c7e-444c-aceb-dfb6b3eeabd6	2026-04-13 21:00:05.664+00	API Failure	503 Service Unavailable	/api/auth/login	Android App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
162caa21-2bdf-4ab5-ae64-2e3186c198e3	2026-04-13 22:08:17.242+00	App Error	Null Reference Exception - Medications	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
ee626fc6-36ce-4c00-8fa9-bc6ded012da2	2026-04-13 22:22:32.072+00	Auth Error	Invalid Response Format	/api/patients	iOS App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
7839d210-512e-4746-a4db-1555c890292b	2026-04-13 22:33:36.82+00	Auth Error	Invalid Response Format	/api/medications	Android App	Riyadh (Central)	2	\N	2026-04-16 05:00:00+00
8afecd4c-e806-49a3-92c2-3eae1fe52de3	2026-04-13 23:08:09.018+00	Validation Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Riyadh (Central)	6	\N	2026-04-16 05:00:00+00
24a16475-0bab-4c42-b253-1f5b5b353850	2026-04-13 23:09:29.239+00	Network Error	Invalid Response Format	/api/prescriptions	Android App	Madinah (Western / North-West)	14	\N	2026-04-16 05:00:00+00
0aba7e34-5342-493a-9008-febf3eac514b	2026-04-13 23:58:15.025+00	API Failure	Null Reference Exception - Medications	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-16 05:00:00+00
826406a0-6b59-457b-9113-3586ca909909	2026-04-14 00:02:08.566+00	Timeout	503 Service Unavailable	/api/medications	Android App	Jeddah (Western)	5	\N	2026-04-16 05:00:00+00
8b681372-e2c7-4e7e-9c54-4e48fbfb0310	2026-04-14 00:41:25.311+00	Auth Error	Invalid Response Format	/api/lab-results	Android App	Madinah (Western / North-West)	18	\N	2026-04-16 05:00:00+00
61ee1a34-ca97-4e88-be6e-a9ba13d364e4	2026-04-14 00:47:41.897+00	Timeout	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-16 05:00:00+00
ad00ee25-f357-4266-b341-73377abb26bd	2026-04-14 02:23:54.236+00	Auth Error	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Riyadh (Central)	19	\N	2026-04-16 05:00:00+00
2a6cfdb7-d3b4-4a76-acb8-9de4ec4d1857	2026-04-14 03:37:19.954+00	Network Error	500 Internal Server Error	/api/auth/login	iOS App	Madinah (Western / North-West)	4	\N	2026-04-16 05:00:00+00
ab485a86-ded7-45ca-9af6-a54b688135b4	2026-04-14 03:42:17.111+00	Auth Error	Null Reference Exception - Medications	/api/patients	Android App	Madinah (Western / North-West)	10	\N	2026-04-16 05:00:00+00
07cc52f3-7c4c-42bb-b77c-69cfbc41615e	2026-04-14 04:12:21.01+00	Validation Error	500 Internal Server Error	/api/lab-results	Android App	Madinah (Western / North-West)	6	\N	2026-04-16 05:00:00+00
cf0ba1d6-6b22-4e84-b107-426754a1052d	2026-04-14 04:41:10.226+00	Timeout	500 Internal Server Error	/api/notifications	iOS App	Jeddah (Western)	9	\N	2026-04-16 05:00:00+00
a5c073dd-41ad-44a7-b7ce-c0a551264d28	2026-04-14 04:44:33.413+00	Auth Error	Invalid Response Format	/api/notifications	Android App	Riyadh (Central)	18	\N	2026-04-16 05:00:00+00
ecebdae3-f459-43b5-a0db-88890d49583a	2026-04-14 04:45:13.685+00	Auth Error	Connection Refused	/api/auth/login	Android App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
1bcecb3b-fd7f-4578-97d9-5ec94ae91b89	2026-04-14 05:04:21.105+00	Validation Error	Connection Refused	/api/patients	iOS App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
877640e9-d621-4e90-8922-7caf6e82ebc3	2026-04-14 05:13:43.547+00	Network Error	Invalid Response Format	/api/auth/refresh	Android App	Riyadh (Central)	19	\N	2026-04-16 05:00:00+00
01752b6e-4e05-402d-a172-73377fcffe04	2026-04-14 05:27:59.324+00	Network Error	Connection Refused	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-16 05:00:00+00
bae8ac7b-afb1-4d1f-a2f9-becdd0574cf0	2026-04-14 06:11:55.806+00	Auth Error	503 Service Unavailable	/api/auth/login	iOS App	Riyadh (Central)	6	\N	2026-04-16 05:00:00+00
7397cad1-0695-47b6-adc1-0b72c07313b7	2026-04-14 06:25:41.057+00	Network Error	Null Reference Exception - Medications	/api/prescriptions	Android App	Jeddah (Western)	20	\N	2026-04-16 05:00:00+00
781c4766-23a9-45c6-8bd9-3648c61c4e1b	2026-04-14 06:40:27.268+00	Validation Error	Request Timeout	/api/medications	iOS App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
63f5962c-5622-4c6a-8ff4-fce1da1062dd	2026-04-14 06:55:03.778+00	Validation Error	Connection Refused	/api/patients	Android App	Jeddah (Western)	10	\N	2026-04-16 05:00:00+00
291c962d-553f-49d3-864e-f3e00cad3118	2026-04-14 07:07:01.145+00	Timeout	503 Service Unavailable	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
23709219-4b17-4d01-ae70-2fd313f95662	2026-04-14 07:23:09.584+00	Auth Error	Null Reference Exception - Medications	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
37fda354-0b8a-41e0-8b51-b05d267b4ca3	2026-04-14 07:30:14.311+00	App Error	Request Timeout	/api/appointments	Android App	Jeddah (Western)	5	\N	2026-04-16 05:00:00+00
86e05450-1a93-4b19-bea2-58dfb4073db8	2026-04-14 07:40:37.762+00	App Error	503 Service Unavailable	/api/appointments	Android App	Riyadh (Central)	20	\N	2026-04-16 05:00:00+00
fdb1a421-5e40-4e4f-8d6a-c39612a99a5c	2026-04-14 07:41:39.726+00	App Error	Invalid Response Format	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
b3f5c675-a38c-4dc6-a800-0516cb127af2	2026-04-14 07:43:29.884+00	API Failure	503 Service Unavailable	/api/auth/login	iOS App	Madinah (Western / North-West)	14	\N	2026-04-16 05:00:00+00
75aa0a3c-4d7c-4b68-9775-e4be2c682654	2026-04-14 08:22:06.953+00	Auth Error	500 Internal Server Error	/api/lab-results	Android App	Madinah (Western / North-West)	19	\N	2026-04-16 05:00:00+00
8d5ecc12-bc18-4419-aa09-11ff83a7da87	2026-04-14 08:29:57.667+00	Timeout	Request Timeout	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-16 05:00:00+00
f0488a91-8fe6-46a9-b943-e8a67fab5fb1	2026-04-14 08:42:09.018+00	Network Error	Invalid Response Format	/api/patients	iOS App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
d495e92b-3b8c-4214-9e33-3e5a1e78085e	2026-04-14 08:51:46.936+00	Auth Error	400 Bad Request	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
d8525890-98dd-46da-ad52-be90633cb5d8	2026-04-14 09:05:29.715+00	API Failure	Null Reference Exception - Medications	/api/medications	iOS App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
1ea5d4f2-a266-4c12-aaac-d83002afdde4	2026-04-14 09:44:32.702+00	Timeout	400 Bad Request	/api/patients	iOS App	Jeddah (Western)	10	\N	2026-04-16 05:00:00+00
5e20af42-bc65-4238-bcea-bb49044b7a31	2026-04-14 10:28:38.668+00	Auth Error	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Madinah (Western / North-West)	20	\N	2026-04-16 05:00:00+00
59b67188-a73c-44c6-8a1c-4648352207a3	2026-04-14 10:36:32.041+00	Network Error	Request Timeout	/api/notifications	iOS App	Riyadh (Central)	16	\N	2026-04-16 05:00:00+00
8490e599-d728-4877-a064-708aedf0f467	2026-04-14 10:38:49.482+00	Validation Error	Connection Refused	/api/notifications	Android App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
648bfd3b-9108-4da2-9309-9a464f766723	2026-04-14 10:39:15.184+00	Timeout	Network Error	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
af6d5911-7bd8-4364-9fd8-53478ce5b31d	2026-04-14 10:41:52.7+00	Auth Error	Null Reference Exception - Medications	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
960dbd87-bca3-4f24-805d-2101c3a5f4e5	2026-04-14 10:53:16.634+00	App Error	500 Internal Server Error	/api/auth/login	iOS App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
34fbfcf6-9e20-4127-b34f-f155de6c14d6	2026-04-14 11:41:15.077+00	API Failure	Invalid Response Format	/api/notifications	iOS App	Jeddah (Western)	7	\N	2026-04-16 05:00:00+00
e02697d6-a0a7-4921-9aaa-1b612e163b3a	2026-04-14 11:59:26.598+00	Network Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
fdd79423-7a23-44e9-9ab8-06f4cedf5c19	2026-04-14 11:59:48.351+00	Timeout	400 Bad Request	/api/prescriptions	Android App	Jeddah (Western)	7	\N	2026-04-16 05:00:00+00
a6ebe16d-e5bc-49f4-a783-275f6a11a66d	2026-04-14 12:18:31.127+00	Auth Error	Null Reference Exception - Medications	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-16 05:00:00+00
fc33a42a-97e7-4287-afea-d6fda8526e76	2026-04-14 12:21:37.813+00	Timeout	Connection Refused	/api/auth/refresh	Android App	Jeddah (Western)	9	\N	2026-04-16 05:00:00+00
423ae34c-829c-4ae9-af79-deafe96ce1c1	2026-04-14 13:17:50.405+00	Timeout	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-16 05:00:00+00
a2542006-14e5-4bba-aa99-bfff17d1d8d4	2026-04-14 13:27:37.828+00	Network Error	Invalid Response Format	/api/auth/refresh	iOS App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
eaad28ae-b15c-4c49-8258-9847ff551029	2026-04-14 14:00:25.447+00	App Error	Connection Refused	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
d871eea3-1c8d-45bc-9753-def2282d5cb0	2026-04-14 14:16:21.106+00	Network Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
cc83fc07-ff3d-4e62-873d-cf275ecf1b20	2026-04-14 15:07:38.341+00	Validation Error	500 Internal Server Error	/api/prescriptions	Android App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
ac59558f-e64b-4715-bc8d-65eff551c44d	2026-04-14 15:12:17.878+00	Validation Error	400 Bad Request	/api/patients	Android App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
1e195e68-f6d8-49c9-8259-ef8cce83b6ea	2026-04-14 15:15:27.289+00	App Error	Null Reference Exception - Medications	/api/lab-results	Android App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
b8a3dae9-94ea-41dd-bfa5-71dcc112a694	2026-04-14 15:23:00.713+00	Auth Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Riyadh (Central)	15	\N	2026-04-16 05:00:00+00
dad6b6d3-f05f-490e-a053-368307c84d33	2026-04-14 15:29:21.103+00	Validation Error	Invalid Response Format	/api/patients	Android App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
f2bcd98e-194f-490c-9cf7-5940ce16705f	2026-04-14 15:37:34.858+00	App Error	Request Timeout	/api/auth/refresh	Android App	Jeddah (Western)	7	\N	2026-04-16 05:00:00+00
be0c0ef4-a705-4a67-b933-328818f60192	2026-04-14 15:46:59.271+00	Network Error	400 Bad Request	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-16 05:00:00+00
4b8190bc-568b-4ec7-8b52-dba420c24f82	2026-04-14 15:49:00.771+00	Auth Error	Request Timeout	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-16 05:00:00+00
893cd790-4590-42dd-9ac9-f31d7194af46	2026-04-14 16:01:06.097+00	App Error	Null Reference Exception - Medications	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
ee8b6b34-68fe-41ec-8baf-24c16245a066	2026-04-14 16:02:04.152+00	Network Error	Invalid Token - /api/auth/refresh	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-16 05:00:00+00
c1796e3d-313c-4cb5-acfc-3cd837b759da	2026-04-14 16:09:23.973+00	Validation Error	400 Bad Request	/api/patients	iOS App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
d9b2682e-7938-4234-aeab-de31b95a2ecb	2026-04-14 16:10:22.806+00	Validation Error	Invalid Response Format	/api/auth/refresh	iOS App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
6facfb88-d88e-46a2-9642-e65c225029eb	2026-04-14 16:14:07.956+00	Validation Error	400 Bad Request	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-16 05:00:00+00
e51000ae-9213-4e85-82ba-d516591a773e	2026-04-14 16:37:09.264+00	App Error	Invalid Response Format	/api/prescriptions	iOS App	Madinah (Western / North-West)	16	\N	2026-04-16 05:00:00+00
446e133a-fe35-4bcf-9f47-b4ab62c5b457	2026-04-14 16:45:05.409+00	Auth Error	500 Internal Server Error	/api/auth/refresh	Android App	Riyadh (Central)	15	\N	2026-04-16 05:00:00+00
2ed5ead0-9f2b-477d-84ef-402a3662486c	2026-04-14 17:34:10.882+00	Validation Error	Connection Refused	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
6ac4ae4e-06e2-48c8-a7a2-e1f99a19fce5	2026-04-14 17:42:09.645+00	Validation Error	500 Internal Server Error	/api/medications	Android App	Jeddah (Western)	17	\N	2026-04-16 05:00:00+00
8a0924c6-be4b-41cc-9565-df5de543dfa3	2026-04-14 18:03:57.019+00	Network Error	Network Error	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-16 05:00:00+00
51edffbb-9066-4de8-bba5-da05cdc358f3	2026-04-14 18:30:52.152+00	App Error	Network Error	/api/auth/refresh	Android App	Jeddah (Western)	5	\N	2026-04-16 05:00:00+00
cbcfa286-ee40-4a0e-9cf7-bb1e456f4739	2026-04-14 18:42:01.461+00	Timeout	Null Reference Exception - Medications	/api/notifications	iOS App	Jeddah (Western)	18	\N	2026-04-16 05:00:00+00
fe2e0ed4-c547-4cd6-8a83-8040c1d73e29	2026-04-14 19:01:54.129+00	Timeout	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Madinah (Western / North-West)	12	\N	2026-04-16 05:00:00+00
9d4c984a-ecf5-4279-8a11-d1a469d8c882	2026-04-14 19:06:48.753+00	App Error	Request Timeout	/api/lab-results	iOS App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
30bdc72f-449f-42f5-8618-cb9648741da8	2026-04-14 19:24:32.727+00	Validation Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-16 05:00:00+00
fc650cf2-d5c8-45a7-83b4-69cf06611d72	2026-04-14 19:38:43.634+00	Timeout	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
8f210661-20b9-4f53-a858-16357a809f79	2026-04-14 19:59:36.302+00	Auth Error	Connection Refused	/api/lab-results	Android App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
d33abfdf-98df-4161-8016-530a88d7f91f	2026-04-14 20:04:09.704+00	App Error	400 Bad Request	/api/lab-results	iOS App	Riyadh (Central)	6	\N	2026-04-16 05:00:00+00
d4d98e4a-991a-4c56-bd27-efa0a21d8df1	2026-04-14 20:04:42.329+00	Auth Error	500 Internal Server Error	/api/auth/login	iOS App	Jeddah (Western)	12	\N	2026-04-16 05:00:00+00
6ab9c22d-c622-438b-a0e9-c0f7de65230c	2026-04-14 20:13:18.11+00	API Failure	Network Error	/api/medications	Android App	Riyadh (Central)	10	\N	2026-04-16 05:00:00+00
ef4821c9-fb6e-45dd-be30-fa1c7cbcfe18	2026-04-14 20:13:21.555+00	Auth Error	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Jeddah (Western)	1	\N	2026-04-16 05:00:00+00
11cb7941-83c9-48ce-8648-c350df5814d9	2026-04-14 20:15:28.785+00	Timeout	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Jeddah (Western)	8	\N	2026-04-16 05:00:00+00
a5b33ced-a364-47d8-9e16-9ae85a66a312	2026-04-14 20:44:10.89+00	App Error	Network Error	/api/notifications	Android App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
77cce792-d2f6-40ae-9abf-1c2c7870eacb	2026-04-14 21:34:04.457+00	API Failure	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Madinah (Western / North-West)	18	\N	2026-04-16 05:00:00+00
81f319fc-9ab1-48b7-b55a-30a21978b273	2026-04-14 21:54:26.241+00	Auth Error	Null Reference Exception - Medications	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-16 05:00:00+00
d56b420b-8d54-4191-b23f-52a126b99628	2026-04-14 22:37:24.669+00	Auth Error	Connection Refused	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
e2a23594-3a8b-44c3-9693-64446cb53657	2026-04-14 22:55:17.922+00	API Failure	Request Timeout	/api/medications	Android App	Madinah (Western / North-West)	4	\N	2026-04-16 05:00:00+00
9fbddd92-f58c-4ae7-adba-8b895d355de5	2026-04-14 23:14:49.697+00	API Failure	Invalid Response Format	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-16 05:00:00+00
1036ec5f-b7fd-4d3c-92c6-ccfa307490cc	2026-04-14 23:19:23.099+00	Network Error	Network Error	/api/auth/login	Android App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
7f9a34fd-1c8c-4998-aaa0-8a35b9e95e7f	2026-04-14 23:24:47.85+00	Auth Error	Invalid Response Format	/api/auth/login	Android App	Riyadh (Central)	11	\N	2026-04-16 05:00:00+00
403513b1-9e7d-4c2b-99cd-9531e30bf72a	2026-04-14 23:40:24.227+00	Timeout	503 Service Unavailable	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-16 05:00:00+00
36624241-457f-4e2d-bad4-20bcb0478aef	2026-04-15 00:04:23.227+00	Validation Error	Connection Refused	/api/appointments	iOS App	Jeddah (Western)	6	\N	2026-04-16 05:00:00+00
cdd33e1f-cd51-4744-bf19-a61b279fd25e	2026-04-15 00:07:46.141+00	Timeout	Null Reference Exception - Medications	/api/medications	Android App	Madinah (Western / North-West)	4	\N	2026-04-16 05:00:00+00
58084e96-62d4-4786-92b2-cf56829c08b0	2026-04-15 00:08:40.666+00	Timeout	Network Error	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-16 05:00:00+00
89062315-f910-4c1b-bd87-c0eaf9037661	2026-04-15 00:13:21.689+00	API Failure	500 Internal Server Error	/api/auth/refresh	Android App	Jeddah (Western)	4	\N	2026-04-16 05:00:00+00
e153aa20-25c2-403b-80c3-deabd0e42b64	2026-04-15 00:43:16.004+00	App Error	Connection Refused	/api/appointments	iOS App	Riyadh (Central)	6	\N	2026-04-16 05:00:00+00
49c42c41-42a4-4b33-a23d-c079eeeeb5b4	2026-04-15 00:45:31.988+00	App Error	Request Timeout	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-16 05:00:00+00
fcbcffd5-7de5-452f-9eb7-489f36e94a75	2026-04-15 00:49:49.989+00	Timeout	Invalid Token - /api/auth/refresh	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-16 05:00:00+00
bd280b87-f4fe-4cbc-923e-6b893019d851	2026-04-15 00:51:44.469+00	Network Error	Null Reference Exception - Medications	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
ec0ff4ac-a9d7-4020-92eb-5f7e5f6c7031	2026-04-15 01:12:07.547+00	App Error	Invalid Response Format	/api/auth/refresh	Android App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
d37b2f4d-5903-4493-a4f2-f4ff8393d19a	2026-04-15 01:25:24.89+00	Auth Error	503 Service Unavailable	/api/prescriptions	Android App	Madinah (Western / North-West)	17	\N	2026-04-16 05:00:00+00
2039ff48-a6e8-4ed0-a029-b65afdf40e0a	2026-04-15 01:26:03.92+00	API Failure	503 Service Unavailable	/api/medications	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
420f2e4a-6078-46da-8263-1db66e8bc05b	2026-04-15 01:29:09.934+00	API Failure	Connection Refused	/api/appointments	iOS App	Madinah (Western / North-West)	19	\N	2026-04-16 05:00:00+00
d6e6d586-5f99-49fa-ac28-2823f1fd214a	2026-04-15 03:37:36.735+00	App Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Riyadh (Central)	11	\N	2026-04-16 05:00:00+00
0d3f3356-7611-4b4e-a323-3b2137a11a97	2026-04-15 04:16:49.493+00	Auth Error	Null Reference Exception - Medications	/api/notifications	iOS App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
de549005-e328-498c-adcb-79a3fb6460ef	2026-04-15 04:28:37.231+00	Timeout	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
0de1c1ac-f386-40b6-a601-f72e09692583	2026-04-15 04:42:17.275+00	Auth Error	Connection Refused	/api/notifications	Android App	Madinah (Western / North-West)	15	\N	2026-04-16 05:00:00+00
08bea23d-3b3a-420e-bae5-40580a680735	2026-04-15 04:43:32.364+00	Auth Error	Network Error	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
727c86a6-67ab-42fe-bbd3-c543a9e85eba	2026-04-15 04:48:11.189+00	Timeout	400 Bad Request	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-16 05:00:00+00
63b94488-e814-4abb-8272-efa7b5fa6be6	2026-04-15 05:05:36.78+00	Timeout	Invalid Response Format	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-16 05:00:00+00
f22ad8de-dc56-4425-8033-e9baae4fb5fc	2026-04-15 05:27:56.702+00	Timeout	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-16 05:00:00+00
ac41d3d1-a1d0-42b7-b5bf-3c95c79b5279	2026-04-15 05:32:42.587+00	Auth Error	500 Internal Server Error	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
6674e20c-3030-4115-96f4-3f2a562655e2	2026-04-15 05:37:06.985+00	App Error	Request Timeout	/api/appointments	Android App	Madinah (Western / North-West)	18	\N	2026-04-16 05:00:00+00
59842c2f-0eea-4587-8725-a68aefbdf55a	2026-04-15 05:43:33.896+00	Validation Error	Network Error	/api/auth/login	iOS App	Riyadh (Central)	16	\N	2026-04-16 05:00:00+00
9663dde8-a050-4be7-b5d1-d10e15992312	2026-04-15 06:10:32.977+00	API Failure	503 Service Unavailable	/api/patients	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
3c507dee-b362-468e-b334-938f58f4b206	2026-04-15 06:19:36.384+00	App Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Madinah (Western / North-West)	8	\N	2026-04-16 05:00:00+00
8df26fae-6150-4261-bdca-091ced64bb31	2026-04-15 06:30:43.117+00	Auth Error	Connection Refused	/api/appointments	iOS App	Jeddah (Western)	16	\N	2026-04-16 05:00:00+00
36c2bc06-856b-4436-b3ab-b5319c90b6f6	2026-04-15 06:47:29.495+00	Auth Error	400 Bad Request	/api/auth/login	Android App	Jeddah (Western)	2	\N	2026-04-16 05:00:00+00
df6adc71-4565-4686-96cf-a4e11b33c3c1	2026-04-15 06:49:35.077+00	Network Error	Connection Refused	/api/patients	Android App	Riyadh (Central)	7	\N	2026-04-16 05:00:00+00
89b11dcd-efe6-46ec-8ea1-3049bbc7a7d4	2026-04-15 07:00:58.655+00	Validation Error	Request Timeout	/api/patients	Android App	Jeddah (Western)	1	\N	2026-04-16 05:00:00+00
d6396b12-58ee-4de1-8b89-b8f7ebd0b4ea	2026-04-15 07:13:26.305+00	Network Error	Request Timeout	/api/patients	iOS App	Riyadh (Central)	6	\N	2026-04-16 05:00:00+00
c0b6ec39-b134-48ca-9a46-23a3ec9e0f62	2026-04-15 07:15:36.042+00	Auth Error	400 Bad Request	/api/medications	Android App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
0ed2d7ab-c6d3-4f9d-9a68-b1cf86081755	2026-04-15 07:15:47.072+00	App Error	503 Service Unavailable	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-16 05:00:00+00
12bb6db0-c97f-48ca-9ac6-042ce5b8189c	2026-04-15 07:25:57.467+00	Auth Error	Null Reference Exception - Medications	/api/prescriptions	iOS App	Madinah (Western / North-West)	5	\N	2026-04-16 05:00:00+00
534049f1-8668-4b42-8c1b-ec83a7edcdcb	2026-04-15 07:46:43.088+00	Validation Error	Invalid Response Format	/api/prescriptions	Android App	Riyadh (Central)	2	\N	2026-04-16 05:00:00+00
6e3a4284-712d-45a6-9687-c5bfdb142b0b	2026-04-15 07:53:49.331+00	Timeout	503 Service Unavailable	/api/auth/refresh	Android App	Riyadh (Central)	8	\N	2026-04-16 05:00:00+00
ea79e554-cd75-4b28-ad5e-e0e2037e75c7	2026-04-15 08:25:50.69+00	Timeout	Connection Refused	/api/notifications	iOS App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
a7ef58ed-da5c-4acc-b0b3-b392b9088ab5	2026-04-15 08:48:25.797+00	Auth Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
006ced72-5989-4b5e-9a2f-4d017117e4ae	2026-04-15 09:47:18.559+00	API Failure	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Madinah (Western / North-West)	3	\N	2026-04-16 05:00:00+00
7e8cedc1-52b4-44e7-87c2-3eec4c0f0dbd	2026-04-15 10:30:02.45+00	Timeout	400 Bad Request	/api/patients	iOS App	Riyadh (Central)	16	\N	2026-04-16 05:00:00+00
00b296ba-e681-4d9c-9063-cf15581d1012	2026-04-15 10:57:09.378+00	Auth Error	Null Reference Exception - Medications	/api/auth/login	Android App	Jeddah (Western)	14	\N	2026-04-16 05:00:00+00
c0703d10-639e-4c76-a192-2c60a1266d00	2026-04-15 11:05:07.517+00	Validation Error	Network Error	/api/auth/login	iOS App	Riyadh (Central)	12	\N	2026-04-16 05:00:00+00
cde224ee-f6b1-4276-b690-8a81625c9030	2026-04-15 11:19:51.542+00	Auth Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Madinah (Western / North-West)	18	\N	2026-04-16 05:00:00+00
df5b3e3e-e48d-4ccd-9363-67de08f71044	2026-04-15 11:25:15.947+00	Timeout	500 Internal Server Error	/api/auth/login	iOS App	Madinah (Western / North-West)	2	\N	2026-04-16 05:00:00+00
b256aa11-5f89-42ed-9da6-c25c833bc4b0	2026-04-15 11:27:49.815+00	App Error	Connection Refused	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-16 05:00:00+00
7be766a2-bb6e-47ce-a59d-ecc944ac836f	2026-04-15 11:32:34.422+00	Validation Error	Network Error	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-16 05:00:00+00
70f6cf59-3fbc-42ee-be1b-3b2c6a3a7347	2026-04-15 11:50:03.681+00	Timeout	Null Reference Exception - Medications	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
1cc66a1d-5980-4b7f-9e1a-56dfa049cdd2	2026-04-15 11:59:45.454+00	Auth Error	Request Timeout	/api/auth/refresh	Android App	Jeddah (Western)	20	\N	2026-04-16 05:00:00+00
5fdc4ff8-f673-4586-bcbe-357d064f9e28	2026-04-15 12:04:18.269+00	Validation Error	Network Error	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
b4208de1-f32f-4471-aaa5-3072412e0625	2026-04-15 12:45:06.577+00	Auth Error	400 Bad Request	/api/auth/refresh	iOS App	Madinah (Western / North-West)	6	\N	2026-04-16 05:00:00+00
ff222d8b-9d16-4302-82db-770da8e30b68	2026-04-15 12:53:15.07+00	Timeout	400 Bad Request	/api/auth/refresh	Android App	Madinah (Western / North-West)	9	\N	2026-04-16 05:00:00+00
d4b07ecd-4186-43f9-b54b-cb43608dc9d5	2026-04-15 13:38:23.277+00	Timeout	Request Timeout	/api/auth/login	iOS App	Jeddah (Western)	3	\N	2026-04-16 05:00:00+00
80475d7f-d6e4-4957-ba78-63a095a1f514	2026-04-15 13:55:14.833+00	Timeout	Request Timeout	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-16 05:00:00+00
c170c405-3474-40c7-af97-b34cccd7d2d2	2026-04-15 14:06:28.883+00	App Error	Connection Refused	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-16 05:00:00+00
4ce4e521-6b39-4b9c-a43c-d2cf3eae863f	2026-04-15 14:14:35.464+00	App Error	Invalid Response Format	/api/appointments	Android App	Madinah (Western / North-West)	20	\N	2026-04-16 05:00:00+00
e79ce8dc-c156-4d65-9c76-139b56801f2e	2026-04-15 14:38:51.936+00	App Error	Request Timeout	/api/lab-results	Android App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
8b68d730-c5bc-4b02-a072-0a0b541faad2	2026-04-15 14:46:51.128+00	App Error	Null Reference Exception - Medications	/api/auth/login	Android App	Jeddah (Western)	11	\N	2026-04-16 05:00:00+00
cea1295a-307a-4366-a94d-87ad43beec1f	2026-04-15 14:50:36.36+00	Auth Error	503 Service Unavailable	/api/patients	iOS App	Jeddah (Western)	13	\N	2026-04-16 05:00:00+00
2760e6ec-795c-4355-8b92-0b776ff1f154	2026-04-15 14:56:58.855+00	Network Error	Connection Refused	/api/appointments	Android App	Riyadh (Central)	3	\N	2026-04-16 05:00:00+00
61a0d985-d420-4200-b935-995efeb505f3	2026-04-15 15:37:58.747+00	Timeout	Request Timeout	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-16 05:00:00+00
564ec1db-0b87-4bff-92fb-7308a5a0018d	2026-04-15 15:42:18.689+00	Timeout	400 Bad Request	/api/auth/login	iOS App	Madinah (Western / North-West)	19	\N	2026-04-16 05:00:00+00
e9ead37f-4910-45fa-9888-16364489cd23	2026-04-15 15:50:26.794+00	Timeout	500 Internal Server Error	/api/auth/login	Android App	Jeddah (Western)	14	\N	2026-04-16 05:00:00+00
4eab353c-a4ca-468f-a8a3-a57814253243	2026-04-15 15:51:13.522+00	API Failure	Invalid Response Format	/api/appointments	Android App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
2e23ce57-cbc7-4a2b-bff4-d96173aa2166	2026-04-15 16:17:18.866+00	App Error	Request Timeout	/api/auth/login	Android App	Madinah (Western / North-West)	11	\N	2026-04-16 05:00:00+00
ffd9574f-47c6-4440-a1bc-df2c59a52c0e	2026-04-15 16:28:17.623+00	Network Error	Connection Refused	/api/medications	Android App	Riyadh (Central)	4	\N	2026-04-16 05:00:00+00
a940dc9f-5af9-4f7d-8c87-8bb821d46919	2026-04-15 16:31:09.88+00	API Failure	Network Error	/api/medications	Android App	Jeddah (Western)	19	\N	2026-04-16 05:00:00+00
db22ddd3-904d-4d6f-ac43-265d9d3dcd7b	2026-04-15 16:35:16.462+00	Network Error	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Jeddah (Western)	20	\N	2026-04-16 05:00:00+00
b12ea140-acff-4102-a01a-a3d00f5b5889	2026-04-15 16:41:15.837+00	App Error	Request Timeout	/api/patients	iOS App	Jeddah (Western)	18	\N	2026-04-16 05:00:00+00
7fa82419-7d9f-4938-94d5-84b6b4d7a08b	2026-04-15 16:55:09.579+00	App Error	Invalid Response Format	/api/auth/login	Android App	Madinah (Western / North-West)	19	\N	2026-04-16 05:00:00+00
22a0de47-8e32-4f7b-b1d0-d01db98cf03e	2026-04-15 17:10:54.555+00	API Failure	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-16 05:00:00+00
fd08cecb-86bf-4949-813e-dc5d01c83360	2026-04-15 17:15:35.187+00	Network Error	Request Timeout	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-16 05:00:00+00
2a38881a-70bb-478e-a3f4-590ee3f0da90	2026-04-15 17:38:56.873+00	Network Error	Network Error	/api/lab-results	iOS App	Madinah (Western / North-West)	20	\N	2026-04-16 05:00:00+00
fb54c781-87b7-4738-8754-422ccc8bf23a	2026-04-15 17:43:39.104+00	Validation Error	Null Reference Exception - Medications	/api/appointments	iOS App	Jeddah (Western)	15	\N	2026-04-16 05:00:00+00
220fd5d5-d977-42ff-bc8c-243eff57e152	2026-04-15 18:25:10.032+00	Timeout	503 Service Unavailable	/api/lab-results	iOS App	Jeddah (Western)	13	\N	2026-04-16 05:00:00+00
20d19974-8682-4e48-862f-4c04e06b421c	2026-04-15 18:47:59.81+00	API Failure	500 Internal Server Error	/api/patients	iOS App	Madinah (Western / North-West)	7	\N	2026-04-16 05:00:00+00
3248588d-a626-4f2e-bfe5-590407c18a5b	2026-04-15 18:53:53.528+00	Timeout	400 Bad Request	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-16 05:00:00+00
d209747c-3415-4470-96ac-1e028ea35404	2026-04-15 19:14:04.948+00	Network Error	Network Error	/api/medications	iOS App	Madinah (Western / North-West)	19	\N	2026-04-16 05:00:00+00
2632f1b9-798c-4af5-8802-fc1dabcef460	2026-04-15 19:14:56.433+00	Timeout	503 Service Unavailable	/api/notifications	Android App	Riyadh (Central)	5	\N	2026-04-16 05:00:00+00
6ecce6af-0297-4742-9248-a6ecdad856e4	2026-04-15 19:18:38.677+00	Validation Error	Connection Refused	/api/medications	Android App	Madinah (Western / North-West)	7	\N	2026-04-16 05:00:00+00
2560e681-e2d3-4e8a-8ec6-25149f0be880	2026-04-15 19:53:01.022+00	Validation Error	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-16 05:00:00+00
5c40fd50-1eae-4c94-83b9-d945ba32b620	2026-04-15 19:53:21.677+00	Network Error	500 Internal Server Error	/api/auth/login	iOS App	Riyadh (Central)	4	\N	2026-04-16 05:00:00+00
74412de6-a8dd-478e-9a3c-de23bc1651a7	2026-04-15 20:27:47.44+00	Auth Error	Connection Refused	/api/lab-results	Android App	Madinah (Western / North-West)	14	\N	2026-04-17 05:00:00+00
bc4c6f77-c643-4e74-a274-45165a281bc9	2026-04-15 20:39:27.367+00	Auth Error	400 Bad Request	/api/medications	iOS App	Riyadh (Central)	1	\N	2026-04-17 05:00:00+00
314f996e-4396-4bf0-bc26-ab8d6b21483c	2026-04-15 20:45:02.107+00	Auth Error	Invalid Response Format	/api/appointments	iOS App	Jeddah (Western)	10	\N	2026-04-17 05:00:00+00
d7029f19-4d92-4964-b72b-11e9cc1248cf	2026-04-15 21:02:43.857+00	Timeout	Connection Refused	/api/lab-results	Android App	Riyadh (Central)	9	\N	2026-04-17 05:00:00+00
e0c7cabd-ca80-4896-b3dd-40aa101febf4	2026-04-15 21:03:27.18+00	Timeout	500 Internal Server Error	/api/notifications	Android App	Riyadh (Central)	1	\N	2026-04-17 05:00:00+00
b5605824-f82c-4a6d-9417-19f5c239e262	2026-04-15 21:23:32.447+00	Network Error	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-17 05:00:00+00
54e7e7b6-8bce-420b-8227-c76fa39de407	2026-04-15 21:44:09.345+00	Timeout	400 Bad Request	/api/prescriptions	Android App	Jeddah (Western)	13	\N	2026-04-17 05:00:00+00
aaf07e44-5408-491f-8a80-98b1ce147aa4	2026-04-15 22:32:33.256+00	API Failure	400 Bad Request	/api/lab-results	Android App	Jeddah (Western)	7	\N	2026-04-17 05:00:00+00
f31ec328-8912-4ef0-b168-36e2ff74dba5	2026-04-15 22:37:36.343+00	Validation Error	503 Service Unavailable	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-17 05:00:00+00
9c8f92a4-cbea-4042-9eef-3a3ba112b579	2026-04-15 22:41:42.169+00	App Error	500 Internal Server Error	/api/notifications	Android App	Madinah (Western / North-West)	16	\N	2026-04-17 05:00:00+00
c5c975f5-1407-43fb-8f72-421f3251da13	2026-04-15 22:43:17.544+00	Timeout	Request Timeout	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-17 05:00:00+00
84a7f78e-cf35-4964-b2b4-47183c74c1af	2026-04-15 22:57:57.761+00	Validation Error	Invalid Response Format	/api/lab-results	iOS App	Madinah (Western / North-West)	18	\N	2026-04-17 05:00:00+00
52a5fbcd-58e6-48d4-9506-407d3ca80741	2026-04-15 23:08:58.033+00	App Error	400 Bad Request	/api/lab-results	Android App	Madinah (Western / North-West)	20	\N	2026-04-17 05:00:00+00
436dde77-d3e2-4bb8-a155-1da6bb45a44f	2026-04-15 23:39:27.446+00	App Error	500 Internal Server Error	/api/lab-results	iOS App	Jeddah (Western)	8	\N	2026-04-17 05:00:00+00
d7757eaa-35fa-4afb-853c-4cddb4f9ac18	2026-04-15 23:48:41.317+00	Timeout	400 Bad Request	/api/prescriptions	iOS App	Riyadh (Central)	9	\N	2026-04-17 05:00:00+00
37868fdc-b23a-41ed-82a9-cfa042645567	2026-04-15 23:52:59.085+00	Network Error	500 Internal Server Error	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-17 05:00:00+00
b43395fc-64f8-4e04-bf0f-92f5ca982e95	2026-04-15 23:59:50.023+00	Timeout	Request Timeout	/api/prescriptions	iOS App	Jeddah (Western)	3	\N	2026-04-17 05:00:00+00
39fe8d77-6bfe-493e-ac1d-b9bdd413369f	2026-04-16 00:05:23.513+00	App Error	500 Internal Server Error	/api/appointments	Android App	Madinah (Western / North-West)	17	\N	2026-04-17 05:00:00+00
c45927c2-2710-4d68-9963-b386c072ab20	2026-04-16 00:09:12.163+00	Auth Error	400 Bad Request	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-17 05:00:00+00
78bc0ab9-350c-4dac-9fbb-92869f8057ac	2026-04-16 00:10:11.15+00	Validation Error	Network Error	/api/auth/refresh	iOS App	Madinah (Western / North-West)	3	\N	2026-04-17 05:00:00+00
933d0c8c-415d-4444-b3b1-ef8c56cfd0cd	2026-04-16 00:16:03.878+00	Auth Error	Connection Refused	/api/auth/login	Android App	Riyadh (Central)	19	\N	2026-04-17 05:00:00+00
4862e0ec-da05-43df-9056-00ff69e3a059	2026-04-16 00:38:02.952+00	Auth Error	400 Bad Request	/api/auth/refresh	Android App	Madinah (Western / North-West)	10	\N	2026-04-17 05:00:00+00
e181bdb7-dd46-4310-866b-603cf626d1fd	2026-04-16 00:42:06.221+00	Validation Error	Connection Refused	/api/patients	iOS App	Madinah (Western / North-West)	2	\N	2026-04-17 05:00:00+00
2ee36f00-6eb2-4d50-ba90-5d4587289b12	2026-04-16 00:45:33.044+00	Validation Error	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Jeddah (Western)	16	\N	2026-04-17 05:00:00+00
742d7b44-dbd2-47fd-b697-c04fde96e263	2026-04-16 01:12:11.317+00	App Error	503 Service Unavailable	/api/prescriptions	Android App	Madinah (Western / North-West)	17	\N	2026-04-17 05:00:00+00
aed13cd5-9fc5-4524-80ba-158a0397f890	2026-04-16 01:25:31.194+00	Auth Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-17 05:00:00+00
bd435bcc-6609-4a18-9512-3811f1a9edb6	2026-04-16 01:58:09.621+00	Validation Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Riyadh (Central)	13	\N	2026-04-17 05:00:00+00
27a3cc9a-cdee-4c7b-a382-7442a893165d	2026-04-16 02:03:39.792+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Riyadh (Central)	19	\N	2026-04-17 05:00:00+00
fab18426-bf3e-4f95-b678-698b9b250382	2026-04-16 02:16:17.271+00	API Failure	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Jeddah (Western)	13	\N	2026-04-17 05:00:00+00
7e306aba-f3af-4b97-b4d2-a439adcf627a	2026-04-16 02:16:34.861+00	Validation Error	Network Error	/api/lab-results	iOS App	Madinah (Western / North-West)	8	\N	2026-04-17 05:00:00+00
a3ea2919-3d6e-410f-b347-3a75c697f522	2026-04-16 02:31:02.87+00	App Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Jeddah (Western)	11	\N	2026-04-17 05:00:00+00
118a3566-4f02-4d87-a061-8a473e75c389	2026-04-16 02:40:17.593+00	API Failure	Connection Refused	/api/appointments	iOS App	Jeddah (Western)	15	\N	2026-04-17 05:00:00+00
68fb9480-2833-4d23-8f79-dd1e1e31f511	2026-04-16 02:50:40.314+00	Timeout	Invalid Response Format	/api/lab-results	Android App	Riyadh (Central)	8	\N	2026-04-17 05:00:00+00
f47c1915-eb3d-44e3-b6b4-f6e3ebc6708d	2026-04-16 04:21:34.824+00	Timeout	Invalid Response Format	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-17 05:00:00+00
9ba02195-ceae-4ba3-9f33-a36cc31f1db2	2026-04-16 04:48:08.663+00	Auth Error	Connection Refused	/api/auth/login	Android App	Riyadh (Central)	19	\N	2026-04-17 05:00:00+00
95f89f8a-a3e8-492c-a065-4f17e0e442a6	2026-04-16 05:08:38.746+00	API Failure	Null Reference Exception - Medications	/api/auth/login	Android App	Madinah (Western / North-West)	14	\N	2026-04-17 05:00:00+00
810307b8-5253-48a0-afbb-af184e7a8aed	2026-04-16 05:31:20.169+00	Timeout	503 Service Unavailable	/api/prescriptions	iOS App	Riyadh (Central)	11	\N	2026-04-17 05:00:00+00
8536e99d-d01a-45fc-aae9-63badc92a07c	2026-04-16 05:45:56.921+00	Validation Error	Network Error	/api/appointments	Android App	Madinah (Western / North-West)	12	\N	2026-04-17 05:00:00+00
e7edb2f3-4bf9-45f7-8d13-641cddea7507	2026-04-16 05:51:17.624+00	Timeout	Null Reference Exception - Medications	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-17 05:00:00+00
4250c4e7-70af-420c-9aae-3ce777f4f41b	2026-04-16 05:56:58.543+00	Timeout	Invalid Response Format	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-17 05:00:00+00
dcd58df7-2fd4-4792-a368-f5a5fe15d263	2026-04-16 06:11:11.464+00	Validation Error	Request Timeout	/api/notifications	iOS App	Riyadh (Central)	2	\N	2026-04-17 05:00:00+00
df97a6b1-6a59-48ac-aadb-ee4012031d1f	2026-04-16 06:16:41.506+00	Validation Error	Request Timeout	/api/prescriptions	Android App	Madinah (Western / North-West)	20	\N	2026-04-17 05:00:00+00
23bd8bd8-7f79-408c-8db5-a302a03be6b8	2026-04-16 06:46:02.297+00	Network Error	Request Timeout	/api/prescriptions	iOS App	Riyadh (Central)	12	\N	2026-04-17 05:00:00+00
23b47b06-f54a-4702-b9e4-38cf0d20c226	2026-04-16 07:25:47.223+00	Validation Error	500 Internal Server Error	/api/prescriptions	Android App	Jeddah (Western)	3	\N	2026-04-17 05:00:00+00
bb1447aa-5160-4165-8159-0baa865b3a06	2026-04-16 07:47:52.785+00	App Error	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Riyadh (Central)	1	\N	2026-04-17 05:00:00+00
735807dc-766d-41c4-aa6c-2f67d43ca40a	2026-04-16 08:34:29.004+00	Validation Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	iOS App	Madinah (Western / North-West)	9	\N	2026-04-17 05:00:00+00
ecf61d69-6553-4610-8831-8560888e0218	2026-04-16 08:52:54.963+00	Validation Error	Request Timeout	/api/appointments	iOS App	Madinah (Western / North-West)	20	\N	2026-04-17 05:00:00+00
e8dd16ad-c07c-4276-af68-be5d6bca47ed	2026-04-16 09:26:35.994+00	App Error	Network Error	/api/medications	iOS App	Jeddah (Western)	13	\N	2026-04-17 05:00:00+00
1d2e9bfe-3a4f-421b-89e3-974b7c989665	2026-04-16 09:43:12.938+00	Validation Error	Invalid Response Format	/api/medications	Android App	Riyadh (Central)	6	\N	2026-04-17 05:00:00+00
e67a0c93-4f47-45a5-b531-17887c46b364	2026-04-16 09:47:50.694+00	Validation Error	Request Timeout	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-17 05:00:00+00
d8c9b36e-6c01-44d5-86d0-75414190ab21	2026-04-16 09:51:46.204+00	App Error	Connection Refused	/api/medications	iOS App	Madinah (Western / North-West)	3	\N	2026-04-17 05:00:00+00
078fc5cf-9e28-45c8-8f80-1da637cc2a89	2026-04-16 10:26:13.02+00	Auth Error	Connection Refused	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-17 05:00:00+00
fda6eafb-7cb0-4fa9-a309-e25ba69255f9	2026-04-16 10:30:42.789+00	API Failure	500 Internal Server Error	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-17 05:00:00+00
cd438d57-b0f6-4e41-984c-411f1cae1c5c	2026-04-16 10:32:49.594+00	Network Error	503 Service Unavailable	/api/prescriptions	iOS App	Jeddah (Western)	15	\N	2026-04-17 05:00:00+00
325bb15a-359d-4608-9cc7-e7110e284ba9	2026-04-16 10:39:32.043+00	Auth Error	Null Reference Exception - Medications	/api/appointments	Android App	Madinah (Western / North-West)	12	\N	2026-04-17 05:00:00+00
3ff3cb9d-a81d-44f6-a846-ce3eb0c54c63	2026-04-16 10:45:27.205+00	Network Error	500 Internal Server Error	/api/patients	Android App	Jeddah (Western)	5	\N	2026-04-17 05:00:00+00
b9acd20f-14e2-4cdf-abd8-6c5dd875afd8	2026-04-16 10:51:56.127+00	Network Error	Invalid Response Format	/api/lab-results	Android App	Madinah (Western / North-West)	6	\N	2026-04-17 05:00:00+00
374d27a5-6934-4baf-b0be-a31a6eeb1190	2026-04-16 10:55:23.149+00	Timeout	Null Reference Exception - Medications	/api/notifications	Android App	Madinah (Western / North-West)	9	\N	2026-04-17 05:00:00+00
65e71e4d-a72f-4bc8-a5c1-75410d97233c	2026-04-16 11:04:32.833+00	Auth Error	Null Reference Exception - Medications	/api/auth/login	iOS App	Riyadh (Central)	12	\N	2026-04-17 05:00:00+00
918d1e61-9f49-4095-90f2-d445e49bea23	2026-04-16 11:13:29.575+00	Validation Error	Connection Refused	/api/notifications	Android App	Madinah (Western / North-West)	9	\N	2026-04-17 05:00:00+00
90d7bbc1-d44a-4ca3-adf2-47546043bbee	2026-04-16 11:15:32.524+00	Validation Error	500 Internal Server Error	/api/lab-results	Android App	Riyadh (Central)	7	\N	2026-04-17 05:00:00+00
0435bf37-f2bb-4b32-af53-15fe7e00ac52	2026-04-16 11:48:12.116+00	Validation Error	400 Bad Request	/api/auth/login	Android App	Jeddah (Western)	14	\N	2026-04-17 05:00:00+00
7539efca-f88e-423f-b2ca-d40ce2c44b15	2026-04-16 11:56:25.431+00	Auth Error	Invalid Response Format	/api/auth/refresh	Android App	Jeddah (Western)	18	\N	2026-04-17 05:00:00+00
8a341a6a-2495-40e8-a618-f7788e0da9c1	2026-04-16 12:10:11.955+00	Timeout	Network Error	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-17 05:00:00+00
4f5e5982-1be7-40ee-a9ba-98710b1634a9	2026-04-16 12:28:16.057+00	Network Error	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Riyadh (Central)	13	\N	2026-04-17 05:00:00+00
679ce3a6-3581-4ec4-94a9-843a91ef4bec	2026-04-16 12:51:47.586+00	Validation Error	400 Bad Request	/api/lab-results	Android App	Jeddah (Western)	6	\N	2026-04-17 05:00:00+00
fb996e55-01e0-4b41-95d2-ca44a84d7e5f	2026-04-16 14:15:47.313+00	API Failure	Network Error	/api/auth/refresh	iOS App	Jeddah (Western)	10	\N	2026-04-17 05:00:00+00
4ff6e0de-76e8-4ca4-88ec-82640fcb45d1	2026-04-16 14:20:51.043+00	API Failure	Network Error	/api/patients	Android App	Madinah (Western / North-West)	12	\N	2026-04-17 05:00:00+00
db51bf85-3f96-4729-8913-914859eec8f7	2026-04-16 14:37:01.235+00	App Error	Network Error	/api/lab-results	Android App	Riyadh (Central)	14	\N	2026-04-17 05:00:00+00
cef51675-9f3a-4b54-9309-c51fc9462f85	2026-04-16 14:47:19.072+00	Timeout	Null Reference Exception - Medications	/api/prescriptions	iOS App	Riyadh (Central)	11	\N	2026-04-17 05:00:00+00
7ff4de1b-fd9f-491a-beed-62ab0156d5d5	2026-04-16 15:00:19.017+00	App Error	Network Error	/api/auth/login	Android App	Riyadh (Central)	1	\N	2026-04-17 05:00:00+00
ee480f09-37cd-44ea-867c-050f0b1d2c98	2026-04-16 15:05:45.232+00	Validation Error	400 Bad Request	/api/prescriptions	iOS App	Madinah (Western / North-West)	9	\N	2026-04-17 05:00:00+00
f4a8d803-9c22-4e0e-a22a-18d81e119395	2026-04-16 15:09:54.311+00	Auth Error	Connection Refused	/api/auth/refresh	iOS App	Riyadh (Central)	20	\N	2026-04-17 05:00:00+00
78df83ec-6d79-4e77-a3fa-67eda903f801	2026-04-16 15:27:13.082+00	API Failure	Null Reference Exception - Medications	/api/medications	Android App	Riyadh (Central)	12	\N	2026-04-17 05:00:00+00
6ff7690d-3afb-4c2f-a876-43769cd6cb06	2026-04-16 15:27:49.944+00	Network Error	Network Error	/api/prescriptions	iOS App	Riyadh (Central)	19	\N	2026-04-17 05:00:00+00
76ec1bf8-fc62-410b-8dba-f5cbae8cecfa	2026-04-16 16:19:43.897+00	API Failure	Null Reference Exception - Medications	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-17 05:00:00+00
aeaaff7d-b9f1-4ebb-8f5c-7023d97ea41b	2026-04-16 16:30:07.085+00	Validation Error	Connection Refused	/api/prescriptions	iOS App	Jeddah (Western)	19	\N	2026-04-17 05:00:00+00
3486cc39-9df1-4678-9345-6939351056e2	2026-04-16 17:04:15.018+00	Network Error	Invalid Response Format	/api/notifications	iOS App	Madinah (Western / North-West)	4	\N	2026-04-17 05:00:00+00
f7201524-96e0-4578-aa03-62206efc2de0	2026-04-16 18:08:46.778+00	App Error	Connection Refused	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-17 05:00:00+00
9725cc50-7129-4cd5-a3f1-96154927b85c	2026-04-16 18:17:25.093+00	Auth Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Jeddah (Western)	7	\N	2026-04-17 05:00:00+00
41439697-7838-4db6-9f75-c9f51fbe0862	2026-04-16 18:19:35.602+00	Timeout	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Madinah (Western / North-West)	15	\N	2026-04-17 05:00:00+00
edfe50e5-70b3-4382-89df-5f083508ef03	2026-04-16 18:26:35.114+00	Auth Error	503 Service Unavailable	/api/medications	Android App	Jeddah (Western)	11	\N	2026-04-17 05:00:00+00
d2198775-5b6a-4c5b-b2a9-02a7d0663b68	2026-04-16 18:36:25.104+00	Auth Error	Network Error	/api/medications	iOS App	Jeddah (Western)	15	\N	2026-04-17 05:00:00+00
4e61b115-5023-446a-ba58-0b752a5c1b69	2026-04-16 19:54:53.373+00	Network Error	Null Reference Exception - Medications	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-17 05:00:00+00
5f4f7712-3bcf-4aba-9b2c-8f158473a858	2026-04-16 19:55:36.426+00	Validation Error	500 Internal Server Error	/api/prescriptions	Android App	Jeddah (Western)	1	\N	2026-04-17 05:00:00+00
c114de87-1dd5-41d3-9459-39810654583b	2026-03-31 20:41:04.83+00	Network Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Riyadh (Central)	12	\N	2026-04-11 05:00:00+00
1a422db8-ac60-44b8-89f0-d9ef092c5e67	2026-03-31 20:44:29.788+00	API Failure	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-11 05:00:00+00
d78885ea-c3a5-4573-b758-ac6629c115f0	2026-03-31 21:02:49.943+00	App Error	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-11 05:00:00+00
62a0eebf-2cd2-4e22-bb99-3d30d4d17d02	2026-03-31 21:13:43.069+00	API Failure	Connection Refused	/api/auth/refresh	Android App	Riyadh (Central)	1	\N	2026-04-11 05:00:00+00
2d0d73d9-6bfd-4917-aa28-0a9aa9be534b	2026-03-31 21:38:30.135+00	Network Error	503 Service Unavailable	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-11 05:00:00+00
c5435d1c-9e44-4f33-8da7-6600bb3de49f	2026-03-31 22:22:14.098+00	API Failure	Connection Refused	/api/auth/refresh	iOS App	Riyadh (Central)	12	\N	2026-04-11 05:00:00+00
29067f8f-c246-40d8-86a3-eb85e33df878	2026-03-31 22:42:10.555+00	Timeout	400 Bad Request	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-11 05:00:00+00
ff857c93-c0c6-40a4-ad5e-f4fac81d8984	2026-03-31 23:55:48.815+00	App Error	503 Service Unavailable	/api/notifications	iOS App	Jeddah (Western)	14	\N	2026-04-11 05:00:00+00
6457cd93-c9a1-4bb7-9e46-ed2dd57f02c1	2026-04-01 00:19:32.75+00	API Failure	500 Internal Server Error	/api/lab-results	iOS App	Jeddah (Western)	10	\N	2026-04-11 05:00:00+00
282277c1-a607-45f0-bfc6-f3c49d7f82cb	2026-04-01 00:22:32.706+00	Validation Error	500 Internal Server Error	/api/lab-results	Android App	Madinah (Western / North-West)	18	\N	2026-04-11 05:00:00+00
8433260c-224a-4889-a6dc-a2563a5bac9f	2026-04-01 00:33:25.66+00	API Failure	Request Timeout	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-11 05:00:00+00
fe2a90f1-9a85-44b9-9879-aa21e745378f	2026-04-01 00:57:30.494+00	Auth Error	Connection Refused	/api/medications	iOS App	Jeddah (Western)	19	\N	2026-04-11 05:00:00+00
056dae75-1f88-4bd3-b1d3-b9111be52671	2026-04-01 01:07:20.784+00	Network Error	Network Error	/api/notifications	iOS App	Jeddah (Western)	8	\N	2026-04-11 05:00:00+00
a27cee50-cc9b-4914-80ed-98e1134a97ff	2026-04-01 01:40:16.063+00	Auth Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Riyadh (Central)	11	\N	2026-04-11 05:00:00+00
cb1624ed-f754-4340-9c90-ba5e3c50a5df	2026-04-01 02:07:27.152+00	Validation Error	Connection Refused	/api/patients	iOS App	Jeddah (Western)	15	\N	2026-04-11 05:00:00+00
0a46a697-d79a-4d0b-b831-af2fb8c28ec1	2026-04-01 02:08:39.091+00	API Failure	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-11 05:00:00+00
baa56d2e-8387-4b5a-bf66-f22555e4b0b6	2026-04-01 02:25:07.573+00	App Error	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Madinah (Western / North-West)	7	\N	2026-04-11 05:00:00+00
3c05ca34-3ac4-4fd1-abcd-73110c8bf26d	2026-04-01 02:32:58.364+00	Timeout	500 Internal Server Error	/api/lab-results	Android App	Riyadh (Central)	3	\N	2026-04-11 05:00:00+00
627744fe-2df5-405a-8d18-41256ec5a655	2026-04-01 02:34:08.176+00	API Failure	Null Reference Exception - Medications	/api/lab-results	Android App	Jeddah (Western)	16	\N	2026-04-11 05:00:00+00
c94ab42d-83fe-440a-b783-bc4f93e4a00f	2026-04-01 02:46:54.667+00	Timeout	Network Error	/api/lab-results	iOS App	Riyadh (Central)	10	\N	2026-04-11 05:00:00+00
e9f0ac19-77e4-40b8-ac78-36dfe3b3c77b	2026-04-01 03:04:02.205+00	Auth Error	Connection Refused	/api/lab-results	Android App	Riyadh (Central)	16	\N	2026-04-11 05:00:00+00
7fd644b2-37d6-40cd-90a0-da76f2f0eda3	2026-04-01 03:16:02.843+00	API Failure	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-11 05:00:00+00
aeb0be12-14c8-443f-8e5a-e32719aada5a	2026-04-01 03:27:27.435+00	Validation Error	Network Error	/api/medications	Android App	Riyadh (Central)	2	\N	2026-04-11 05:00:00+00
9cd0dfbf-0798-4c9a-96a3-46231fdc7f7a	2026-04-01 04:26:22.728+00	Timeout	Connection Refused	/api/appointments	iOS App	Madinah (Western / North-West)	8	\N	2026-04-11 05:00:00+00
81782073-3af2-439f-bc7d-b36416e6dad7	2026-04-01 04:29:25.244+00	App Error	Connection Refused	/api/notifications	iOS App	Madinah (Western / North-West)	1	\N	2026-04-11 05:00:00+00
4543801a-deb3-4a09-8ab3-2dc393c0c842	2026-04-01 04:49:19.982+00	Validation Error	500 Internal Server Error	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-11 05:00:00+00
b153fe92-fd41-41e5-8c8d-6830b5282d90	2026-04-01 05:04:52.874+00	App Error	Request Timeout	/api/notifications	Android App	Jeddah (Western)	6	\N	2026-04-11 05:00:00+00
c6a582ad-d829-4f80-84c8-bb8709ca4123	2026-04-01 05:22:40.803+00	Network Error	Request Timeout	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-11 05:00:00+00
daff69c6-b225-4526-85cb-561aed4cf7a0	2026-04-01 05:34:48.728+00	Network Error	Null Reference Exception - Medications	/api/medications	iOS App	Riyadh (Central)	5	\N	2026-04-11 05:00:00+00
e6ec157d-b968-4cdd-bb3e-ea6e0c2e5def	2026-04-01 05:41:03.68+00	API Failure	400 Bad Request	/api/medications	iOS App	Riyadh (Central)	11	\N	2026-04-11 05:00:00+00
b6f128ea-1667-4769-95e3-7ea4350a826d	2026-04-01 06:05:37.388+00	Auth Error	Network Error	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-11 05:00:00+00
beeb5143-55a2-48fb-8dbe-d758ae1979be	2026-04-01 07:04:30.805+00	API Failure	Request Timeout	/api/notifications	Android App	Riyadh (Central)	20	\N	2026-04-11 05:00:00+00
817f7fa4-29db-4a9b-a078-1bf6693d5c18	2026-04-01 08:02:18.656+00	Timeout	Request Timeout	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-11 05:00:00+00
d33a464e-089d-41c5-a988-da168e0cdd5f	2026-04-01 08:10:22.585+00	API Failure	Request Timeout	/api/notifications	iOS App	Riyadh (Central)	10	\N	2026-04-11 05:00:00+00
5dceac3b-450b-4414-95f9-b293dd543abd	2026-04-01 08:35:00.304+00	Validation Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Riyadh (Central)	8	\N	2026-04-11 05:00:00+00
a28b3ada-da66-4c8e-b150-1ec8439d5d62	2026-04-01 08:41:44.243+00	Network Error	Invalid Response Format	/api/prescriptions	Android App	Jeddah (Western)	6	\N	2026-04-11 05:00:00+00
36b50f33-11b0-49b2-be7d-07872119aee1	2026-04-01 09:17:07.611+00	Timeout	500 Internal Server Error	/api/medications	Android App	Riyadh (Central)	2	\N	2026-04-11 05:00:00+00
fb33c631-0cb5-49bf-b953-b6e4b59d95d8	2026-04-01 09:35:16.928+00	App Error	Request Timeout	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-11 05:00:00+00
1c9b44fb-ecf8-4056-918c-0bd43dc851de	2026-04-01 10:06:49.407+00	Validation Error	500 Internal Server Error	/api/medications	Android App	Riyadh (Central)	19	\N	2026-04-11 05:00:00+00
809b77d3-8dec-4c92-bb48-927f1a043117	2026-04-01 10:10:05.207+00	API Failure	500 Internal Server Error	/api/appointments	Android App	Riyadh (Central)	14	\N	2026-04-11 05:00:00+00
0d782d94-221c-4659-bbaf-42c6967e8c29	2026-04-01 10:36:36.034+00	API Failure	400 Bad Request	/api/medications	iOS App	Madinah (Western / North-West)	11	\N	2026-04-11 05:00:00+00
db44ba3e-38b9-48d8-b490-f7afca93f574	2026-04-01 10:40:13.807+00	Network Error	Null Reference Exception - Medications	/api/auth/login	Android App	Riyadh (Central)	4	\N	2026-04-11 05:00:00+00
67bf3c9c-4ffe-4181-9c3b-927608f00d24	2026-04-01 11:04:24.425+00	Auth Error	Null Reference Exception - Medications	/api/appointments	Android App	Jeddah (Western)	4	\N	2026-04-11 05:00:00+00
6d340eed-18ae-452b-a684-faa49d17e826	2026-04-01 11:19:52.793+00	Auth Error	Network Error	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-11 05:00:00+00
373e3ad2-5fa7-4f40-8293-7a914d4d71a2	2026-04-01 12:25:09.769+00	API Failure	Connection Refused	/api/notifications	Android App	Madinah (Western / North-West)	18	\N	2026-04-11 05:00:00+00
3bdedd2d-d2c5-4465-a144-4e2fff0d30e3	2026-04-01 12:48:15.315+00	Validation Error	Request Timeout	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-11 05:00:00+00
7f6d9116-8c79-454c-9db0-aa7ca77b2435	2026-04-01 13:05:48.115+00	API Failure	Connection Refused	/api/appointments	iOS App	Riyadh (Central)	18	\N	2026-04-11 05:00:00+00
5f71e6cb-deee-4944-9ede-3cd1da77711e	2026-04-01 13:11:41.629+00	Auth Error	Network Error	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-11 05:00:00+00
7183009c-a366-4a66-8276-7e357ddfbe7b	2026-04-01 13:14:02.45+00	Auth Error	Request Timeout	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-11 05:00:00+00
4f6ab9c2-c3aa-4cd5-8fa9-84ac9ab6e627	2026-04-01 13:40:25.141+00	Validation Error	Request Timeout	/api/appointments	Android App	Jeddah (Western)	16	\N	2026-04-11 05:00:00+00
f615274c-6e99-44a7-b0e3-3172c622c897	2026-04-01 14:04:54.354+00	Timeout	Invalid Response Format	/api/auth/refresh	iOS App	Riyadh (Central)	4	\N	2026-04-11 05:00:00+00
bb7d6fcf-1c9b-4d22-acf4-d52248802fb5	2026-04-01 15:01:42.801+00	Auth Error	500 Internal Server Error	/api/auth/refresh	Android App	Madinah (Western / North-West)	2	\N	2026-04-11 05:00:00+00
87cd64d5-c17a-49d3-b95e-a63c7b794e10	2026-04-01 15:20:29.889+00	API Failure	500 Internal Server Error	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-11 05:00:00+00
fdc35f51-2c7f-4161-ac11-f2ff58e09b3f	2026-04-01 15:30:10.749+00	API Failure	Null Reference Exception - Medications	/api/prescriptions	iOS App	Riyadh (Central)	4	\N	2026-04-11 05:00:00+00
fc2bf648-37ef-4bac-a466-d2eddf3fd022	2026-04-01 15:36:21.882+00	API Failure	Null Reference Exception - Medications	/api/lab-results	iOS App	Riyadh (Central)	16	\N	2026-04-11 05:00:00+00
2fd6ec5a-db88-4caa-b84d-b65b5b6c0411	2026-04-01 15:43:56.891+00	API Failure	Request Timeout	/api/notifications	iOS App	Jeddah (Western)	16	\N	2026-04-11 05:00:00+00
b89d2dbe-20af-41f9-9ccf-8ca86bf7e5da	2026-04-01 16:11:18.465+00	App Error	Null Reference Exception - Medications	/api/prescriptions	iOS App	Madinah (Western / North-West)	20	\N	2026-04-11 05:00:00+00
23413054-2e5d-4820-8fa2-fa5e3988e510	2026-04-01 18:16:07.807+00	App Error	Network Error	/api/notifications	Android App	Riyadh (Central)	4	\N	2026-04-11 05:00:00+00
162d3177-9559-4575-8554-1bcf2c18f4f7	2026-04-01 18:45:10.71+00	API Failure	Request Timeout	/api/patients	Android App	Madinah (Western / North-West)	14	\N	2026-04-11 05:00:00+00
995260a4-f75a-48ac-8c09-d9161776739c	2026-04-01 19:38:28.859+00	Timeout	Invalid Response Format	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-11 05:00:00+00
2af6846e-3694-418a-95bf-b2a0fcd562cd	2026-04-01 20:09:13.048+00	Auth Error	Request Timeout	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-11 05:00:00+00
b7645551-0bad-4cf9-886f-a417bc6f441d	2026-04-01 21:11:36.579+00	Timeout	Connection Refused	/api/auth/refresh	iOS App	Jeddah (Western)	18	\N	2026-04-11 05:00:00+00
03870d7d-3b80-4439-92f6-02f780fdc3a0	2026-04-01 21:13:55.989+00	Network Error	503 Service Unavailable	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-11 05:00:00+00
684daba5-9ae6-4a2a-80ae-ea93c8e18f11	2026-04-01 21:22:09.708+00	API Failure	Null Reference Exception - Medications	/api/notifications	Android App	Madinah (Western / North-West)	9	\N	2026-04-11 05:00:00+00
68c2247b-fe2f-4443-a939-183e9d4e6814	2026-04-01 21:55:22.935+00	API Failure	Invalid Response Format	/api/auth/refresh	iOS App	Madinah (Western / North-West)	19	\N	2026-04-11 05:00:00+00
bec06e20-1f9e-44c5-92d9-24fe1e750e98	2026-04-01 21:55:43.687+00	API Failure	400 Bad Request	/api/lab-results	Android App	Jeddah (Western)	20	\N	2026-04-11 05:00:00+00
5ce58e21-c0a3-43e5-baa5-ed0e70c50db8	2026-04-01 22:13:25.523+00	Auth Error	Network Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-11 05:00:00+00
3bf6b8f9-cab3-446b-8b32-e2e336dc429a	2026-04-01 22:31:02.069+00	Validation Error	500 Internal Server Error	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-11 05:00:00+00
44d76748-63c4-4ce8-94ca-4496274647a9	2026-04-01 22:54:15.522+00	App Error	Request Timeout	/api/patients	iOS App	Riyadh (Central)	8	\N	2026-04-11 05:00:00+00
5984a8f3-e78d-4855-b8bd-1e14f1720c16	2026-04-01 22:55:53.089+00	Network Error	Invalid Response Format	/api/lab-results	Android App	Jeddah (Western)	10	\N	2026-04-11 05:00:00+00
53e7dbb3-67c5-4359-bcd2-ac445f64ae28	2026-04-01 23:03:28.918+00	Timeout	400 Bad Request	/api/auth/login	Android App	Jeddah (Western)	9	\N	2026-04-11 05:00:00+00
f22473c4-230a-4da4-934b-0741f5af2fcd	2026-04-01 23:33:29.861+00	Auth Error	400 Bad Request	/api/lab-results	Android App	Madinah (Western / North-West)	10	\N	2026-04-11 05:00:00+00
c6a5bfbe-4d6e-4ba4-b4dc-d28d311d946c	2026-04-01 23:33:50.422+00	App Error	500 Internal Server Error	/api/lab-results	iOS App	Jeddah (Western)	16	\N	2026-04-11 05:00:00+00
fa1727cf-a719-43e0-aaed-956666b408dc	2026-04-02 00:22:04.944+00	API Failure	Connection Refused	/api/patients	iOS App	Madinah (Western / North-West)	13	\N	2026-04-11 05:00:00+00
e299cb80-1a5b-434f-8327-b7f995b06491	2026-04-02 00:54:20.492+00	Timeout	Network Error	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-11 05:00:00+00
048f4a87-4ccf-4d58-bde0-c449504fadc7	2026-04-02 01:05:09.375+00	Network Error	500 Internal Server Error	/api/medications	iOS App	Jeddah (Western)	16	\N	2026-04-11 05:00:00+00
0b706572-66fe-4ebe-a8ed-19c318bda2f0	2026-04-02 03:27:02.063+00	API Failure	Null Reference Exception - Medications	/api/appointments	Android App	Jeddah (Western)	13	\N	2026-04-11 05:00:00+00
e1824419-2448-4f87-a18a-427f64a497c8	2026-04-02 03:31:10.827+00	API Failure	Invalid Response Format	/api/medications	iOS App	Jeddah (Western)	4	\N	2026-04-11 05:00:00+00
e6b9f812-8c9b-4635-abe2-cb5bcfcfa012	2026-04-02 04:22:54.13+00	App Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Riyadh (Central)	9	\N	2026-04-11 05:00:00+00
aaa5829c-3e95-432f-9ae5-5443fe53d92d	2026-04-02 04:50:57.671+00	Auth Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Madinah (Western / North-West)	10	\N	2026-04-11 05:00:00+00
d1ff0e6d-9e20-4b3e-aa1c-d30730e16912	2026-04-02 04:54:01.921+00	Auth Error	400 Bad Request	/api/appointments	Android App	Riyadh (Central)	13	\N	2026-04-11 05:00:00+00
83f9f483-676a-425a-82d7-5b2e7c142d3a	2026-04-02 05:27:17.685+00	Auth Error	400 Bad Request	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-11 05:00:00+00
65bf870f-55aa-404a-919f-1b6ff96e3eff	2026-04-02 05:31:01.788+00	Auth Error	Request Timeout	/api/notifications	iOS App	Madinah (Western / North-West)	10	\N	2026-04-11 05:00:00+00
1b9fc926-1419-4dcf-a2f4-28594e6a7c52	2026-04-02 05:46:49.872+00	App Error	400 Bad Request	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-11 05:00:00+00
c055eb43-d505-495e-a5d2-0595c400e6cc	2026-04-02 05:55:05.233+00	Network Error	Connection Refused	/api/medications	Android App	Jeddah (Western)	2	\N	2026-04-11 05:00:00+00
78c49d95-8629-4c70-9f4f-cf2c905ad291	2026-04-02 05:58:36.711+00	Validation Error	Invalid Response Format	/api/appointments	Android App	Jeddah (Western)	2	\N	2026-04-11 05:00:00+00
7e3ec801-fc34-4578-93d2-f7b49e4b8848	2026-04-02 06:13:26.675+00	Timeout	Request Timeout	/api/medications	Android App	Jeddah (Western)	6	\N	2026-04-11 05:00:00+00
17bed689-88e3-421a-9e8f-5ee8f3cc73b7	2026-04-02 06:25:27.777+00	App Error	Network Error	/api/auth/refresh	Android App	Riyadh (Central)	9	\N	2026-04-11 05:00:00+00
747a6d70-cd95-46b3-a498-187c47836f0f	2026-04-02 06:28:15.381+00	Auth Error	Connection Refused	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-11 05:00:00+00
c5df90b9-144d-4d3c-a11a-cc94f6ebc75d	2026-04-02 06:29:44.478+00	Validation Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-11 05:00:00+00
2827dee1-b884-4ba4-b75d-dc05e119bfde	2026-04-02 07:01:02.955+00	Timeout	Invalid Response Format	/api/notifications	Android App	Madinah (Western / North-West)	20	\N	2026-04-11 05:00:00+00
f5bcfa94-1579-4181-ad69-85698d6b4284	2026-04-02 07:33:21.201+00	Network Error	400 Bad Request	/api/notifications	Android App	Madinah (Western / North-West)	8	\N	2026-04-11 05:00:00+00
88bb76fd-c050-44c8-b916-fdfcf0e42e4e	2026-04-02 07:52:12.125+00	Auth Error	503 Service Unavailable	/api/lab-results	Android App	Jeddah (Western)	8	\N	2026-04-11 05:00:00+00
c54f0021-109a-437b-a23e-1eb539c5d70c	2026-04-02 08:14:03.61+00	Auth Error	Network Error	/api/notifications	Android App	Riyadh (Central)	20	\N	2026-04-11 05:00:00+00
9ac95b9a-1c20-466f-8d93-73798b18239c	2026-04-02 09:08:45.5+00	Validation Error	Connection Refused	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-11 05:00:00+00
0a0d8aa8-27f1-453f-92a7-e95152b2a498	2026-04-02 09:32:33.413+00	Network Error	400 Bad Request	/api/appointments	iOS App	Riyadh (Central)	20	\N	2026-04-11 05:00:00+00
4f0f413a-c925-4f50-988a-5ff78b3befb0	2026-04-02 09:59:43.009+00	Validation Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-11 05:00:00+00
37d9c9cd-9927-43ed-bd9e-5a80305c7137	2026-04-02 11:18:54.189+00	API Failure	500 Internal Server Error	/api/patients	iOS App	Madinah (Western / North-West)	2	\N	2026-04-11 05:00:00+00
9d5ac115-ce7e-4fc8-8b9a-62212c71384b	2026-04-02 12:00:07.222+00	Auth Error	Invalid Response Format	/api/appointments	Android App	Riyadh (Central)	2	\N	2026-04-11 05:00:00+00
d30910c7-cbb2-4d0d-9bdb-07db30f87326	2026-04-02 12:21:23.762+00	Network Error	Invalid Response Format	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-11 05:00:00+00
430636bd-7eab-4131-993c-126c7074a056	2026-04-02 12:29:05.251+00	Timeout	Request Timeout	/api/medications	Android App	Madinah (Western / North-West)	16	\N	2026-04-11 05:00:00+00
beb999bd-3696-4917-bf13-9088b161f564	2026-04-02 12:56:14.687+00	App Error	Invalid Response Format	/api/patients	iOS App	Jeddah (Western)	13	\N	2026-04-11 05:00:00+00
c2ba4b03-5458-4647-a873-ade895074fee	2026-04-02 12:57:51.351+00	Validation Error	400 Bad Request	/api/medications	Android App	Jeddah (Western)	19	\N	2026-04-11 05:00:00+00
f4bf1245-8ad3-4374-9a95-8cc6d270faf9	2026-04-02 13:00:03.666+00	Network Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-11 05:00:00+00
1b94c79e-7bbf-4872-87cd-8baf6897e585	2026-04-02 13:32:42.351+00	App Error	Network Error	/api/prescriptions	Android App	Riyadh (Central)	13	\N	2026-04-11 05:00:00+00
a4fd103b-1652-4826-9057-4debacc205a1	2026-04-02 13:59:30.33+00	Timeout	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Madinah (Western / North-West)	12	\N	2026-04-11 05:00:00+00
b4a4ee7d-e43d-4837-8b00-55b9530f5e98	2026-04-02 14:09:25.137+00	Validation Error	500 Internal Server Error	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-11 05:00:00+00
f8a4dacc-3c37-47cf-bb9d-4d3597e57f7e	2026-04-02 14:19:33.42+00	Network Error	Connection Refused	/api/notifications	iOS App	Madinah (Western / North-West)	16	\N	2026-04-11 05:00:00+00
af49720c-81b9-4bb8-9515-f3cb2f6b187d	2026-04-02 14:20:08.704+00	Network Error	400 Bad Request	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-11 05:00:00+00
1fb2ba41-c66c-4edf-b927-42cc394955fc	2026-04-02 14:41:09.563+00	Validation Error	Network Error	/api/medications	Android App	Riyadh (Central)	15	\N	2026-04-11 05:00:00+00
f4fd1041-0b1e-49fc-8013-3b68bfc897cd	2026-04-02 14:54:01.255+00	App Error	500 Internal Server Error	/api/lab-results	iOS App	Jeddah (Western)	5	\N	2026-04-11 05:00:00+00
2a44ac04-48e9-4173-afb4-1ba23c293461	2026-04-02 15:24:07.174+00	Validation Error	Invalid Response Format	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-11 05:00:00+00
7009e86d-73ff-40e1-ba55-8c41ee2552f9	2026-04-02 15:37:53.744+00	Network Error	503 Service Unavailable	/api/patients	Android App	Jeddah (Western)	14	\N	2026-04-11 05:00:00+00
e6a31053-9cd7-4581-9109-83e34c101eaa	2026-04-02 15:38:20.932+00	Timeout	503 Service Unavailable	/api/prescriptions	Android App	Riyadh (Central)	5	\N	2026-04-11 05:00:00+00
46a9dae2-c813-4301-a93a-5172fc84c7c4	2026-04-02 16:09:07.384+00	Auth Error	Null Reference Exception - Medications	/api/auth/login	Android App	Riyadh (Central)	16	\N	2026-04-11 05:00:00+00
e84c5302-2184-4a6d-84c7-06d1f46eff1f	2026-04-02 16:20:22.474+00	Validation Error	Invalid Response Format	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-11 05:00:00+00
416a4bad-852f-46dc-85ac-26c77a50dc86	2026-04-02 16:24:31.051+00	Timeout	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Madinah (Western / North-West)	4	\N	2026-04-11 05:00:00+00
20bc20db-4188-45f5-abe6-6ae4139e07c9	2026-04-02 16:31:06.991+00	Timeout	Request Timeout	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-11 05:00:00+00
99bbecd7-34fd-4895-94de-bddb21c73392	2026-04-02 16:48:11.581+00	App Error	Invalid Response Format	/api/prescriptions	Android App	Riyadh (Central)	9	\N	2026-04-11 05:00:00+00
53ccfc37-c8da-4a89-a2d7-accbdb27059d	2026-04-02 17:04:36.964+00	Validation Error	Connection Refused	/api/patients	Android App	Jeddah (Western)	20	\N	2026-04-11 05:00:00+00
475c49df-80d6-4614-8c51-96766c33d7f1	2026-04-02 17:13:57.765+00	Auth Error	500 Internal Server Error	/api/prescriptions	Android App	Jeddah (Western)	14	\N	2026-04-11 05:00:00+00
f5a95646-0ea3-4752-9b7f-a400a2e2d941	2026-04-02 17:44:47.953+00	Timeout	Connection Refused	/api/medications	Android App	Riyadh (Central)	13	\N	2026-04-11 05:00:00+00
c9826bad-8e31-4edf-9466-ac310a840e2f	2026-04-02 18:17:34.328+00	Validation Error	Connection Refused	/api/auth/login	iOS App	Madinah (Western / North-West)	20	\N	2026-04-11 05:00:00+00
42b0d53b-ad67-422a-90b0-c4337ecfde7c	2026-04-02 19:21:59.021+00	Validation Error	400 Bad Request	/api/lab-results	Android App	Madinah (Western / North-West)	18	\N	2026-04-11 05:00:00+00
5c30444e-863b-42ee-b8f3-9ca465721c0d	2026-04-02 19:23:26.049+00	App Error	Null Reference Exception - Medications	/api/notifications	iOS App	Madinah (Western / North-West)	8	\N	2026-04-11 05:00:00+00
ffb27b01-eafe-4378-8242-5fa23617f5d2	2026-04-02 19:45:47.481+00	Validation Error	500 Internal Server Error	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-11 05:00:00+00
c6fd0e4c-458b-4336-a72a-f4e6e805566f	2026-04-02 20:06:35.678+00	Timeout	Connection Refused	/api/notifications	iOS App	Madinah (Western / North-West)	11	\N	2026-04-11 05:00:00+00
5b37eccf-25cb-491f-81aa-295dce610688	2026-04-02 20:33:37.911+00	Validation Error	Network Error	/api/medications	iOS App	Riyadh (Central)	4	\N	2026-04-11 05:00:00+00
56d19d6e-82ae-4076-ba07-3041376092a2	2026-04-02 20:54:14.126+00	Network Error	503 Service Unavailable	/api/auth/login	Android App	Madinah (Western / North-West)	15	\N	2026-04-11 05:00:00+00
1102434b-e25c-4287-b289-8c32fb507761	2026-04-02 21:44:50.496+00	App Error	Null Reference Exception - Medications	/api/auth/login	iOS App	Madinah (Western / North-West)	11	\N	2026-04-11 05:00:00+00
d2df0063-c3d3-4629-8e53-f97a45a371d9	2026-04-02 21:47:08.769+00	App Error	503 Service Unavailable	/api/medications	iOS App	Riyadh (Central)	13	\N	2026-04-11 05:00:00+00
44cd79c4-e7f7-4193-9603-9dbd8a3bf5d0	2026-04-02 22:26:17.761+00	Network Error	Request Timeout	/api/lab-results	Android App	Madinah (Western / North-West)	11	\N	2026-04-11 05:00:00+00
619cf2d1-9c80-46f9-b8db-54e78d57af6d	2026-04-02 22:34:31.917+00	Auth Error	Connection Refused	/api/auth/login	iOS App	Madinah (Western / North-West)	15	\N	2026-04-11 05:00:00+00
3123af88-7ede-4610-8e29-fb5fb2961dfa	2026-04-02 22:37:11.277+00	API Failure	Request Timeout	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-11 05:00:00+00
d4fa7e2d-6ca3-4225-afbe-b0138fa187a3	2026-04-02 22:43:08.377+00	Auth Error	400 Bad Request	/api/prescriptions	iOS App	Jeddah (Western)	17	\N	2026-04-11 05:00:00+00
1b902e48-71f6-46df-bfc2-8028c9e17fd1	2026-04-02 23:09:25.889+00	Validation Error	Connection Refused	/api/medications	iOS App	Madinah (Western / North-West)	17	\N	2026-04-11 05:00:00+00
59143e2d-f942-4fb4-bc7b-af9a5101bca3	2026-04-02 23:18:24.68+00	API Failure	Request Timeout	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-11 05:00:00+00
5baab958-efac-4a85-acb4-82afd0fe4c74	2026-04-03 00:20:24.716+00	Timeout	Null Reference Exception - Medications	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-11 05:00:00+00
31ae17c1-6cc2-47af-9185-8ec5e5d78888	2026-04-03 00:26:32.145+00	API Failure	Network Error	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-11 05:00:00+00
6d3dcc52-69e2-4c68-8e80-a416fe282a4c	2026-04-03 00:56:51.062+00	Network Error	Null Reference Exception - Medications	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-11 05:00:00+00
54fda2b1-f981-43fe-9cc4-b9a844515fa2	2026-04-03 01:01:37.763+00	API Failure	Null Reference Exception - Medications	/api/patients	iOS App	Jeddah (Western)	11	\N	2026-04-11 05:00:00+00
3327fce1-f6f6-4dc8-9cfe-3186e3e885a0	2026-04-03 01:03:06.711+00	Timeout	Request Timeout	/api/prescriptions	iOS App	Madinah (Western / North-West)	7	\N	2026-04-11 05:00:00+00
9c8bd77c-aa7f-42ad-94a3-1fa741cfa5b9	2026-04-03 01:29:42.02+00	Auth Error	Network Error	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-11 05:00:00+00
2964be2c-f253-4504-a067-4013b2afa799	2026-04-03 01:38:22.34+00	Auth Error	400 Bad Request	/api/notifications	iOS App	Riyadh (Central)	9	\N	2026-04-11 05:00:00+00
06c86cd9-d290-4614-b47a-d01c03208bfa	2026-04-03 01:42:40.271+00	App Error	Network Error	/api/appointments	Android App	Jeddah (Western)	18	\N	2026-04-11 05:00:00+00
b8dcaae8-b0fc-4cb5-89e1-bc7ce39fef71	2026-04-03 02:50:15.688+00	API Failure	500 Internal Server Error	/api/patients	iOS App	Jeddah (Western)	6	\N	2026-04-11 05:00:00+00
247488a5-f489-43dc-81bf-c6a2cd3eccc9	2026-04-03 02:52:02.514+00	Auth Error	503 Service Unavailable	/api/medications	iOS App	Jeddah (Western)	16	\N	2026-04-11 05:00:00+00
66b77798-e30a-4dfa-8259-03a99c5cb426	2026-04-03 02:53:06.36+00	API Failure	Invalid Response Format	/api/notifications	Android App	Riyadh (Central)	19	\N	2026-04-11 05:00:00+00
3f1cef4f-b182-4552-973a-b5fcbd830959	2026-04-03 03:12:30.919+00	App Error	Connection Refused	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-11 05:00:00+00
95f00436-4fae-4151-a975-efef9f9c9726	2026-04-03 03:22:32.818+00	App Error	Request Timeout	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-11 05:00:00+00
7f7c5890-0bdc-499c-bfff-5f888e1a9a84	2026-04-03 04:28:58.655+00	App Error	Network Error	/api/auth/login	Android App	Madinah (Western / North-West)	8	\N	2026-04-11 05:00:00+00
3f0b6800-a5d3-43ea-ab68-ea0f3afe8575	2026-04-03 04:33:20.103+00	Timeout	400 Bad Request	/api/auth/refresh	iOS App	Madinah (Western / North-West)	6	\N	2026-04-11 05:00:00+00
cbf8e4be-d3df-4627-be18-add55ac9d24b	2026-04-03 04:47:16.627+00	Network Error	Null Reference Exception - Medications	/api/patients	Android App	Riyadh (Central)	17	\N	2026-04-11 05:00:00+00
595e6473-f60e-400f-9c33-f76b8cb0c397	2026-04-03 04:48:03.35+00	Timeout	503 Service Unavailable	/api/lab-results	Android App	Jeddah (Western)	3	\N	2026-04-11 05:00:00+00
7426cc0a-2749-4c50-89b0-65d26b116496	2026-04-03 04:51:42.623+00	Validation Error	Invalid Response Format	/api/medications	iOS App	Jeddah (Western)	12	\N	2026-04-11 05:00:00+00
7a7faec4-58ea-4d24-96bc-bb58daeecbd8	2026-04-03 06:02:24.278+00	Timeout	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Riyadh (Central)	7	\N	2026-04-11 05:00:00+00
9a25a6db-8981-400b-95b2-b448aafe19e6	2026-04-03 06:24:57.425+00	API Failure	503 Service Unavailable	/api/auth/refresh	Android App	Riyadh (Central)	5	\N	2026-04-11 05:00:00+00
d6e8475f-e1b3-482a-abfa-ee096fa33895	2026-04-03 06:25:53.747+00	API Failure	Connection Refused	/api/auth/login	iOS App	Jeddah (Western)	13	\N	2026-04-11 05:00:00+00
6c70e2c1-ab7e-4192-b796-6da1a476b62c	2026-04-03 06:47:50.279+00	API Failure	Null Reference Exception - Medications	/api/prescriptions	Android App	Jeddah (Western)	8	\N	2026-04-11 05:00:00+00
319a6251-deae-4e08-ae15-90c51a4fd03a	2026-04-03 06:51:22.865+00	Validation Error	Connection Refused	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-11 05:00:00+00
19d45a9e-1454-45ea-a450-1638b7a95d19	2026-04-03 06:57:12.966+00	Validation Error	503 Service Unavailable	/api/lab-results	iOS App	Riyadh (Central)	15	\N	2026-04-11 05:00:00+00
02285d05-fc2b-4be6-8e51-06f577b381eb	2026-04-03 07:00:57.452+00	Network Error	400 Bad Request	/api/appointments	Android App	Madinah (Western / North-West)	7	\N	2026-04-11 05:00:00+00
56d726b7-f1b8-4261-8dd1-2a70d5fcce49	2026-04-03 07:15:23.256+00	Validation Error	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Jeddah (Western)	5	\N	2026-04-11 05:00:00+00
35bb41b5-7850-4807-9720-9feade97f758	2026-04-03 07:30:51.334+00	App Error	Request Timeout	/api/lab-results	Android App	Jeddah (Western)	16	\N	2026-04-11 05:00:00+00
e097a55e-e5b8-4369-a831-daeb3efffd49	2026-04-03 07:45:53.101+00	API Failure	Request Timeout	/api/lab-results	Android App	Madinah (Western / North-West)	3	\N	2026-04-11 05:00:00+00
90ade0dc-6be4-46f4-ac6a-8555ad9f337a	2026-04-03 08:02:28.064+00	Network Error	Null Reference Exception - Medications	/api/auth/login	iOS App	Riyadh (Central)	15	\N	2026-04-11 05:00:00+00
ca2c7fb4-6009-4fc7-9f4d-328c114e52f9	2026-04-03 08:51:39.713+00	Network Error	500 Internal Server Error	/api/notifications	Android App	Madinah (Western / North-West)	5	\N	2026-04-11 05:00:00+00
fb6f0c20-c9c8-4b42-b5f0-c8a8313773b2	2026-04-03 08:53:17.973+00	Network Error	503 Service Unavailable	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-11 05:00:00+00
c3b5eb6b-c9a9-47cc-9a54-6de8c3efc8c8	2026-04-03 08:55:13.972+00	Timeout	400 Bad Request	/api/notifications	Android App	Riyadh (Central)	10	\N	2026-04-11 05:00:00+00
8933fdf7-4f5d-44ba-aa2c-39801c833092	2026-04-03 09:21:14.612+00	Validation Error	Request Timeout	/api/patients	Android App	Madinah (Western / North-West)	2	\N	2026-04-11 05:00:00+00
ee33244e-6a6c-44cf-8130-a49d3b1e6b2e	2026-04-03 09:38:56.138+00	Auth Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	iOS App	Jeddah (Western)	1	\N	2026-04-11 05:00:00+00
2592648c-b340-49e7-b197-787f5cda6ef7	2026-04-03 10:11:53.868+00	Network Error	Network Error	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-11 05:00:00+00
7dc4cf84-57d3-4f72-875d-0ba5a1c0af02	2026-04-03 10:28:09.216+00	Network Error	500 Internal Server Error	/api/lab-results	iOS App	Jeddah (Western)	3	\N	2026-04-11 05:00:00+00
d8663d3a-84f9-4b4c-a3c2-cdaea0a3acc3	2026-04-03 11:22:36.185+00	Validation Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Jeddah (Western)	12	\N	2026-04-11 05:00:00+00
e0ef910c-3939-4154-b256-942ba076099b	2026-04-03 11:27:25.243+00	App Error	503 Service Unavailable	/api/notifications	Android App	Jeddah (Western)	13	\N	2026-04-11 05:00:00+00
3d369e8d-c840-4c8e-bead-53ca072c7c9e	2026-04-03 11:29:33.666+00	Timeout	Null Reference Exception - Medications	/api/prescriptions	Android App	Madinah (Western / North-West)	14	\N	2026-04-11 05:00:00+00
422765c8-c086-4b34-975d-fc8e3933a5e5	2026-04-03 11:42:33.882+00	Network Error	Network Error	/api/appointments	iOS App	Riyadh (Central)	20	\N	2026-04-11 05:00:00+00
adb95872-6fc9-401c-9726-2dacfbdcd980	2026-04-03 11:59:34.509+00	Timeout	Network Error	/api/notifications	Android App	Madinah (Western / North-West)	6	\N	2026-04-11 05:00:00+00
bff47a74-0028-44a8-a8d9-dfd2e1099299	2026-04-03 12:13:04.55+00	Auth Error	400 Bad Request	/api/medications	iOS App	Riyadh (Central)	20	\N	2026-04-11 05:00:00+00
721e9018-b763-41a8-b7c8-08eb4a35c2ff	2026-04-03 12:30:01.227+00	Network Error	Network Error	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-11 05:00:00+00
ccbf8b35-6044-4a31-826e-cfa038a7fe43	2026-04-03 12:33:19.338+00	API Failure	Null Reference Exception - Medications	/api/prescriptions	iOS App	Jeddah (Western)	10	\N	2026-04-11 05:00:00+00
03e3a5f5-1d35-4bce-b17f-605a0187e297	2026-04-03 12:47:51.968+00	App Error	Network Error	/api/notifications	iOS App	Jeddah (Western)	7	\N	2026-04-11 05:00:00+00
45643fdd-da06-4223-ac16-a81483ae314e	2026-04-03 12:50:39.667+00	Auth Error	Request Timeout	/api/auth/login	Android App	Riyadh (Central)	5	\N	2026-04-11 05:00:00+00
b8f7176f-e8c8-44d3-a3d6-3407ea923f98	2026-04-03 13:18:15.285+00	Network Error	Network Error	/api/patients	Android App	Jeddah (Western)	11	\N	2026-04-11 05:00:00+00
2c346752-2752-4122-a179-7f3315386163	2026-04-03 13:22:09.348+00	Validation Error	Network Error	/api/appointments	iOS App	Riyadh (Central)	6	\N	2026-04-11 05:00:00+00
6215829e-284f-4614-8b7e-98be0646b7f9	2026-04-03 13:37:23.698+00	Network Error	503 Service Unavailable	/api/lab-results	iOS App	Jeddah (Western)	5	\N	2026-04-11 05:00:00+00
0c54a1ae-8f07-4210-923d-2f909e91b4c5	2026-04-03 13:58:11.746+00	Network Error	500 Internal Server Error	/api/medications	Android App	Riyadh (Central)	14	\N	2026-04-11 05:00:00+00
c16ae0bb-0223-4c71-b79a-97b1a52bcc8d	2026-04-03 14:09:17.816+00	API Failure	500 Internal Server Error	/api/notifications	Android App	Madinah (Western / North-West)	2	\N	2026-04-11 05:00:00+00
3c3b4fb1-f888-4f4a-a7fb-9f0e595d1857	2026-04-03 14:12:55.809+00	Network Error	Invalid Response Format	/api/auth/login	Android App	Madinah (Western / North-West)	3	\N	2026-04-11 05:00:00+00
adaa116b-5383-4c9b-89cf-cfe61830f40a	2026-04-03 14:33:39.738+00	Timeout	500 Internal Server Error	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-11 05:00:00+00
b5575399-6e6d-42de-971b-a4031f6f6732	2026-04-03 14:33:41.354+00	Network Error	Request Timeout	/api/prescriptions	iOS App	Riyadh (Central)	7	\N	2026-04-11 05:00:00+00
407a7956-e076-4683-89ed-02385c28e0fe	2026-04-03 15:56:18.151+00	Timeout	400 Bad Request	/api/auth/login	Android App	Jeddah (Western)	1	\N	2026-04-11 05:00:00+00
2d59b8ef-0bc0-4cca-8135-970c6bacc388	2026-04-03 16:03:47.514+00	Validation Error	Null Reference Exception - Medications	/api/auth/login	Android App	Jeddah (Western)	15	\N	2026-04-11 05:00:00+00
1d6bc165-ab6a-48b3-b3fa-f541311958f3	2026-04-03 16:17:47.275+00	Network Error	Connection Refused	/api/appointments	iOS App	Jeddah (Western)	16	\N	2026-04-11 05:00:00+00
bd8cdb07-6205-40ac-9deb-cb774ff043cd	2026-04-03 16:30:05.069+00	API Failure	Network Error	/api/lab-results	Android App	Riyadh (Central)	8	\N	2026-04-11 05:00:00+00
f3425266-c162-49d0-a92d-8ff340b9dea1	2026-04-03 16:40:05.576+00	Network Error	Network Error	/api/prescriptions	iOS App	Madinah (Western / North-West)	18	\N	2026-04-11 05:00:00+00
90ba6e05-2a6e-40b6-8bac-23c4ce0cc10c	2026-04-03 16:43:49.644+00	API Failure	Null Reference Exception - Medications	/api/patients	Android App	Jeddah (Western)	11	\N	2026-04-11 05:00:00+00
dd9ed2d3-1db5-422d-a9d2-3535e9a114b2	2026-04-03 17:19:29.895+00	Auth Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Jeddah (Western)	13	\N	2026-04-11 05:00:00+00
e259dfdf-bd1d-4138-bd39-2ded63c6af48	2026-04-03 17:35:20.299+00	Auth Error	400 Bad Request	/api/patients	iOS App	Madinah (Western / North-West)	11	\N	2026-04-11 05:00:00+00
10a83bb0-6888-4f4e-b656-4ef855938d4f	2026-04-03 18:00:19.304+00	API Failure	Request Timeout	/api/patients	Android App	Riyadh (Central)	8	\N	2026-04-11 05:00:00+00
bf869f8a-a046-44bd-b693-8aa71f6f6829	2026-04-03 18:06:06.826+00	Network Error	Request Timeout	/api/prescriptions	iOS App	Riyadh (Central)	11	\N	2026-04-11 05:00:00+00
4e049a55-1554-486f-848c-81dd45f550f0	2026-04-03 18:25:15.033+00	Timeout	Network Error	/api/medications	Android App	Madinah (Western / North-West)	2	\N	2026-04-11 05:00:00+00
e21a2283-bcde-4e8d-9943-b00ed452158e	2026-04-03 18:43:38.015+00	Network Error	Request Timeout	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-11 05:00:00+00
2824587e-607a-42bd-a59c-93d91522f134	2026-04-03 19:08:02.249+00	API Failure	Network Error	/api/auth/login	iOS App	Riyadh (Central)	6	\N	2026-04-11 05:00:00+00
48dc2bf8-ea03-4865-ad89-a7fd4747aa3b	2026-04-03 20:09:49.797+00	API Failure	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Madinah (Western / North-West)	18	\N	2026-04-11 05:00:00+00
6cebd4dd-5c1d-4659-968b-a897cff55ea3	2026-04-03 20:12:44.199+00	Timeout	Network Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-11 05:00:00+00
1e236ea2-dec0-43fa-bda2-a4808012fb11	2026-04-03 20:18:51.978+00	Timeout	Null Reference Exception - Medications	/api/patients	iOS App	Madinah (Western / North-West)	12	\N	2026-04-11 05:00:00+00
fe1363a2-16b3-4ac2-b298-fe4c98bf550d	2026-04-03 20:31:24.64+00	Validation Error	Request Timeout	/api/lab-results	Android App	Madinah (Western / North-West)	19	\N	2026-04-11 05:00:00+00
9fa55c13-31f6-4505-9f0f-ad63a9e8558a	2026-04-03 20:49:10.747+00	Auth Error	Connection Refused	/api/auth/refresh	iOS App	Riyadh (Central)	8	\N	2026-04-11 05:00:00+00
565989db-a294-47b9-86e7-68c5eb543f0f	2026-04-03 21:11:58.173+00	Validation Error	Request Timeout	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-11 05:00:00+00
88640704-dbdd-46b5-8fd2-ca8a4c8d6315	2026-04-03 21:28:40.276+00	Validation Error	Request Timeout	/api/notifications	Android App	Jeddah (Western)	8	\N	2026-04-11 05:00:00+00
2f78b806-083a-44a5-8492-ed6673eeec99	2026-04-03 21:29:23.49+00	App Error	Connection Refused	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-11 05:00:00+00
8dfd5d73-7aca-458a-99c0-56b678ce832c	2026-04-03 21:30:04.761+00	Auth Error	Network Error	/api/auth/refresh	Android App	Madinah (Western / North-West)	2	\N	2026-04-11 05:00:00+00
d0b32533-56c6-482a-b027-ad08c305e418	2026-04-03 21:54:14.26+00	Auth Error	Network Error	/api/auth/login	Android App	Madinah (Western / North-West)	17	\N	2026-04-11 05:00:00+00
aada3419-8f2d-42fb-9bec-b367f750e8b2	2026-04-03 21:56:03.669+00	Auth Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	iOS App	Riyadh (Central)	15	\N	2026-04-11 05:00:00+00
8a9e347b-c4fb-4189-b040-159413a40a50	2026-04-03 22:17:41.259+00	Timeout	503 Service Unavailable	/api/notifications	Android App	Riyadh (Central)	11	\N	2026-04-11 05:00:00+00
f2d8cd26-d337-4d01-98ea-52e3a6cc7fa8	2026-04-03 22:31:32.916+00	Validation Error	Invalid Response Format	/api/auth/refresh	iOS App	Madinah (Western / North-West)	17	\N	2026-04-11 05:00:00+00
da2100c1-2164-4ad7-a503-62df8d15f604	2026-04-03 22:56:42.799+00	Network Error	Request Timeout	/api/appointments	iOS App	Madinah (Western / North-West)	16	\N	2026-04-11 05:00:00+00
9760fdf8-92c9-4b19-a16f-3c29f94e38f2	2026-04-03 23:06:10.058+00	Network Error	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Jeddah (Western)	4	\N	2026-04-11 05:00:00+00
3dcf94eb-2472-4989-94a5-babb4a502ecd	2026-04-03 23:12:18.052+00	Validation Error	500 Internal Server Error	/api/auth/refresh	Android App	Jeddah (Western)	8	\N	2026-04-11 05:00:00+00
943ce5b1-ce25-4be0-b1ef-68b90aaaa584	2026-04-03 23:43:23.986+00	API Failure	Connection Refused	/api/lab-results	iOS App	Riyadh (Central)	7	\N	2026-04-11 05:00:00+00
9b70bd8d-1b04-4bc4-88db-a64ba906118d	2026-04-03 23:44:18.162+00	Auth Error	Request Timeout	/api/auth/refresh	Android App	Madinah (Western / North-West)	10	\N	2026-04-11 05:00:00+00
d777263b-2957-46ef-87c9-736ec7c59be2	2026-04-04 00:22:33.613+00	App Error	Null Reference Exception - Medications	/api/notifications	iOS App	Madinah (Western / North-West)	9	\N	2026-04-11 05:00:00+00
3518856b-cbc8-40be-9cbf-dd84398f97fd	2026-04-04 00:36:59.457+00	Validation Error	Invalid Response Format	/api/medications	Android App	Riyadh (Central)	12	\N	2026-04-11 05:00:00+00
56d801e0-7c0b-4a7c-a415-89724ff6b187	2026-04-04 01:07:44.898+00	Timeout	Invalid Response Format	/api/appointments	Android App	Madinah (Western / North-West)	1	\N	2026-04-11 05:00:00+00
6afe1ab5-a6db-426c-a6cd-37e48c5ec64c	2026-04-04 01:34:09.372+00	App Error	Network Error	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-11 05:00:00+00
7f8a2cd5-e9cc-40fc-87c1-4c9b63a58ae5	2026-04-04 01:53:26.242+00	Auth Error	400 Bad Request	/api/auth/refresh	Android App	Jeddah (Western)	18	\N	2026-04-11 05:00:00+00
665949fe-a2e8-4501-bc6c-9108425c8eba	2026-04-04 01:55:18.983+00	Network Error	Invalid Token - /api/auth/refresh	/api/patients	Android App	Jeddah (Western)	8	\N	2026-04-11 05:00:00+00
084f8887-d0d8-47b3-aec0-8798891c0a89	2026-04-04 02:39:09.34+00	Validation Error	Null Reference Exception - Medications	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-11 05:00:00+00
9eb19ebe-9063-4d1c-865a-571e7b4cfad9	2026-04-04 03:55:34.002+00	Network Error	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Jeddah (Western)	17	\N	2026-04-11 05:00:00+00
98eb76b2-6365-41b0-a19b-966d609e39aa	2026-04-04 04:18:44.598+00	Network Error	400 Bad Request	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-11 05:00:00+00
c2f4d2ad-2ec6-40a4-96e8-3cc7d309db48	2026-04-04 04:58:19.917+00	API Failure	400 Bad Request	/api/appointments	Android App	Jeddah (Western)	6	\N	2026-04-11 05:00:00+00
bc6dfd9c-98b4-4801-97c1-217af4ef1b38	2026-04-04 05:15:26.283+00	Timeout	Connection Refused	/api/prescriptions	Android App	Riyadh (Central)	19	\N	2026-04-11 05:00:00+00
23e392a7-8956-4bd5-b041-8bb8cd5764e4	2026-04-04 06:05:52.772+00	API Failure	500 Internal Server Error	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-11 05:00:00+00
af12b319-1f7a-4079-acaa-2674a44e08a4	2026-04-04 06:18:30.879+00	Validation Error	500 Internal Server Error	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-11 05:00:00+00
39c382ba-0d4e-40f5-92ae-2f623a465c6d	2026-04-04 07:15:22.081+00	App Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-11 05:00:00+00
0b91cc7c-10bc-4fd9-b3cb-d7f7d2a81bfa	2026-04-04 07:25:56.796+00	Auth Error	Null Reference Exception - Medications	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-11 05:00:00+00
79a617e8-aca1-42d4-8568-1f609d3fd639	2026-04-04 07:26:49.03+00	App Error	Connection Refused	/api/auth/login	Android App	Madinah (Western / North-West)	18	\N	2026-04-11 05:00:00+00
bd39ee50-bc1d-49a9-a3e4-7cec242bb28c	2026-04-04 07:34:31.365+00	API Failure	Connection Refused	/api/appointments	iOS App	Jeddah (Western)	9	\N	2026-04-11 05:00:00+00
e43d50d1-7492-4570-8528-f9ecb945b06e	2026-04-04 08:11:44.082+00	Validation Error	Request Timeout	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-11 05:00:00+00
6581414a-efd9-4cf3-9b79-37d7b5613877	2026-04-04 08:19:54.195+00	Validation Error	Null Reference Exception - Medications	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-11 05:00:00+00
a39c39fc-35e2-433b-bc8b-2320a20f5122	2026-04-04 08:49:04.544+00	Validation Error	Invalid Response Format	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-11 05:00:00+00
0c0a683e-e906-4122-8250-9a5ceae709d0	2026-04-04 09:46:46.993+00	Network Error	Network Error	/api/prescriptions	iOS App	Madinah (Western / North-West)	16	\N	2026-04-11 05:00:00+00
be917308-5abf-4955-ad1d-c1838dfb454b	2026-04-04 11:02:41.715+00	Timeout	503 Service Unavailable	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-11 05:00:00+00
c6ab5917-500c-4d23-bf7b-4c6b404a3360	2026-04-04 11:04:44.171+00	Auth Error	Null Reference Exception - Medications	/api/notifications	Android App	Madinah (Western / North-West)	15	\N	2026-04-11 05:00:00+00
4b0c3381-1868-4207-a1f8-d0a571f9d781	2026-04-04 11:26:05.361+00	API Failure	503 Service Unavailable	/api/medications	Android App	Madinah (Western / North-West)	1	\N	2026-04-11 05:00:00+00
1f9611d0-0a95-4842-9905-b79b671f8fdc	2026-04-04 11:28:02.344+00	Validation Error	500 Internal Server Error	/api/patients	Android App	Riyadh (Central)	18	\N	2026-04-11 05:00:00+00
4c368ad1-0de1-4a6a-983e-0c96be98ca62	2026-04-04 11:35:29.3+00	Validation Error	Invalid Response Format	/api/auth/refresh	iOS App	Riyadh (Central)	12	\N	2026-04-11 05:00:00+00
347f89ac-9fcf-49ff-b624-767679568362	2026-04-04 12:17:43.08+00	Network Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Madinah (Western / North-West)	3	\N	2026-04-11 05:00:00+00
7074e2cc-c3ad-4cff-b44f-54a846bce6d3	2026-04-04 12:44:44.921+00	Validation Error	Network Error	/api/medications	iOS App	Madinah (Western / North-West)	9	\N	2026-04-11 05:00:00+00
8692078f-d9ea-4353-988c-3d7df84c9539	2026-04-04 13:28:39.368+00	Validation Error	Network Error	/api/appointments	Android App	Riyadh (Central)	5	\N	2026-04-11 05:00:00+00
b67dadab-16e7-4667-bdee-0b678f1ef081	2026-04-04 14:05:45.161+00	API Failure	Invalid Token - /api/auth/refresh	/api/patients	Android App	Madinah (Western / North-West)	20	\N	2026-04-11 05:00:00+00
1d31a59e-a005-4dc9-a891-8819a570e8a2	2026-04-04 14:20:23.815+00	API Failure	Connection Refused	/api/medications	iOS App	Jeddah (Western)	1	\N	2026-04-11 05:00:00+00
e9dd13dd-5fb0-4a73-bf2f-94af2d8f951b	2026-04-04 14:49:12.623+00	Auth Error	Connection Refused	/api/prescriptions	Android App	Riyadh (Central)	11	\N	2026-04-11 05:00:00+00
03b4b9fd-4fb3-4282-9127-a07139bf696e	2026-04-04 14:58:57.407+00	API Failure	500 Internal Server Error	/api/prescriptions	iOS App	Riyadh (Central)	7	\N	2026-04-11 05:00:00+00
845fc33e-e3b2-4b4c-bd5b-55e792567301	2026-04-04 15:27:31.086+00	Auth Error	400 Bad Request	/api/medications	Android App	Riyadh (Central)	16	\N	2026-04-11 05:00:00+00
c7fd822d-851c-4cd5-9a61-651978c767ef	2026-04-04 15:29:54.407+00	Timeout	Invalid Token - /api/auth/refresh	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-11 05:00:00+00
c38ca609-e56a-4530-97a0-aacdbe7478c2	2026-04-04 16:00:41.353+00	Network Error	Invalid Response Format	/api/appointments	iOS App	Madinah (Western / North-West)	10	\N	2026-04-11 05:00:00+00
ad04817a-8414-4719-aa0b-2c4dcb6ea257	2026-04-04 16:05:16.952+00	Validation Error	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-11 05:00:00+00
8ba4ea29-008a-4313-b9b2-c21a20c5f0b6	2026-04-04 16:11:01.651+00	Auth Error	500 Internal Server Error	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-11 05:00:00+00
5baeeccc-fc11-4603-a1a0-c7ad8c83dc58	2026-04-04 16:12:02.646+00	Auth Error	500 Internal Server Error	/api/auth/login	Android App	Jeddah (Western)	10	\N	2026-04-11 05:00:00+00
6482f491-804a-49b4-a490-85b58f9e41e6	2026-04-04 16:15:40.139+00	Validation Error	Connection Refused	/api/lab-results	iOS App	Madinah (Western / North-West)	3	\N	2026-04-11 05:00:00+00
575d354d-7c07-40b2-8765-fe2d770b3ca0	2026-04-04 16:26:50.521+00	Validation Error	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Madinah (Western / North-West)	16	\N	2026-04-11 05:00:00+00
c733fce7-cdab-4d68-a132-c68ce7e3a38b	2026-04-04 16:45:37.859+00	App Error	400 Bad Request	/api/prescriptions	Android App	Riyadh (Central)	10	\N	2026-04-11 05:00:00+00
0d05f681-c410-422c-bd7c-e956c7931261	2026-04-04 16:55:29.367+00	API Failure	Connection Refused	/api/notifications	Android App	Riyadh (Central)	16	\N	2026-04-11 05:00:00+00
d0da5b7b-178e-4090-be08-675afded2390	2026-04-04 17:39:34.596+00	Validation Error	Null Reference Exception - Medications	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-11 05:00:00+00
01dd9c81-24b6-490c-9358-6ef47bc96573	2026-04-04 18:25:03.306+00	Network Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Jeddah (Western)	6	\N	2026-04-11 05:00:00+00
942914ff-fd7a-4ee8-b8b7-388437194628	2026-04-04 19:10:17.847+00	App Error	400 Bad Request	/api/auth/login	iOS App	Riyadh (Central)	12	\N	2026-04-11 05:00:00+00
c46b30b3-2d22-4dcb-aa0d-44116c4a8644	2026-04-04 19:33:12.869+00	Validation Error	Null Reference Exception - Medications	/api/patients	iOS App	Riyadh (Central)	5	\N	2026-04-11 05:00:00+00
2a100d6f-4c54-4523-9e0b-d47e3bdc0ff9	2026-04-04 19:54:40.232+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-11 05:00:00+00
d927bc03-cac4-4464-b0f0-412e9eb7a7fb	2026-04-04 20:05:36.973+00	App Error	503 Service Unavailable	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-11 05:00:00+00
1fc3ef01-2e35-4563-b652-02270565f00d	2026-04-04 21:13:13.46+00	Network Error	Request Timeout	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-11 05:00:00+00
57395854-a2e5-43f9-b336-4be3bf57bf59	2026-04-04 21:25:11.743+00	App Error	Request Timeout	/api/appointments	Android App	Madinah (Western / North-West)	18	\N	2026-04-11 05:00:00+00
9ad34b3b-b9aa-44e4-9f25-5f0657f90994	2026-04-04 21:51:29.034+00	Timeout	Invalid Token - /api/auth/refresh	/api/medications	Android App	Jeddah (Western)	8	\N	2026-04-11 05:00:00+00
bb52e344-1d1d-404a-8081-fffceaaa4f1c	2026-04-04 22:03:46.074+00	Timeout	Connection Refused	/api/appointments	iOS App	Madinah (Western / North-West)	11	\N	2026-04-11 05:00:00+00
6cfcd909-a670-4e05-834f-7b9f10e3884e	2026-04-04 22:06:55.458+00	Validation Error	Network Error	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-11 05:00:00+00
c9729a06-d3ac-4b7e-b3f3-f97b2b5e1549	2026-04-04 22:13:57.806+00	Auth Error	400 Bad Request	/api/auth/refresh	iOS App	Riyadh (Central)	11	\N	2026-04-11 05:00:00+00
a308b6ce-cb2d-488c-bacf-8a37def2e258	2026-04-04 22:24:56.358+00	App Error	Invalid Response Format	/api/notifications	Android App	Riyadh (Central)	17	\N	2026-04-11 05:00:00+00
5220ef8b-79bc-4fad-b977-54a74a3fad35	2026-04-04 22:40:16.906+00	Network Error	400 Bad Request	/api/prescriptions	Android App	Riyadh (Central)	2	\N	2026-04-11 05:00:00+00
9090fc41-140b-430a-af3b-74253b5d43f1	2026-04-04 23:02:47.143+00	Network Error	503 Service Unavailable	/api/medications	Android App	Madinah (Western / North-West)	5	\N	2026-04-11 05:00:00+00
c1bc789c-a967-44c2-a68f-7b3dde165206	2026-04-04 23:19:22.32+00	API Failure	Request Timeout	/api/auth/login	Android App	Jeddah (Western)	15	\N	2026-04-11 05:00:00+00
23d58c0e-00c9-401b-a8e7-e64a935b9277	2026-04-04 23:19:45.372+00	API Failure	Invalid Response Format	/api/prescriptions	Android App	Jeddah (Western)	15	\N	2026-04-11 05:00:00+00
571711de-6ca9-462e-b538-04abf2794fe3	2026-04-04 23:31:52.611+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Jeddah (Western)	4	\N	2026-04-11 05:00:00+00
ac1747f3-31c3-42f6-8aab-379314d1e41e	2026-04-04 23:42:27.926+00	Timeout	Request Timeout	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-11 05:00:00+00
31370e01-4e8c-4679-8cd1-8fb4a316f95b	2026-04-04 23:47:42.584+00	API Failure	400 Bad Request	/api/prescriptions	Android App	Madinah (Western / North-West)	3	\N	2026-04-11 05:00:00+00
f95686ca-c6de-495b-9be3-e88c0541b64b	2026-04-05 00:00:09.427+00	API Failure	Invalid Response Format	/api/appointments	Android App	Madinah (Western / North-West)	11	\N	2026-04-11 05:00:00+00
80ba4424-acc9-4fa9-96f7-0efbd500918c	2026-04-05 00:13:10.348+00	Timeout	Network Error	/api/lab-results	iOS App	Madinah (Western / North-West)	5	\N	2026-04-11 05:00:00+00
e04f774d-7f32-4e99-a40d-5db6e5f0d6e3	2026-04-05 00:17:32.133+00	Network Error	Network Error	/api/notifications	Android App	Riyadh (Central)	15	\N	2026-04-11 05:00:00+00
6c8c3bb3-d874-4ab9-bc0f-1fa69010befc	2026-04-05 00:22:41.403+00	Auth Error	Network Error	/api/notifications	iOS App	Riyadh (Central)	16	\N	2026-04-11 05:00:00+00
25b374bb-a1d5-4fa0-a5b4-1e8528e11ecf	2026-04-05 00:45:28.191+00	API Failure	500 Internal Server Error	/api/auth/refresh	Android App	Jeddah (Western)	12	\N	2026-04-11 05:00:00+00
a46e1a26-e0e1-46f3-a444-d0f6a42d6124	2026-04-05 01:40:54.857+00	Auth Error	Connection Refused	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-11 05:00:00+00
9a458980-beb7-4374-a5ca-b83c8a245ee6	2026-04-05 02:05:26.246+00	Validation Error	Invalid Response Format	/api/lab-results	Android App	Madinah (Western / North-West)	10	\N	2026-04-11 05:00:00+00
4b4aa73d-3583-48c4-b977-efc71e76dbb2	2026-04-05 02:49:13.824+00	API Failure	Null Reference Exception - Medications	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-11 05:00:00+00
3518cc9e-47aa-4cd4-a6e5-069cf419d546	2026-04-05 03:38:10.047+00	App Error	Connection Refused	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-11 05:00:00+00
50850f9b-a22b-4e43-96ee-3f67775be13d	2026-04-05 03:42:50.8+00	Network Error	Network Error	/api/appointments	iOS App	Madinah (Western / North-West)	17	\N	2026-04-11 05:00:00+00
cea72eb8-252a-4719-b8ac-ba7bb79c8f1d	2026-04-05 05:05:19.924+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-11 05:00:00+00
7746e49f-48c9-47fc-9347-0ec1e2a17b61	2026-04-05 05:41:48.622+00	Auth Error	Connection Refused	/api/prescriptions	Android App	Madinah (Western / North-West)	15	\N	2026-04-11 05:00:00+00
822f1aea-1e81-4275-a766-d45d0a5fc358	2026-04-05 05:49:43.894+00	Auth Error	Connection Refused	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-11 05:00:00+00
16f44a4a-b675-4ee5-92e1-3331703113e9	2026-04-05 06:03:01.787+00	Network Error	500 Internal Server Error	/api/patients	iOS App	Riyadh (Central)	3	\N	2026-04-11 05:00:00+00
27ff9fcc-4859-485b-8082-b91fe9bcda3a	2026-04-05 07:37:32.168+00	API Failure	Request Timeout	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-11 05:00:00+00
b10a5f92-1916-40bc-b59c-eae03d07c145	2026-04-05 07:49:41.759+00	Validation Error	Request Timeout	/api/auth/refresh	Android App	Madinah (Western / North-West)	15	\N	2026-04-11 05:00:00+00
2fbb59f6-9f03-47de-8a1d-97bd7581fd63	2026-04-05 08:06:19.753+00	Validation Error	Null Reference Exception - Medications	/api/prescriptions	Android App	Madinah (Western / North-West)	19	\N	2026-04-11 05:00:00+00
db709bfc-002a-4ffe-a875-b075171ab9c1	2026-04-05 08:07:51.749+00	Timeout	Null Reference Exception - Medications	/api/patients	Android App	Riyadh (Central)	6	\N	2026-04-11 05:00:00+00
ec9ef24e-8436-45ce-bec6-bdb213a007b7	2026-04-05 08:33:44.493+00	Validation Error	400 Bad Request	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-11 05:00:00+00
9169bf32-6630-4c2a-aebf-76c917ca7e37	2026-04-05 08:43:42.736+00	Timeout	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Jeddah (Western)	9	\N	2026-04-11 05:00:00+00
8caf45fd-01e1-4fd9-9725-c7932c3ba5ce	2026-04-05 08:54:08.052+00	App Error	Request Timeout	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-11 05:00:00+00
7f04897b-ddf9-46ee-9d62-a92b357e8f02	2026-04-05 09:28:10.614+00	Validation Error	Network Error	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-11 05:00:00+00
7efcb60d-3bc0-45de-82f6-966a3b266508	2026-04-05 09:33:05.756+00	Timeout	Connection Refused	/api/lab-results	iOS App	Riyadh (Central)	7	\N	2026-04-11 05:00:00+00
25141a43-9d4c-45f8-9d9a-575a51d60d50	2026-04-05 09:40:38.301+00	Timeout	500 Internal Server Error	/api/appointments	Android App	Riyadh (Central)	8	\N	2026-04-11 05:00:00+00
05cd2644-30f8-4031-a378-5f4b73087893	2026-04-05 09:42:15.514+00	Timeout	503 Service Unavailable	/api/prescriptions	Android App	Jeddah (Western)	19	\N	2026-04-11 05:00:00+00
d91d768b-d909-400b-8e42-2447e5207e99	2026-04-05 09:45:49.048+00	Timeout	500 Internal Server Error	/api/prescriptions	Android App	Jeddah (Western)	5	\N	2026-04-11 05:00:00+00
311a4cc0-2135-4eb9-9289-65c052e10745	2026-04-05 09:59:08.824+00	Network Error	Invalid Token - /api/auth/refresh	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-11 05:00:00+00
aef3d309-5080-43b1-9309-a6e24f205a7f	2026-04-05 10:11:07.576+00	Network Error	Network Error	/api/appointments	Android App	Riyadh (Central)	14	\N	2026-04-11 05:00:00+00
e91d5335-9d03-41d7-8464-f558815a9c8c	2026-04-05 10:20:02.597+00	API Failure	Network Error	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-11 05:00:00+00
cb362ab8-60fd-4700-aa45-debc55dbd10e	2026-04-05 10:42:56.411+00	App Error	Null Reference Exception - Medications	/api/lab-results	Android App	Madinah (Western / North-West)	20	\N	2026-04-11 05:00:00+00
a3d80045-2291-4762-b976-c9af389dd9d1	2026-04-05 10:58:56.747+00	API Failure	Network Error	/api/prescriptions	iOS App	Jeddah (Western)	14	\N	2026-04-11 05:00:00+00
0fa6a5a3-e490-46a5-b99c-85c8d550f0ec	2026-04-05 11:40:04.356+00	API Failure	Request Timeout	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-11 05:00:00+00
223893d5-ed6b-4bb2-a9cd-f3142fb39201	2026-04-05 11:49:28.631+00	API Failure	500 Internal Server Error	/api/auth/refresh	iOS App	Riyadh (Central)	5	\N	2026-04-11 05:00:00+00
f0dd3c11-9a15-4997-91c2-9cb7c901dd4a	2026-04-05 11:53:55.3+00	App Error	500 Internal Server Error	/api/lab-results	iOS App	Jeddah (Western)	2	\N	2026-04-11 05:00:00+00
cebf8eb3-dc25-400d-870f-1d0ed4b7a339	2026-04-05 13:03:34.603+00	Network Error	Null Reference Exception - Medications	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-11 05:00:00+00
5b170506-36cb-4934-a33e-ddc47946d889	2026-04-05 13:18:57.662+00	Network Error	Request Timeout	/api/patients	iOS App	Madinah (Western / North-West)	3	\N	2026-04-11 05:00:00+00
f4cdec45-67c1-4ac1-abdc-8a6bf9c5e69b	2026-04-05 14:08:55.774+00	Timeout	Null Reference Exception - Medications	/api/prescriptions	Android App	Riyadh (Central)	4	\N	2026-04-11 05:00:00+00
30161056-1b89-47eb-9622-da5b97309e37	2026-04-05 14:09:02.388+00	Network Error	Null Reference Exception - Medications	/api/lab-results	Android App	Riyadh (Central)	11	\N	2026-04-11 05:00:00+00
ffd4d2e9-a53f-451f-bbf6-f97ec0237f57	2026-04-05 14:13:08.674+00	Validation Error	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Jeddah (Western)	11	\N	2026-04-11 05:00:00+00
0f3a6410-eaee-4efa-94b2-4357f9009f53	2026-04-05 14:31:35.789+00	API Failure	Network Error	/api/notifications	iOS App	Riyadh (Central)	20	\N	2026-04-11 05:00:00+00
c51764e1-a9ff-481f-b137-19c5e2027e68	2026-04-05 14:32:34.549+00	API Failure	Invalid Response Format	/api/auth/refresh	iOS App	Jeddah (Western)	6	\N	2026-04-11 05:00:00+00
e2bb391b-7372-4f6d-9e71-fa4c2bbae420	2026-04-05 14:36:45.394+00	API Failure	503 Service Unavailable	/api/notifications	iOS App	Madinah (Western / North-West)	17	\N	2026-04-11 05:00:00+00
f5a5cc24-111c-4153-b213-c979e74dcb3f	2026-04-05 15:00:27.227+00	Validation Error	Invalid Response Format	/api/appointments	iOS App	Madinah (Western / North-West)	16	\N	2026-04-11 05:00:00+00
0cbe8746-d599-49ad-9959-ee8166dc8445	2026-04-05 16:46:57.484+00	Timeout	Null Reference Exception - Medications	/api/medications	iOS App	Riyadh (Central)	7	\N	2026-04-11 05:00:00+00
50abf838-f0b1-4aeb-8bd0-0b634892e3fe	2026-04-05 17:04:03.161+00	Timeout	Invalid Response Format	/api/auth/login	Android App	Madinah (Western / North-West)	2	\N	2026-04-11 05:00:00+00
bcf6d0d3-9fc5-4500-951f-b59042a66077	2026-04-05 17:54:59.702+00	Auth Error	400 Bad Request	/api/prescriptions	Android App	Jeddah (Western)	14	\N	2026-04-11 05:00:00+00
e5fccb46-820a-44aa-8e69-ae3bf4fac515	2026-04-05 18:03:14.579+00	Timeout	500 Internal Server Error	/api/appointments	Android App	Riyadh (Central)	20	\N	2026-04-11 05:00:00+00
52100071-6121-43ef-bd8a-921cba35dd32	2026-04-05 18:03:53.177+00	API Failure	500 Internal Server Error	/api/patients	iOS App	Madinah (Western / North-West)	13	\N	2026-04-11 05:00:00+00
e24d1904-c29d-43de-a285-f5d74f593f89	2026-04-05 18:21:18.775+00	Network Error	Connection Refused	/api/medications	Android App	Madinah (Western / North-West)	12	\N	2026-04-11 05:00:00+00
709d8126-5a06-48d5-8a5b-de7e35eeffde	2026-04-05 18:43:30.216+00	API Failure	Null Reference Exception - Medications	/api/auth/refresh	Android App	Jeddah (Western)	3	\N	2026-04-11 05:00:00+00
0ecf22b3-7e57-4508-a219-87d936a566c1	2026-04-05 18:48:00.908+00	Auth Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-11 05:00:00+00
7a674a5f-a1ab-4e20-ac32-1f13cc0a56ab	2026-04-05 19:21:56.463+00	Validation Error	Network Error	/api/prescriptions	iOS App	Madinah (Western / North-West)	4	\N	2026-04-11 05:00:00+00
46ea8ced-525d-44c5-a4ca-8e09d9301de1	2026-04-05 19:46:22.514+00	Validation Error	500 Internal Server Error	/api/patients	Android App	Madinah (Western / North-West)	16	\N	2026-04-11 05:00:00+00
2932b05f-8ac5-47a8-b51e-11d1299c32b6	2026-04-05 20:34:26.704+00	Validation Error	Request Timeout	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	13	\N	2026-04-11 05:00:00+00
226212d2-452e-4b27-83c4-fd58b1b89f41	2026-04-05 21:00:50.086+00	API Failure	503 Service Unavailable	/api/auth/login	Android App	Madinah (Western / North-West)	2	\N	2026-04-11 05:00:00+00
f17bc9c2-917e-4a66-b008-1e0e7389cdb3	2026-04-05 21:27:06.716+00	Validation Error	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Madinah (Western / North-West)	7	\N	2026-04-11 05:00:00+00
3c399ca4-35fc-48cc-ad88-472eb466ecb3	2026-04-05 21:50:21.008+00	Auth Error	400 Bad Request	/api/prescriptions	iOS App	Riyadh (Central)	16	\N	2026-04-11 05:00:00+00
9af37da9-9c82-4fc7-b4d7-f680c352e781	2026-04-05 22:50:48.65+00	Auth Error	400 Bad Request	/api/lab-results	Android App	Riyadh (Central)	20	\N	2026-04-11 05:00:00+00
89627c94-7e59-415b-a02e-5d1c83c0339a	2026-04-05 22:55:02.223+00	Validation Error	400 Bad Request	/api/lab-results	Android App	Jeddah (Western)	5	\N	2026-04-11 05:00:00+00
4fc08ab7-7b78-45e0-9840-61b9dd9eb60a	2026-04-05 22:55:43.303+00	Auth Error	Request Timeout	/api/appointments	iOS App	Jeddah (Western)	7	\N	2026-04-11 05:00:00+00
84a1324c-e699-4f09-ab81-0ce5777169d9	2026-04-05 23:01:59.992+00	Timeout	Invalid Response Format	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-11 05:00:00+00
3e437ea8-6b1d-47f9-9888-46d8a003476f	2026-04-05 23:15:28.206+00	Auth Error	503 Service Unavailable	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-11 05:00:00+00
8829858e-beeb-4795-9bbe-a5bb939da847	2026-04-05 23:16:32.49+00	Network Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Jeddah (Western)	5	\N	2026-04-11 05:00:00+00
f77b62b3-96ad-4fd3-b867-19e5728315b9	2026-04-05 23:24:23.966+00	App Error	500 Internal Server Error	/api/medications	Android App	Madinah (Western / North-West)	10	\N	2026-04-11 05:00:00+00
066268a6-0701-4772-9bb6-2c8d385dba10	2026-04-05 23:32:24.973+00	Timeout	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-11 05:00:00+00
4e2892d7-244f-4e7f-b1e3-1cec654348e9	2026-04-05 23:44:14.846+00	Validation Error	500 Internal Server Error	/api/patients	Android App	Riyadh (Central)	2	\N	2026-04-11 05:00:00+00
fd105879-7f90-4798-b0e4-a4ec39b9780e	2026-04-05 23:51:08.852+00	Validation Error	Connection Refused	/api/notifications	Android App	Jeddah (Western)	10	\N	2026-04-11 05:00:00+00
6534c997-ea27-4079-8909-016d70067dde	2026-04-06 01:19:47.59+00	Network Error	Invalid Response Format	/api/auth/login	iOS App	Riyadh (Central)	19	\N	2026-04-11 05:00:00+00
8d6746f3-94c6-4c77-a455-e91b0c4f6239	2026-04-06 01:24:37.642+00	Validation Error	Invalid Response Format	/api/lab-results	iOS App	Madinah (Western / North-West)	4	\N	2026-04-11 05:00:00+00
7e6a4098-02a5-4cb0-ad20-2244a374d619	2026-04-06 01:46:42.767+00	App Error	Network Error	/api/prescriptions	iOS App	Jeddah (Western)	5	\N	2026-04-11 05:00:00+00
15ae2465-774e-43f5-aa86-b27d31d2e057	2026-04-06 02:30:00.534+00	Validation Error	Network Error	/api/notifications	Android App	Riyadh (Central)	2	\N	2026-04-11 05:00:00+00
c88942e4-b947-4771-8b39-98c31a360e25	2026-04-06 03:11:59.433+00	Network Error	400 Bad Request	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-11 05:00:00+00
661c7fdc-a917-4ac4-bc3b-fe62eff26461	2026-04-06 03:20:08.462+00	API Failure	Connection Refused	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-11 05:00:00+00
7c85cf00-c9d7-4c84-90b4-fee1e62f44c5	2026-04-06 04:13:25.384+00	App Error	500 Internal Server Error	/api/lab-results	iOS App	Madinah (Western / North-West)	16	\N	2026-04-11 05:00:00+00
748cd871-e1e9-4710-930c-0e381e7b3ffe	2026-04-06 04:15:11.002+00	API Failure	Network Error	/api/prescriptions	iOS App	Jeddah (Western)	13	\N	2026-04-11 05:00:00+00
6442f6ec-3849-4f09-bf69-a44fd6cdcf67	2026-04-06 04:32:13.676+00	Network Error	Network Error	/api/lab-results	iOS App	Riyadh (Central)	20	\N	2026-04-11 05:00:00+00
ad0b0fb8-14dd-4eb1-89b9-8fc8a1dd6ca1	2026-04-06 05:03:33.572+00	Validation Error	500 Internal Server Error	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-11 05:00:00+00
eb459bb5-ae45-4678-99d5-ba35bd6d7fd8	2026-04-06 05:15:04.394+00	App Error	Null Reference Exception - Medications	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-11 05:00:00+00
fd7ccf59-a04e-472e-8535-8decb6d0bf90	2026-04-06 05:26:07.877+00	Timeout	Request Timeout	/api/prescriptions	iOS App	Riyadh (Central)	8	\N	2026-04-11 05:00:00+00
0a191315-14a6-4b29-91c9-b463a597bd85	2026-04-06 05:30:48.384+00	API Failure	Network Error	/api/auth/refresh	Android App	Riyadh (Central)	9	\N	2026-04-11 05:00:00+00
fe09efc6-d7c2-46a8-b677-aa4aed6bdf4e	2026-04-06 05:42:27.025+00	Auth Error	Invalid Response Format	/api/patients	Android App	Jeddah (Western)	11	\N	2026-04-11 05:00:00+00
97994fc3-1c1d-41ff-b696-8262790920de	2026-04-06 06:07:02.944+00	Auth Error	500 Internal Server Error	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-11 05:00:00+00
1d30083c-dbda-43fa-b56f-2dae0f2208ed	2026-04-06 06:23:55.779+00	Network Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Jeddah (Western)	2	\N	2026-04-11 05:00:00+00
975ad2fb-e6c6-47a2-bf8e-c65909ebd423	2026-04-06 06:39:09.036+00	Auth Error	Connection Refused	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-11 05:00:00+00
2cdf831f-884b-464a-a380-0181e42b7219	2026-04-06 07:10:22.386+00	Timeout	Connection Refused	/api/appointments	iOS App	Jeddah (Western)	17	\N	2026-04-11 05:00:00+00
116b3c48-add2-4f79-ad9c-e962a4d8e3eb	2026-04-06 07:19:26.185+00	Auth Error	400 Bad Request	/api/appointments	iOS App	Madinah (Western / North-West)	7	\N	2026-04-11 05:00:00+00
fb33fef3-2fe9-42e8-b740-857626896844	2026-04-06 08:28:10.416+00	App Error	500 Internal Server Error	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-11 05:00:00+00
f7838ba4-2361-4d27-971c-52b5c158c9cb	2026-04-06 08:47:55.679+00	Validation Error	400 Bad Request	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-11 05:00:00+00
fca96eff-e866-476c-b663-cb845e0e37f8	2026-04-06 09:13:57.269+00	Validation Error	400 Bad Request	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-11 05:00:00+00
ea9c0e20-9929-4a0a-81eb-04bdd35c5d8f	2026-04-06 09:17:06.317+00	Validation Error	Invalid Response Format	/api/prescriptions	iOS App	Jeddah (Western)	8	\N	2026-04-11 05:00:00+00
f76d68c6-1b3b-4694-a302-3e46b0856d7d	2026-04-06 09:32:14.957+00	App Error	500 Internal Server Error	/api/patients	iOS App	Jeddah (Western)	2	\N	2026-04-11 05:00:00+00
b464ea9c-4837-49ae-9d06-cae85e3bf5b2	2026-04-06 10:34:12.337+00	Validation Error	500 Internal Server Error	/api/auth/refresh	iOS App	Madinah (Western / North-West)	20	\N	2026-04-11 05:00:00+00
a8911eef-20fa-421e-9bc4-b45f884ef98a	2026-04-06 11:16:25.382+00	Network Error	Request Timeout	/api/auth/refresh	iOS App	Jeddah (Western)	7	\N	2026-04-11 05:00:00+00
61645695-6005-4216-a991-2e3f6ece5177	2026-04-06 11:36:54.406+00	Network Error	503 Service Unavailable	/api/prescriptions	iOS App	Riyadh (Central)	11	\N	2026-04-11 05:00:00+00
45b4a3b6-f762-4d95-ae8c-5e4df477ff77	2026-04-06 12:11:22.609+00	Validation Error	500 Internal Server Error	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-11 05:00:00+00
2852c54f-1217-4b00-955e-5ea8699e8d9b	2026-04-06 12:14:54.177+00	App Error	503 Service Unavailable	/api/lab-results	Android App	Jeddah (Western)	1	\N	2026-04-11 05:00:00+00
8c2ddb95-1718-4289-a901-f62f0728de04	2026-04-06 12:25:11.467+00	Auth Error	Invalid Token - /api/auth/refresh	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-11 05:00:00+00
44ea9cfe-424f-42d9-8fc0-b624d4a9aee6	2026-04-06 12:25:49.081+00	API Failure	Invalid Token - /api/auth/refresh	/api/auth/refresh	iOS App	Madinah (Western / North-West)	14	\N	2026-04-11 05:00:00+00
f951f12a-bf4a-4c74-a68a-3a1060135745	2026-04-06 12:37:15.468+00	Validation Error	500 Internal Server Error	/api/auth/refresh	Android App	Jeddah (Western)	19	\N	2026-04-11 05:00:00+00
e767bb57-1209-4faf-9fcb-32c388129a20	2026-04-06 12:58:52.641+00	Auth Error	503 Service Unavailable	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-11 05:00:00+00
b8b4b160-ef69-457c-bee6-35c82c76af05	2026-04-06 13:20:54.002+00	Validation Error	400 Bad Request	/api/notifications	iOS App	Madinah (Western / North-West)	16	\N	2026-04-11 05:00:00+00
fe6ef46a-ec8f-4f4b-93e7-a47dfd6ff489	2026-04-06 13:25:24.078+00	Auth Error	Network Error	/api/patients	Android App	Riyadh (Central)	2	\N	2026-04-11 05:00:00+00
cbf46cd5-bcab-4962-9235-91fa3ce0abdb	2026-04-06 13:31:38.73+00	App Error	400 Bad Request	/api/auth/refresh	iOS App	Madinah (Western / North-West)	8	\N	2026-04-11 05:00:00+00
8576534b-db72-4bd8-a637-eed7a4a6c185	2026-04-06 13:49:08.283+00	App Error	Request Timeout	/api/appointments	iOS App	Jeddah (Western)	17	\N	2026-04-11 05:00:00+00
6b4dda40-3043-48a4-a901-ef9469c5fce5	2026-04-06 14:24:37.349+00	Auth Error	Network Error	/api/notifications	Android App	Riyadh (Central)	14	\N	2026-04-11 05:00:00+00
aaca5fa3-2168-446c-9876-022974c7a4dc	2026-04-06 14:25:35.71+00	Auth Error	500 Internal Server Error	/api/appointments	iOS App	Jeddah (Western)	18	\N	2026-04-11 05:00:00+00
ed5da46f-1036-459b-a1e0-d6c28843524f	2026-04-06 14:29:22.432+00	Validation Error	Connection Refused	/api/lab-results	iOS App	Riyadh (Central)	8	\N	2026-04-11 05:00:00+00
28fff694-a0b3-4c10-b771-4158005362f2	2026-04-06 14:34:34.253+00	App Error	400 Bad Request	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-11 05:00:00+00
f5e34de0-6d7f-470c-bf4e-25cf0bdf7292	2026-04-06 14:46:52.513+00	Validation Error	Network Error	/api/medications	iOS App	Jeddah (Western)	16	\N	2026-04-11 05:00:00+00
255ed151-916b-4e10-b94f-4caa2bde5cc9	2026-04-06 14:46:59.92+00	Auth Error	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Madinah (Western / North-West)	20	\N	2026-04-11 05:00:00+00
1950fe3e-e4bd-4f42-b595-188e3e010ce1	2026-04-06 15:19:19.315+00	API Failure	Connection Refused	/api/notifications	Android App	Jeddah (Western)	13	\N	2026-04-11 05:00:00+00
9f255940-ad49-47e1-a4b7-7d182b8c7b11	2026-04-06 15:26:50.135+00	Network Error	Request Timeout	/api/auth/login	Android App	Riyadh (Central)	5	\N	2026-04-11 05:00:00+00
b6259d8f-e030-442e-b34e-dc73e70646e2	2026-04-06 16:06:29.269+00	Auth Error	Null Reference Exception - Medications	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-11 05:00:00+00
3ed7662d-8cbe-41f9-bf7a-2a21e1373f3a	2026-04-06 16:20:51.41+00	App Error	Invalid Response Format	/api/lab-results	iOS App	Jeddah (Western)	7	\N	2026-04-11 05:00:00+00
759c8b12-1e5c-4303-8cd8-42a4bc408591	2026-04-06 16:22:18.533+00	Timeout	400 Bad Request	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-11 05:00:00+00
f54ed6d1-f5b5-4504-824c-ea7a69ac3cd5	2026-04-06 16:48:50.59+00	Timeout	Request Timeout	/api/medications	Android App	Madinah (Western / North-West)	14	\N	2026-04-11 05:00:00+00
2f9de8bc-3f53-4bae-ae85-1e008068a38d	2026-04-06 16:50:38.377+00	API Failure	Invalid Token - /api/auth/refresh	/api/patients	Android App	Jeddah (Western)	20	\N	2026-04-11 05:00:00+00
7cbc5bd8-f41d-4757-b641-34c3c656f80e	2026-04-06 17:28:24.006+00	App Error	503 Service Unavailable	/api/auth/login	Android App	Madinah (Western / North-West)	14	\N	2026-04-11 05:00:00+00
96564bb5-42c6-4612-8b16-c6a97370ce17	2026-04-06 17:28:51.203+00	Network Error	Network Error	/api/prescriptions	iOS App	Madinah (Western / North-West)	19	\N	2026-04-11 05:00:00+00
77694fb0-4026-476b-bbc0-6e5794818fea	2026-04-06 17:32:33.056+00	Validation Error	503 Service Unavailable	/api/prescriptions	Android App	Jeddah (Western)	1	\N	2026-04-11 05:00:00+00
5f9837c2-a9fb-4791-8f9c-18311ed89c59	2026-04-06 17:43:05.71+00	Auth Error	Invalid Response Format	/api/prescriptions	iOS App	Riyadh (Central)	12	\N	2026-04-11 05:00:00+00
58e15c63-6c7c-4e42-85e2-d12dbb0fc883	2026-04-06 17:47:48.655+00	Network Error	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Jeddah (Western)	5	\N	2026-04-11 05:00:00+00
f4d2c3b9-4b0d-4443-936c-5828ab0034e3	2026-04-06 18:54:24.555+00	Validation Error	500 Internal Server Error	/api/medications	Android App	Jeddah (Western)	16	\N	2026-04-11 05:00:00+00
d14335c3-34b4-400e-bb00-da3793dc122d	2026-04-06 19:10:56.46+00	Auth Error	Request Timeout	/api/auth/login	iOS App	Riyadh (Central)	9	\N	2026-04-11 05:00:00+00
3507ba5e-24fb-45f0-8585-1c37611a01a2	2026-04-06 19:40:41.5+00	Validation Error	500 Internal Server Error	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-11 05:00:00+00
bd96e74e-056b-428e-8fa2-d372b2641123	2026-04-06 20:04:35.964+00	Auth Error	500 Internal Server Error	/api/auth/login	Android App	Riyadh (Central)	5	\N	2026-04-11 05:00:00+00
832db5d2-c16f-42fa-b22b-9189216b5327	2026-04-06 20:07:51.987+00	App Error	400 Bad Request	/api/lab-results	Android App	Riyadh (Central)	20	\N	2026-04-11 05:00:00+00
059dd5f1-dca1-4a67-8d12-22610bad18c1	2026-04-06 20:08:24.446+00	API Failure	503 Service Unavailable	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-11 05:00:00+00
d787ed0a-2d8f-4d46-9d63-52c9a6bbd87e	2026-04-06 20:20:12.03+00	Auth Error	Request Timeout	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-11 05:00:00+00
7c7177b5-ff13-4c08-aced-67929174c2f9	2026-04-06 20:25:31.558+00	Validation Error	Invalid Response Format	/api/patients	iOS App	Riyadh (Central)	10	\N	2026-04-11 05:00:00+00
eaf65d79-6f2a-440a-b9da-c9b39c9d94f2	2026-04-06 20:31:43.743+00	Auth Error	503 Service Unavailable	/api/appointments	Android App	Jeddah (Western)	15	\N	2026-04-11 05:00:00+00
15aacf3a-f0bf-42e5-b87c-bdb0fc728e21	2026-04-06 20:36:35.925+00	Network Error	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Riyadh (Central)	7	\N	2026-04-11 05:00:00+00
a958d2e2-f068-41e2-ba49-97ee8e02a472	2026-04-06 20:54:15.264+00	Validation Error	Request Timeout	/api/auth/refresh	Android App	Riyadh (Central)	3	\N	2026-04-11 05:00:00+00
becd5ada-a0fd-404a-8679-86814b4614c8	2026-04-06 21:10:17.668+00	API Failure	Invalid Response Format	/api/appointments	iOS App	Madinah (Western / North-West)	18	\N	2026-04-11 05:00:00+00
87fca353-3ab0-439b-af1a-f8cce2333da7	2026-04-06 21:15:17.607+00	App Error	Connection Refused	/api/lab-results	Android App	Riyadh (Central)	6	\N	2026-04-11 05:00:00+00
2e0820e3-3a9a-45a9-91d6-491442d533dc	2026-04-06 21:22:35.172+00	Timeout	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Madinah (Western / North-West)	17	\N	2026-04-11 05:00:00+00
8b0af10e-485f-4a81-a8e1-b1f391226edf	2026-04-06 22:24:32.475+00	Network Error	Network Error	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-11 05:00:00+00
9c08da4c-8ff0-4d20-bc43-2da9f33777ac	2026-04-06 22:52:47.712+00	Timeout	503 Service Unavailable	/api/notifications	iOS App	Jeddah (Western)	3	\N	2026-04-11 05:00:00+00
87979e22-46fa-4d04-832d-0220398ab25b	2026-04-06 23:16:40.504+00	App Error	503 Service Unavailable	/api/auth/refresh	iOS App	Jeddah (Western)	12	\N	2026-04-11 05:00:00+00
db8146dc-23b3-43d3-b640-de133fb72fe1	2026-04-06 23:25:04.029+00	App Error	Connection Refused	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-11 05:00:00+00
654eee81-3142-4cb7-b136-d7f57ef6a14b	2026-04-07 00:48:59.305+00	App Error	400 Bad Request	/api/patients	iOS App	Madinah (Western / North-West)	20	\N	2026-04-11 05:00:00+00
3987a6a9-3f74-4d34-96d5-c90c9d07eb72	2026-04-07 00:50:01.642+00	Validation Error	Null Reference Exception - Medications	/api/medications	Android App	Jeddah (Western)	10	\N	2026-04-11 05:00:00+00
f179b456-dfd9-42d3-a3ca-dcf33d79a119	2026-04-07 00:53:28.163+00	App Error	400 Bad Request	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-11 05:00:00+00
6985691d-2e23-4226-9fb0-ac06fcd82b5c	2026-04-07 00:55:54.387+00	Network Error	Invalid Response Format	/api/prescriptions	iOS App	Jeddah (Western)	18	\N	2026-04-11 05:00:00+00
8a281ce1-7852-442f-b512-7554de4865e4	2026-04-07 01:00:23.646+00	API Failure	Null Reference Exception - Medications	/api/patients	iOS App	Jeddah (Western)	3	\N	2026-04-11 05:00:00+00
34aef8e1-3991-4bb4-a6fd-a1975d6e2ecc	2026-04-07 01:28:43.323+00	App Error	Network Error	/api/notifications	iOS App	Jeddah (Western)	14	\N	2026-04-11 05:00:00+00
490001a9-58bb-44c6-a8b3-a473db95de05	2026-04-07 01:31:00.717+00	Validation Error	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Jeddah (Western)	13	\N	2026-04-11 05:00:00+00
c444923e-60ef-46c9-aa60-bb75200d5abd	2026-04-07 01:40:29.099+00	Timeout	503 Service Unavailable	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	1	\N	2026-04-11 05:00:00+00
c9d47bb8-cb4c-4eda-b8bb-0921d92b2a42	2026-04-07 01:42:05.713+00	Auth Error	Invalid Response Format	/api/lab-results	iOS App	Madinah (Western / North-West)	11	\N	2026-04-11 05:00:00+00
812a0ba9-aa75-4e88-a7b7-2e932de8b3b9	2026-04-07 02:01:47.992+00	App Error	Request Timeout	/api/appointments	Android App	Madinah (Western / North-West)	20	\N	2026-04-11 05:00:00+00
1b6156fc-a48b-4f31-a7bf-7109ecf59d40	2026-04-07 02:03:04.692+00	Network Error	Null Reference Exception - Medications	/api/notifications	iOS App	Jeddah (Western)	8	\N	2026-04-11 05:00:00+00
6b38dfbb-5bf5-4ac3-b2c7-4a4461ecd4d6	2026-04-07 02:19:07.718+00	API Failure	503 Service Unavailable	/api/auth/refresh	Android App	Riyadh (Central)	2	\N	2026-04-11 05:00:00+00
bd698327-1f48-4098-96f7-2619fcbe17ed	2026-04-07 02:37:13.815+00	Auth Error	Invalid Response Format	/api/notifications	iOS App	Riyadh (Central)	19	\N	2026-04-11 05:00:00+00
7bcd48cb-dc86-4921-98a7-1a530647d128	2026-04-07 02:54:17.229+00	Network Error	Network Error	/api/appointments	iOS App	Jeddah (Western)	15	\N	2026-04-11 05:00:00+00
bbe87563-aacd-4acc-b456-585dc57a0966	2026-04-07 02:59:51.569+00	Timeout	Network Error	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-11 05:00:00+00
f8127bec-1977-4fce-8358-2826a5eb1ae4	2026-04-07 03:00:56.196+00	Auth Error	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Madinah (Western / North-West)	7	\N	2026-04-11 05:00:00+00
17287c37-f708-4fe4-950f-6798e5767db8	2026-04-07 03:06:13.893+00	App Error	Connection Refused	/api/notifications	iOS App	Jeddah (Western)	18	\N	2026-04-11 05:00:00+00
2d2d3cd7-e2bc-4ac8-8f0f-95c0701eb8eb	2026-04-07 03:30:54.071+00	Network Error	Connection Refused	/api/prescriptions	iOS App	Jeddah (Western)	19	\N	2026-04-11 05:00:00+00
db77a388-91f3-45c5-becf-3ed426069538	2026-04-07 03:39:16.696+00	Timeout	400 Bad Request	/api/auth/login	Android App	Madinah (Western / North-West)	8	\N	2026-04-11 05:00:00+00
13a41b4a-5b39-466e-bf02-d4f4e65f8ec4	2026-04-07 03:42:01.951+00	Auth Error	Connection Refused	/api/lab-results	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-11 05:00:00+00
55e8f139-2c17-4806-a23c-3d796a18bb25	2026-04-07 03:45:03.943+00	Auth Error	400 Bad Request	/api/prescriptions	Android App	Jeddah (Western)	5	\N	2026-04-11 05:00:00+00
0e624593-1a4c-490d-9783-aac8176b8a6f	2026-04-07 04:18:52.039+00	Validation Error	Null Reference Exception - Medications	/api/auth/login	Android App	Madinah (Western / North-West)	13	\N	2026-04-11 05:00:00+00
e7a3b6ad-d82b-4ff2-b670-18c8bc17001a	2026-04-07 05:09:21.774+00	Auth Error	500 Internal Server Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-11 05:00:00+00
ab648dbb-1486-4a9a-9041-2a47e7b106c1	2026-04-07 05:14:09.421+00	Timeout	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-11 05:00:00+00
feba30fa-9c42-4fa3-887c-9ff32aa8e5ab	2026-04-07 05:26:05.971+00	Timeout	Connection Refused	/api/notifications	iOS App	Madinah (Western / North-West)	3	\N	2026-04-11 05:00:00+00
597aa3b9-ecd9-4dd9-ab89-72e0de1b4f16	2026-04-07 05:27:36.166+00	Auth Error	Request Timeout	/api/appointments	Android App	Jeddah (Western)	20	\N	2026-04-11 05:00:00+00
04a3b307-8f37-46f7-af14-790951e09d05	2026-04-07 05:52:35.689+00	App Error	Network Error	/api/auth/refresh	Android App	Madinah (Western / North-West)	17	\N	2026-04-11 05:00:00+00
9d1c841d-f143-46c5-82f5-6570ba392ee1	2026-04-07 06:26:32.117+00	Auth Error	Network Error	/api/notifications	iOS App	Jeddah (Western)	14	\N	2026-04-11 05:00:00+00
4e2cab49-2125-4f1c-ba2a-2328d63908c8	2026-04-07 06:33:37.712+00	API Failure	Request Timeout	/api/lab-results	iOS App	Madinah (Western / North-West)	15	\N	2026-04-11 05:00:00+00
46854ef8-b648-4cce-bc4f-087d42322c1d	2026-04-07 06:42:11.563+00	App Error	400 Bad Request	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-11 05:00:00+00
43e1f118-240f-4113-9b9f-8c4f9c975230	2026-04-07 06:58:26.116+00	App Error	503 Service Unavailable	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-11 05:00:00+00
9ecc83bd-1200-4fed-a9ae-8d2f940168ba	2026-04-07 07:02:01.067+00	Auth Error	500 Internal Server Error	/api/patients	Android App	Riyadh (Central)	20	\N	2026-04-11 05:00:00+00
2751e943-6ccd-472e-98c6-ddcd895d2bba	2026-04-07 07:22:24.483+00	API Failure	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Jeddah (Western)	17	\N	2026-04-11 05:00:00+00
24403cd7-a3da-4943-91f3-90b93992926a	2026-04-07 07:28:39.706+00	Network Error	Null Reference Exception - Medications	/api/prescriptions	Android App	Jeddah (Western)	10	\N	2026-04-11 05:00:00+00
b431a23f-2426-4b02-992a-b43a16772a08	2026-04-07 07:45:40.208+00	API Failure	Request Timeout	/api/notifications	iOS App	Madinah (Western / North-West)	16	\N	2026-04-11 05:00:00+00
ba309df3-b597-4f02-bb52-a8bc501c13c4	2026-04-07 08:03:40.959+00	Network Error	Null Reference Exception - Medications	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-11 05:00:00+00
7df41acd-1abb-4345-9bc8-ba96603487d5	2026-04-07 08:05:42.77+00	Auth Error	Null Reference Exception - Medications	/api/notifications	Android App	Madinah (Western / North-West)	10	\N	2026-04-11 05:00:00+00
6729a636-41d8-476e-a909-e132596500eb	2026-04-07 08:18:59.552+00	App Error	Invalid Response Format	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-11 05:00:00+00
316d1dfb-2c58-49c1-8c62-de0bc4c7d609	2026-04-07 08:20:10.59+00	App Error	500 Internal Server Error	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-11 05:00:00+00
4f5effe0-1907-4279-ba1b-117c65dcfbde	2026-04-07 08:23:18.607+00	API Failure	503 Service Unavailable	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-11 05:00:00+00
c89e61d4-57e5-40c5-95cd-0c2326a92e82	2026-04-07 08:24:18.737+00	API Failure	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-11 05:00:00+00
ac01f95f-7630-46e5-b319-80454fa0a4ea	2026-04-07 08:44:05.488+00	Timeout	503 Service Unavailable	/api/auth/login	iOS App	Madinah (Western / North-West)	15	\N	2026-04-11 05:00:00+00
b95c75f1-1ee0-4937-a6a1-6d307d30d2b9	2026-04-07 08:46:32.134+00	Auth Error	Network Error	/api/notifications	Android App	Jeddah (Western)	12	\N	2026-04-11 05:00:00+00
bc9be069-3a58-497a-a742-6af592173223	2026-04-07 09:02:28.542+00	API Failure	503 Service Unavailable	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-11 05:00:00+00
7f6983ae-9582-425a-b304-9a8a5f5984cb	2026-04-07 09:07:23.078+00	API Failure	500 Internal Server Error	/api/patients	Android App	Riyadh (Central)	13	\N	2026-04-11 05:00:00+00
7c1401ff-5b85-4ecf-97a2-c9741d50243a	2026-04-07 09:23:42.481+00	Validation Error	400 Bad Request	/api/patients	iOS App	Madinah (Western / North-West)	15	\N	2026-04-11 05:00:00+00
de629f8e-3ff5-425d-b1fe-20758e466134	2026-04-07 09:38:53.333+00	Network Error	500 Internal Server Error	/api/auth/refresh	Android App	Jeddah (Western)	4	\N	2026-04-11 05:00:00+00
f9bbf67e-da70-414e-9acb-6c53fec7a784	2026-04-07 10:22:17.059+00	App Error	Invalid Response Format	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-11 05:00:00+00
323200ee-3c2d-4c56-b3cc-fdb1f6edadf8	2026-04-07 10:22:54.932+00	Validation Error	Request Timeout	/api/patients	iOS App	Madinah (Western / North-West)	17	\N	2026-04-11 05:00:00+00
e5dd2a79-ad01-4e5a-8628-28aa038b1a11	2026-04-07 10:44:31.833+00	API Failure	Request Timeout	/api/notifications	iOS App	Jeddah (Western)	13	\N	2026-04-11 05:00:00+00
c13c7822-440e-40db-9a70-66ac5b220742	2026-04-07 11:03:39.121+00	Network Error	Request Timeout	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-11 05:00:00+00
25e032c2-ffea-4986-8c5f-2ace4c9a2b73	2026-04-07 11:07:52.949+00	Timeout	Request Timeout	/api/prescriptions	Android App	Jeddah (Western)	18	\N	2026-04-11 05:00:00+00
276b2069-2659-47f6-b0d1-84468e1b785e	2026-04-07 11:26:19.869+00	Network Error	500 Internal Server Error	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-11 05:00:00+00
c9767fa1-e8d8-4850-b264-0b6e717f9710	2026-04-07 11:33:14.533+00	App Error	500 Internal Server Error	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-11 05:00:00+00
ead79711-a6bb-4bbc-86cf-97f54d91c7f2	2026-04-07 11:34:26.245+00	API Failure	400 Bad Request	/api/patients	iOS App	Jeddah (Western)	16	\N	2026-04-11 05:00:00+00
b5b51e2e-3dc5-4bd1-8a6b-601e05bbdc19	2026-04-07 11:48:24.773+00	Validation Error	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-11 05:00:00+00
aba9f961-ed77-48d6-b0f5-9be354fc8ea2	2026-04-07 11:49:12.135+00	Auth Error	Invalid Response Format	/api/lab-results	iOS App	Madinah (Western / North-West)	15	\N	2026-04-11 05:00:00+00
819c3722-4d5c-41db-a22f-b191e2bf78f8	2026-04-07 12:19:50.231+00	App Error	Invalid Response Format	/api/prescriptions	Android App	Madinah (Western / North-West)	17	\N	2026-04-11 05:00:00+00
742a4dad-8d95-4cbc-be33-1938d95f7d96	2026-04-07 12:47:01.789+00	Auth Error	503 Service Unavailable	/api/prescriptions	iOS App	Jeddah (Western)	2	\N	2026-04-11 05:00:00+00
a5343542-f640-44b9-af89-abc6a524652a	2026-04-07 12:56:37.843+00	Validation Error	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Riyadh (Central)	13	\N	2026-04-11 05:00:00+00
09a0e062-0cd5-45e4-b688-01ab794d205a	2026-04-07 13:32:21.765+00	App Error	Connection Refused	/api/notifications	Android App	Madinah (Western / North-West)	3	\N	2026-04-11 05:00:00+00
8767513e-8cb8-43c0-b33e-fc69d23f6b01	2026-04-07 14:17:25.978+00	Timeout	400 Bad Request	/api/auth/refresh	iOS App	Riyadh (Central)	9	\N	2026-04-11 05:00:00+00
81fc4ec0-270f-4218-982a-cf49b05c9fb0	2026-04-07 14:57:04.834+00	Auth Error	Invalid Response Format	/api/prescriptions	iOS App	Madinah (Western / North-West)	20	\N	2026-04-11 05:00:00+00
2ec72e5d-ddf7-4267-b77a-c0decc8529be	2026-04-07 15:45:03.871+00	Timeout	Network Error	/api/prescriptions	Android App	Riyadh (Central)	9	\N	2026-04-11 05:00:00+00
872948e8-cc30-4aff-ac07-ac05ec43de0c	2026-04-07 15:47:47.317+00	API Failure	Connection Refused	/api/medications	Android App	Riyadh (Central)	4	\N	2026-04-11 05:00:00+00
ab93c8b0-4dfd-449c-b378-1beec163a965	2026-04-07 15:53:24.704+00	API Failure	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Riyadh (Central)	12	\N	2026-04-11 05:00:00+00
bf3a60af-8e78-424b-9416-e525f4385bee	2026-04-07 16:30:29.431+00	Auth Error	500 Internal Server Error	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-11 05:00:00+00
34c4e8ec-64ff-4578-a6df-52c8ff973cc0	2026-04-07 17:06:18.946+00	Auth Error	Network Error	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-11 05:00:00+00
4a2987d3-d31f-496c-bf01-60a8aaeb3631	2026-04-07 17:10:41.094+00	Validation Error	Connection Refused	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-11 05:00:00+00
42f0a781-7707-49b0-9670-f4f4f12aee52	2026-04-07 17:27:38.397+00	Auth Error	Invalid Response Format	/api/auth/refresh	Android App	Riyadh (Central)	19	\N	2026-04-11 05:00:00+00
71437b9e-a26a-4001-ab6a-9df60280537e	2026-04-07 17:32:34.086+00	API Failure	400 Bad Request	/api/prescriptions	Android App	Jeddah (Western)	15	\N	2026-04-11 05:00:00+00
db16719f-df42-4ecc-929f-54ce808212e0	2026-04-07 17:45:17.386+00	Validation Error	500 Internal Server Error	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-11 05:00:00+00
7b22a4fd-56d2-4543-adc3-b88069eac345	2026-04-07 18:14:01.158+00	Network Error	500 Internal Server Error	/api/lab-results	iOS App	Jeddah (Western)	4	\N	2026-04-11 05:00:00+00
e5f1bfe2-7a88-47ce-9547-870269289b51	2026-04-07 18:16:46.977+00	Auth Error	500 Internal Server Error	/api/appointments	Android App	Riyadh (Central)	4	\N	2026-04-11 05:00:00+00
e03a68ab-da95-43b2-bd39-f2afb8ec7432	2026-04-07 18:52:55.231+00	Validation Error	Connection Refused	/api/notifications	iOS App	Jeddah (Western)	6	\N	2026-04-11 05:00:00+00
8d6e6e58-9b87-4c3b-8b58-9cae891baee8	2026-04-07 20:26:28.24+00	Validation Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Madinah (Western / North-West)	17	\N	2026-04-11 05:00:00+00
b7f59fb4-f429-4378-89a8-def34c6b19dc	2026-04-07 20:27:32.811+00	Validation Error	Connection Refused	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-11 05:00:00+00
6980e122-3db8-4203-b1bf-d1ced8a929c5	2026-04-07 21:26:15.162+00	Auth Error	Network Error	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-11 05:00:00+00
41b6c0c0-8e96-463d-bfd3-e3813d75af46	2026-04-07 21:28:47.312+00	Validation Error	Null Reference Exception - Medications	/api/auth/login	Android App	Madinah (Western / North-West)	1	\N	2026-04-11 05:00:00+00
6ba6d775-9c99-4305-8a5a-baa518ae61a9	2026-04-07 21:32:42.252+00	Timeout	Network Error	/api/notifications	iOS App	Riyadh (Central)	18	\N	2026-04-11 05:00:00+00
fa25c76b-2e06-465c-be14-01796cf120cd	2026-04-07 22:15:32.41+00	App Error	Invalid Response Format	/api/auth/login	iOS App	Jeddah (Western)	6	\N	2026-04-11 05:00:00+00
177d20a4-b044-427e-aad4-f846cd9f6204	2026-04-07 22:32:12.02+00	Timeout	Network Error	/api/notifications	iOS App	Riyadh (Central)	13	\N	2026-04-11 05:00:00+00
41717ad0-02c1-4043-b0e0-538acedd09ab	2026-04-07 22:36:23.558+00	API Failure	500 Internal Server Error	/api/auth/refresh	iOS App	Riyadh (Central)	6	\N	2026-04-11 05:00:00+00
0d7edfab-fee8-4a33-8a1c-dd96e98798c0	2026-04-07 23:11:39.395+00	App Error	Invalid Token - /api/auth/refresh	/api/medications	iOS App	Jeddah (Western)	16	\N	2026-04-11 05:00:00+00
9fd8715d-60d6-4592-afb8-0e231d2fa01c	2026-04-07 23:44:50.356+00	Timeout	Invalid Response Format	/api/prescriptions	Android App	Riyadh (Central)	4	\N	2026-04-11 05:00:00+00
d2c768f6-3bc8-49cb-b04e-529211de96a8	2026-04-08 00:55:26.71+00	Network Error	Invalid Token - /api/auth/refresh	/api/auth/login	iOS App	Riyadh (Central)	15	\N	2026-04-11 05:00:00+00
abb7d6a2-0231-46ba-9e6b-9adcb871a6bf	2026-04-08 01:47:12.287+00	API Failure	Invalid Token - /api/auth/refresh	/api/prescriptions	Android App	Madinah (Western / North-West)	19	\N	2026-04-11 05:00:00+00
c6d882c7-18b5-40ff-91bd-2fe982b9844f	2026-04-08 01:48:00.272+00	Validation Error	Connection Refused	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-11 05:00:00+00
59a046d4-c7bc-4bbc-af37-f2fba9fd62d4	2026-04-08 01:56:14.71+00	App Error	Connection Refused	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-11 05:00:00+00
0243ae4f-850b-4a9d-a02e-4b976aafda3b	2026-04-08 01:58:43.645+00	Validation Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-11 05:00:00+00
93c2abd5-cf72-4ed4-b412-7b8a091d492c	2026-04-08 02:12:25.216+00	Timeout	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Madinah (Western / North-West)	2	\N	2026-04-11 05:00:00+00
80859220-9722-4127-8e9e-8c07d0b55e4d	2026-04-08 02:16:39.556+00	App Error	400 Bad Request	/api/patients	Android App	Madinah (Western / North-West)	8	\N	2026-04-11 05:00:00+00
a2d23524-371d-4cfa-9d17-2511732f90de	2026-04-08 02:41:28.822+00	Validation Error	400 Bad Request	/api/patients	iOS App	Riyadh (Central)	5	\N	2026-04-11 05:00:00+00
f4c28954-1f69-4690-a86c-bfdda28df0ea	2026-04-08 02:45:35.47+00	API Failure	Invalid Token - /api/auth/refresh	/api/medications	Android App	Madinah (Western / North-West)	2	\N	2026-04-11 05:00:00+00
9c71ec62-65ba-4753-bd8a-e62a711fa8fd	2026-04-08 03:45:11.5+00	API Failure	Invalid Response Format	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-11 05:00:00+00
bd19debd-f53e-428f-a774-7ee62bdcade3	2026-04-08 03:54:50.078+00	Auth Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	iOS App	Madinah (Western / North-West)	10	\N	2026-04-11 05:00:00+00
9defd889-1204-41ef-9a9e-fff7d9ee2ee6	2026-04-08 04:56:43.255+00	App Error	Null Reference Exception - Medications	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	12	\N	2026-04-11 05:00:00+00
5c32608d-2048-4bea-b648-9d067cb199eb	2026-04-08 05:00:11.573+00	Auth Error	Request Timeout	/api/lab-results	iOS App	Madinah (Western / North-West)	7	\N	2026-04-11 05:00:00+00
660d50fc-2b15-4bb7-a20b-d256872c247d	2026-04-08 05:12:25.757+00	Validation Error	500 Internal Server Error	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-11 05:00:00+00
797488df-1b47-4a07-9fa1-737b2ba68b68	2026-04-08 05:22:35.37+00	Validation Error	400 Bad Request	/api/lab-results	iOS App	Madinah (Western / North-West)	18	\N	2026-04-11 05:00:00+00
1cb7119b-fc27-4b59-aa1d-c8d64b5657b9	2026-04-08 05:37:01.787+00	App Error	Network Error	/api/medications	Android App	Jeddah (Western)	12	\N	2026-04-11 05:00:00+00
fd508083-c6cd-4e75-8fe2-b365542e4214	2026-04-08 06:44:28.646+00	Timeout	503 Service Unavailable	/api/patients	iOS App	Riyadh (Central)	7	\N	2026-04-11 05:00:00+00
e6159744-fb1d-4d0c-bdf7-ab08de68298e	2026-04-08 06:50:18.664+00	Auth Error	Invalid Response Format	/api/medications	iOS App	Jeddah (Western)	18	\N	2026-04-11 05:00:00+00
0a74445e-ec89-43d0-9e88-8b024bbe5744	2026-04-08 07:14:19.965+00	Timeout	Invalid Response Format	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-11 05:00:00+00
81a68bf5-502e-42fb-aec1-2bebc5df5dc5	2026-04-08 07:35:52.215+00	App Error	Invalid Response Format	/api/appointments	Android App	Madinah (Western / North-West)	18	\N	2026-04-11 05:00:00+00
be4948eb-67fd-4841-bb94-288fcad21191	2026-04-08 07:50:11.105+00	API Failure	Connection Refused	/api/prescriptions	Android App	Riyadh (Central)	19	\N	2026-04-11 05:00:00+00
5febb692-4bbf-49d0-ae0c-d3e0f30e07c5	2026-04-08 08:43:48.767+00	API Failure	Invalid Token - /api/auth/refresh	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-11 05:00:00+00
61365221-075f-49ae-a546-ead8c40209a2	2026-04-08 09:31:05.577+00	App Error	Connection Refused	/api/medications	Android App	Jeddah (Western)	13	\N	2026-04-11 05:00:00+00
4e27f98e-741d-44f8-a86e-df3735d1e302	2026-04-08 10:58:51.272+00	Timeout	500 Internal Server Error	/api/patients	iOS App	Riyadh (Central)	1	\N	2026-04-11 05:00:00+00
d5f0f29a-2066-431b-a084-4fa36efa0113	2026-04-08 11:16:02.675+00	Network Error	400 Bad Request	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	19	\N	2026-04-11 05:00:00+00
ecf82d06-1c56-49d5-b5b0-650d07fee40c	2026-04-08 12:36:10.638+00	API Failure	503 Service Unavailable	/api/auth/refresh	iOS App	Madinah (Western / North-West)	16	\N	2026-04-11 05:00:00+00
5214fe20-c747-49dd-8bb6-853d68660238	2026-04-08 14:25:15.308+00	App Error	503 Service Unavailable	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	9	\N	2026-04-11 05:00:00+00
421ddbdd-8b9c-49ea-9371-1cfffc2e6f9b	2026-04-08 14:27:10.375+00	App Error	Invalid Response Format	/api/prescriptions	iOS App	Madinah (Western / North-West)	16	\N	2026-04-11 05:00:00+00
ec20342a-eeea-48a5-939f-18eaa69be5e6	2026-04-08 14:30:38.024+00	Timeout	Network Error	/api/notifications	iOS App	Riyadh (Central)	17	\N	2026-04-11 05:00:00+00
c05e7acf-81a6-4ef5-b0c4-97e1bcd8404c	2026-04-08 14:45:45.44+00	Validation Error	500 Internal Server Error	/api/auth/refresh	iOS App	Riyadh (Central)	18	\N	2026-04-11 05:00:00+00
dac67aca-bfec-4a27-ab1a-a40d3d2b9c67	2026-04-08 14:50:03.151+00	App Error	Request Timeout	/api/patients	Android App	Jeddah (Western)	6	\N	2026-04-11 05:00:00+00
fc00ff41-1a8a-4ea2-9dd1-d2655e005664	2026-04-08 15:00:33.036+00	App Error	Invalid Response Format	/api/patients	Android App	Jeddah (Western)	16	\N	2026-04-11 05:00:00+00
12c9eb53-6596-4f91-a778-0f847b5848e5	2026-04-08 15:22:43.493+00	Validation Error	503 Service Unavailable	/api/auth/login	iOS App	Riyadh (Central)	2	\N	2026-04-11 05:00:00+00
67d15942-9f4b-4d92-833f-54cfb945fb61	2026-04-08 15:40:18.325+00	Auth Error	Request Timeout	/api/medications	Android App	Jeddah (Western)	16	\N	2026-04-11 05:00:00+00
bb72d90d-9048-49af-9254-e848a3d3c4a0	2026-04-08 15:44:41.075+00	Timeout	500 Internal Server Error	/api/lab-results	iOS App	Jeddah (Western)	9	\N	2026-04-11 05:00:00+00
0967bec9-8547-465c-a9f8-374700905a34	2026-04-08 16:08:19.284+00	Timeout	Connection Refused	/api/auth/login	iOS App	Madinah (Western / North-West)	3	\N	2026-04-11 05:00:00+00
6a543ab2-2249-4bce-88ff-3ac30ecc17fa	2026-04-08 16:21:22.514+00	Auth Error	500 Internal Server Error	/api/auth/login	Android App	Jeddah (Western)	12	\N	2026-04-11 05:00:00+00
4350f708-60e2-4a06-a2bd-28dc0b70ae00	2026-04-08 16:31:45.302+00	API Failure	503 Service Unavailable	/api/appointments	iOS App	Riyadh (Central)	16	\N	2026-04-11 05:00:00+00
53a2e717-99d7-4672-a7ab-2ae6f4303183	2026-04-08 16:52:19.439+00	Network Error	Request Timeout	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-11 05:00:00+00
2cea9028-7750-4ed2-8036-01b5c0318ae0	2026-04-08 16:57:02.364+00	Validation Error	Invalid Response Format	/api/auth/login	iOS App	Jeddah (Western)	10	\N	2026-04-11 05:00:00+00
0c624a4f-595c-4f5a-ad37-2383ab1473bd	2026-04-08 16:57:46.372+00	Network Error	500 Internal Server Error	/api/auth/refresh	iOS App	Riyadh (Central)	5	\N	2026-04-11 05:00:00+00
68bb7a99-872b-463d-8507-54d91ea4d25c	2026-04-08 17:28:01.804+00	API Failure	Null Reference Exception - Medications	/api/medications	Android App	Riyadh (Central)	10	\N	2026-04-11 05:00:00+00
1da8935e-3cd0-4fda-bc69-a5a85c48aac9	2026-04-08 17:40:47.495+00	App Error	Request Timeout	/api/auth/refresh	iOS App	Riyadh (Central)	2	\N	2026-04-11 05:00:00+00
1b6899c0-a037-482e-9004-84e916558344	2026-04-08 18:05:29.746+00	App Error	Invalid Response Format	/api/auth/login	Android App	Jeddah (Western)	5	\N	2026-04-11 05:00:00+00
138114e5-a647-42ab-96d6-4b025dea43c5	2026-04-08 18:11:25.256+00	API Failure	Request Timeout	/api/prescriptions	iOS App	Jeddah (Western)	15	\N	2026-04-11 05:00:00+00
1ad1c9b6-9d80-451f-85d4-3f69a70b16ee	2026-04-08 18:13:42.816+00	Network Error	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Madinah (Western / North-West)	20	\N	2026-04-11 05:00:00+00
8d43d235-3360-4694-b25d-216489f8ce2b	2026-04-08 18:13:51.482+00	Timeout	400 Bad Request	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-11 05:00:00+00
4ce4abd6-9e69-4704-8cf8-889e703b8e30	2026-04-08 18:31:39.557+00	API Failure	Invalid Response Format	/api/auth/login	iOS App	Jeddah (Western)	18	\N	2026-04-11 05:00:00+00
65d9bd90-d256-4a0e-84f8-9d658e2c126a	2026-04-08 19:21:56.273+00	Validation Error	Connection Refused	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-11 05:00:00+00
0c91d1eb-ba0e-41d2-8a7a-9a05d203990b	2026-04-08 19:27:30.085+00	API Failure	Invalid Token - /api/auth/refresh	/api/notifications	iOS App	Madinah (Western / North-West)	10	\N	2026-04-11 05:00:00+00
c82e1f37-5706-4004-90fc-1d1ccd6bca09	2026-04-08 19:40:30.285+00	App Error	503 Service Unavailable	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-11 05:00:00+00
39ecc75e-33c7-42bb-8415-5e28d539ff37	2026-04-08 20:23:54.067+00	Auth Error	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Madinah (Western / North-West)	19	\N	2026-04-11 05:00:00+00
faf5b366-c752-42a1-9599-8bd86f31a9d2	2026-04-08 21:09:27.463+00	API Failure	Request Timeout	/api/medications	iOS App	Madinah (Western / North-West)	6	\N	2026-04-11 05:00:00+00
7a40f267-0d8e-40ea-a6b5-b7034321a2d2	2026-04-08 21:11:19.202+00	API Failure	Null Reference Exception - Medications	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-11 05:00:00+00
3984be93-e9a0-4593-b8bb-6262d036b0dc	2026-04-08 21:31:30.241+00	Network Error	400 Bad Request	/api/medications	iOS App	Jeddah (Western)	6	\N	2026-04-11 05:00:00+00
fe2d22fb-7c39-4a77-8d5d-5c7288e4260d	2026-04-08 21:37:23.118+00	Validation Error	500 Internal Server Error	/api/patients	Android App	Jeddah (Western)	9	\N	2026-04-11 05:00:00+00
678af23e-b206-424c-ac30-abb9915e4156	2026-04-08 22:12:18.74+00	Validation Error	500 Internal Server Error	/api/notifications	iOS App	Madinah (Western / North-West)	12	\N	2026-04-11 05:00:00+00
5e445ab5-be1e-47e9-a793-61c048f9aced	2026-04-08 22:36:26.776+00	Timeout	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Madinah (Western / North-West)	18	\N	2026-04-11 05:00:00+00
c3183901-1245-4d19-bf67-4277ecf4614f	2026-04-08 23:04:43.717+00	Validation Error	500 Internal Server Error	/api/lab-results	Android App	Jeddah (Western)	4	\N	2026-04-11 05:00:00+00
dbf19b6a-fb0c-4cef-9303-a83d2ae8107b	2026-04-08 23:17:48.138+00	Timeout	Connection Refused	/api/auth/refresh	Android App	Jeddah (Western)	7	\N	2026-04-11 05:00:00+00
0c67025c-19b1-414d-9e5b-cc1ba50f1478	2026-04-08 23:34:30.843+00	Timeout	Invalid Token - /api/auth/refresh	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-11 05:00:00+00
4f593d54-74df-4710-9b0e-30151ce4038e	2026-04-08 23:46:59.769+00	Validation Error	Invalid Response Format	/api/notifications	iOS App	Madinah (Western / North-West)	18	\N	2026-04-11 05:00:00+00
98347da3-7698-4247-a7ba-b0afcc46f374	2026-04-08 23:56:27.934+00	App Error	503 Service Unavailable	/api/auth/login	iOS App	Madinah (Western / North-West)	4	\N	2026-04-11 05:00:00+00
eb7c7f32-e09d-4455-a071-ee85f8f9035a	2026-04-09 00:12:29.109+00	App Error	500 Internal Server Error	/api/auth/login	iOS App	Jeddah (Western)	3	\N	2026-04-11 05:00:00+00
318cfe37-97e6-49c2-aeb1-4c837145b435	2026-04-09 00:17:34.726+00	API Failure	Null Reference Exception - Medications	/api/appointments	iOS App	Jeddah (Western)	7	\N	2026-04-11 05:00:00+00
590fee69-6f5e-4069-a129-2c9e9c0b188b	2026-04-09 00:54:55.04+00	Auth Error	503 Service Unavailable	/api/patients	iOS App	Jeddah (Western)	9	\N	2026-04-11 05:00:00+00
2a22111b-3be1-4700-86fe-2d916a958ad2	2026-04-09 01:10:03.262+00	Network Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Jeddah (Western)	4	\N	2026-04-11 05:00:00+00
14a64620-a0dd-4772-a888-f2445379892a	2026-04-09 01:17:34.479+00	App Error	500 Internal Server Error	/api/medications	Android App	Jeddah (Western)	9	\N	2026-04-11 05:00:00+00
e2b01fd9-c5b4-4f46-b896-7ad499bf55f1	2026-04-09 01:21:12.181+00	API Failure	503 Service Unavailable	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-11 05:00:00+00
58bd8267-911c-4cf2-a3b0-746e5c3e1982	2026-04-09 01:35:19.345+00	Network Error	503 Service Unavailable	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-11 05:00:00+00
d91b6a83-7040-4e02-babb-fc002b992c00	2026-04-09 01:39:05.74+00	Auth Error	Request Timeout	/api/prescriptions	Android App	Jeddah (Western)	15	\N	2026-04-11 05:00:00+00
3476f7fb-2109-49f5-9208-8d03ca9110df	2026-04-09 02:30:04.225+00	Timeout	503 Service Unavailable	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-11 05:00:00+00
5a6fcd99-79ed-4fe3-881c-77358345aba1	2026-04-09 02:35:31.897+00	Timeout	400 Bad Request	/api/prescriptions	Android App	Jeddah (Western)	4	\N	2026-04-11 05:00:00+00
1e4b391c-b774-4a09-8a0a-52c94a5aa5f5	2026-04-09 02:50:24.376+00	Validation Error	503 Service Unavailable	/api/auth/refresh	iOS App	Madinah (Western / North-West)	2	\N	2026-04-11 05:00:00+00
42442ca3-a5fb-471f-9d14-c451aa9077a9	2026-04-09 03:07:45.575+00	Timeout	400 Bad Request	/api/auth/login	iOS App	Riyadh (Central)	18	\N	2026-04-11 05:00:00+00
f484cf58-b331-4c0e-af2e-6a0b8f351d5b	2026-04-09 03:14:53.523+00	Auth Error	Request Timeout	/api/auth/refresh	Android App	Jeddah (Western)	10	\N	2026-04-11 05:00:00+00
53275ff9-9314-44cf-835f-4a26db891096	2026-04-09 03:29:36.164+00	App Error	Network Error	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-11 05:00:00+00
58d18956-9832-40db-ba7b-a58d52f16bf9	2026-04-09 03:32:53.891+00	App Error	Invalid Token - /api/auth/refresh	/api/lab-results	iOS App	Jeddah (Western)	3	\N	2026-04-11 05:00:00+00
465d094a-8180-4dc8-bdaa-78931a593404	2026-04-09 03:35:36.958+00	Network Error	503 Service Unavailable	/api/auth/login	iOS App	Riyadh (Central)	3	\N	2026-04-11 05:00:00+00
21a902c5-1dfc-4da4-a514-560e8f5e6a9d	2026-04-09 03:41:12.576+00	Network Error	Null Reference Exception - Medications	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-11 05:00:00+00
9c39d606-9433-423b-aef6-8e2966851494	2026-04-09 03:43:55.362+00	Network Error	Invalid Token - /api/auth/refresh	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-11 05:00:00+00
e8a1cd85-2a41-46fd-ba21-eb82b8560757	2026-04-09 04:20:04.533+00	Auth Error	500 Internal Server Error	/api/medications	Android App	Jeddah (Western)	1	\N	2026-04-11 05:00:00+00
ff419653-6453-42f1-88d9-e770e55dbe51	2026-04-09 04:37:42.948+00	App Error	Null Reference Exception - Medications	/api/patients	iOS App	Jeddah (Western)	10	\N	2026-04-11 05:00:00+00
f79d4315-4ea9-4724-ad43-26edbd653238	2026-04-09 04:40:07.472+00	Validation Error	Null Reference Exception - Medications	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-11 05:00:00+00
bb863eb4-7bae-4541-a238-0f51339487de	2026-04-09 04:41:25.423+00	App Error	Invalid Token - /api/auth/refresh	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-11 05:00:00+00
dd9addbe-d7ff-45cc-a229-3c5263372e06	2026-04-09 05:26:07.863+00	Auth Error	Request Timeout	/api/auth/login	iOS App	Jeddah (Western)	17	\N	2026-04-11 05:00:00+00
47b04515-86a3-485f-aa23-8874a03c0786	2026-04-09 05:34:26.007+00	Auth Error	Network Error	/api/appointments	Android App	Madinah (Western / North-West)	16	\N	2026-04-11 05:00:00+00
061a504e-1dbf-4af0-a45e-3fceb84f3a55	2026-04-09 05:40:54.323+00	API Failure	Invalid Response Format	/api/patients	Android App	Madinah (Western / North-West)	19	\N	2026-04-11 05:00:00+00
29ce80fe-bea9-4fff-a662-b8c0001f4f8e	2026-04-09 05:41:29.424+00	Auth Error	503 Service Unavailable	/api/auth/login	iOS App	Jeddah (Western)	8	\N	2026-04-11 05:00:00+00
e00f70b5-94b1-48e7-8f7a-2d1ca854c913	2026-04-09 05:42:13.635+00	Timeout	Connection Refused	/api/appointments	Android App	Jeddah (Western)	7	\N	2026-04-11 05:00:00+00
73ac5d4e-1ac2-490d-a2be-571ddbbd33c0	2026-04-09 05:59:02.896+00	Network Error	Network Error	/api/auth/refresh	Android App	Jeddah (Western)	5	\N	2026-04-11 05:00:00+00
2c9f3c5a-789c-4a87-b9a2-d4d0d4a71160	2026-04-09 06:09:01.236+00	Timeout	400 Bad Request	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-11 05:00:00+00
0ddc27e4-76b6-4bf7-aa1c-fd49ce6e82ca	2026-04-09 06:48:42.987+00	Network Error	Invalid Response Format	/api/medications	iOS App	Madinah (Western / North-West)	4	\N	2026-04-11 05:00:00+00
f26ceaf4-b159-41d8-9aac-920dda5c4df9	2026-04-09 06:49:44.285+00	API Failure	Network Error	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-11 05:00:00+00
047f0242-785c-4c0f-83b9-93e0b7e21674	2026-04-09 07:07:58.301+00	Auth Error	Request Timeout	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-11 05:00:00+00
d5bccf49-7b6f-4fae-8c7e-524dfc1f8787	2026-04-09 07:29:27.045+00	Validation Error	Network Error	/api/patients	iOS App	Jeddah (Western)	14	\N	2026-04-11 05:00:00+00
d3f98f36-1c89-40cf-8f50-7a1b7a099c78	2026-04-09 08:33:05.358+00	App Error	Network Error	/api/prescriptions	Android App	Jeddah (Western)	8	\N	2026-04-11 05:00:00+00
94c675cb-173b-45ce-930e-b284c076a723	2026-04-09 08:39:54.997+00	API Failure	Invalid Token - /api/auth/refresh	/api/patients	iOS App	Madinah (Western / North-West)	13	\N	2026-04-11 05:00:00+00
24531968-4400-49b3-a06b-9f786954bf21	2026-04-09 08:42:03.028+00	Validation Error	500 Internal Server Error	/api/notifications	Android App	Riyadh (Central)	3	\N	2026-04-11 05:00:00+00
6514e257-9da3-4f8f-b2f1-ca2fe1d01412	2026-04-09 09:05:29.029+00	App Error	Request Timeout	/api/lab-results	iOS App	Madinah (Western / North-West)	2	\N	2026-04-11 05:00:00+00
b404c261-b052-4ae5-90a9-34a17144bb53	2026-04-09 09:36:51.156+00	Auth Error	Connection Refused	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-11 05:00:00+00
5159a625-21a1-40c3-8e91-6301f57ac2b7	2026-04-09 09:38:23.546+00	App Error	Invalid Response Format	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-11 05:00:00+00
3021da63-28e7-4c9f-954f-2123ebc8b9b9	2026-04-09 09:40:44.284+00	Validation Error	Connection Refused	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-11 05:00:00+00
856d535b-cba2-45e9-9c05-9035a19326d8	2026-04-09 09:42:15.301+00	Validation Error	Null Reference Exception - Medications	/api/lab-results	Android App	Madinah (Western / North-West)	3	\N	2026-04-11 05:00:00+00
451514dd-b7a5-4a15-9091-dece40992450	2026-04-09 09:44:18.114+00	App Error	Null Reference Exception - Medications	/api/patients	iOS App	Riyadh (Central)	5	\N	2026-04-11 05:00:00+00
922d5850-022c-44a9-9e26-ce2ea86f205b	2026-04-09 09:48:56.535+00	Timeout	Connection Refused	/api/notifications	iOS App	Madinah (Western / North-West)	11	\N	2026-04-11 05:00:00+00
666b7a2c-a75e-44f1-b964-d27fca9eead4	2026-04-09 09:59:20.648+00	Validation Error	500 Internal Server Error	/api/notifications	Android App	Riyadh (Central)	8	\N	2026-04-11 05:00:00+00
4da07d30-0fe2-48ec-81e6-f158829fe253	2026-04-09 10:17:56.727+00	Timeout	Request Timeout	/api/auth/login	iOS App	Jeddah (Western)	7	\N	2026-04-11 05:00:00+00
d075fe9a-a0cf-480c-8b6c-11d32f1f5a2d	2026-04-09 10:57:55.562+00	Network Error	Network Error	/api/auth/login	iOS App	Riyadh (Central)	1	\N	2026-04-11 05:00:00+00
7b071b60-f55e-4215-a3d1-15d904c6825a	2026-04-09 11:01:25.532+00	API Failure	Null Reference Exception - Medications	/api/patients	iOS App	Jeddah (Western)	12	\N	2026-04-11 05:00:00+00
4ee4635b-9a84-42a8-ad84-c11384df6963	2026-04-09 11:06:54.76+00	Auth Error	Null Reference Exception - Medications	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-11 05:00:00+00
81f2ad63-b159-4e96-bda6-f52997fc9de0	2026-04-09 11:16:31.596+00	Validation Error	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Madinah (Western / North-West)	6	\N	2026-04-11 05:00:00+00
bf19da6c-c20d-4ea7-9d1c-49e9431afacc	2026-04-09 11:36:05.089+00	Network Error	Connection Refused	/api/lab-results	Android App	Jeddah (Western)	19	\N	2026-04-11 05:00:00+00
5ab92f53-9354-4cc5-b47a-d310de979894	2026-04-09 11:44:44.944+00	App Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Madinah (Western / North-West)	3	\N	2026-04-11 05:00:00+00
73a9fb86-14e7-4d75-9f3a-a49071e9b5ff	2026-04-09 11:45:38.245+00	Auth Error	503 Service Unavailable	/api/notifications	iOS App	Jeddah (Western)	6	\N	2026-04-11 05:00:00+00
72c9da63-e612-4547-b23b-c181515fb2f3	2026-04-09 11:47:23.687+00	Validation Error	Invalid Response Format	/api/auth/refresh	iOS App	Riyadh (Central)	13	\N	2026-04-11 05:00:00+00
e5a830ee-4e64-4284-8480-07cf16a8daac	2026-04-09 12:13:22.83+00	Validation Error	500 Internal Server Error	/api/appointments	Android App	Riyadh (Central)	13	\N	2026-04-11 05:00:00+00
67ad8da0-9263-434d-99fe-b2c55e7381d8	2026-04-09 12:20:50.597+00	Validation Error	500 Internal Server Error	/api/lab-results	iOS App	Madinah (Western / North-West)	17	\N	2026-04-11 05:00:00+00
28d609fa-0ef7-424d-afb7-435853ec59a9	2026-04-09 12:33:29.317+00	Network Error	Null Reference Exception - Medications	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-11 05:00:00+00
831fbf24-fff6-49f9-99f6-95ccecc048ee	2026-04-09 12:58:31.615+00	API Failure	Request Timeout	/api/patients	iOS App	Riyadh (Central)	18	\N	2026-04-11 05:00:00+00
03dcc3e9-45e3-429a-accf-b88eed1f6bf8	2026-04-09 13:05:26.85+00	API Failure	Network Error	/api/notifications	Android App	Jeddah (Western)	10	\N	2026-04-11 05:00:00+00
374fc0f1-f0a8-4085-a63a-9256e4094a72	2026-04-09 13:06:01.731+00	Validation Error	Invalid Response Format	/api/prescriptions	iOS App	Jeddah (Western)	19	\N	2026-04-11 05:00:00+00
783e55aa-4d0a-41e8-b676-175b3fa08ba4	2026-04-09 13:24:51.974+00	API Failure	500 Internal Server Error	/api/appointments	iOS App	Riyadh (Central)	6	\N	2026-04-11 05:00:00+00
65d7a4e5-4f34-48eb-b98d-899f43916da8	2026-04-09 13:32:03.954+00	API Failure	Invalid Response Format	/api/lab-results	iOS App	Jeddah (Western)	10	\N	2026-04-11 05:00:00+00
7b218d7f-5fab-44cb-a97a-8422b73683f5	2026-04-09 13:34:01.22+00	API Failure	Null Reference Exception - Medications	/api/patients	Android App	Madinah (Western / North-West)	16	\N	2026-04-11 05:00:00+00
424b927f-eb58-4602-8afa-875438509dfc	2026-04-09 13:41:17.547+00	Validation Error	400 Bad Request	/api/patients	iOS App	Riyadh (Central)	20	\N	2026-04-11 05:00:00+00
f1a96d14-89e1-4dbf-b535-150d4a3053ec	2026-04-09 13:50:45.56+00	API Failure	400 Bad Request	/api/notifications	Android App	Madinah (Western / North-West)	15	\N	2026-04-11 05:00:00+00
b2cc7d5a-8cc9-4068-9a60-aea036d1aaae	2026-04-09 13:54:12.197+00	Timeout	400 Bad Request	/api/auth/refresh	iOS App	Riyadh (Central)	19	\N	2026-04-11 05:00:00+00
193a6076-4546-46cd-99a9-88a3f9721eec	2026-04-09 15:16:59.411+00	Validation Error	503 Service Unavailable	/api/auth/refresh	Android App	Madinah (Western / North-West)	13	\N	2026-04-11 05:00:00+00
399a02df-4894-4bad-a6b3-969fbc73b05d	2026-04-09 15:21:56.718+00	Validation Error	Network Error	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	5	\N	2026-04-11 05:00:00+00
1052f184-e759-4de1-ba95-77f95ddb5c5f	2026-04-09 15:41:17.775+00	Network Error	Invalid Response Format	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-11 05:00:00+00
c508f204-84b5-4a8a-a9b4-68f1d8a76e19	2026-04-09 15:51:53.468+00	API Failure	Invalid Token - /api/auth/refresh	/api/notifications	iOS App	Jeddah (Western)	4	\N	2026-04-11 05:00:00+00
c19c8c08-2299-4c8b-af48-a8e10271d595	2026-04-09 16:24:39.994+00	Timeout	500 Internal Server Error	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-11 05:00:00+00
ca101c47-29e1-457f-8620-2b174de79ce7	2026-04-09 16:34:25.134+00	Auth Error	Request Timeout	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	7	\N	2026-04-11 05:00:00+00
48dc8ff2-0c39-4b0d-b3cd-e99ef3ad31bc	2026-04-09 16:49:19.528+00	Timeout	503 Service Unavailable	/api/auth/refresh	Android App	Riyadh (Central)	6	\N	2026-04-11 05:00:00+00
afe7bed8-591b-45d5-b015-35eaa7bf839c	2026-04-09 16:58:09.676+00	Timeout	Null Reference Exception - Medications	/api/auth/login	Android App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-11 05:00:00+00
e1bbe27b-8a04-488b-b6dd-ea0e21920a61	2026-04-09 17:04:03.312+00	Auth Error	Invalid Response Format	/api/appointments	Android App	Riyadh (Central)	16	\N	2026-04-11 05:00:00+00
a6ac5bca-4669-4d7e-9d8b-6055aa8d1f38	2026-04-09 17:05:33.046+00	Timeout	Request Timeout	/api/auth/refresh	Android App	Madinah (Western / North-West)	18	\N	2026-04-11 05:00:00+00
cfca18a2-49d8-4e18-ad1e-9556ef82d3b4	2026-04-09 17:07:17.047+00	Auth Error	500 Internal Server Error	/api/auth/refresh	Android App	Riyadh (Central)	20	\N	2026-04-11 05:00:00+00
942fe538-f170-4d41-a1db-5af7e2291e51	2026-04-09 17:18:06.514+00	App Error	Connection Refused	/api/lab-results	iOS App	Riyadh (Central)	19	\N	2026-04-11 05:00:00+00
963ede9b-6fcb-49c2-8ae0-a78d919af24e	2026-04-09 17:46:30.262+00	App Error	Null Reference Exception - Medications	/api/lab-results	Android App	Madinah (Western / North-West)	15	\N	2026-04-11 05:00:00+00
c7896dee-97be-4c47-a6a2-c62eea65c19f	2026-04-09 18:30:32.826+00	App Error	Invalid Response Format	/api/patients	iOS App	Jeddah (Western)	3	\N	2026-04-11 05:00:00+00
2c44f775-8320-4cf6-8dc4-e81cae47211d	2026-04-09 18:32:33.428+00	App Error	Connection Refused	/api/medications	Android App	Madinah (Western / North-West)	6	\N	2026-04-11 05:00:00+00
de9ff987-f2fa-4252-9496-96d661dfe30a	2026-04-09 18:52:43.466+00	Validation Error	Invalid Token - /api/auth/refresh	/api/appointments	Android App	Madinah (Western / North-West)	19	\N	2026-04-11 05:00:00+00
7451a214-f889-4e79-8665-ee43bab4dd39	2026-04-09 19:32:34.362+00	App Error	Request Timeout	/api/appointments	iOS App	Madinah (Western / North-West)	2	\N	2026-04-11 05:00:00+00
7ccdaa9b-7190-4fe3-9821-c4728114caf6	2026-04-09 19:45:17.743+00	Auth Error	503 Service Unavailable	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	4	\N	2026-04-11 05:00:00+00
acd0821e-85e3-400c-b272-7428d612ae2a	2026-04-09 20:25:48.96+00	API Failure	Network Error	/api/notifications	Android App	Jeddah (Western)	19	\N	2026-04-11 05:00:00+00
90cd6868-92a2-4a51-b81d-f6afec9a6caf	2026-04-09 20:53:44.358+00	App Error	Invalid Response Format	/api/prescriptions	iOS App	Madinah (Western / North-West)	5	\N	2026-04-11 05:00:00+00
b02a669a-1bdc-4427-941d-2616d1f9e06a	2026-04-09 21:16:41.785+00	Validation Error	500 Internal Server Error	/api/lab-results	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-11 05:00:00+00
67f617ea-3592-41e5-b03f-d35ae45a01b3	2026-04-09 21:34:30.05+00	App Error	Null Reference Exception - Medications	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-11 05:00:00+00
69d850b7-805e-4460-a543-e35ba3a27500	2026-04-09 22:10:42.659+00	Auth Error	400 Bad Request	/api/appointments	iOS App	Jeddah (Western)	14	\N	2026-04-11 05:00:00+00
86ab2007-e050-4ac9-832f-1f92db259089	2026-04-09 22:27:03.973+00	Network Error	500 Internal Server Error	/api/patients	iOS App	Jeddah (Western)	8	\N	2026-04-11 05:00:00+00
c2606cfa-b229-49eb-809d-2944c0e58803	2026-04-09 22:32:44.142+00	Timeout	Connection Refused	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-11 05:00:00+00
ad7fea11-056d-4eac-bbac-0fdd9d741b57	2026-04-09 23:34:02.414+00	Auth Error	Connection Refused	/api/patients	iOS App	Jeddah (Western)	16	\N	2026-04-11 05:00:00+00
3d3fd7eb-f6d6-4745-9fff-4a905acd5fdb	2026-04-09 23:38:35.894+00	Timeout	Invalid Token - /api/auth/refresh	/api/auth/refresh	Android App	Dammam / Al-Ahsa (Eastern)	3	\N	2026-04-11 05:00:00+00
abc25380-d360-41a8-9497-d68852f0cfc6	2026-04-09 23:38:54.197+00	Timeout	Connection Refused	/api/prescriptions	Android App	Madinah (Western / North-West)	11	\N	2026-04-11 05:00:00+00
d11c7bf4-c56c-4bfe-b9b1-26798fd5a5b7	2026-04-09 23:41:12.749+00	API Failure	Connection Refused	/api/appointments	iOS App	Madinah (Western / North-West)	5	\N	2026-04-11 05:00:00+00
7c8c8c10-396d-4725-8347-7d5c4345658d	2026-04-09 23:48:56.632+00	Network Error	Invalid Token - /api/auth/refresh	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-11 05:00:00+00
0698ed13-85f7-40c3-9da1-7628b8a5625b	2026-04-09 23:52:24.318+00	API Failure	400 Bad Request	/api/prescriptions	Android App	Madinah (Western / North-West)	8	\N	2026-04-11 05:00:00+00
4f4dcb12-2b51-4edd-9fe2-b0579094387d	2026-04-09 23:55:25.093+00	Auth Error	Null Reference Exception - Medications	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-11 05:00:00+00
47225541-284d-4906-99f7-cafd728a9fcc	2026-04-10 00:06:59.011+00	Auth Error	500 Internal Server Error	/api/patients	iOS App	Riyadh (Central)	12	\N	2026-04-11 05:00:00+00
bec36e8e-df05-4902-b7c2-ba27bcdaf459	2026-04-10 00:34:29.29+00	API Failure	Request Timeout	/api/lab-results	iOS App	Jeddah (Western)	14	\N	2026-04-11 05:00:00+00
bcf1c625-3908-417f-835a-8f8b1eebe712	2026-04-10 01:12:11.106+00	Timeout	Invalid Response Format	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-11 05:00:00+00
14e51590-6658-4045-9559-7f5231673b2c	2026-04-10 01:15:46.006+00	App Error	400 Bad Request	/api/lab-results	iOS App	Madinah (Western / North-West)	15	\N	2026-04-11 05:00:00+00
ed000b74-cae1-4aa4-9cc0-421e381cea30	2026-04-10 01:36:28.797+00	API Failure	503 Service Unavailable	/api/patients	Android App	Jeddah (Western)	1	\N	2026-04-11 05:00:00+00
ea9dd0c6-f445-4f1d-9d3d-ad59a5ba1416	2026-04-10 01:54:48.984+00	Auth Error	400 Bad Request	/api/auth/login	Android App	Jeddah (Western)	16	\N	2026-04-11 05:00:00+00
d2f159d3-0c93-405f-b3a4-4bfa6196c477	2026-04-10 01:58:40.655+00	Network Error	400 Bad Request	/api/lab-results	iOS App	Riyadh (Central)	16	\N	2026-04-11 05:00:00+00
4c16df71-abcf-48a8-80c9-60a0a697d1d3	2026-04-10 02:03:28.831+00	API Failure	Request Timeout	/api/medications	Android App	Jeddah (Western)	8	\N	2026-04-11 05:00:00+00
5d03e973-32ca-4e49-a0ae-48d9ba855ee9	2026-04-10 02:11:32.18+00	Timeout	Request Timeout	/api/notifications	Android App	Riyadh (Central)	12	\N	2026-04-11 05:00:00+00
ddee5cb3-7d09-41e1-ba5b-f7675f59b3b6	2026-04-10 02:24:20.9+00	Validation Error	400 Bad Request	/api/appointments	Android App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-11 05:00:00+00
bd29d395-ad67-4b7b-86ce-33cb38e11e20	2026-04-10 02:40:25.553+00	App Error	Null Reference Exception - Medications	/api/lab-results	iOS App	Riyadh (Central)	14	\N	2026-04-11 05:00:00+00
a9bf29db-d9cc-4deb-a232-f6c024b66a2a	2026-04-10 02:50:24.916+00	Timeout	Network Error	/api/notifications	iOS App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-11 05:00:00+00
e82e4b69-c4be-48fd-9ace-9f70da0fa148	2026-04-10 03:03:30.669+00	Network Error	Request Timeout	/api/auth/login	Android App	Jeddah (Western)	19	\N	2026-04-11 05:00:00+00
ba53ee06-1c13-4721-8e3d-a70ec18a7d94	2026-04-10 03:09:24.967+00	Auth Error	Connection Refused	/api/prescriptions	Android App	Riyadh (Central)	3	\N	2026-04-11 05:00:00+00
ad2557ae-719f-4dcd-a690-c24e4ee9b57f	2026-04-10 03:10:39.402+00	App Error	Connection Refused	/api/prescriptions	Android App	Madinah (Western / North-West)	8	\N	2026-04-11 05:00:00+00
db963a3e-8777-422f-b950-1f54bf90419d	2026-04-10 04:57:39.412+00	Network Error	503 Service Unavailable	/api/patients	Android App	Riyadh (Central)	17	\N	2026-04-11 05:00:00+00
8c6d3128-c406-42a9-ac2a-634ace2d5584	2026-04-10 05:42:58.398+00	Timeout	503 Service Unavailable	/api/auth/login	iOS App	Jeddah (Western)	5	\N	2026-04-11 05:00:00+00
fd3a1846-c756-4820-b47a-850b62b110d6	2026-04-10 07:40:13.52+00	App Error	500 Internal Server Error	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	16	\N	2026-04-11 05:00:00+00
eebfe482-7cc0-4321-a814-b9a7d7fa05d9	2026-04-10 08:01:49.396+00	Auth Error	500 Internal Server Error	/api/notifications	iOS App	Jeddah (Western)	3	\N	2026-04-11 05:00:00+00
ee439714-9bb0-4c59-9145-9c4d129a2e76	2026-04-10 08:06:12.79+00	Auth Error	Network Error	/api/auth/login	iOS App	Riyadh (Central)	7	\N	2026-04-11 05:00:00+00
98e356e5-6cc3-45a1-a040-e56a7dc849b6	2026-04-10 08:10:04.956+00	Timeout	Request Timeout	/api/auth/login	iOS App	Dammam / Al-Ahsa (Eastern)	6	\N	2026-04-11 05:00:00+00
8518ed61-255d-4d07-b502-0798f3f45570	2026-04-10 08:14:03.894+00	Timeout	Connection Refused	/api/appointments	iOS App	Riyadh (Central)	7	\N	2026-04-11 05:00:00+00
97811073-df3a-4277-b2c2-01fa4ccfa94d	2026-04-10 08:21:51.568+00	Auth Error	400 Bad Request	/api/patients	Android App	Madinah (Western / North-West)	9	\N	2026-04-11 05:00:00+00
f6285be0-1cc2-4604-8b85-f6ddc00e3e8d	2026-04-10 08:37:00.081+00	Validation Error	503 Service Unavailable	/api/appointments	Android App	Riyadh (Central)	1	\N	2026-04-11 05:00:00+00
276af540-c20c-45c0-8d39-e0e40002ce4b	2026-04-10 08:37:04.707+00	API Failure	Request Timeout	/api/auth/login	iOS App	Madinah (Western / North-West)	15	\N	2026-04-11 05:00:00+00
17fe094b-25bc-4af6-a3b8-517eb88983de	2026-04-10 09:00:37.937+00	Network Error	400 Bad Request	/api/prescriptions	iOS App	Riyadh (Central)	8	\N	2026-04-11 05:00:00+00
f31b54fe-5441-41f9-9bdc-ab2b576780fc	2026-04-10 09:16:08.483+00	Network Error	Connection Refused	/api/auth/login	iOS App	Riyadh (Central)	5	\N	2026-04-11 05:00:00+00
cc94de0c-cd96-4eb6-9ed6-e67540924eec	2026-04-10 09:16:58.257+00	App Error	Invalid Token - /api/auth/refresh	/api/auth/refresh	iOS App	Madinah (Western / North-West)	11	\N	2026-04-11 05:00:00+00
97d6f93e-b1cb-4bf3-a1be-62485846c3d8	2026-04-10 09:30:29.805+00	API Failure	Connection Refused	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-11 05:00:00+00
1984db03-2bb3-4896-a543-4c34f0a65210	2026-04-10 09:46:11.953+00	Timeout	Connection Refused	/api/appointments	Android App	Jeddah (Western)	14	\N	2026-04-11 05:00:00+00
50d0aa33-845b-43b5-b7f7-cd2412628388	2026-04-10 09:53:58.233+00	Validation Error	Request Timeout	/api/lab-results	iOS App	Madinah (Western / North-West)	2	\N	2026-04-11 05:00:00+00
f1c870fd-7fd9-421e-9110-f0d068583348	2026-04-10 10:00:28.442+00	Validation Error	Network Error	/api/patients	iOS App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-11 05:00:00+00
6a6e0ced-778c-424f-8e47-ab306aff8897	2026-04-10 10:05:02.251+00	Validation Error	400 Bad Request	/api/appointments	Android App	Jeddah (Western)	16	\N	2026-04-11 05:00:00+00
9bf4ae2b-f091-4ba3-ad17-cb9f95c7b0ce	2026-04-10 10:09:57.879+00	API Failure	Request Timeout	/api/medications	Android App	Jeddah (Western)	2	\N	2026-04-11 05:00:00+00
ee4bd586-2b2a-467e-afa6-f985a3253b09	2026-04-10 10:26:10.231+00	App Error	Network Error	/api/lab-results	iOS App	Madinah (Western / North-West)	5	\N	2026-04-11 05:00:00+00
2d001ea8-90fb-41e0-8fdf-a1b543b9c947	2026-04-10 10:56:17.268+00	Validation Error	503 Service Unavailable	/api/auth/refresh	iOS App	Dammam / Al-Ahsa (Eastern)	8	\N	2026-04-11 05:00:00+00
0c81c191-653d-40d3-9621-9175791945bf	2026-04-10 11:10:23.01+00	Timeout	Connection Refused	/api/notifications	Android App	Jeddah (Western)	4	\N	2026-04-11 05:00:00+00
ef5494a7-5e0b-4210-b792-efc21b549f31	2026-04-10 11:28:47.431+00	Timeout	Invalid Token - /api/auth/refresh	/api/auth/login	Android App	Riyadh (Central)	18	\N	2026-04-11 05:00:00+00
8b33126f-3f1a-4a03-8717-feda420a3e14	2026-04-10 11:34:37.041+00	API Failure	Connection Refused	/api/notifications	Android App	Jeddah (Western)	3	\N	2026-04-11 05:00:00+00
5e3f9a44-2a85-4a3a-b0e6-840682935af5	2026-04-10 11:36:17.375+00	Network Error	Network Error	/api/medications	Android App	Riyadh (Central)	18	\N	2026-04-11 05:00:00+00
e8f3c69e-68b6-4bda-96d4-e3e74ece51c1	2026-04-10 11:46:46.875+00	Timeout	Network Error	/api/lab-results	Android App	Jeddah (Western)	5	\N	2026-04-11 05:00:00+00
6cdeae70-dda3-4bd9-ba94-411e0e6d932e	2026-04-10 12:43:45.15+00	Validation Error	500 Internal Server Error	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	17	\N	2026-04-11 05:00:00+00
ee91c41f-9a89-4329-a584-c04038cfc14b	2026-04-10 12:51:56.119+00	Timeout	400 Bad Request	/api/notifications	iOS App	Jeddah (Western)	4	\N	2026-04-11 05:00:00+00
b6f1597e-7760-488d-ad61-655d4c16f839	2026-04-10 12:55:51.991+00	Validation Error	400 Bad Request	/api/lab-results	Android App	Madinah (Western / North-West)	16	\N	2026-04-11 05:00:00+00
ca53cbc7-227b-4f64-8145-b8c32dd545e8	2026-04-10 13:09:28.478+00	Timeout	503 Service Unavailable	/api/auth/login	Android App	Jeddah (Western)	5	\N	2026-04-11 05:00:00+00
80ab58e5-caf4-415d-aad1-5706c7c11264	2026-04-10 13:54:24.539+00	App Error	Invalid Response Format	/api/appointments	Android App	Riyadh (Central)	3	\N	2026-04-11 05:00:00+00
897c694a-fda0-4b73-b208-f541da2474c6	2026-04-10 14:01:42.253+00	Network Error	503 Service Unavailable	/api/medications	iOS App	Dammam / Al-Ahsa (Eastern)	14	\N	2026-04-11 05:00:00+00
3facab28-9626-4f61-b839-f3910f88c6b2	2026-04-10 14:21:28.306+00	Validation Error	Null Reference Exception - Medications	/api/auth/login	iOS App	Madinah (Western / North-West)	13	\N	2026-04-11 05:00:00+00
33f64882-e6b0-44b4-801e-592fff703aee	2026-04-10 14:30:19.941+00	Network Error	Request Timeout	/api/medications	Android App	Madinah (Western / North-West)	6	\N	2026-04-11 05:00:00+00
b9f0b94e-ab3d-4903-9d0e-470633f85840	2026-04-10 14:34:27.012+00	Auth Error	Connection Refused	/api/notifications	Android App	Madinah (Western / North-West)	4	\N	2026-04-11 05:00:00+00
b1cacafb-34f8-4b20-9553-275758a2eb52	2026-04-10 14:37:14.213+00	Timeout	503 Service Unavailable	/api/auth/login	Android App	Jeddah (Western)	2	\N	2026-04-11 05:00:00+00
0cd44ade-26bc-40e7-878d-7b6b664e35fe	2026-04-10 15:02:44.471+00	API Failure	Request Timeout	/api/medications	Android App	Riyadh (Central)	13	\N	2026-04-11 05:00:00+00
a29a074b-9d95-4ef5-b75f-390508c905e9	2026-04-10 15:07:16.609+00	App Error	Network Error	/api/auth/login	iOS App	Jeddah (Western)	2	\N	2026-04-11 05:00:00+00
b5c76943-bb86-4335-82f3-7ff3247d6463	2026-04-10 15:15:21.564+00	Timeout	503 Service Unavailable	/api/prescriptions	iOS App	Dammam / Al-Ahsa (Eastern)	2	\N	2026-04-11 05:00:00+00
fb54733d-9965-44dc-8f1a-281b82d6c485	2026-04-10 15:42:51.788+00	Auth Error	503 Service Unavailable	/api/notifications	iOS App	Riyadh (Central)	9	\N	2026-04-11 05:00:00+00
347c1e89-dbeb-4ee5-99c2-e14b9bb00391	2026-04-10 16:09:20.671+00	Timeout	500 Internal Server Error	/api/notifications	Android App	Madinah (Western / North-West)	2	\N	2026-04-11 05:00:00+00
daff8e55-688b-4141-99dc-219db1294c7d	2026-04-10 17:03:37.86+00	API Failure	Request Timeout	/api/medications	Android App	Dammam / Al-Ahsa (Eastern)	20	\N	2026-04-11 05:00:00+00
9e260829-fa40-4669-b174-3022e9534995	2026-04-10 17:48:08.934+00	API Failure	Request Timeout	/api/notifications	Android App	Riyadh (Central)	7	\N	2026-04-11 05:00:00+00
c53c5432-82a0-4b23-aeed-6370c064e722	2026-04-10 17:49:41.485+00	Network Error	503 Service Unavailable	/api/medications	Android App	Madinah (Western / North-West)	9	\N	2026-04-11 05:00:00+00
b36933f5-0fa1-4b1f-9a74-ea4efc7bc837	2026-04-10 17:55:46.432+00	Network Error	Null Reference Exception - Medications	/api/notifications	Android App	Dammam / Al-Ahsa (Eastern)	15	\N	2026-04-11 05:00:00+00
f3a05bad-96f9-4a94-9d31-92f691dc9660	2026-04-10 18:13:37.75+00	Timeout	Request Timeout	/api/patients	Android App	Dammam / Al-Ahsa (Eastern)	10	\N	2026-04-11 05:00:00+00
3f5364a7-436c-47af-b19b-0e98f6e2e40a	2026-04-10 18:32:57.247+00	API Failure	Connection Refused	/api/notifications	Android App	Jeddah (Western)	7	\N	2026-04-11 05:00:00+00
6dac36f8-9f63-4dd0-b6c6-11a32cdff30f	2026-04-10 18:44:07.272+00	App Error	Network Error	/api/appointments	Android App	Jeddah (Western)	4	\N	2026-04-11 05:00:00+00
36a7c550-e4a5-4edd-a06d-b5028c2b9542	2026-04-10 18:51:45.035+00	Network Error	Null Reference Exception - Medications	/api/notifications	Android App	Riyadh (Central)	5	\N	2026-04-11 05:00:00+00
f174e0d1-9ea7-4b75-97a8-62e5be28dfd2	2026-04-10 18:55:22.606+00	API Failure	Request Timeout	/api/medications	iOS App	Riyadh (Central)	13	\N	2026-04-11 05:00:00+00
ab0c9efd-e028-4341-bf08-64fa6b428bab	2026-04-10 19:04:19.611+00	Validation Error	Invalid Token - /api/auth/refresh	/api/notifications	iOS App	Madinah (Western / North-West)	19	\N	2026-04-11 05:00:00+00
950cf266-3b0a-49c5-bf91-c0e4e6fd95d7	2026-04-10 19:06:56.108+00	Validation Error	400 Bad Request	/api/lab-results	Android App	Madinah (Western / North-West)	2	\N	2026-04-11 05:00:00+00
bc88ca89-7ff1-416e-9599-1b185d42bd70	2026-04-10 19:09:06.587+00	Validation Error	400 Bad Request	/api/medications	iOS App	Riyadh (Central)	10	\N	2026-04-11 05:00:00+00
7e6792b7-6c58-44a1-a61e-40d68dd0d1ef	2026-04-10 19:43:39.467+00	Network Error	Network Error	/api/appointments	iOS App	Dammam / Al-Ahsa (Eastern)	18	\N	2026-04-11 05:00:00+00
45580a51-31ea-455d-b0cf-1eab6bd4e531	2026-04-10 19:51:45.643+00	Auth Error	500 Internal Server Error	/api/prescriptions	Android App	Dammam / Al-Ahsa (Eastern)	11	\N	2026-04-11 05:00:00+00
\.


--
-- Data for Name: feature_adoption_screens; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".feature_adoption_screens (id, screen_name, users_affected, dropoff_pct, reason, severity, created_at, age, time_since_signup, language, region, device) FROM stdin;
2	Older Patients Have Lowest Activation	\N	\N	Patients aged 65+ have the lowest activation rate (52%), well below the 70% average	high	\N	\N	\N	\N	\N	\N
1	Activation Drop-off After Signup	797	45.00	Activation drops from 70% to 49% by setup completion, indicating early engagement loss.	high	\N	\N	\N	\N	\N	\N
3	In-Person Sign-up Drives Highest Activation	200	\N	In-person sign-up has the highest activation rate (76%), outperforming other channels.	medium	\N	\N	\N	\N	\N	\N
\.


--
-- Data for Name: feature_usage; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".feature_usage (id, group_name, group_icon, group_color, action_name, users, percent, actions_count, trend_pct, is_positive_metric, sort_order, created_at, age, time_since_signup, language, region, device) FROM stdin;
1	Login / Authentication	ShieldCheck	emerald	login_success	124352	98.00	210514	9.30	t	10	2026-04-24 10:18:07.316701+00	All Ages	All Users	All Languages	All Regions	All Devices
2	Login / Authentication	ShieldCheck	emerald	login_failure	3142	2.50	3896	-4.80	f	11	2026-04-24 10:18:07.316701+00	All Ages	All Users	All Languages	All Regions	All Devices
3	Health Records	FileText	blue	lab_result_viewed	78812	62.60	112091	10.60	t	20	2026-04-24 10:18:07.316701+00	All Ages	All Users	All Languages	All Regions	All Devices
4	Health Records	FileText	blue	medications_viewed	76543	60.80	98765	8.10	t	21	2026-04-24 10:18:07.316701+00	All Ages	All Users	All Languages	All Regions	All Devices
5	Health Records	FileText	blue	visit_summary_viewed	69221	55.00	88342	7.30	t	22	2026-04-24 10:18:07.316701+00	All Ages	All Users	All Languages	All Regions	All Devices
6	Appointments	Calendar	rose	appointment_booked	32487	25.80	34515	6.70	t	30	2026-04-24 10:18:07.316701+00	All Ages	All Users	All Languages	All Regions	All Devices
7	Appointments	Calendar	rose	appointment_rescheduled	12845	10.20	13142	4.20	t	31	2026-04-24 10:18:07.316701+00	All Ages	All Users	All Languages	All Regions	All Devices
8	Appointments	Calendar	rose	appointment_cancelled	8761	7.00	8902	-1.90	f	32	2026-04-24 10:18:07.316701+00	All Ages	All Users	All Languages	All Regions	All Devices
9	Appointments	Calendar	rose	appointment_confirmed	31904	25.40	32987	5.60	t	33	2026-04-24 10:18:07.316701+00	All Ages	All Users	All Languages	All Regions	All Devices
10	Previsit Actions	ClipboardList	orange	previsit_actions_read	45887	36.40	61223	9.80	t	40	2026-04-24 10:18:07.316701+00	All Ages	All Users	All Languages	All Regions	All Devices
11	Previsit Actions	ClipboardList	orange	previsit_actions_started	22671	18.00	27812	11.50	t	41	2026-04-24 10:18:07.316701+00	All Ages	All Users	All Languages	All Regions	All Devices
12	Previsit Actions	ClipboardList	orange	previsit_actions_completed	18903	15.00	21776	12.30	t	42	2026-04-24 10:18:07.316701+00	All Ages	All Users	All Languages	All Regions	All Devices
13	Postvisit Actions	CheckCircle2	emerald	postvisit_survey_submitted	28761	22.80	33442	8.40	t	50	2026-04-24 10:18:13.661261+00	All Ages	All Users	All Languages	All Regions	All Devices
14	Postvisit Actions	CheckCircle2	emerald	postvisit_feedback_given	14221	11.30	15987	6.20	t	51	2026-04-24 10:18:13.661261+00	All Ages	All Users	All Languages	All Regions	All Devices
15	Telehealth / Video Visits	Video	indigo	video_visit_joined	16842	13.40	18765	9.10	t	60	2026-04-24 10:18:13.661261+00	All Ages	All Users	All Languages	All Regions	All Devices
16	Telehealth / Video Visits	Video	indigo	video_visit_ended	15901	12.60	17002	8.80	t	61	2026-04-24 10:18:13.661261+00	All Ages	All Users	All Languages	All Regions	All Devices
17	Communication	MessageSquare	teal	message_sent	15432	12.20	17892	7.20	t	70	2026-04-24 10:18:13.661261+00	All Ages	All Users	All Languages	All Regions	All Devices
18	Communication	MessageSquare	teal	message_read	30221	24.00	41223	10.30	t	71	2026-04-24 10:18:13.661261+00	All Ages	All Users	All Languages	All Regions	All Devices
19	Prescription Management	Pill	lime	medication_refill_requested	19876	15.80	21456	8.60	t	80	2026-04-24 10:18:13.661261+00	All Ages	All Users	All Languages	All Regions	All Devices
20	Prescription Management	Pill	lime	prescription_viewed	42311	33.60	51098	9.20	t	81	2026-04-24 10:18:13.661261+00	All Ages	All Users	All Languages	All Regions	All Devices
24	Appointments	Calendar	rose	appointment_noshow	2561	4.20	2545	4.20	t	34	2026-04-27 02:28:46.892+00	All Ages	All Users	All Languages	All Regions	All Devices
\.


--
-- Data for Name: funnel_steps; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".funnel_steps (id, step_order, step_name, users, dropoff_pct, created_at, age, time_since_signup, language, region, device) FROM stdin;
1	1	App Launch	24500	0.00	2026-04-24 09:48:24.75376+00	All Ages	All Users	All Languages	All Regions	All Devices
2	2	Login Success	22150	9.60	2026-04-24 09:48:24.75376+00	All Ages	All Users	All Languages	All Regions	All Devices
3	3	Dashboard View	20840	5.90	2026-04-24 09:48:24.75376+00	All Ages	All Users	All Languages	All Regions	All Devices
4	4	Feature Selected	16420	21.20	2026-04-24 09:48:24.75376+00	All Ages	All Users	All Languages	All Regions	All Devices
5	5	Action Started	12380	24.60	2026-04-24 09:48:24.75376+00	All Ages	All Users	All Languages	All Regions	All Devices
6	6	Action Completed	9210	25.60	2026-04-24 09:48:24.75376+00	All Ages	All Users	All Languages	All Regions	All Devices
\.


--
-- Data for Name: saved_views; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".saved_views (id, user_id, name, config, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: user_journeys; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl; Owner: -
--

COPY "prj_5C-apTSR4fMl".user_journeys (id, path_steps, users, share_pct, avg_duration_seconds, conversion_rate, created_at, age, time_since_signup, language, region, device) FROM stdin;
1	{Login,Dashboard,"Health Records","Lab Results","Download PDF"}	4820	24.80	222	78.40	2026-04-24 09:48:24.652225+00	All Ages	All Users	All Languages	All Regions	All Devices
2	{Login,Appointments,"Book New","Select Provider",Confirm}	3612	18.70	178	65.20	2026-04-24 09:48:24.652225+00	All Ages	All Users	All Languages	All Regions	All Devices
3	{Login,Notifications,"Previsit Action","Complete Form"}	2780	14.30	251	71.90	2026-04-24 09:48:24.652225+00	All Ages	All Users	All Languages	All Regions	All Devices
4	{Login,Telehealth,"Join Call","Postvisit Summary"}	1864	9.60	1324	82.10	2026-04-24 09:48:24.652225+00	All Ages	All Users	All Languages	All Regions	All Devices
5	{Login,Messaging,"New Message",Send}	1592	8.20	108	54.70	2026-04-24 09:48:24.652225+00	All Ages	All Users	All Languages	All Regions	All Devices
6	{Login,Profile,"Edit Info",Save}	1104	5.70	82	91.30	2026-04-24 09:48:24.652225+00	All Ages	All Users	All Languages	All Regions	All Devices
7	{Login,Prescriptions,"Request Refill",Confirm}	986	5.10	130	68.50	2026-04-24 09:48:24.652225+00	All Ages	All Users	All Languages	All Regions	All Devices
\.


--
-- Data for Name: identities; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

COPY "prj_5C-apTSR4fMl_auth".identities (id, user_id, provider, identity_data, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: users; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

COPY "prj_5C-apTSR4fMl_auth".users (id, email, encrypted_password, email_confirmed_at, phone, created_at, updated_at, last_sign_in_at, raw_app_meta_data, raw_user_meta_data, is_anonymous, phone_confirmed_at, confirmation_token, confirmation_sent_at, recovery_token, recovery_sent_at) FROM stdin;
55dea979-62b8-4ed2-bf22-30f8e28a25f7	craig.macartney@sutherlandglobal.com	$2b$10$WoPIIj6FeWd5PkISu2lV5.swJkorqetumZy.pNLbEoP.G8Rret/Z6	2026-04-24 14:48:21.195+00	\N	2026-04-24 14:48:21.195+00	2026-04-24 14:48:21.195+00	\N	{}	{}	f	\N	\N	\N	\N	\N
d6391cef-e301-4d32-9e39-7187ac09ced2	shital.joshi@sutherland.com	$2b$10$6iATTdDFz.cRjtoCq28x6uwfj3q08JQ2FQmBOn6lLEfiOtAG3acXy	2026-05-13 12:31:31.864+00	\N	2026-05-13 12:31:31.864+00	2026-05-13 12:31:31.864+00	\N	{}	{}	f	\N	\N	\N	\N	\N
45b874dd-4e86-4abd-a511-8ac1f80763f9	william.moroz@sutherlandglobal.com	$2b$10$KfB/cZpINMllOUoJmRlUDuPHckLwrqTBAyXPMEO2fZ/vbYEowb.Y.	2026-04-24 12:55:12.477+00	\N	2026-04-24 12:55:12.477+00	2026-05-01 16:41:34.898+00	2026-05-01 16:41:34.898+00	{}	{}	f	\N	\N	\N	\N	\N
235fdfa1-2dd3-41e3-bb07-b429be6a6ae4	siva@baiondata.com	$2b$10$GVzMKcamSMB3z02z8tpX8uSM9j2aNiAAvdsqJYq3WLWQ8tHi3me3i	2026-04-24 05:54:12.465+00	\N	2026-04-24 05:54:12.465+00	2026-05-22 17:44:34.882+00	2026-05-22 17:44:34.882+00	{}	{}	f	\N	\N	\N	\N	\N
\.


--
-- Data for Name: buckets; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl_storage; Owner: -
--

COPY "prj_5C-apTSR4fMl_storage".buckets (id, name, public, created_at, updated_at, file_size_limit, allowed_mime_types) FROM stdin;
\.


--
-- Data for Name: objects; Type: TABLE DATA; Schema: prj_5C-apTSR4fMl_storage; Owner: -
--

COPY "prj_5C-apTSR4fMl_storage".objects (id, bucket_id, name, owner, created_at, updated_at, last_accessed_at, metadata, path_tokens, version) FROM stdin;
\.


--
-- Name: dropoff_screens_id_seq; Type: SEQUENCE SET; Schema: prj_5C-apTSR4fMl; Owner: -
--

SELECT pg_catalog.setval('"prj_5C-apTSR4fMl".dropoff_screens_id_seq', 6, true);


--
-- Name: feature_usage_id_seq; Type: SEQUENCE SET; Schema: prj_5C-apTSR4fMl; Owner: -
--

SELECT pg_catalog.setval('"prj_5C-apTSR4fMl".feature_usage_id_seq', 23, true);


--
-- Name: funnel_steps_id_seq; Type: SEQUENCE SET; Schema: prj_5C-apTSR4fMl; Owner: -
--

SELECT pg_catalog.setval('"prj_5C-apTSR4fMl".funnel_steps_id_seq', 6, true);


--
-- Name: user_journeys_id_seq; Type: SEQUENCE SET; Schema: prj_5C-apTSR4fMl; Owner: -
--

SELECT pg_catalog.setval('"prj_5C-apTSR4fMl".user_journeys_id_seq', 8, true);


--
-- Name: admin_profiles admin_profiles_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".admin_profiles
    ADD CONSTRAINT admin_profiles_pkey PRIMARY KEY (user_id);


--
-- Name: crm_appointments crm_appointments_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_appointments
    ADD CONSTRAINT crm_appointments_pkey PRIMARY KEY (id);


--
-- Name: crm_availability crm_availability_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_availability
    ADD CONSTRAINT crm_availability_pkey PRIMARY KEY (id);


--
-- Name: crm_calendar_members crm_calendar_members_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_calendar_members
    ADD CONSTRAINT crm_calendar_members_pkey PRIMARY KEY (id);


--
-- Name: crm_calendars crm_calendars_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_calendars
    ADD CONSTRAINT crm_calendars_pkey PRIMARY KEY (id);


--
-- Name: crm_calendly_connections crm_calendly_connections_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_calendly_connections
    ADD CONSTRAINT crm_calendly_connections_pkey PRIMARY KEY (id);


--
-- Name: crm_campaigns crm_campaigns_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_campaigns
    ADD CONSTRAINT crm_campaigns_pkey PRIMARY KEY (id);


--
-- Name: crm_contact_lists crm_contact_lists_contact_id_list_id_key; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_contact_lists
    ADD CONSTRAINT crm_contact_lists_contact_id_list_id_key UNIQUE (contact_id, list_id);


--
-- Name: crm_contact_lists crm_contact_lists_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_contact_lists
    ADD CONSTRAINT crm_contact_lists_pkey PRIMARY KEY (id);


--
-- Name: crm_contacts crm_contacts_email_key; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_contacts
    ADD CONSTRAINT crm_contacts_email_key UNIQUE (email);


--
-- Name: crm_contacts crm_contacts_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_contacts
    ADD CONSTRAINT crm_contacts_pkey PRIMARY KEY (id);


--
-- Name: crm_events crm_events_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_events
    ADD CONSTRAINT crm_events_pkey PRIMARY KEY (id);


--
-- Name: crm_flow_logs crm_flow_logs_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_flow_logs
    ADD CONSTRAINT crm_flow_logs_pkey PRIMARY KEY (id);


--
-- Name: crm_flow_step_queue crm_flow_step_queue_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_flow_step_queue
    ADD CONSTRAINT crm_flow_step_queue_pkey PRIMARY KEY (id);


--
-- Name: crm_flow_steps crm_flow_steps_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_flow_steps
    ADD CONSTRAINT crm_flow_steps_pkey PRIMARY KEY (id);


--
-- Name: crm_flows crm_flows_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_flows
    ADD CONSTRAINT crm_flows_pkey PRIMARY KEY (id);


--
-- Name: crm_goal_actions crm_goal_actions_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_goal_actions
    ADD CONSTRAINT crm_goal_actions_pkey PRIMARY KEY (id);


--
-- Name: crm_goal_contacts crm_goal_contacts_goal_id_contact_id_key; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_goal_contacts
    ADD CONSTRAINT crm_goal_contacts_goal_id_contact_id_key UNIQUE (goal_id, contact_id);


--
-- Name: crm_goal_contacts crm_goal_contacts_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_goal_contacts
    ADD CONSTRAINT crm_goal_contacts_pkey PRIMARY KEY (id);


--
-- Name: crm_goal_runs crm_goal_runs_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_goal_runs
    ADD CONSTRAINT crm_goal_runs_pkey PRIMARY KEY (id);


--
-- Name: crm_goal_work crm_goal_work_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_goal_work
    ADD CONSTRAINT crm_goal_work_pkey PRIMARY KEY (id);


--
-- Name: crm_goals crm_goals_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_goals
    ADD CONSTRAINT crm_goals_pkey PRIMARY KEY (id);


--
-- Name: crm_lists crm_lists_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_lists
    ADD CONSTRAINT crm_lists_pkey PRIMARY KEY (id);


--
-- Name: crm_sends crm_sends_idempotency_key_key; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_sends
    ADD CONSTRAINT crm_sends_idempotency_key_key UNIQUE (idempotency_key);


--
-- Name: crm_sends crm_sends_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_sends
    ADD CONSTRAINT crm_sends_pkey PRIMARY KEY (id);


--
-- Name: dropoff_screens dropoff_screens_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".dropoff_screens
    ADD CONSTRAINT dropoff_screens_pkey PRIMARY KEY (id);


--
-- Name: error_events error_events_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".error_events
    ADD CONSTRAINT error_events_pkey PRIMARY KEY (id);


--
-- Name: feature_usage feature_usage_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".feature_usage
    ADD CONSTRAINT feature_usage_pkey PRIMARY KEY (id);


--
-- Name: funnel_steps funnel_steps_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".funnel_steps
    ADD CONSTRAINT funnel_steps_pkey PRIMARY KEY (id);


--
-- Name: saved_views saved_views_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".saved_views
    ADD CONSTRAINT saved_views_pkey PRIMARY KEY (id);


--
-- Name: user_journeys user_journeys_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".user_journeys
    ADD CONSTRAINT user_journeys_pkey PRIMARY KEY (id);


--
-- Name: identities identities_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl_auth".identities
    ADD CONSTRAINT identities_pkey PRIMARY KEY (id);


--
-- Name: users users_email_key; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl_auth".users
    ADD CONSTRAINT users_email_key UNIQUE (email);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl_auth".users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: buckets buckets_name_key; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl_storage; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl_storage".buckets
    ADD CONSTRAINT buckets_name_key UNIQUE (name);


--
-- Name: buckets buckets_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl_storage; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl_storage".buckets
    ADD CONSTRAINT buckets_pkey PRIMARY KEY (id);


--
-- Name: objects objects_bucket_id_name_key; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl_storage; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl_storage".objects
    ADD CONSTRAINT objects_bucket_id_name_key UNIQUE (bucket_id, name);


--
-- Name: objects objects_pkey; Type: CONSTRAINT; Schema: prj_5C-apTSR4fMl_storage; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl_storage".objects
    ADD CONSTRAINT objects_pkey PRIMARY KEY (id);


--
-- Name: crm_calendar_members_calendar_user_unique; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE UNIQUE INDEX crm_calendar_members_calendar_user_unique ON "prj_5C-apTSR4fMl".crm_calendar_members USING btree (calendar_id, user_id);


--
-- Name: crm_calendars_slug_unique; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE UNIQUE INDEX crm_calendars_slug_unique ON "prj_5C-apTSR4fMl".crm_calendars USING btree (slug) WHERE (slug IS NOT NULL);


--
-- Name: crm_calendly_connections_user_uri_unique; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE UNIQUE INDEX crm_calendly_connections_user_uri_unique ON "prj_5C-apTSR4fMl".crm_calendly_connections USING btree (user_id, calendly_user_uri);


--
-- Name: crm_events_channel_event_type_created_idx; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX crm_events_channel_event_type_created_idx ON "prj_5C-apTSR4fMl".crm_events USING btree (channel, event_type, created_at DESC);


--
-- Name: crm_events_contact_channel_event_type_idx; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX crm_events_contact_channel_event_type_idx ON "prj_5C-apTSR4fMl".crm_events USING btree (contact_id, channel, event_type);


--
-- Name: idx_crm_appointments_assigned_user_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_appointments_assigned_user_id ON "prj_5C-apTSR4fMl".crm_appointments USING btree (assigned_user_id);


--
-- Name: idx_crm_appointments_calendar_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_appointments_calendar_id ON "prj_5C-apTSR4fMl".crm_appointments USING btree (calendar_id);


--
-- Name: idx_crm_appointments_contact_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_appointments_contact_id ON "prj_5C-apTSR4fMl".crm_appointments USING btree (contact_id);


--
-- Name: idx_crm_appointments_starts_at; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_appointments_starts_at ON "prj_5C-apTSR4fMl".crm_appointments USING btree (starts_at);


--
-- Name: idx_crm_appointments_status; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_appointments_status ON "prj_5C-apTSR4fMl".crm_appointments USING btree (status);


--
-- Name: idx_crm_availability_calendar_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_availability_calendar_id ON "prj_5C-apTSR4fMl".crm_availability USING btree (calendar_id);


--
-- Name: idx_crm_calendar_members_calendar_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_calendar_members_calendar_id ON "prj_5C-apTSR4fMl".crm_calendar_members USING btree (calendar_id);


--
-- Name: idx_crm_calendar_members_user_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_calendar_members_user_id ON "prj_5C-apTSR4fMl".crm_calendar_members USING btree (user_id);


--
-- Name: idx_crm_calendars_calendly_connection; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_calendars_calendly_connection ON "prj_5C-apTSR4fMl".crm_calendars USING btree (calendly_connection_id) WHERE (calendly_connection_id IS NOT NULL);


--
-- Name: idx_crm_calendars_is_active; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_calendars_is_active ON "prj_5C-apTSR4fMl".crm_calendars USING btree (is_active);


--
-- Name: idx_crm_calendars_owner_user_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_calendars_owner_user_id ON "prj_5C-apTSR4fMl".crm_calendars USING btree (owner_user_id);


--
-- Name: idx_crm_calendly_connections_user_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_calendly_connections_user_id ON "prj_5C-apTSR4fMl".crm_calendly_connections USING btree (user_id);


--
-- Name: idx_crm_campaigns_created_at; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_campaigns_created_at ON "prj_5C-apTSR4fMl".crm_campaigns USING btree (created_at);


--
-- Name: idx_crm_campaigns_goal_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_campaigns_goal_id ON "prj_5C-apTSR4fMl".crm_campaigns USING btree (goal_id);


--
-- Name: idx_crm_campaigns_status; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_campaigns_status ON "prj_5C-apTSR4fMl".crm_campaigns USING btree (status);


--
-- Name: idx_crm_contact_lists_contact_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_contact_lists_contact_id ON "prj_5C-apTSR4fMl".crm_contact_lists USING btree (contact_id);


--
-- Name: idx_crm_contact_lists_list_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_contact_lists_list_id ON "prj_5C-apTSR4fMl".crm_contact_lists USING btree (list_id);


--
-- Name: idx_crm_contacts_created_at; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_contacts_created_at ON "prj_5C-apTSR4fMl".crm_contacts USING btree (created_at);


--
-- Name: idx_crm_contacts_email; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE UNIQUE INDEX idx_crm_contacts_email ON "prj_5C-apTSR4fMl".crm_contacts USING btree (email);


--
-- Name: idx_crm_contacts_purchased_product_ids; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_contacts_purchased_product_ids ON "prj_5C-apTSR4fMl".crm_contacts USING gin (purchased_product_ids);


--
-- Name: idx_crm_contacts_purchased_product_names; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_contacts_purchased_product_names ON "prj_5C-apTSR4fMl".crm_contacts USING gin (purchased_product_names);


--
-- Name: idx_crm_contacts_source; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_contacts_source ON "prj_5C-apTSR4fMl".crm_contacts USING btree (source);


--
-- Name: idx_crm_contacts_subscribed; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_contacts_subscribed ON "prj_5C-apTSR4fMl".crm_contacts USING btree (subscribed);


--
-- Name: idx_crm_contacts_tags; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_contacts_tags ON "prj_5C-apTSR4fMl".crm_contacts USING gin (tags);


--
-- Name: idx_crm_events_campaign_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_events_campaign_id ON "prj_5C-apTSR4fMl".crm_events USING btree (campaign_id);


--
-- Name: idx_crm_events_channel; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_events_channel ON "prj_5C-apTSR4fMl".crm_events USING btree (channel);


--
-- Name: idx_crm_events_contact_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_events_contact_id ON "prj_5C-apTSR4fMl".crm_events USING btree (contact_id);


--
-- Name: idx_crm_events_created_at; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_events_created_at ON "prj_5C-apTSR4fMl".crm_events USING btree (created_at);


--
-- Name: idx_crm_events_event_key; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE UNIQUE INDEX idx_crm_events_event_key ON "prj_5C-apTSR4fMl".crm_events USING btree (event_key) WHERE (event_key IS NOT NULL);


--
-- Name: idx_crm_events_event_type; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_events_event_type ON "prj_5C-apTSR4fMl".crm_events USING btree (event_type);


--
-- Name: idx_crm_events_goal_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_events_goal_id ON "prj_5C-apTSR4fMl".crm_events USING btree (goal_id);


--
-- Name: idx_crm_events_send_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_events_send_id ON "prj_5C-apTSR4fMl".crm_events USING btree (send_id);


--
-- Name: idx_crm_flow_logs_contact_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_flow_logs_contact_id ON "prj_5C-apTSR4fMl".crm_flow_logs USING btree (contact_id);


--
-- Name: idx_crm_flow_logs_created_at; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_flow_logs_created_at ON "prj_5C-apTSR4fMl".crm_flow_logs USING btree (created_at);


--
-- Name: idx_crm_flow_logs_flow_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_flow_logs_flow_id ON "prj_5C-apTSR4fMl".crm_flow_logs USING btree (flow_id);


--
-- Name: idx_crm_flow_step_queue_due; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_flow_step_queue_due ON "prj_5C-apTSR4fMl".crm_flow_step_queue USING btree (run_at) WHERE ((finished_at IS NULL) AND (attempts < max_attempts));


--
-- Name: idx_crm_flow_steps_flow_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_flow_steps_flow_id ON "prj_5C-apTSR4fMl".crm_flow_steps USING btree (flow_id);


--
-- Name: idx_crm_flows_goal_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_flows_goal_id ON "prj_5C-apTSR4fMl".crm_flows USING btree (goal_id);


--
-- Name: idx_crm_flows_is_active; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_flows_is_active ON "prj_5C-apTSR4fMl".crm_flows USING btree (is_active);


--
-- Name: idx_crm_flows_trigger_type; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_flows_trigger_type ON "prj_5C-apTSR4fMl".crm_flows USING btree (trigger_type);


--
-- Name: idx_crm_goal_actions_goal_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_goal_actions_goal_id ON "prj_5C-apTSR4fMl".crm_goal_actions USING btree (goal_id);


--
-- Name: idx_crm_goal_contacts_contact_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_goal_contacts_contact_id ON "prj_5C-apTSR4fMl".crm_goal_contacts USING btree (contact_id);


--
-- Name: idx_crm_goal_contacts_goal_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_goal_contacts_goal_id ON "prj_5C-apTSR4fMl".crm_goal_contacts USING btree (goal_id);


--
-- Name: idx_crm_goal_contacts_status; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_goal_contacts_status ON "prj_5C-apTSR4fMl".crm_goal_contacts USING btree (status);


--
-- Name: idx_crm_goal_runs_goal_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_goal_runs_goal_id ON "prj_5C-apTSR4fMl".crm_goal_runs USING btree (goal_id);


--
-- Name: idx_crm_goal_work_due; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_goal_work_due ON "prj_5C-apTSR4fMl".crm_goal_work USING btree (not_before) WHERE ((finished_at IS NULL) AND (attempts < max_attempts));


--
-- Name: idx_crm_goals_status; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_goals_status ON "prj_5C-apTSR4fMl".crm_goals USING btree (status);


--
-- Name: idx_crm_lists_goal_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_lists_goal_id ON "prj_5C-apTSR4fMl".crm_lists USING btree (goal_id);


--
-- Name: idx_crm_sends_campaign_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_sends_campaign_id ON "prj_5C-apTSR4fMl".crm_sends USING btree (campaign_id);


--
-- Name: idx_crm_sends_contact_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_sends_contact_id ON "prj_5C-apTSR4fMl".crm_sends USING btree (contact_id);


--
-- Name: idx_crm_sends_goal_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_sends_goal_id ON "prj_5C-apTSR4fMl".crm_sends USING btree (goal_id);


--
-- Name: idx_crm_sends_in_reply_to; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_sends_in_reply_to ON "prj_5C-apTSR4fMl".crm_sends USING btree (in_reply_to);


--
-- Name: idx_crm_sends_mailgun_message_id; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_sends_mailgun_message_id ON "prj_5C-apTSR4fMl".crm_sends USING btree (mailgun_message_id);


--
-- Name: idx_crm_sends_status; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_crm_sends_status ON "prj_5C-apTSR4fMl".crm_sends USING btree (status);


--
-- Name: idx_dropoff_screens_pct; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_dropoff_screens_pct ON "prj_5C-apTSR4fMl".dropoff_screens USING btree (dropoff_pct DESC);


--
-- Name: idx_error_events_device; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_error_events_device ON "prj_5C-apTSR4fMl".error_events USING btree (device);


--
-- Name: idx_error_events_region; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_error_events_region ON "prj_5C-apTSR4fMl".error_events USING btree (region);


--
-- Name: idx_error_events_timestamp; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_error_events_timestamp ON "prj_5C-apTSR4fMl".error_events USING btree ("timestamp" DESC);


--
-- Name: idx_error_events_type; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_error_events_type ON "prj_5C-apTSR4fMl".error_events USING btree (type);


--
-- Name: idx_feature_usage_group; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_feature_usage_group ON "prj_5C-apTSR4fMl".feature_usage USING btree (group_name);


--
-- Name: idx_feature_usage_sort; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_feature_usage_sort ON "prj_5C-apTSR4fMl".feature_usage USING btree (sort_order);


--
-- Name: idx_funnel_steps_order; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_funnel_steps_order ON "prj_5C-apTSR4fMl".funnel_steps USING btree (step_order);


--
-- Name: idx_user_journeys_conv; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_user_journeys_conv ON "prj_5C-apTSR4fMl".user_journeys USING btree (conversion_rate DESC);


--
-- Name: idx_user_journeys_users; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX idx_user_journeys_users ON "prj_5C-apTSR4fMl".user_journeys USING btree (users DESC);


--
-- Name: saved_views_user_id_idx; Type: INDEX; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE INDEX saved_views_user_id_idx ON "prj_5C-apTSR4fMl".saved_views USING btree (user_id);


--
-- Name: idx_identities_user_id; Type: INDEX; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE INDEX idx_identities_user_id ON "prj_5C-apTSR4fMl_auth".identities USING btree (user_id);


--
-- Name: crm_appointments crm_appointments_calendar_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_appointments
    ADD CONSTRAINT crm_appointments_calendar_id_fkey FOREIGN KEY (calendar_id) REFERENCES "prj_5C-apTSR4fMl".crm_calendars(id) ON DELETE CASCADE;


--
-- Name: crm_appointments crm_appointments_contact_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_appointments
    ADD CONSTRAINT crm_appointments_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES "prj_5C-apTSR4fMl".crm_contacts(id) ON DELETE SET NULL;


--
-- Name: crm_availability crm_availability_calendar_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_availability
    ADD CONSTRAINT crm_availability_calendar_id_fkey FOREIGN KEY (calendar_id) REFERENCES "prj_5C-apTSR4fMl".crm_calendars(id) ON DELETE CASCADE;


--
-- Name: crm_calendar_members crm_calendar_members_calendar_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_calendar_members
    ADD CONSTRAINT crm_calendar_members_calendar_id_fkey FOREIGN KEY (calendar_id) REFERENCES "prj_5C-apTSR4fMl".crm_calendars(id) ON DELETE CASCADE;


--
-- Name: crm_calendars crm_calendars_calendly_connection_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_calendars
    ADD CONSTRAINT crm_calendars_calendly_connection_id_fkey FOREIGN KEY (calendly_connection_id) REFERENCES "prj_5C-apTSR4fMl".crm_calendly_connections(id) ON DELETE SET NULL;


--
-- Name: crm_campaigns crm_campaigns_list_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_campaigns
    ADD CONSTRAINT crm_campaigns_list_id_fkey FOREIGN KEY (list_id) REFERENCES "prj_5C-apTSR4fMl".crm_lists(id) ON DELETE SET NULL;


--
-- Name: crm_contact_lists crm_contact_lists_contact_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_contact_lists
    ADD CONSTRAINT crm_contact_lists_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES "prj_5C-apTSR4fMl".crm_contacts(id) ON DELETE CASCADE;


--
-- Name: crm_contact_lists crm_contact_lists_list_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_contact_lists
    ADD CONSTRAINT crm_contact_lists_list_id_fkey FOREIGN KEY (list_id) REFERENCES "prj_5C-apTSR4fMl".crm_lists(id) ON DELETE CASCADE;


--
-- Name: crm_events crm_events_campaign_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_events
    ADD CONSTRAINT crm_events_campaign_id_fkey FOREIGN KEY (campaign_id) REFERENCES "prj_5C-apTSR4fMl".crm_campaigns(id) ON DELETE CASCADE;


--
-- Name: crm_events crm_events_contact_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_events
    ADD CONSTRAINT crm_events_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES "prj_5C-apTSR4fMl".crm_contacts(id) ON DELETE CASCADE;


--
-- Name: crm_flow_logs crm_flow_logs_contact_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_flow_logs
    ADD CONSTRAINT crm_flow_logs_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES "prj_5C-apTSR4fMl".crm_contacts(id) ON DELETE CASCADE;


--
-- Name: crm_flow_logs crm_flow_logs_flow_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_flow_logs
    ADD CONSTRAINT crm_flow_logs_flow_id_fkey FOREIGN KEY (flow_id) REFERENCES "prj_5C-apTSR4fMl".crm_flows(id) ON DELETE CASCADE;


--
-- Name: crm_flow_logs crm_flow_logs_step_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_flow_logs
    ADD CONSTRAINT crm_flow_logs_step_id_fkey FOREIGN KEY (step_id) REFERENCES "prj_5C-apTSR4fMl".crm_flow_steps(id) ON DELETE SET NULL;


--
-- Name: crm_flow_step_queue crm_flow_step_queue_contact_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_flow_step_queue
    ADD CONSTRAINT crm_flow_step_queue_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES "prj_5C-apTSR4fMl".crm_contacts(id) ON DELETE CASCADE;


--
-- Name: crm_flow_step_queue crm_flow_step_queue_flow_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_flow_step_queue
    ADD CONSTRAINT crm_flow_step_queue_flow_id_fkey FOREIGN KEY (flow_id) REFERENCES "prj_5C-apTSR4fMl".crm_flows(id) ON DELETE CASCADE;


--
-- Name: crm_flow_steps crm_flow_steps_flow_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_flow_steps
    ADD CONSTRAINT crm_flow_steps_flow_id_fkey FOREIGN KEY (flow_id) REFERENCES "prj_5C-apTSR4fMl".crm_flows(id) ON DELETE CASCADE;


--
-- Name: crm_goal_actions crm_goal_actions_goal_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_goal_actions
    ADD CONSTRAINT crm_goal_actions_goal_id_fkey FOREIGN KEY (goal_id) REFERENCES "prj_5C-apTSR4fMl".crm_goals(id) ON DELETE CASCADE;


--
-- Name: crm_goal_contacts crm_goal_contacts_contact_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_goal_contacts
    ADD CONSTRAINT crm_goal_contacts_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES "prj_5C-apTSR4fMl".crm_contacts(id) ON DELETE CASCADE;


--
-- Name: crm_goal_contacts crm_goal_contacts_goal_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_goal_contacts
    ADD CONSTRAINT crm_goal_contacts_goal_id_fkey FOREIGN KEY (goal_id) REFERENCES "prj_5C-apTSR4fMl".crm_goals(id) ON DELETE CASCADE;


--
-- Name: crm_goal_runs crm_goal_runs_goal_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_goal_runs
    ADD CONSTRAINT crm_goal_runs_goal_id_fkey FOREIGN KEY (goal_id) REFERENCES "prj_5C-apTSR4fMl".crm_goals(id) ON DELETE CASCADE;


--
-- Name: crm_goal_work crm_goal_work_goal_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_goal_work
    ADD CONSTRAINT crm_goal_work_goal_id_fkey FOREIGN KEY (goal_id) REFERENCES "prj_5C-apTSR4fMl".crm_goals(id) ON DELETE CASCADE;


--
-- Name: crm_sends crm_sends_campaign_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_sends
    ADD CONSTRAINT crm_sends_campaign_id_fkey FOREIGN KEY (campaign_id) REFERENCES "prj_5C-apTSR4fMl".crm_campaigns(id) ON DELETE SET NULL;


--
-- Name: crm_sends crm_sends_contact_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_sends
    ADD CONSTRAINT crm_sends_contact_id_fkey FOREIGN KEY (contact_id) REFERENCES "prj_5C-apTSR4fMl".crm_contacts(id) ON DELETE CASCADE;


--
-- Name: crm_sends crm_sends_flow_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_sends
    ADD CONSTRAINT crm_sends_flow_id_fkey FOREIGN KEY (flow_id) REFERENCES "prj_5C-apTSR4fMl".crm_flows(id) ON DELETE SET NULL;


--
-- Name: crm_sends crm_sends_goal_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".crm_sends
    ADD CONSTRAINT crm_sends_goal_id_fkey FOREIGN KEY (goal_id) REFERENCES "prj_5C-apTSR4fMl".crm_goals(id) ON DELETE SET NULL;


--
-- Name: saved_views saved_views_user_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl".saved_views
    ADD CONSTRAINT saved_views_user_id_fkey FOREIGN KEY (user_id) REFERENCES "prj_5C-apTSR4fMl_auth".users(id) ON DELETE CASCADE;


--
-- Name: identities identities_user_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl_auth".identities
    ADD CONSTRAINT identities_user_id_fkey FOREIGN KEY (user_id) REFERENCES "prj_5C-apTSR4fMl_auth".users(id) ON DELETE CASCADE;


--
-- Name: objects objects_bucket_id_fkey; Type: FK CONSTRAINT; Schema: prj_5C-apTSR4fMl_storage; Owner: -
--

ALTER TABLE ONLY "prj_5C-apTSR4fMl_storage".objects
    ADD CONSTRAINT objects_bucket_id_fkey FOREIGN KEY (bucket_id) REFERENCES "prj_5C-apTSR4fMl_storage".buckets(id) ON DELETE CASCADE;


--
-- Name: crm_appointments CRM appointments deletable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM appointments deletable" ON "prj_5C-apTSR4fMl".crm_appointments FOR DELETE USING (true);


--
-- Name: crm_appointments CRM appointments insertable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM appointments insertable" ON "prj_5C-apTSR4fMl".crm_appointments FOR INSERT WITH CHECK (true);


--
-- Name: crm_appointments CRM appointments readable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM appointments readable" ON "prj_5C-apTSR4fMl".crm_appointments FOR SELECT USING (true);


--
-- Name: crm_appointments CRM appointments updatable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM appointments updatable" ON "prj_5C-apTSR4fMl".crm_appointments FOR UPDATE USING (true);


--
-- Name: crm_availability CRM availability deletable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM availability deletable" ON "prj_5C-apTSR4fMl".crm_availability FOR DELETE USING (true);


--
-- Name: crm_availability CRM availability insertable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM availability insertable" ON "prj_5C-apTSR4fMl".crm_availability FOR INSERT WITH CHECK (true);


--
-- Name: crm_availability CRM availability readable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM availability readable" ON "prj_5C-apTSR4fMl".crm_availability FOR SELECT USING (true);


--
-- Name: crm_availability CRM availability updatable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM availability updatable" ON "prj_5C-apTSR4fMl".crm_availability FOR UPDATE USING (true);


--
-- Name: crm_calendar_members CRM calendar members deletable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM calendar members deletable" ON "prj_5C-apTSR4fMl".crm_calendar_members FOR DELETE USING (true);


--
-- Name: crm_calendar_members CRM calendar members insertable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM calendar members insertable" ON "prj_5C-apTSR4fMl".crm_calendar_members FOR INSERT WITH CHECK (true);


--
-- Name: crm_calendar_members CRM calendar members readable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM calendar members readable" ON "prj_5C-apTSR4fMl".crm_calendar_members FOR SELECT USING (true);


--
-- Name: crm_calendar_members CRM calendar members updatable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM calendar members updatable" ON "prj_5C-apTSR4fMl".crm_calendar_members FOR UPDATE USING (true);


--
-- Name: crm_calendars CRM calendars deletable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM calendars deletable" ON "prj_5C-apTSR4fMl".crm_calendars FOR DELETE USING (true);


--
-- Name: crm_calendars CRM calendars insertable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM calendars insertable" ON "prj_5C-apTSR4fMl".crm_calendars FOR INSERT WITH CHECK (true);


--
-- Name: crm_calendars CRM calendars readable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM calendars readable" ON "prj_5C-apTSR4fMl".crm_calendars FOR SELECT USING (true);


--
-- Name: crm_calendars CRM calendars updatable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM calendars updatable" ON "prj_5C-apTSR4fMl".crm_calendars FOR UPDATE USING (true);


--
-- Name: crm_campaigns CRM campaigns deletable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM campaigns deletable" ON "prj_5C-apTSR4fMl".crm_campaigns FOR DELETE USING (true);


--
-- Name: crm_campaigns CRM campaigns insertable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM campaigns insertable" ON "prj_5C-apTSR4fMl".crm_campaigns FOR INSERT WITH CHECK (true);


--
-- Name: crm_campaigns CRM campaigns readable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM campaigns readable" ON "prj_5C-apTSR4fMl".crm_campaigns FOR SELECT USING (true);


--
-- Name: crm_campaigns CRM campaigns updatable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM campaigns updatable" ON "prj_5C-apTSR4fMl".crm_campaigns FOR UPDATE USING (true);


--
-- Name: crm_contact_lists CRM contact lists deletable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM contact lists deletable" ON "prj_5C-apTSR4fMl".crm_contact_lists FOR DELETE USING (true);


--
-- Name: crm_contact_lists CRM contact lists insertable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM contact lists insertable" ON "prj_5C-apTSR4fMl".crm_contact_lists FOR INSERT WITH CHECK (true);


--
-- Name: crm_contact_lists CRM contact lists readable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM contact lists readable" ON "prj_5C-apTSR4fMl".crm_contact_lists FOR SELECT USING (true);


--
-- Name: crm_contacts CRM contacts deletable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM contacts deletable" ON "prj_5C-apTSR4fMl".crm_contacts FOR DELETE USING (true);


--
-- Name: crm_contacts CRM contacts insertable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM contacts insertable" ON "prj_5C-apTSR4fMl".crm_contacts FOR INSERT WITH CHECK (true);


--
-- Name: crm_contacts CRM contacts readable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM contacts readable" ON "prj_5C-apTSR4fMl".crm_contacts FOR SELECT USING (true);


--
-- Name: crm_contacts CRM contacts updatable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM contacts updatable" ON "prj_5C-apTSR4fMl".crm_contacts FOR UPDATE USING (true);


--
-- Name: crm_events CRM events insertable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM events insertable" ON "prj_5C-apTSR4fMl".crm_events FOR INSERT WITH CHECK (true);


--
-- Name: crm_events CRM events readable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM events readable" ON "prj_5C-apTSR4fMl".crm_events FOR SELECT USING (true);


--
-- Name: crm_flow_logs CRM flow logs insertable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM flow logs insertable" ON "prj_5C-apTSR4fMl".crm_flow_logs FOR INSERT WITH CHECK (true);


--
-- Name: crm_flow_logs CRM flow logs readable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM flow logs readable" ON "prj_5C-apTSR4fMl".crm_flow_logs FOR SELECT USING (true);


--
-- Name: crm_flow_step_queue CRM flow queue deletable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM flow queue deletable" ON "prj_5C-apTSR4fMl".crm_flow_step_queue FOR DELETE USING (true);


--
-- Name: crm_flow_step_queue CRM flow queue insertable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM flow queue insertable" ON "prj_5C-apTSR4fMl".crm_flow_step_queue FOR INSERT WITH CHECK (true);


--
-- Name: crm_flow_step_queue CRM flow queue readable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM flow queue readable" ON "prj_5C-apTSR4fMl".crm_flow_step_queue FOR SELECT USING (true);


--
-- Name: crm_flow_step_queue CRM flow queue updatable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM flow queue updatable" ON "prj_5C-apTSR4fMl".crm_flow_step_queue FOR UPDATE USING (true);


--
-- Name: crm_flow_steps CRM flow steps deletable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM flow steps deletable" ON "prj_5C-apTSR4fMl".crm_flow_steps FOR DELETE USING (true);


--
-- Name: crm_flow_steps CRM flow steps insertable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM flow steps insertable" ON "prj_5C-apTSR4fMl".crm_flow_steps FOR INSERT WITH CHECK (true);


--
-- Name: crm_flow_steps CRM flow steps readable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM flow steps readable" ON "prj_5C-apTSR4fMl".crm_flow_steps FOR SELECT USING (true);


--
-- Name: crm_flow_steps CRM flow steps updatable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM flow steps updatable" ON "prj_5C-apTSR4fMl".crm_flow_steps FOR UPDATE USING (true);


--
-- Name: crm_flows CRM flows deletable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM flows deletable" ON "prj_5C-apTSR4fMl".crm_flows FOR DELETE USING (true);


--
-- Name: crm_flows CRM flows insertable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM flows insertable" ON "prj_5C-apTSR4fMl".crm_flows FOR INSERT WITH CHECK (true);


--
-- Name: crm_flows CRM flows readable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM flows readable" ON "prj_5C-apTSR4fMl".crm_flows FOR SELECT USING (true);


--
-- Name: crm_flows CRM flows updatable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM flows updatable" ON "prj_5C-apTSR4fMl".crm_flows FOR UPDATE USING (true);


--
-- Name: crm_goal_actions CRM goal actions all; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM goal actions all" ON "prj_5C-apTSR4fMl".crm_goal_actions USING (true) WITH CHECK (true);


--
-- Name: crm_goal_contacts CRM goal contacts all; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM goal contacts all" ON "prj_5C-apTSR4fMl".crm_goal_contacts USING (true) WITH CHECK (true);


--
-- Name: crm_goal_runs CRM goal runs all; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM goal runs all" ON "prj_5C-apTSR4fMl".crm_goal_runs USING (true) WITH CHECK (true);


--
-- Name: crm_goal_work CRM goal work all; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM goal work all" ON "prj_5C-apTSR4fMl".crm_goal_work USING (true) WITH CHECK (true);


--
-- Name: crm_goals CRM goals all; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM goals all" ON "prj_5C-apTSR4fMl".crm_goals USING (true) WITH CHECK (true);


--
-- Name: crm_lists CRM lists deletable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM lists deletable" ON "prj_5C-apTSR4fMl".crm_lists FOR DELETE USING (true);


--
-- Name: crm_lists CRM lists insertable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM lists insertable" ON "prj_5C-apTSR4fMl".crm_lists FOR INSERT WITH CHECK (true);


--
-- Name: crm_lists CRM lists readable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM lists readable" ON "prj_5C-apTSR4fMl".crm_lists FOR SELECT USING (true);


--
-- Name: crm_lists CRM lists updatable; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM lists updatable" ON "prj_5C-apTSR4fMl".crm_lists FOR UPDATE USING (true);


--
-- Name: crm_sends CRM sends all; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "CRM sends all" ON "prj_5C-apTSR4fMl".crm_sends USING (true) WITH CHECK (true);


--
-- Name: crm_calendly_connections Calendly connections service only; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "Calendly connections service only" ON "prj_5C-apTSR4fMl".crm_calendly_connections USING (false) WITH CHECK (false);


--
-- Name: saved_views Users can delete their own views; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "Users can delete their own views" ON "prj_5C-apTSR4fMl".saved_views FOR DELETE USING (((NULLIF(current_setting('request.jwt.claim.sub'::text, true), ''::text))::uuid = user_id));


--
-- Name: saved_views Users can insert their own views; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "Users can insert their own views" ON "prj_5C-apTSR4fMl".saved_views FOR INSERT WITH CHECK (((NULLIF(current_setting('request.jwt.claim.sub'::text, true), ''::text))::uuid = user_id));


--
-- Name: saved_views Users can update their own views; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "Users can update their own views" ON "prj_5C-apTSR4fMl".saved_views FOR UPDATE USING (((NULLIF(current_setting('request.jwt.claim.sub'::text, true), ''::text))::uuid = user_id));


--
-- Name: saved_views Users can view their own views; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY "Users can view their own views" ON "prj_5C-apTSR4fMl".saved_views FOR SELECT USING (((NULLIF(current_setting('request.jwt.claim.sub'::text, true), ''::text))::uuid = user_id));


--
-- Name: admin_profiles; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".admin_profiles ENABLE ROW LEVEL SECURITY;

--
-- Name: dropoff_screens admins_read_dropoff_screens; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY admins_read_dropoff_screens ON "prj_5C-apTSR4fMl".dropoff_screens FOR SELECT USING ((EXISTS ( SELECT 1
   FROM "prj_5C-apTSR4fMl".admin_profiles
  WHERE ((admin_profiles.user_id = (NULLIF(current_setting('request.jwt.claim.sub'::text, true), ''::text))::uuid) AND (admin_profiles.is_admin = true)))));


--
-- Name: error_events admins_read_error_events; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY admins_read_error_events ON "prj_5C-apTSR4fMl".error_events FOR SELECT USING ((( SELECT count(*) AS count
   FROM "prj_5C-apTSR4fMl".admin_profiles
  WHERE ((admin_profiles.user_id = (NULLIF(current_setting('request.jwt.claim.sub'::text, true), ''::text))::uuid) AND (admin_profiles.is_admin = true))) > 0));


--
-- Name: feature_usage admins_read_feature_usage; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY admins_read_feature_usage ON "prj_5C-apTSR4fMl".feature_usage FOR SELECT USING ((EXISTS ( SELECT 1
   FROM "prj_5C-apTSR4fMl".admin_profiles
  WHERE ((admin_profiles.user_id = (NULLIF(current_setting('request.jwt.claim.sub'::text, true), ''::text))::uuid) AND (admin_profiles.is_admin = true)))));


--
-- Name: funnel_steps admins_read_funnel_steps; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY admins_read_funnel_steps ON "prj_5C-apTSR4fMl".funnel_steps FOR SELECT USING ((EXISTS ( SELECT 1
   FROM "prj_5C-apTSR4fMl".admin_profiles
  WHERE ((admin_profiles.user_id = (NULLIF(current_setting('request.jwt.claim.sub'::text, true), ''::text))::uuid) AND (admin_profiles.is_admin = true)))));


--
-- Name: user_journeys admins_read_user_journeys; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY admins_read_user_journeys ON "prj_5C-apTSR4fMl".user_journeys FOR SELECT USING ((EXISTS ( SELECT 1
   FROM "prj_5C-apTSR4fMl".admin_profiles
  WHERE ((admin_profiles.user_id = (NULLIF(current_setting('request.jwt.claim.sub'::text, true), ''::text))::uuid) AND (admin_profiles.is_admin = true)))));


--
-- Name: admin_profiles admins_self_read; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY admins_self_read ON "prj_5C-apTSR4fMl".admin_profiles FOR SELECT USING ((user_id = (NULLIF(current_setting('request.jwt.claim.sub'::text, true), ''::text))::uuid));


--
-- Name: crm_appointments; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_appointments ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_availability; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_availability ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_calendar_members; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_calendar_members ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_calendars; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_calendars ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_calendly_connections; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_calendly_connections ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_campaigns; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_campaigns ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_contact_lists; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_contact_lists ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_contacts; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_contacts ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_events; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_events ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_flow_logs; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_flow_logs ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_flow_step_queue; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_flow_step_queue ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_flow_steps; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_flow_steps ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_flows; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_flows ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_goal_actions; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_goal_actions ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_goal_contacts; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_goal_contacts ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_goal_runs; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_goal_runs ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_goal_work; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_goal_work ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_goals; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_goals ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_lists; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_lists ENABLE ROW LEVEL SECURITY;

--
-- Name: crm_sends; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".crm_sends ENABLE ROW LEVEL SECURITY;

--
-- Name: dropoff_screens; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".dropoff_screens ENABLE ROW LEVEL SECURITY;

--
-- Name: error_events; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".error_events ENABLE ROW LEVEL SECURITY;

--
-- Name: feature_usage; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".feature_usage ENABLE ROW LEVEL SECURITY;

--
-- Name: funnel_steps; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".funnel_steps ENABLE ROW LEVEL SECURITY;

--
-- Name: saved_views; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".saved_views ENABLE ROW LEVEL SECURITY;

--
-- Name: admin_profiles self_insert_admin; Type: POLICY; Schema: prj_5C-apTSR4fMl; Owner: -
--

CREATE POLICY self_insert_admin ON "prj_5C-apTSR4fMl".admin_profiles FOR INSERT WITH CHECK ((user_id = (NULLIF(current_setting('request.jwt.claim.sub'::text, true), ''::text))::uuid));


--
-- Name: user_journeys; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl".user_journeys ENABLE ROW LEVEL SECURITY;

--
-- Name: users Admin can delete all users; Type: POLICY; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE POLICY "Admin can delete all users" ON "prj_5C-apTSR4fMl_auth".users FOR DELETE TO "prj_5C-apTSR4fMl_role" USING (true);


--
-- Name: identities Admin can delete identities; Type: POLICY; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE POLICY "Admin can delete identities" ON "prj_5C-apTSR4fMl_auth".identities FOR DELETE TO "prj_5C-apTSR4fMl_role" USING (true);


--
-- Name: users Admin can insert users; Type: POLICY; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE POLICY "Admin can insert users" ON "prj_5C-apTSR4fMl_auth".users FOR INSERT TO "prj_5C-apTSR4fMl_role" WITH CHECK (true);


--
-- Name: users Admin can update all users; Type: POLICY; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE POLICY "Admin can update all users" ON "prj_5C-apTSR4fMl_auth".users FOR UPDATE TO "prj_5C-apTSR4fMl_role" USING (true);


--
-- Name: users Admin can view all users; Type: POLICY; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE POLICY "Admin can view all users" ON "prj_5C-apTSR4fMl_auth".users FOR SELECT TO "prj_5C-apTSR4fMl_role" USING (true);


--
-- Name: identities Users can delete own identities; Type: POLICY; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE POLICY "Users can delete own identities" ON "prj_5C-apTSR4fMl_auth".identities FOR DELETE USING ((user_id = "prj_5C-apTSR4fMl_auth".auth_uid()));


--
-- Name: users Users can delete own profile; Type: POLICY; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE POLICY "Users can delete own profile" ON "prj_5C-apTSR4fMl_auth".users FOR DELETE USING ((id = "prj_5C-apTSR4fMl_auth".auth_uid()));


--
-- Name: identities Users can insert own identities; Type: POLICY; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE POLICY "Users can insert own identities" ON "prj_5C-apTSR4fMl_auth".identities FOR INSERT WITH CHECK ((user_id = "prj_5C-apTSR4fMl_auth".auth_uid()));


--
-- Name: users Users can insert own profile; Type: POLICY; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE POLICY "Users can insert own profile" ON "prj_5C-apTSR4fMl_auth".users FOR INSERT WITH CHECK ((id = "prj_5C-apTSR4fMl_auth".auth_uid()));


--
-- Name: identities Users can update own identities; Type: POLICY; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE POLICY "Users can update own identities" ON "prj_5C-apTSR4fMl_auth".identities FOR UPDATE USING ((user_id = "prj_5C-apTSR4fMl_auth".auth_uid()));


--
-- Name: users Users can update own profile; Type: POLICY; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE POLICY "Users can update own profile" ON "prj_5C-apTSR4fMl_auth".users FOR UPDATE USING ((id = "prj_5C-apTSR4fMl_auth".auth_uid()));


--
-- Name: identities Users can view own identities; Type: POLICY; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE POLICY "Users can view own identities" ON "prj_5C-apTSR4fMl_auth".identities FOR SELECT USING ((user_id = "prj_5C-apTSR4fMl_auth".auth_uid()));


--
-- Name: users Users can view own profile; Type: POLICY; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

CREATE POLICY "Users can view own profile" ON "prj_5C-apTSR4fMl_auth".users FOR SELECT USING ((id = "prj_5C-apTSR4fMl_auth".auth_uid()));


--
-- Name: identities; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl_auth".identities ENABLE ROW LEVEL SECURITY;

--
-- Name: users; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl_auth; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl_auth".users ENABLE ROW LEVEL SECURITY;

--
-- Name: buckets Service role can manage buckets; Type: POLICY; Schema: prj_5C-apTSR4fMl_storage; Owner: -
--

CREATE POLICY "Service role can manage buckets" ON "prj_5C-apTSR4fMl_storage".buckets USING (true);


--
-- Name: objects Service role can manage objects; Type: POLICY; Schema: prj_5C-apTSR4fMl_storage; Owner: -
--

CREATE POLICY "Service role can manage objects" ON "prj_5C-apTSR4fMl_storage".objects USING (true);


--
-- Name: buckets; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl_storage; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl_storage".buckets ENABLE ROW LEVEL SECURITY;

--
-- Name: objects; Type: ROW SECURITY; Schema: prj_5C-apTSR4fMl_storage; Owner: -
--

ALTER TABLE "prj_5C-apTSR4fMl_storage".objects ENABLE ROW LEVEL SECURITY;

--
-- PostgreSQL database dump complete
--


