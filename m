From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Subject: [PATCH v2 0/2] soc: qcom: smsm: Don't log an error for hosts
 without a mailbox
Date: Thu, 03 Dec 2026 11:56:59 +0100
Message-Id: <20261203-smsm-null-mbox-v2-0-b4b6e224b127@atlr-engineering.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAPtKEWsC/3WPwQ7CIAyGX8VwtkbAEfXke5gdgHUbZoCh2zKz7
 N2Fefb4/W2/tisjTA6J3Q8rSzg7cjFkEMcDs70OHYJrMjNxFopzoYA8eQjTMIA3cQFZSd1Ic73
 cKmR56J2wdcsufNY/psm80I7FUjqMJgSTdLB9iXZfyUqtdzTG9NmvmXlx/F08c+DQKqsaa4WWp
 n3ocUiAoXMB80+hO9noWb1t2xeSheUY5QAAAA==
X-Change-ID: 20261126-smsm-null-mbox-353ad3b8495e
To: Jassi Brar <jassisinghbrar@gmail.com>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Luca Weiss <luca@lucaweiss.eu>
Cc: linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Alexandre Rapaille <arapaille@atlr-engineering.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796295420; l=1383;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=othWW8pbq3Way9+Nb3Iws+YZIXf3WB1er2k5oosbrbc=;
 b=M7D5zs4n7DkZOT2UVko3sjeCYMsqbMBzldArOEAWHyBePIIheO8DJNhRTpiG5TiWhxR0GbpC0
 ZjWoHh1sAqcD6IiU6v6Z/JrPV/cSbJjL81RxmoIids1F2NWPzpF2cFO
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On msm8974, smsm logs a mailbox error twice at every boot, once for each
host that has no mailbox. Patch 1 adds mbox_request_channel_optional()
to the mailbox core, patch 2 uses it in smsm. Patch 2 depends on
patch 1.

Tested on a Fairphone 2 with next-20261127: without the series the line
is printed twice at boot, with it not at all. The modem recovered from
3 forced crashes on both kernels. A boot-time kprobe on
mbox_request_channel_optional() shows hosts 1-3 get a channel and hosts 0
and 4 get NULL.

---
Changes in v2:
- Add mbox_request_channel_optional() to the mailbox core and use it,
  instead of parsing "mboxes" in smsm (Konrad)
- Drop Fixes: from the smsm patch, it now depends on patch 1
- Link to v1: https://patch.msgid.link/20261126-smsm-null-mbox-v1-1-f6c6dcc2a3bf@atlr-engineering.com

---
Alexandre Rapaille (2):
      mailbox: Add mbox_request_channel_optional()
      soc: qcom: smsm: Don't log an error for hosts without a mailbox

 drivers/mailbox/mailbox.c      | 62 ++++++++++++++++++++++++++++++------------
 drivers/soc/qcom/smsm.c        |  4 ++-
 include/linux/mailbox_client.h |  1 +
 3 files changed, 48 insertions(+), 19 deletions(-)
---
base-commit: 20eef29b7c8465ac98d7dd6d6f2ac07a8d8056ca
change-id: 20261126-smsm-null-mbox-353ad3b8495e

Best regards,
--  
Alexandre Rapaille <arapaille@atlr-engineering.com>

