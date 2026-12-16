From: Ted Vanderfeen <ted.vanderfeen@gmail.com>
Date: Wed, 16 Dec 2026 14:59:49 +1000
Subject: [PATCH] media: cec: core: enable monitor modes on an already
 enabled adapter
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-cec-monitor-all-fix-v1-1-5d41269e7a74@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0QrCMAxFf2Xk2eC6wRB/RXxoY7ZFZippJ4Oxf
 7fVx3O49+yQ2IQTXJsdjD+SJGoBd2qAZq8TozwKQ9d2g+vcgMSEr6iSo6FfFhxlQ6KxD6Gni/M
 tlOfbuOhf9Xb/c1rDkynXVF0EnxiDeaW5qmgyiZ6VtwzH8QWufBEYlQAAAA==
X-Change-ID: 20261216-cec-monitor-all-fix-ccf3bb3c81a0
To: Hans Verkuil <hverkuil@kernel.org>
Cc: Mauro Carvalho Chehab <mchehab@kernel.org>, linux-media@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Ted Vanderfeen <ted.vanderfeen@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797397189; l=4245;
 i=ted.vanderfeen@gmail.com; s=20261216; h=from:subject:message-id;
 bh=Nc3CufqLLmucZPJTKQNGqhM/kAGxLw1RLCe1uXONk+Y=;
 b=CKh8I1q3AEb+5T8DP1oB3jZ5nY38rEPwWledjbPSLqysHut3dbWdHUHxmrO2B6BP587IAuje7
 8eMwdYGSJgVBTT6i6iRMH0PyL5m79oSX1OS4Aq5ofucGixFBMCE96K9
X-Developer-Key: i=ted.vanderfeen@gmail.com; a=ed25519;
 pk=fvoGozrfo0a7B0aHSK0BaRLzkdOoHlmdukNjBMJugqQ=
X-Endpoint-Received: by B4 Relay for ted.vanderfeen@gmail.com/20261216 with auth_id=1895
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit f9222f8ca18b ("media: cec-adap.c: drop activate_cnt, use
state info instead"), cec_monitor_all_cnt_inc() only calls
cec_adap_enable(), which calls adap_monitor_all_enable(true) only when
the adapter goes from disabled to enabled. So if the adapter is already
enabled, e.g. because it has claimed a logical address, the first
CEC_MODE_MONITOR_ALL filehandle never turns on monitor-all mode in the
driver, and messages between other devices stay invisible until the
adapter is disabled and enabled again, such as by an HPD toggle.
cec_monitor_pin_cnt_inc() has the same problem.

Conversely, the decrement paths call adap_monitor_all/pin_enable(false)
even when the adapter is disabled. In that state monitoring is either
not active or was already disabled by cec_adap_enable(), and for
CEC_CAP_NEEDS_HPD adapters the driver may touch unpowered hardware.

In-tree hardware drivers implementing adap_monitor_all_enable
(drm_dp_cec, tegra_cec, tc358743) are affected.

Fix this by calling the op directly when the adapter is already
enabled, and by calling it with false only while the adapter is
enabled.

Claude (an AI coding assistant) found the bug, wrote the fix and the
QEMU tests, and drafted this changelog. I saw the bug on my own
hardware and reviewed the patch and the test results.

Fixes: f9222f8ca18b ("media: cec-adap.c: drop activate_cnt, use state info instead")
Cc: stable@vger.kernel.org
Signed-off-by: Ted Vanderfeen <ted.vanderfeen@gmail.com>
---
Reproduce: cec-ctl --playback on a drm_dp_cec adapter (or tegra,
tc358743), then cec-ctl -M. Without this patch DP_CEC_TUNNELING_CONTROL
(0x3001) never gets DP_CEC_SNOOPING_ENABLE; with it, it does. Closing
the monitor while HPD is low no longer reads 0x3001 from the absent
sink.

Originally observed on a CH7218 DP-to-HDMI adapter with an out-of-tree
DP CEC tunneling driver on 7.2.15. Tested in QEMU on 6.12.117 and 7.3.7
with the in-tree drm_dp_cec.c driven through an emulated DPCD, and with
that driver (also on 7.3.7 with KASAN and lockdep); all fail without
the patch and pass with it. Build-tested with W=1 on media next
(7.4-rc1). Not tested with the patch on real hardware, tegra or
tc358743; no in-tree driver implements adap_monitor_pin_enable, so that
half is untested.
---
 drivers/media/cec/core/cec-adap.c | 20 ++++++++++++++++----
 1 file changed, 16 insertions(+), 4 deletions(-)

diff --git a/drivers/media/cec/core/cec-adap.c b/drivers/media/cec/core/cec-adap.c
index fec7a58aff65..5d936c848033 100644
--- a/drivers/media/cec/core/cec-adap.c
+++ b/drivers/media/cec/core/cec-adap.c
@@ -2319,7 +2319,14 @@ int cec_monitor_all_cnt_inc(struct cec_adapter *adap)
 	if (adap->monitor_all_cnt++)
 		return 0;
 
-	ret = cec_adap_enable(adap);
+	/*
+	 * An enabled adapter is not enabled again, so cec_adap_enable()
+	 * would not turn on monitor-all mode: do it here.
+	 */
+	if (adap->is_enabled)
+		ret = call_op(adap, adap_monitor_all_enable, true);
+	else
+		ret = cec_adap_enable(adap);
 	if (ret)
 		adap->monitor_all_cnt--;
 	return ret;
@@ -2331,7 +2338,8 @@ void cec_monitor_all_cnt_dec(struct cec_adapter *adap)
 		return;
 	if (--adap->monitor_all_cnt)
 		return;
-	WARN_ON(call_op(adap, adap_monitor_all_enable, false));
+	if (adap->is_enabled)
+		WARN_ON(call_op(adap, adap_monitor_all_enable, false));
 	cec_adap_enable(adap);
 }
 
@@ -2347,7 +2355,10 @@ int cec_monitor_pin_cnt_inc(struct cec_adapter *adap)
 	if (adap->monitor_pin_cnt++)
 		return 0;
 
-	ret = cec_adap_enable(adap);
+	if (adap->is_enabled)
+		ret = call_op(adap, adap_monitor_pin_enable, true);
+	else
+		ret = cec_adap_enable(adap);
 	if (ret)
 		adap->monitor_pin_cnt--;
 	return ret;
@@ -2359,7 +2370,8 @@ void cec_monitor_pin_cnt_dec(struct cec_adapter *adap)
 		return;
 	if (--adap->monitor_pin_cnt)
 		return;
-	WARN_ON(call_op(adap, adap_monitor_pin_enable, false));
+	if (adap->is_enabled)
+		WARN_ON(call_op(adap, adap_monitor_pin_enable, false));
 	cec_adap_enable(adap);
 }
 

---
base-commit: fe39b5f0500489dd8ee38ba4ad149ce3d081f4fa
change-id: 20261216-cec-monitor-all-fix-ccf3bb3c81a0

Best regards,
--  
Ted Vanderfeen <ted.vanderfeen@gmail.com>

