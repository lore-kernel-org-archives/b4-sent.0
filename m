From: Sebastian LUCAS <gomme600@gmail.com>
Date: Tue, 08 Dec 2026 16:41:34 +0100
Subject: [PATCH wireless-next 7/7] wifi: mwifiex: enable host MLME and
 disable ext_scan on SD8887
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-mwifiex-host-mlme-fixes-v1-7-ed6d16639549@gmail.com>
References: <20261208-mwifiex-host-mlme-fixes-v1-0-ed6d16639549@gmail.com>
In-Reply-To: <20261208-mwifiex-host-mlme-fixes-v1-0-ed6d16639549@gmail.com>
To: Brian Norris <briannorris@chromium.org>, 
 Francesco Dolcini <francesco@dolcini.it>
Cc: David Lin <yu-hao.lin@nxp.com>, linux-wireless@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Sebastian LUCAS <sebastian.lucas@actia.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796744525; l=1454;
 i=gomme600@gmail.com; s=b4web; h=from:subject:message-id;
 bh=+2UEPUijI+np7L84juH6TN7Dn03eJWGzFIa0w52MLAQ=;
 b=67yGoHAaCMRqXjy+nmYC8FyicmnCaXseVQB0swfI/mVw2t2Ak9alt7PT+wOHctSRTSY8LuZwH
 T9JpC3uJ3qdDMH+seJcZwFPop4pWbjsVFZCcYYv7279HhzYpdZg5BzJ
X-Developer-Key: i=gomme600@gmail.com; a=ed25519;
 pk=/HiazxZc9wDoTxBDZT9YkSdrk6MXUAFD28cKiEMk0Po=
X-Endpoint-Received: by B4 Relay for gomme600@gmail.com/b4web with auth_id=1801
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Sebastian LUCAS <sebastian.lucas@actia.fr>

Enable host MLME on SD8887, which is required for WPA3 (SAE) in
station mode and for WPA3 support with hostapd. As for the other
chips, host MLME is only actually enabled when the firmware reports
key API v2, so it stays disabled with firmwares lacking support for it.

The SD8887 firmware can hang when extended scans run concurrently with
host MLME activity, so stop using extended scans on this chip. Note that
this applies regardless of the firmware version, as scans then use the
legacy scan command.

Tested with the NXP SD8887 firmware W15.68.19.p75 (sd8887_uapsta_a2.bin)
in STA (WPA2/WPA3-Personal/WPA3-Enterprise), AP and P2P modes.

Signed-off-by: Sebastian LUCAS <sebastian.lucas@actia.fr>
---
 drivers/net/wireless/marvell/mwifiex/sdio.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/net/wireless/marvell/mwifiex/sdio.c b/drivers/net/wireless/marvell/mwifiex/sdio.c
index 6b18b4b07..97d6a7e0e 100644
--- a/drivers/net/wireless/marvell/mwifiex/sdio.c
+++ b/drivers/net/wireless/marvell/mwifiex/sdio.c
@@ -453,9 +453,9 @@ static const struct mwifiex_sdio_device mwifiex_sdio_sd8887 = {
 	.has_control_mask = false,
 	.can_dump_fw = false,
 	.can_auto_tdls = true,
-	.can_ext_scan = true,
+	.can_ext_scan = false,
 	.fw_ready_extra_delay = false,
-	.host_mlme = false,
+	.host_mlme = true,
 };
 
 static const struct mwifiex_sdio_device mwifiex_sdio_sd8987 = {

-- 
2.39.5

