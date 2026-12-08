From: Sebastian LUCAS <gomme600@gmail.com>
Date: Tue, 08 Dec 2026 16:41:28 +0100
Subject: [PATCH wireless-next 1/7] wifi: mwifiex: support WPA3-Enterprise
 (WPA-EAP-SHA256) in AP mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-mwifiex-host-mlme-fixes-v1-1-ed6d16639549@gmail.com>
References: <20261208-mwifiex-host-mlme-fixes-v1-0-ed6d16639549@gmail.com>
In-Reply-To: <20261208-mwifiex-host-mlme-fixes-v1-0-ed6d16639549@gmail.com>
To: Brian Norris <briannorris@chromium.org>, 
 Francesco Dolcini <francesco@dolcini.it>
Cc: David Lin <yu-hao.lin@nxp.com>, linux-wireless@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Sebastian LUCAS <sebastian.lucas@actia.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796744525; l=1332;
 i=gomme600@gmail.com; s=b4web; h=from:subject:message-id;
 bh=1RncIpCG9DpMdnW4FsZhPwDO4MzrNQJjbHE7dRSSsZ4=;
 b=hVZRrnvliP/ePzLNPuSGFJ5muWq4iO+X1GhpT3ad6sULWXIGqMaBK6kcwCLRyDScPgfXEkjMu
 MtBBT4N1+PVBqQJK6NWAThn6aLvqnjp8+6au5O+sUU3EqeP6L+VUdIH
X-Developer-Key: i=gomme600@gmail.com; a=ed25519;
 pk=/HiazxZc9wDoTxBDZT9YkSdrk6MXUAFD28cKiEMk0Po=
X-Endpoint-Received: by B4 Relay for gomme600@gmail.com/b4web with auth_id=1801
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Sebastian LUCAS <sebastian.lucas@actia.fr>

mwifiex_set_secure_params() ignores WLAN_AKM_SUITE_8021X_SHA256, so
no key management is configured when hostapd is set up with
wpa_key_mgmt=WPA-EAP-SHA256 (WPA3-Enterprise only mode), and the AP
is started without any 802.1X key management.

Handle WLAN_AKM_SUITE_8021X_SHA256 like WLAN_AKM_SUITE_8021X and set
KEY_MGMT_EAP. The 802.1X authentication and the 4-way handshake are
handled by hostapd (KEY_MGMT_ON_HOST), so the firmware only needs to
know that EAP based key management is used.

Tested on SD8887 with hostapd and wpa_supplicant using
WPA-EAP-SHA256.

Signed-off-by: Sebastian LUCAS <sebastian.lucas@actia.fr>
---
 drivers/net/wireless/marvell/mwifiex/uap_cmd.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/net/wireless/marvell/mwifiex/uap_cmd.c b/drivers/net/wireless/marvell/mwifiex/uap_cmd.c
index 1c0ceac6b..3ddcf0fa3 100644
--- a/drivers/net/wireless/marvell/mwifiex/uap_cmd.c
+++ b/drivers/net/wireless/marvell/mwifiex/uap_cmd.c
@@ -56,6 +56,7 @@ int mwifiex_set_secure_params(struct mwifiex_private *priv,
 	for (i = 0; i < params->crypto.n_akm_suites; i++) {
 		switch (params->crypto.akm_suites[i]) {
 		case WLAN_AKM_SUITE_8021X:
+		case WLAN_AKM_SUITE_8021X_SHA256:
 			bss_config->key_mgmt |= KEY_MGMT_EAP;
 			break;
 		case WLAN_AKM_SUITE_PSK:

-- 
2.39.5

