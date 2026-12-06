From: Patrick Fischer <admin@tsv-stahl-riesa.de>
Date: Mon, 07 Dec 2026 00:21:37 +0100
Subject: [PATCH RFC wireless-next v2 1/2] wifi: wlcore: Allow lower drivers
 without firmware statistics
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-upstream-wl18xx-fw-stats-v2-1-17e0362fc7af@tsv-stahl-riesa.de>
References: <20261207-upstream-wl18xx-fw-stats-v2-0-17e0362fc7af@tsv-stahl-riesa.de>
In-Reply-To: <20261207-upstream-wl18xx-fw-stats-v2-0-17e0362fc7af@tsv-stahl-riesa.de>
To: Johannes Berg <johannes@sipsolutions.net>, 
 linux-wireless@vger.kernel.org
Cc: Svyatoslav Ryhel <clamor95@gmail.com>, linux-kernel@vger.kernel.org, 
 Patrick Fischer <admin@tsv-stahl-riesa.de>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796599300; l=2907;
 i=admin@tsv-stahl-riesa.de; s=20261020; h=from:subject:message-id;
 bh=eXhbgjAc2AskaFGS79mKfBusqQKhrEX0jKPfBttQMao=;
 b=JS2J+R18gmrWDxDDKgo+BO19DCktN90U6ecl4XOTBxXiyWfl3xkN0VAvmKx589rmkxOUytXD7
 6EGyeDfx/4wB4Q7DOkK+CEbLwbl3oZp77VZqlZGZcptrsh85fgmySes
X-Developer-Key: i=admin@tsv-stahl-riesa.de; a=ed25519;
 pk=D+v6EloYcEY9PIUHFyTM5sqcGIU/fIXzLUdkR8vjAtk=
X-Endpoint-Received: by B4 Relay for admin@tsv-stahl-riesa.de/20261020 with auth_id=1251
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

wl1271_debugfs_init() always allocates wl->stats.fw_stats and exposes
it as fw_stats_raw, and the lower drivers query the firmware for it
with ACX_STATISTICS. A lower driver that cannot use ACX_STATISTICS
safely has no way to opt out.

Treat a fw_stats_len of 0 as "no firmware statistics": don't allocate
the buffer, don't create fw_stats_raw, and never send ACX_STATISTICS
from wl1271_debugfs_update_stats(). wl1271_debugfs_exit() already
copes with a NULL buffer. wl1271_debugfs_reset() returned early
without one, so it would no longer clear the host-side retry_count and
excessive_retries counters on stop; only clear the firmware statistics
buffer conditionally there, as wl1251_debugfs_reset() does.

No functional change for wl12xx and wl18xx, which both set
fw_stats_len.

Signed-off-by: Patrick Fischer <admin@tsv-stahl-riesa.de>
---
Tool use: Claude Code wrote this change from my instructions.
---
 drivers/net/wireless/ti/wlcore/debugfs.c | 24 +++++++++++++++---------
 1 file changed, 15 insertions(+), 9 deletions(-)

diff --git a/drivers/net/wireless/ti/wlcore/debugfs.c b/drivers/net/wireless/ti/wlcore/debugfs.c
index bbfd2725215b..952fbd7d1b2a 100644
--- a/drivers/net/wireless/ti/wlcore/debugfs.c
+++ b/drivers/net/wireless/ti/wlcore/debugfs.c
@@ -47,6 +47,9 @@ void wl1271_debugfs_update_stats(struct wl1271 *wl)
 {
 	int ret;
 
+	if (!wl->stats.fw_stats)
+		return;
+
 	mutex_lock(&wl->mutex);
 
 	if (unlikely(wl->state != WLCORE_STATE_ON))
@@ -1274,7 +1277,8 @@ static void wl1271_debugfs_add_files(struct wl1271 *wl,
 	DEBUGFS_ADD(irq_pkt_threshold, rootdir);
 	DEBUGFS_ADD(irq_blk_threshold, rootdir);
 	DEBUGFS_ADD(irq_timeout, rootdir);
-	DEBUGFS_ADD(fw_stats_raw, rootdir);
+	if (wl->stats.fw_stats)
+		DEBUGFS_ADD(fw_stats_raw, rootdir);
 	DEBUGFS_ADD(sleep_auth, rootdir);
 	DEBUGFS_ADD(fw_logger, rootdir);
 
@@ -1288,10 +1292,8 @@ static void wl1271_debugfs_add_files(struct wl1271 *wl,
 
 void wl1271_debugfs_reset(struct wl1271 *wl)
 {
-	if (!wl->stats.fw_stats)
-		return;
-
-	memset(wl->stats.fw_stats, 0, wl->stats.fw_stats_len);
+	if (wl->stats.fw_stats)
+		memset(wl->stats.fw_stats, 0, wl->stats.fw_stats_len);
 	wl->stats.retry_count = 0;
 	wl->stats.excessive_retries = 0;
 }
@@ -1304,10 +1306,14 @@ int wl1271_debugfs_init(struct wl1271 *wl)
 	rootdir = debugfs_create_dir(KBUILD_MODNAME,
 				     wl->hw->wiphy->debugfsdir);
 
-	wl->stats.fw_stats = kzalloc(wl->stats.fw_stats_len, GFP_KERNEL);
-	if (!wl->stats.fw_stats) {
-		ret = -ENOMEM;
-		goto out_remove;
+	/* A lower driver without firmware statistics leaves fw_stats_len 0 */
+	if (wl->stats.fw_stats_len) {
+		wl->stats.fw_stats = kzalloc(wl->stats.fw_stats_len,
+					     GFP_KERNEL);
+		if (!wl->stats.fw_stats) {
+			ret = -ENOMEM;
+			goto out_remove;
+		}
 	}
 
 	wl->stats.fw_stats_update = jiffies;

-- 
2.56.1

