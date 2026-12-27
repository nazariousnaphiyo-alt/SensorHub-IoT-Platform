# Supabase database migrations

Apply the SQL files in timestamp order. These versions match the migrations currently applied to the live SensorHub project.

1. 20261227082800_initial_sensorhub_schema.sql
2. 20261227183242_multi_tenant_projects_and_analysis_config.sql
3. 20261227183351_project_scoped_analysis_jobs_and_results.sql
4. 20261227194045_platform_admin_and_time_limited_customer_access.sql
5. 20261227194241_admin_customer_provisioning_and_access_grants.sql
6. 20261227194735_allow_customer_workspace_identity_after_access_expiry.sql
7. 20261227195129_harden_device_ingestion_and_store_custom_metrics.sql
8. 20261227195208_move_privileged_rpcs_to_private_schema.sql
9. 20261227195643_extend_customer_access_from_existing_expiry.sql
10. 20261227200703_complete_workspace_management_and_policy_cleanup.sql
11. 20261227200919_scope_workspace_member_rpc_permissions.sql
12. 20261227201227_add_per_device_ingestion_rate_limit.sql
13. 20261227201720_enforce_analysis_job_device_tenant_scope.sql
14. 20261227202311_restrict_analysis_job_creation_to_valid_contributors.sql

The platform administrator seed references the initial Auth user created for the live project. For a fresh Supabase project, replace that user UUID with the intended administrator's Auth user UUID before applying the platform-admin migration. Do not seed a guessed UUID.

Public privileged RPCs are SECURITY INVOKER wrappers. Privileged implementations live in the non-exposed private schema, validate the authenticated administrator/workspace role and have scoped execute grants. Device ingestion is intentionally available to the anon role because physical devices do not sign in as Supabase users; it validates the device-specific secret, bounds payload size and enforces a per-device ingestion rate limit.
