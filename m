From: Daniel Turull <daniel.turull@ericsson.com>
Subject: [blacksail][PATCH 0/8] busybox: fix 8 CVEs
Date: Thu, 10 Dec 2026 14:14:19 +0000
Message-Id: <20261210-busybox-cves-v1-0-ad6613d300d8@ericsson.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIALyzGmsC/yXMQQqDQAxA0atI1h3QIKK9iriYxNimFS0TFUW8u
 6NdvsX/O5gEFYNnskOQRU3HISJ7JMBvP7zEaRsNmGKRYVo5mm2jcXW8iDnOW6rKskNCDzH5Bel
 0vXd187fN9BGerkdNveevee0bOI4TCTnjZ3sAAAA=
X-Change-ID: 20261209-busybox-cves-c4db988f2b2a
To: openembedded-core@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796912071; l=1516;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=//7GRsrdMNabVwXEt9O4Cpj2jFVreSSZ67M1XGIdSeU=;
 b=ypnUUNqxhl0nj+FNCYnNBz/3NO5Cm0HNH9hxZaCdtuWI5uuyeUX54tvdOTYx9RqVcjZ7CECvZ
 SSnpOaBKkzTARVMg0DLLS9LT4k9XXv5st0/gyufcY1FutrdG11i17gW
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Backport CVE fixes for busybox to blacksail:

  busybox: fix CVE-2026-88830
  busybox: fix CVE-2026-88832
  busybox: fix CVE-2026-88839
  busybox: fix CVE-2026-108119
  busybox: fix CVE-2026-88831
  busybox: fix CVE-2026-88840
  busybox: fix CVE-2026-124742
  busybox: fix CVE-2026-88834

Information on where the fix was done in comming from Blackduck

---
Daniel Turull (8):
      busybox: fix CVE-2026-88830
      busybox: fix CVE-2026-88832
      busybox: fix CVE-2026-88839
      busybox: fix CVE-2026-108119
      busybox: fix CVE-2026-88831
      busybox: fix CVE-2026-88840
      busybox: fix CVE-2026-124742
      busybox: fix CVE-2026-88834

 .../busybox/busybox/CVE-2026-108119.patch          | 171 ++++++++++++++++++++
 .../busybox/busybox/CVE-2026-124742.patch          | 172 +++++++++++++++++++++
 .../busybox/busybox/CVE-2026-88830.patch           |  59 +++++++
 .../busybox/busybox/CVE-2026-88831.patch           | 138 +++++++++++++++++
 .../busybox/busybox/CVE-2026-88832.patch           |  52 +++++++
 .../busybox/busybox/CVE-2026-88834.patch           |  56 +++++++
 .../busybox/busybox/CVE-2026-88839.patch           |  34 ++++
 .../busybox/busybox/CVE-2026-88840.patch           |  39 +++++
 meta/recipes-core/busybox/busybox_1.38.0.bb        |   8 +
 9 files changed, 729 insertions(+)
---
base-commit: 0233fe4d405efeef80f8559bafd0c1f2a3b77010
change-id: 20261209-busybox-cves-c4db988f2b2a

Best regards,
--  
Daniel Turull <daniel.turull@ericsson.com>

