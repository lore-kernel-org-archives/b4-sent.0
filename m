From: Ruidong Han <rdhan@smu.edu.sg>
Date: Sun, 06 Dec 2026 23:24:37 +0800
Subject: [PATCH wireless] wifi: mac80211: fix 32-bit CSA deadline
 calculation
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-mac80211-csa-deadline-v1-1-c355824d8c3a@smu.edu.sg>
X-B4-Tracking: v=1; b=H4sIADR+FWsC/yWMyw7CIBBFf6WZtUQgkbT+inExwNCOaalhfCVN/
 13Q5bmPs4FQYRI4dxsUerHwmiuYQwdhwjyS4lgZrLbOWO3UgqHX1hgVBFUkjDNnUm6gAftTSto
 lqN97ocSfn/cCby40kwhc/408/Y3Co2nb1qOQ8gVzmFq0Fh45HxfkDPv+BZSfLu6hAAAA
X-Change-ID: 20261206-mac80211-csa-deadline-69e9a85ff06f
To: Johannes Berg <johannes@sipsolutions.net>
Cc: linux-wireless@vger.kernel.org, Benjamin Berg <benjamin.berg@intel.com>, 
 Miri Korenblit <miriam.rachel.korenblit@intel.com>, stable@vger.kernel.org, 
 Ruidong Han <rdhan@smu.edu.sg>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796570676; l=1640;
 i=rdhan@smu.edu.sg; s=20261206; h=from:subject:message-id;
 bh=RsDg4+4Uxoq47ac0XD8HGTRPs5Tb/CYDzP/seccBHpU=;
 b=d8z8nVuUknF0Vb29Fsf1gxQpjbW1rcz7min7K58hKbfus7mSa+jU9VcIe9UIYMfkZnZZ5P2p4
 4nzF0fL1cvcCWRhne2L1fm4h/kUnKfAWnbJReAp6Pvb4uA/7+9DzPOF
X-Developer-Key: i=rdhan@smu.edu.sg; a=ed25519;
 pk=fIIMTvwLojwKL077x9p9rc5yWTqMT45WhfJMPkjDiSk=
X-Endpoint-Received: by B4 Relay for rdhan@smu.edu.sg/20261206 with auth_id=1766
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On 32-bit kernels, ieee80211_tu_to_usec() can wrap in unsigned
long before us_to_ktime() converts the delay to nanoseconds. The
resulting deadline can cause mac80211 to switch channels too
early when it handles the switch in software.

Cast the delay to u64 before multiplying by 1024 to avoid the
32-bit overflow, and calculate the deadline with ktime_add_us().

A standalone arithmetic test checked the new conversion on i386
and x86-64 for every delay from 0 through 16,645,890 TU. Built
mlme.o with GCC and W=1 on i386, x86-64 and ARMv7.

Fixes: fbc1cc697309 ("wifi: mac80211: use wiphy_hrtimer_work for csa.switch_work")
Cc: stable@vger.kernel.org
Signed-off-by: Ruidong Han <rdhan@smu.edu.sg>
---
 net/mac80211/mlme.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/net/mac80211/mlme.c b/net/mac80211/mlme.c
index b5efc6ccc..d6389001e 100644
--- a/net/mac80211/mlme.c
+++ b/net/mac80211/mlme.c
@@ -3478,7 +3478,7 @@ ieee80211_sta_process_chanswitch(struct ieee80211_link_data *link,
 	/* we may have to handle timeout for deactivated link in software */
 	now = ktime_get_boottime();
 	csa_time_tu = (max_t(int, csa_ie.count, 1) - 1) * link->conf->beacon_int;
-	link->u.mgd.csa.time = now + us_to_ktime(ieee80211_tu_to_usec(csa_time_tu));
+	link->u.mgd.csa.time = ktime_add_us(now, (u64)csa_time_tu * 1024);
 
 	if (ieee80211_vif_link_active(&sdata->vif, link->link_id) &&
 	    local->ops->channel_switch) {

---
base-commit: 2dcd468aff400f859d8e520e41814e7fd35e35aa
change-id: 20261206-mac80211-csa-deadline-69e9a85ff06f

Best regards,
--  
Ruidong Han <rdhan@smu.edu.sg>

