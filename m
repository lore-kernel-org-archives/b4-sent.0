From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 02:53:40 +0000
Subject: [PATCH 6.18.y] wifi: mac80211: only operate on TDLS peers in the
 TDLS code
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-tdls-618-v1-1-5706459a27c7@certik.com>
X-B4-Tracking: v=1; b=H4sIALNlG2sC/zWMywrCMBAAf6Xs2dRu0DT6K+Ihj9VGSiLZKErpv
 5soHmcYZgGmHIjh2C2Q6Rk4pFgBNx24ycQrieArgxykQokoip9ZKNRi2KEepRvtYe+h5vdMl/D
 6rk6getT9G84/zw97I1fap5XWMAmbTXRTU0zRl5Rm0fz2/4d1/QDoH54dnQAAAA==
X-Change-ID: 20261211-tdls-618-041872c7b95d
To: stable@vger.kernel.org
Cc: Johannes Berg <johannes.berg@intel.com>, linux-wireless@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796957619; l=3506;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=LSmesbl+DnpiRQUoKcWcPT+puCTPFqNDv6kNcUIeM0w=;
 b=0k3WD4QxPKvt75+7iTLBE5tDqPAuzgzb8P9isUoWxvDyMbJ+pIAw2umMFBuvUsxTNbZJRRflW
 FLis3W4IY3bBoz7YC4STE8BH894SjsNGcP16gSVE8/s1pOEFJVgSW9B
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Johannes Berg <johannes.berg@intel.com>

commit 6f0a100df8539ce90f37c14e1945f396ca2410bc upstream.

ieee80211_tdls_oper() can operate on the AP station, which then
yields various warnings when the AP station is removed then or
at a later point in time after being confused for a TDLS peer.

Always check that the station is a TDLS peer.

Assisted-by: LLM
Fixes: dfe018bf9953 ("mac80211: handle TDLS high-level commands and frames")
Fixes: 17e6a59a365a ("mac80211: cleanup TDLS state during failed setup")
Reported-by: syzbot+a59b5291776979816910@syzkaller.appspotmail.com
Closes: https://syzkaller.appspot.com/bug?extid=a59b5291776979816910
Link: https://patch.msgid.link/20260904165722.3bad8b79679b.I99618745e83cbe9b9804179387be15fcd3505ae3@changeid
Signed-off-by: Johannes Berg <johannes.berg@intel.com>
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Clean cherry-pick. 6.18.y has the same TDLS station lookups as the
upstream parent, and the setup-confirm sibling is already fixed here
by fce36d242a18.

Tested on v6.18.67:
- x86_64 allmodconfig W=1 build of net/mac80211/tdls.o, base vs
  patched, no new warnings
- booted base and patched kernels under QEMU/KVM with mac80211_hwsim
  (two radios); five mac80211 KUnit suites pass on both. The TDLS
  setup and teardown paths were not exercised at runtime (no
  wpa_supplicant in the guest).

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 net/mac80211/tdls.c | 21 +++++++++------------
 1 file changed, 9 insertions(+), 12 deletions(-)

diff --git a/net/mac80211/tdls.c b/net/mac80211/tdls.c
index 83ebd9ab2e9b..bca300e5d0d9 100644
--- a/net/mac80211/tdls.c
+++ b/net/mac80211/tdls.c
@@ -1143,6 +1143,7 @@ ieee80211_tdls_mgmt_setup(struct wiphy *wiphy, struct net_device *dev,
 	struct ieee80211_local *local = sdata->local;
 	enum ieee80211_smps_mode smps_mode =
 		sdata->deflink.u.mgd.driver_smps_mode;
+	struct sta_info *sta;
 	int ret;
 
 	/* don't support setup with forced SMPS mode that's not off */
@@ -1169,14 +1170,10 @@ ieee80211_tdls_mgmt_setup(struct wiphy *wiphy, struct net_device *dev,
 	 * Allow error packets to be sent - sometimes we don't even add a STA
 	 * before failing the setup.
 	 */
-	if (status_code == 0) {
-		rcu_read_lock();
-		if (!sta_info_get(sdata, peer)) {
-			rcu_read_unlock();
-			ret = -ENOLINK;
-			goto out_unlock;
-		}
-		rcu_read_unlock();
+	sta = sta_info_get(sdata, peer);
+	if ((status_code == 0 && !sta) || (sta && !sta->sta.tdls)) {
+		ret = -ENOLINK;
+		goto out_unlock;
 	}
 
 	ieee80211_flush_queues(local, sdata, false);
@@ -1458,6 +1455,10 @@ int ieee80211_tdls_oper(struct wiphy *wiphy, struct net_device *dev,
 	 */
 	tdls_dbg(sdata, "TDLS oper %d peer %pM\n", oper, peer);
 
+	sta = sta_info_get(sdata, peer);
+	if (!sta || !sta->sta.tdls)
+		return -ENOLINK;
+
 	switch (oper) {
 	case NL80211_TDLS_ENABLE_LINK:
 		if (sdata->vif.bss_conf.csa_active) {
@@ -1465,10 +1466,6 @@ int ieee80211_tdls_oper(struct wiphy *wiphy, struct net_device *dev,
 			return -EBUSY;
 		}
 
-		sta = sta_info_get(sdata, peer);
-		if (!sta || !sta->sta.tdls)
-			return -ENOLINK;
-
 		iee80211_tdls_recalc_chanctx(sdata, sta);
 		iee80211_tdls_recalc_ht_protection(sdata, sta);
 

---
base-commit: 18432203ad73e7a43af5a25973d8c8f0746a8121
change-id: 20261211-tdls-618-041872c7b95d

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

