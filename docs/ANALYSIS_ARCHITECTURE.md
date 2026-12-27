# SensorHub analysis architecture

Analysis is configured per project, not globally. A project can be display-only or enable selected analysis modules.

## Module catalogue
- trend: long-term drift, slope and change over time
- stability: mean, range, standard deviation and coefficient of variation
- anomaly: transparent statistical outlier flags with limitations
- rolling-average: moving averages and smoothing
- threshold-performance: time above/below configured thresholds
- correlation: relationships between sensor channels
- reporting: periodic summaries and CSV/PDF exports

## Execution strategy
Small descriptive calculations may run in the browser. Larger scheduled analysis should be dispatched to a separate Python service (FastAPI + worker/queue) or lightweight event-driven Supabase Edge Functions. The ingestion path should never wait for analytics. Store immutable raw readings separately from derived analysis results.

## Safety
Do not represent statistical outlier detection as a validated medical alarm or safety control. Safety-critical actions remain local on the device. The cloud is monitoring, logging and advisory analysis.
