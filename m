From: Daniel Turull <daniel.turull@ericsson.com>
Subject: [scarthgap][PATCH 0/7] busybox: fix 7 CVEs
Date: Thu, 10 Dec 2026 14:18:30 +0000
Message-Id: <20261210-busybox-cves-v1-0-22abfadcb8f6@ericsson.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIALa0GmsC/yXMTQ5AMBBA4avIrDWhQcJVxKI/03YskA5CxN0Vy
 2/x3gWMkZChyy6IuBPTPCWUeQYmqMmjIJsMspBNKYtW6I1PPR/C7MhCVrZx1tbOaYSULBEdHd+
 uH37zpkc06/vo2ai4Bq+WAe77AQPr5Tt7AAAA
X-Change-ID: 20261209-busybox-cves-24d6fdd5ffbe
To: openembedded-core@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796912318; l=1318;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=bZ9pRaXpyNyd2Dv8i/5cn6lAfb4RBKpQZycslgNrMOw=;
 b=tSXG8RrCYEnsZ2yEbWB5iemVZxsGzD2wURZZfEuAKdNQKV/cqrR4oxQLaFDFalZ82LfLM0SIJ
 EaXZwBDJ32sCWcBN2/Y/YDf2O/AvYk6QQawQNrDsh5akJxOpPpE3PED
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Backport CVE fixes for busybox to scarthgap:

  busybox: fix CVE-2026-88830
  busybox: fix CVE-2026-88832
  busybox: fix CVE-2026-88839
  busybox: fix CVE-2026-88831
  busybox: fix CVE-2026-108119
  busybox: fix CVE-2026-124742
  busybox: fix CVE-2026-88834

---
Daniel Turull (7):
      busybox: fix CVE-2026-88830
      busybox: fix CVE-2026-88832
      busybox: fix CVE-2026-88839
      busybox: fix CVE-2026-88831
      busybox: fix CVE-2026-108119
      busybox: fix CVE-2026-124742
      busybox: fix CVE-2026-88834

 .../busybox/busybox/CVE-2026-108119.patch          | 171 ++++++++++++++++++++
 .../busybox/busybox/CVE-2026-124742.patch          | 172 +++++++++++++++++++++
 .../busybox/busybox/CVE-2026-88830.patch           |  59 +++++++
 .../busybox/busybox/CVE-2026-88831.patch           | 138 +++++++++++++++++
 .../busybox/busybox/CVE-2026-88832.patch           |  52 +++++++
 .../busybox/busybox/CVE-2026-88834.patch           |  56 +++++++
 .../busybox/busybox/CVE-2026-88839.patch           |  34 ++++
 meta/recipes-core/busybox/busybox_1.36.1.bb        |   7 +
 8 files changed, 689 insertions(+)
---
base-commit: f8a0c99b3a8130d2ce60ecdec01f0b6c4b79b305
change-id: 20261209-busybox-cves-24d6fdd5ffbe

Best regards,
--  
Daniel Turull <daniel.turull@ericsson.com>

