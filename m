From: Daniel Turull <daniel.turull@ericsson.com>
Subject: [wrynose][PATCH 0/7] busybox: fix 7 CVEs
Date: Thu, 10 Dec 2026 14:15:36 +0000
Message-Id: <20261210-busybox-cves-v1-0-131ccc42f758@ericsson.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAm0GmsC/yXMTQ6DIBBA4auYWZdEMBL1KsaFwFTHBTRM/Yvh7
 mK7/BbvXcAYCRm64oKIGzEFnyFfBdh59BMKctmgSqWlKhthVj5NOITdkIWWbVNrMzpbtZCTT8Q
 3Hb9dP/zNq1nQfp9Hv8fTB8YBUroB0tyqa3kAAAA=
X-Change-ID: 20261208-busybox-cves-619856badc39
To: openembedded-core@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796912150; l=1316;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=GKVCwNUP/Z3dIjb2chrM846OTVRn2OpFsFmp/T6aVJA=;
 b=Ovly2OQViHhnauAiZWY751XPIOY2tt1CYwe/E8fq+W0pslBQwRUfrTJZ6tF1Su/J5uylRY5Bh
 8zvewIhrCAcBAv8tdOmbcxytydphNPwQtOJhz05DGnZSeYptwPm+PS5
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Backport CVE fixes for busybox to wrynose:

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
 meta/recipes-core/busybox/busybox_1.37.0.bb        |   7 +
 8 files changed, 689 insertions(+)
---
base-commit: 1dc4b90903b014a610c753ce0cc65b343a17796b
change-id: 20261208-busybox-cves-619856badc39

Best regards,
--  
Daniel Turull <daniel.turull@ericsson.com>

