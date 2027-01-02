From: Peter Favrholdt <linux@how.dk>
Subject: [PATCH v3 0/2] ACPI: TAD: Fix disabling RTC wake alarms
Date: Sat, 02 Jan 2027 18:50:36 +0100
Message-Id: <20270102-acpi-tad-clear-wake-status-v3-0-db1b928d709f@how.dk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43NQQ6CMBQE0KuQrq1pPxKoK+9hXJT2VyoGSFuKh
 nB3CybGlXE5mcmbmXh0Fj05ZjNxGK23fZdCvsuIamR3RWp1ygQYlIwzTqUaLA1SU3VH6egkW6Q
 +yDB6WgCAKKEQrJIkAYNDYx8bfr68sx/rG6qwiuuisT707rm9R77u/jqKnKbeMF1UuTmYip2af
 trrlqwvEb4d+OlAcmoEaYQoa8XFx1mW5QV/A7cMGwEAAA==
X-Change-ID: 20270101-acpi-tad-clear-wake-status-52229725908a
To: "Rafael J. Wysocki" <rafael@kernel.org>, Len Brown <lenb@kernel.org>
Cc: linux-acpi@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Peter Favrholdt <linux@how.dk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798912236; l=2447;
 i=linux@how.dk; s=20261224; h=from:subject:message-id;
 bh=JDxkklPASQ3FlbDIObODndX2+EDP4S8/b0ZPJW5u9Ig=;
 b=D6RKcS6/OysDK0HIa64UZJfYn9gbU7pB1VgBHFlkL+BaSoq0RRIyeigEgED+/ozxtXilLmi+G
 q91f43z5swEBwLrTM1MYB2uL4ghNVS6nbcnAZ/rbSpmYWfT6x7nzODD
X-Developer-Key: i=linux@how.dk; a=ed25519;
 pk=cbkfs6tFdODedO7bUx/BY9J8nSjRKU9ajNzIcwblsC8=
X-Endpoint-Received: by B4 Relay for linux@how.dk/20261224 with auth_id=1987
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Please disregard v1 and v2 of this patch. Those earlier single-patch
revisions combined two separate issues, retained unrelated _CWS status
handling from v1, and had commit descriptions written with too much
implicit context from our local debugging session.

v3 splits the changes into two self-contained patches with clearer commit
descriptions and inline comments:

1. Implement .alarm_irq_enable in acpi_tad_rtc_ops so disabling an alarm
   via the RTC subsystem (e.g. RTC_AIE_OFF, rtc_timer_cancel(), or
   "rtcwake -m disable") actually disables the TAD AC/DC wake timers
   instead of being a no-op.
2. Fall back to _STV(0) in __acpi_tad_disable_timer() on embedded
   controller firmwares (such as Lenovo Yoga Pro 9 15N1X11) that reject
   _STV(ACPI_TAD_WAKE_DISABLED), route sysfs "disabled" writes through the
   same helper, and treat _TIV == 0 as disabled in
   acpi_tad_rtc_read_alarm().

Signed-off-by: Peter Favrholdt <linux@how.dk>
---
Changes in v3:
- Please disregard v1 and v2: rewrite commit descriptions and add inline
  comments for clarity without implicit local test-session context.
- Split the generic RTC .alarm_irq_enable fix (patch 1/2) from the
  firmware _STV(0) fallback (patch 2/2).
- Drop the unrelated _CWS (__acpi_tad_clear_status) changes carried over
  from v1 and avoid moving existing sysfs helper functions.
- Link to v2: https://patch.msgid.link/20270102-acpi-tad-clear-wake-status-v2-1-be2af997bc19@how.dk

Changes in v2:
- Implement .alarm_irq_enable in acpi_tad_rtc_ops so RTC_AIE_OFF and
  rtc_timer_cancel() actually disarm the AC/DC wake timers.
- Fall back to _STV(0) in __acpi_tad_disable_timer() when firmware
  rejects _STV(ACPI_TAD_WAKE_DISABLED), and treat _TIV == 0 as
  disabled/expired in acpi_tad_rtc_read_alarm().
- Drop the asymmetric .complete / .shutdown _GWS sweeps from v1.
- Link to v1: https://patch.msgid.link/20270101-acpi-tad-clear-wake-status-v1-1-af0d583f4f80@how.dk

---
Peter Favrholdt (2):
      ACPI: TAD: Implement .alarm_irq_enable in acpi_tad_rtc_ops
      ACPI: TAD: Fall back to _STV(0) when disabling wake timers

 drivers/acpi/acpi_tad.c | 105 +++++++++++++++++++++++++++++++++++-------------
 1 file changed, 78 insertions(+), 27 deletions(-)
---
base-commit: 7161004595a766697526af856704f9cebad77ff6
change-id: 20270101-acpi-tad-clear-wake-status-52229725908a

Best regards,
--  
Peter Favrholdt <linux@how.dk>

