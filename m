From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Fri, 18 Dec 2026 14:02:41 -0500
Subject: [PATCH wireless 1/3] wifi: mac80211: end a scheduled scan when its
 interface is stopped
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-b4-disp-7d662483-v1-1-c7f5badeed9b@proton.me>
References: <20261218-b4-disp-7d662483-v1-0-c7f5badeed9b@proton.me>
In-Reply-To: <20261218-b4-disp-7d662483-v1-0-c7f5badeed9b@proton.me>
To: Johannes Berg <johannes@sipsolutions.net>
Cc: Luciano Coelho <coelho@ti.com>, Eliad Peller <eliad@wizery.com>, 
 "John W. Linville" <linville@tuxdriver.com>, linux-wireless@vger.kernel.org, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797620561; l=5530;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=AeV2+J5deMvnXDRqEM467aOP4icg9t12SXQ00IJGqvw=;
 b=PKjb9iWMFskTHWkc58FmTATP1f8u/VTASL1qEJ0i9a8aE8FKFp+Il+KfLUlNm3bPNh8Ata5U0
 EWx1gxK6edGD/iZ8oXpZQOzozWShvodQQcSZpr3Lt7DzjoF2rkFzl6O
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ieee80211_request_sched_scan_stop() clears local->sched_scan_sdata
only when the driver's stop op returns 0. A driver error at close makes
the stop fail. For an interface that is not a station or a P2P client,
the stop always fails: cfg80211 asks for it only at NETDEV_DOWN, after
the interface has left the driver. local->sched_scan_sdata then
outlives the interface. A later stop request reads freed memory. So
does ieee80211_scan_rx() when a probe response arrives.

When the interface that owns the scheduled scan is stopped, ask the
driver to stop the scan if no stop was requested yet. Then end the scan
in mac80211 and cfg80211, whatever the driver returns. Every stop
request clears local->sched_scan_req. If that pointer is set, no stop
was requested yet.

Fixes: ba846a502c6b ("mac80211: don't clear sched_scan_sdata on sched scan stop request")
Cc: stable@vger.kernel.org
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Tested under KASAN and lockdep with a software model of the MT7921U
(raw_gadget on dummy_hcd). mac80211_hwsim has no sched_scan op, so it
cannot show the cases below. The driver is mt7921u from the mt76 tree
at 5b05cc15b1f4, built as modules for a kernel made from mainline at
93204efc930b. cfg80211 and mac80211 were built from that mainline
source, with and without the patches. One run per case. The exception
is the reopen case without the series (the last case below): in two
runs its one-shot fault hit another command, not the stop, and those
two runs are not counted.

Without the series:
  - an AP interface with a scheduled scan is closed and deleted, with
    no fault on the device. The close gives two WARNINGs: the WARN_ON
    in cfg80211_netdev_notifier_call() and
    "Failed check-sdata-in-driver check". A stop requested on a
    monitor interface of the same wiphy then reads the freed interface:
    "BUG: KASAN: use-after-free in ieee80211_request_sched_scan_stop"
  - a station whose stop fails at close (the test makes the USB
    transfers on the command endpoint fail with -EPROTO): the same two
    WARNINGs and the same read
  - the AP case again, then one probe response received while the
    monitor interface is up: a read in ieee80211_scan_accept_presp(),
    called from ieee80211_scan_rx() in the RX path. KASAN reported it
    as slab-out-of-bounds, because the memory had already been reused
  - a stop that fails at close, then the interface up again (no
    delete): the next scheduled scan start on it fails with
    -EINPROGRESS

With this patch alone, the first two cases have no report and no
WARNING, and the later stop gets -ENOENT. With the series, all four
cases are clean. A new scheduled scan starts afterwards in the two AP
cases and after the reopen. In the failed-stop case, a station added
after the delete does not come up, because the command endpoint still
fails (setting the interface up returns -EPROTO).

Another fix would clear local->sched_scan_sdata in
ieee80211_request_sched_scan_stop() whatever the driver returns. That
is not enough. cfg80211 keeps its request after a failed stop, so the
next start still gets -EINPROGRESS and a results event reads req->dev.
It would also drop the pointer after a stop that fails while the
interface stays up, and a second stop could no longer reach the
driver. In the reopen case without the series, the kept pointer let
the later stop reach the driver, and the stop returned 0.

After a stop that failed, the device may still be scanning. By
reading, a late results event finds no request in cfg80211 and is
dropped, as long as no new scheduled scan runs. A late stopped event
finds no interface in mac80211 and does nothing. In the reopen case,
the model was never told to stop the first scan, and the next start
returned 0.

With 2/3 applied, cfg80211 stops the scan at NETDEV_GOING_DOWN, before
ndo_stop, so the driver call added here is not reached. Without 2/3,
this call is the only stop that reaches the driver for an AP, P2P GO,
mesh, IBSS or OCB interface.

local->sched_scan_sdata has stayed set after a stop request since
ba846a502c6b. 71228a1eabaf later made a stop clear it when the driver
returns 0.

Not run: other drivers, real hardware, mesh, IBSS, OCB and P2P GO
interfaces, an MLD link leaving, cfg80211_stop_iface(), suspend and
the regulatory leave. The RX read was not run with this patch alone.
---
 net/mac80211/iface.c | 15 +++++++++++++++
 1 file changed, 15 insertions(+)

diff --git a/net/mac80211/iface.c b/net/mac80211/iface.c
index 588f26611a10..4fed7e293002 100644
--- a/net/mac80211/iface.c
+++ b/net/mac80211/iface.c
@@ -531,6 +531,21 @@ static void ieee80211_do_stop(struct ieee80211_sub_if_data *sdata, bool going_do
 	if (cancel_scan)
 		ieee80211_scan_cancel(local);
 
+	/*
+	 * The interface leaves the driver below, and a stop from cfg80211
+	 * cannot reach the driver after that. End the scheduled scan here:
+	 * ask the driver to stop it, unless a stop was already requested
+	 * and failed, and end the scan whatever the driver returns.
+	 */
+	if (going_down &&
+	    rcu_access_pointer(local->sched_scan_sdata) == sdata) {
+		if (local->ops->sched_scan_stop &&
+		    rcu_access_pointer(local->sched_scan_req) &&
+		    (sdata->flags & IEEE80211_SDATA_IN_DRIVER))
+			drv_sched_scan_stop(local, sdata);
+		ieee80211_sched_scan_end(local);
+	}
+
 	ieee80211_roc_purge(local, sdata);
 
 	switch (sdata->vif.type) {

-- 
2.56.1

