create or replace view SKYPOINTS_DEV.MART.VW_MEMBER_REDEMPTIONS(
	TXN_ID,
	TXN_DATE,
	FEED_DATE,
	PARTNER_AIRLINE,
	MILES_REDEEMED,
	TXN_STATUS,
	MEMBER_ID,
	MEMBER_NAME,
	COUNTRY_CODE,
	STATE_CODE,
	TIER_CODE,
	AGE,
	IS_ACTIVE,
	STALE_MEMBER,
	IS_ORPHAN_MEMBER
) as
SELECT
    red.txn_id,
    red.txn_date,
    red.feed_date,
    red.partner_airline,
    red.miles_redeemed,
    red.txn_status,
    mem.member_id,
    mem.member_name,
    mem.country_code,
    mem.state_code,
    mem.tier_code,
    mem.age,
    mem.is_active,
    mem.stale_member,
    IFF(mem.member_id IS NULL, TRUE, FALSE) AS is_orphan_member
FROM MART.FACT_REDEMPTIONS red
LEFT JOIN STAGING.DIM_MEMBERS_LATEST mem
    ON red.member_id = mem.member_id;
