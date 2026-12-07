From: Maoyi Xie <maoyixie.tju@gmail.com>
Subject: [PATCH wireless 0/4] wifi: nxpwifi: check lengths reported by the
 firmware
Date: Mon, 07 Dec 2026 17:25:24 +0800
Message-Id: <20261207-nxpwifi-fw-lengths-v1-0-9204d8bafbe5@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAIR7FmsC/22MwQ6CMBBEf4Xs2U0Kkhr9FeOhLVu6hlTSBUtC+
 HdbvXqcmTdvB6HEJHBrdkj0ZuFXLKE9NeCCiSMhDyVDpzrddkpj3ObMntFnnCiOSxAczn1/Vfr
 iHBGU45zI8/aV3iFzoolE4PFbZLVPckt1VtYaIbTJRBdq9cdeCTiODwCxVlCqAAAA
X-Change-ID: 20261206-nxpwifi-fw-lengths-d3449067ccee
To: Jeff Chen <jeff.chen_1@nxp.com>
Cc: linux-wireless@vger.kernel.org, 
 Francesco Dolcini <francesco@dolcini.it>, 
 Maoyi Xie <maoyixie.tju@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796635524; l=1189;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=m6ClqxmKPatvz6qx8o+Xn5GkYNLKIKWYWi+K3Wdey5A=;
 b=N1cXt0971+kcdOeFyx6J6AGS8331VTEU59bFuMj6Ogb2y5x/hbn2FN7TLj2tjvCxnhHvpbMWJ
 usf4YbZBMfsAkGtlu/4g5PPnLfQGMNWO94Co1WsyEKg+L4YZ87lPOMf
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These patches add length checks to five command response handlers
and to the BSS start event handler of nxpwifi. Patch 1 follows the
mwifiex fix fbcdcc450c47. Patch 3 follows the mwifiex fix 3687d7d48070.

Found with a CodeQL-based static analysis tool that we are developing.
Each case was reproduced in a userspace harness under AddressSanitizer.
Not tested on hardware. Compile-tested with W=1.

I used an LLM to help write the harnesses and these patches.

---
Maoyi Xie (4):
      wifi: nxpwifi: validate GET_HW_SPEC TLV lengths before parsing
      wifi: nxpwifi: handle command responses shorter than the fixed part
      wifi: nxpwifi: validate scan response extents
      wifi: nxpwifi: check the vendor TLV length in the BSS start event

 drivers/net/wireless/nxp/nxpwifi/scan.c      | 21 +++++++++++++++------
 drivers/net/wireless/nxp/nxpwifi/sta_cmd.c   | 18 +++++++++++++++---
 drivers/net/wireless/nxp/nxpwifi/uap_event.c |  3 +++
 3 files changed, 33 insertions(+), 9 deletions(-)
---
base-commit: 2dcd468aff400f859d8e520e41814e7fd35e35aa
change-id: 20261206-nxpwifi-fw-lengths-d3449067ccee

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

