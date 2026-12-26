From: Bin Kong <0x200kb@gmail.com>
Subject: [PATCH 0/2] wifi: wcn36xx: Fix early SMD receive and vif_list
 initialization races
Date: Sun, 27 Dec 2026 02:09:53 +0800
Message-Id: <20261227-lumia-09-wcn36xx-smd-init-v1-0-f4c5d8bae3fc@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAPECMGsC/yXMQQ6CMBBA0auQWTtJO42gXsWwqGXQMVJNB7AJ4
 e4WXL7F/wsoJ2GFS7VA4llU3rHAHioIDx/vjNIVAxmqLVGDr2kQj+aM3xBdnTPq0KFEGdHR8US
 98cbaBkr/SdxL3t/X9m+dbk8O4zaEdf0BBkertn0AAAA=
X-Change-ID: 20261227-lumia-09-wcn36xx-smd-init-32582f0a0117
To: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Jeff Johnson <jjohnson@kernel.org>
Cc: linux-wireless@vger.kernel.org, wcn36xx@lists.infradead.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798308595; l=1399;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=4sr1lUuJDQp7LhlLe6q1fWN1Ur0LHOVHJ6/w6ofJtjw=;
 b=Sf2LMDVs13CTrJmpFH8DngZnnzI+6bf8/KBf9gt2yD+x+ywARI/lcAQD3mC5zuoo0pFdwacEh
 1gqUda9xJ2fC/UZ+g3CbP+i+m0DsajAFkjaNCMFJcTSXOSOVKAoTXCJ
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Base: linux-next (next-20261221)

Two initialization ordering fixes for wcn36xx SMD receive handling:
1. Initialize the HAL receive lock and completion before opening the
   WLAN_CTRL RPMsg channel in probe, guard hal_buf/completion handoff
   with hal_rsp_pending, and publish/detach hal_ind_wq under the same
   lock. Fixes a real "spinlock bad magic" crash observed during WCNSS
   remoteproc recovery.
2. Initialize wcn->vif_list before wcn36xx_smd_open() in wcn36xx_start()
   so early indication work cannot traverse an uninitialized list head.

Tool disclosure: an AI coding assistant assisted with investigating the
RIVA recovery oops and drafting these patches; both fixes were verified
on real WCN3660 hardware (Nokia Lumia 1020 RM-875) running Linux 6.12
and rebased onto linux-next (next-20261221).

---
Bin Kong (2):
      wifi: wcn36xx: Prepare SMD receive state before opening WLAN_CTRL
      wifi: wcn36xx: Initialize vif_list before opening SMD

 drivers/net/wireless/ath/wcn36xx/main.c    |  7 +++-
 drivers/net/wireless/ath/wcn36xx/smd.c     | 66 +++++++++++++++++++++++-------
 drivers/net/wireless/ath/wcn36xx/wcn36xx.h |  4 +-
 3 files changed, 60 insertions(+), 17 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261227-lumia-09-wcn36xx-smd-init-32582f0a0117

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

