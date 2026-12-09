From: Shunsuke Nagashima <shunsuke@nagashi.ma>
Subject: [PATCH ath-next v2 0/2] wifi: ath10k: WCN3990 station fixes for
 failed connections
Date: Wed, 09 Dec 2026 20:34:04 +0900
Message-Id: <20261209-ath10k-series-v1-send-v2-0-d46cc978b62e@nagashi.ma>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/4WOTQ6CMBCFr0JmbU1/oAVX3sOwKLTS0VhMWwmGc
 HcLHMDVvJeZ771ZINqANsKlWCDYCSOOPht+KqB32g+WoMkeOOWSUSaJTo7RJzkwMrGsvCFKSca
 bshbCGMjsO9g7znvuDTJCvJ0TtMcmfrqH7dMWu906jGkM3/2Fie3En7Y8KenrUslGdaKq6qvXg
 44Ozy8N7bquPxiDiOPXAAAA
X-Change-ID: 20261016-ath10k-series-v1-send-7761294833dd
To: Jeff Johnson <jjohnson@kernel.org>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>
Cc: linux-wireless@vger.kernel.org, ath10k@lists.infradead.org, 
 linux-kernel@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 James Prestwood <prestwoj@gmail.com>, Conn O'Griofa <connogriofa@gmail.com>, 
 Tawheed Makhdoomi <_@tawheed.cc>, Michael Auer <mick@yoxcu.de>, 
 Fabricio Akio <fabricioakio@gmail.com>, Orel Fichman <orelmz@gmail.com>, 
 Shunsuke Nagashima <shunsuke@nagashi.ma>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796816058; l=3185;
 i=shunsuke@nagashi.ma; s=20260927; h=from:subject:message-id;
 bh=Em4vJs1b7KrnUypbgQd7f+dyl3eFqze9p59vOUIuIYk=;
 b=a0uRZpTzqcrgEW+ED3Y3cpNZ4qNimQLCkgjFlTMbYJTwhQi8WTSnhLBpUlSu9BPKrzJK9yDXZ
 F+OsYUdhjndD1FTp4dKlWu7djKBTxZM5NpuHfLWHPCjC9XrZCu6hCuC
X-Developer-Key: i=shunsuke@nagashi.ma; a=ed25519;
 pk=5WP8Bzifiy3DFoCeQ1lLy2osPmlNAkq71Un7ly9lbpk=
X-Endpoint-Received: by B4 Relay for shunsuke@nagashi.ma/20260927 with auth_id=1069
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These two patches fix the station vdev teardown after a connection
attempt that failed before the vdev came up. ath10k stops the vdev but
does not bring it down, and WCN3990 firmware WLAN.HL.2.0.c10-00459 then
holds the Auth frames of the next attempt on that vdev for about 20 s.
Patch 2 sends the down after the stop. Patch 1 makes
ath10k_bss_disassoc() skip its down for a vdev that is not up, so that
the down is not sent while the peer still exists.

My results come from device runs of v1 on a comma four (SDM845, WCN3990
hw1.0 SNOC, WLAN.HL.2.0.c10-00459), on a v7.2-based kernel that also
carries three out-of-tree ath10k patches (MAC address, in-order rx
A-MSDU, SET_KEY wait). Michael Auer tested v1 of both patches on a
OnePlus 6 (WCN3990, WLAN.HL.2.0.c8-00050). v2 has not run on a device:
it is rebased on current ath-next and only build-tested.

AI-assistance disclosure:

I worked on this with Claude (mainly claude-opus-5-5 and
claude-fable-5-1) and Codex (gpt-6-astra). They helped go through the
logs and sniffer captures, draft the code changes and the debug builds,
and write the English of the commit messages and this letter. For v2,
Claude (claude-opus-5-5) also did the rebase onto ath-next and the
build checks. I reviewed the code. All device tests ran on my own comma
four, and the results come from those runs.

---
Changes in v2:
- Dropped v1 patch 1 ("wifi: ath10k: set the PMF peer flag on
  WCN3990"). As Loic suggested, the MFP capability belongs in
  firmware-5.bin, so I sent a qcm2290 firmware-5.bin with the
  mfp-support bit to the ath10k list instead [1]. The other two patches
  do not depend on it. v1 patches 2 and 3 are now patches 1 and 2.
- Rebased on ath-next after commit 0517d60096ee ("wifi: ath10k: reset
  TXBF before taking the vdev down on disassoc"). In patch 1 the TXBF
  reset now comes before the down, as that commit put it, and the down
  is still skipped for a vdev that is not up. The lines the patch adds
  and removes are the same as in v1. Patch 2's code applied unchanged.
- Patch 2: no code change. The commit message no longer calls the PMF
  peer flag change "the first patch of this series". No numbers
  changed.
- Added Michael Auer's Tested-by (given on v1) to both patches. Their
  code is unchanged; patch 1 only got new context.
- Removed the Assisted-by trailers. The AI note is now only in this
  letter and below the "---" line of each patch.
- Link to v1: https://patch.msgid.link/20261016-ath10k-series-v1-send-v1-0-c847697b3558@nagashi.ma

[1] https://lists.infradead.org/pipermail/ath10k/2026-November/017492.html

---
Shunsuke Nagashima (2):
      wifi: ath10k: skip disassociation down for a station vdev that is not up
      wifi: ath10k: bring down a station vdev that never came up

 drivers/net/wireless/ath/ath10k/core.h |  2 ++
 drivers/net/wireless/ath/ath10k/mac.c  | 40 ++++++++++++++++++++++++++++++----
 2 files changed, 38 insertions(+), 4 deletions(-)
---
base-commit: 3a63af4482e09a10b0084e6b0d974f3767247e61
change-id: 20261016-ath10k-series-v1-send-7761294833dd

Best regards,
--  
Shunsuke Nagashima <shunsuke@nagashi.ma>

