# SensorHub analysis architecture

Analysis is configured per project, not globally. A project can remain display-only or enable selected modules. Raw sensor readings are stored separately from derived analysis results.

## Implemented modules

- **trend:** linear trend slope per hour for each numeric channel.
- **stability:** mean, range, standard deviation, outlier count and coefficient of variation.
- **anomaly:** transparent 3-standard-deviation outlier flags with timestamps and z-scores.
- **rolling-average:** moving average over up to 10 samples.
- **correlation:** Pearson correlation for channels with aligned timestamps.
- **reporting:** sample count, channels, time window and descriptive statistics.

The authenticated `analysis-runner` Supabase Edge Function checks the caller's user session, reads the queued job through the caller's RLS-scoped client, verifies that analysis is enabled for the project and that the selected device belongs to the same tenant and project, then processes up to 5,000 readings using a server-only privileged client. Results are written to `analysis_results`; job state and errors are recorded in `analysis_jobs`.

## Execution and limitations

The dashboard creates a job for a selected device and invokes the worker for the most recent 24 hours. Larger scheduled or high-volume analytics can later move to a dedicated queue/worker without changing the raw data contract.

## Safety

Analysis is descriptive and advisory. It is not a validated medical alarm, clinical decision system or safety control. Safety-critical actions remain local on the device. The cloud is for monitoring, logging and analysis only.
