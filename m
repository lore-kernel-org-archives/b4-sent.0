From: Sebastian LUCAS <gomme600@gmail.com>
Date: Tue, 08 Dec 2026 16:41:29 +0100
Subject: [PATCH wireless-next 2/7] wifi: mwifiex: fix P2P GO management
 frame registration with host MLME
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-mwifiex-host-mlme-fixes-v1-2-ed6d16639549@gmail.com>
References: <20261208-mwifiex-host-mlme-fixes-v1-0-ed6d16639549@gmail.com>
In-Reply-To: <20261208-mwifiex-host-mlme-fixes-v1-0-ed6d16639549@gmail.com>
To: Brian Norris <briannorris@chromium.org>, 
 Francesco Dolcini <francesco@dolcini.it>
Cc: David Lin <yu-hao.lin@nxp.com>, linux-wireless@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Sebastian LUCAS <sebastian.lucas@actia.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796744525; l=1775;
 i=gomme600@gmail.com; s=b4web; h=from:subject:message-id;
 bh=hYQYLmeofUrdjLJLaUisIv2eiUTwtYvFS7ESYLfKUGs=;
 b=LZzxoAoTkITbvwMR2YONdYYBVyPmd7aJ8RFhGrgXLor9yBBCOyYOmA6CVQqd/Mf8wzimO8vVt
 vFg3l5fuO2FDwDWD5+a1+d16Tc9Rri4u348PQTunaf2kaz+sesoe8Y7
X-Developer-Key: i=gomme600@gmail.com; a=ed25519;
 pk=/HiazxZc9wDoTxBDZT9YkSdrk6MXUAFD28cKiEMk0Po=
X-Endpoint-Received: by B4 Relay for gomme600@gmail.com/b4web with auth_id=1801
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Sebastian LUCAS <sebastian.lucas@actia.fr>

When host MLME is enabled, mwifiex builds its own copy of the
management frame stypes and extends the AP rx mask with the AUTH,
ASSOC_REQ, DEAUTH, etc. subtypes so that hostapd/wpa_supplicant can
handle them. The P2P GO entry is left with the original, reduced mask.

A P2P group owner is an AP from the MLME point of view: when
wpa_supplicant brings up the GO it registers for AUTH frames, which
cfg80211 rejects because the subtype is not advertised for
NL80211_IFTYPE_P2P_GO. Group formation then fails.

Use the AP management frame registrations for P2P GO as well.

Fixes: 9588469d0697 ("wifi: mwifiex: add host mlme for AP mode")
Signed-off-by: Sebastian LUCAS <sebastian.lucas@actia.fr>
---
 drivers/net/wireless/marvell/mwifiex/cfg80211.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/drivers/net/wireless/marvell/mwifiex/cfg80211.c b/drivers/net/wireless/marvell/mwifiex/cfg80211.c
index a30fd0c93..19bc7ec45 100644
--- a/drivers/net/wireless/marvell/mwifiex/cfg80211.c
+++ b/drivers/net/wireless/marvell/mwifiex/cfg80211.c
@@ -4763,6 +4763,15 @@ int mwifiex_register_cfg80211(struct mwifiex_adapter *adapter)
 			BIT(IEEE80211_STYPE_AUTH >> 4) |
 			BIT(IEEE80211_STYPE_DEAUTH >> 4) |
 			BIT(IEEE80211_STYPE_ACTION >> 4);
+
+		/* A P2P group owner is an AP, so it needs the exact same
+		 * management frame registrations. Without this, cfg80211
+		 * rejects the AUTH frame registration done by user space
+		 * when it brings up a P2P GO and group formation fails.
+		 */
+		adapter->mwifiex_mgmt_stypes[NL80211_IFTYPE_P2P_GO] =
+			adapter->mwifiex_mgmt_stypes[NL80211_IFTYPE_AP];
+
 		wiphy->mgmt_stypes = adapter->mwifiex_mgmt_stypes;
 	} else {
 		wiphy->mgmt_stypes = mwifiex_mgmt_stypes;

-- 
2.39.5

