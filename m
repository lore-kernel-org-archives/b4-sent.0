From: Zijie Zhao <zzjas98@gmail.com>
Date: Mon, 07 Dec 2026 17:12:51 -0600
Subject: [PATCH ath-next] wifi: ath9k: refuse beaconing interfaces when no
 beacon buffer is left
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-kbug-l2482-v1-1-a289f9097abc@gmail.com>
X-B4-Tracking: v=1; b=H4sIAHI9F2sC/yWMwQ6CMBAFf4W8s5uUDVr0VwwHFldYNdW0xZAQ/
 t2qx8lkZkXSaJpwqlZEfVuyZyhQ7yoMUx9GJbsUBjs+1Ow83WUe6cFNy9TK0e+lcV5EUIJX1Ks
 tv9kZfZ4o6JLR/U2a5aZD/r6wbR/ObnYHeAAAAA==
X-Change-ID: 20261207-kbug-l2482-8b975b407bbb
To: =?utf-8?q?Toke_H=C3=B8iland-J=C3=B8rgensen?= <toke@toke.dk>
Cc: Felix Fietkau <nbd@openwrt.org>, linux-wireless@vger.kernel.org, 
 Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796685170; l=2318;
 i=zzjas98@gmail.com; s=20261126; h=from:subject:message-id;
 bh=Qbu2dPJe1/6NppX+sB+KtD2SDPY71sCp8/uChUrIvxo=;
 b=30g8YqhFt1xtjdtktjCMAdZ4nHZba5fiVwO58onBFF41bw5Z3+n+B56Dj/7lOSEhISgMk+iIy
 6X4YEGEzqR4CcXmc268FNKRMawMk4spbWkjO/WUu5ToRVGk5VHxQlia
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=JH1SXIjc6vLfCjl6NzH9q8FTNJnOj4FyHWYhz1uELOE=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261126 with auth_id=1645
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ath9k has ATH_BCBUF (8) beacon buffers, but the interface combination
allows eight AP/mesh interfaces plus a P2P GO, which mac80211 adds as
an AP vif. For the ninth one, ath9k_beacon_assign_slot() takes the
head of the empty sc->beacon.bbuf list as its ath_buf, corrupting the
list and struct ath_softc and overwriting another vif's beacon slot.

Return -ENOBUFS from ath9k_add_interface() when no beacon buffer is
free, and from ath9k_change_interface() when a vif changes to a
beaconing type and none is free.

Found by a static analysis tool.

Fixes: 95ae4812461b ("ath9k: support only one P2P interface")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
If you prefer, I can also stop advertising 8 AP/mesh + P2P GO in if_comb.

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/wireless/ath/ath9k/main.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/wireless/ath/ath9k/main.c | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/drivers/net/wireless/ath/ath9k/main.c b/drivers/net/wireless/ath/ath9k/main.c
index 740a6fc7b067..85dbdb08f93f 100644
--- a/drivers/net/wireless/ath/ath9k/main.c
+++ b/drivers/net/wireless/ath/ath9k/main.c
@@ -1336,6 +1336,11 @@ static int ath9k_add_interface(struct ieee80211_hw *hw,
 	struct ath_node *an = &avp->mcast_node;
 
 	mutex_lock(&sc->mutex);
+	if (ath9k_uses_beacons(vif->type) && list_empty(&sc->beacon.bbuf)) {
+		mutex_unlock(&sc->mutex);
+		return -ENOBUFS;
+	}
+
 	if (IS_ENABLED(CONFIG_ATH9K_TX99)) {
 		if (sc->cur_chan->nvifs >= 1) {
 			mutex_unlock(&sc->mutex);
@@ -1391,6 +1396,12 @@ static int ath9k_change_interface(struct ieee80211_hw *hw,
 		return -EOPNOTSUPP;
 	}
 
+	if (!ath9k_uses_beacons(vif->type) && ath9k_uses_beacons(new_type) &&
+	    list_empty(&sc->beacon.bbuf)) {
+		mutex_unlock(&sc->mutex);
+		return -ENOBUFS;
+	}
+
 	ath_dbg(common, CONFIG, "Change Interface\n");
 
 	if (ath9k_uses_beacons(vif->type))

---
base-commit: 5a8133e555325daad4cb4638887a5dc55e9e7ed8
change-id: 20261207-kbug-l2482-8b975b407bbb

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

