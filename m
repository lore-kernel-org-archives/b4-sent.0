From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Subject: [PATCH rtw-next 0/5] wifi: rtw88: hw_scan fixes
Date: Tue, 29 Dec 2026 16:09:04 +0300
Message-Id: <20261229-rtw88-hw-scan-fixes-v1-0-d74a1b17213c@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3JQQrCMBAF0KsMf90BE62NuYq4CHVqZxNlJphC6
 d0F3/btcDEVR6YdJl91fVdkCgNhXkt9CesTmRBP8RpinNhaT4nXzj6Xyotu4jyO6Vxui0yhXDA
 QPib/QKY7rHWusjU8juMHQ5CO7m8AAAA=
X-Change-ID: 20261227-rtw88-hw-scan-fixes-5583a9fe71a4
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, stable@vger.kernel.org, 
 =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798549745; l=1475;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=OSGmmhqX9z3krcBAhorByhghhH9JrAe9d50UKXuV9bg=;
 b=wRjcuEigYt0Ccc3Cg7ZpAVFCDJMOm/Arinle9U/A822mDBLvAe54F0GGHwSafpgtiSpiliIA4
 QgzMjjlHO4XBK9n9appPqVktjqDXbeq5nFqfHyyGGR3rUmRyhCrfubn
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Five fixes for scans that the firmware runs, tested on RTL8822CE with
firmware 9.9.15.

The bug in patch 1 needs the scan setup to fail while an AP is active, so
I forced that in a modified driver. The others can be triggered with iw
and wpa_supplicant. For patches 2 and 4 I read the registers through a
debug parameter.

I tested the same changes on 7.3.10. On rtw-next they are only built.

The probe request leak that Luyao Bai is working on is not touched here:
https://lore.kernel.org/linux-wireless/20261222215149.2691389-1-bailuyao1997@gmail.com/

Claude Code helped me find these bugs and write the patches, the messages
and the test scripts. I ran the tests on my laptop.

---
Eren Özen (5):
      wifi: rtw88: don't lose the hw_scan error while an AP is active
      wifi: rtw88: turn the AP beacon back on after an aborted scan
      wifi: rtw88: limit hw_scan to two SSIDs with 4-page probe requests
      wifi: rtw88: stop a running scan before starting an AP
      wifi: rtw88: keep receiving all beacons in monitor mode after a scan

 drivers/net/wireless/realtek/rtw88/fw.c       | 7 ++++---
 drivers/net/wireless/realtek/rtw88/mac80211.c | 4 ++++
 drivers/net/wireless/realtek/rtw88/main.c     | 4 ++++
 3 files changed, 12 insertions(+), 3 deletions(-)
---
base-commit: f5a117028015ec3f135673e3c2584df4a1c9a238
change-id: 20261227-rtw88-hw-scan-fixes-5583a9fe71a4

Best regards,
-- 
Eren Özen <erenozen@protonmail.com>

