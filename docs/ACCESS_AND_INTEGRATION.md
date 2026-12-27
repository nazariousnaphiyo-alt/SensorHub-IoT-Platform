# SensorHub access and integration

## Customer access

Customer access is granted by a platform administrator for a defined period. PostgreSQL checks active grants inside the membership helper used by RLS, so expired users cannot bypass the UI and continue reading customer data through the Data API. Renewals create a new grant; historical grants remain available.

The platform administrator role is attached to an Auth user. It is not a shared master password. Initial administrator: nazariousnaphiyo@gmail.com.

## Workspace roles

- owner: full workspace administration.
- admin: manage projects, devices and members.
- member: view workspace projects, devices and readings.
- viewer: read-only workspace access.

An administrator can add an existing email-confirmed SensorHub account by email. The person must register and confirm their email first. Role changes and removals are enforced by database RLS policies.

## Authentication

The login page supports email/password registration, sign-in and password recovery. The recovery email redirects to the configured application origin; the hosted Supabase Auth URL allow-list and email delivery configuration must include the deployed application origin.

## Hardware integration

- ESP32/ESP8266 devices send HTTPS requests to the ingestion RPC.
- Arduino Nano/Uno can emit one JSON object per serial line and use the Linux/Raspberry Pi serial gateway.
- Raspberry Pi applications can call the same ingestion RPC from Python.
- Ethernet and cellular devices can use the same HTTPS contract with board/modem-specific transport code.

The code-paste workflow performs lightweight source detection and offers supported adapters. It does not blindly rewrite arbitrary source code. Review, merge, compile and test the generated adapter. ESP32 TLS validation must use the server CA certificate before use outside a controlled test bench.

Keep safety-critical control local.
