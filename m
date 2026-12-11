From: Maksim Kukuruza <cyeteam@proton.me>
Date: Sat, 12 Dec 2026 00:31:28 +0400
Subject: [PATCH net 5/9] net: wwan: t7xx: Retry TX done when the sleep lock
 times out
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-b4-t7xx-fm350-s1-v1-5-733ff4626976@proton.me>
References: <20261212-b4-t7xx-fm350-s1-v1-0-733ff4626976@proton.me>
In-Reply-To: <20261212-b4-t7xx-fm350-s1-v1-0-733ff4626976@proton.me>
To: Chandrashekar Devegowda <chandrashekar.devegowda@intel.com>, 
 Liu Haijun <haijun.liu@mediatek.com>, 
 Ricardo Martinez <ricardo.martinez@linux.intel.com>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Sergey Ryazanov <ryazanov.s.a@gmail.com>, 
 Johannes Berg <johannes@sipsolutions.net>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, Maksim Kukuruza <cyeteam@proton.me>, 
 stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797021083; l=2763;
 i=cyeteam@proton.me; s=proton; h=from:subject:message-id;
 bh=cq9LGc6YyZVQIqf5D7D4ti1vRLIiMlzKawVPCowDTOQ=;
 b=ZAIlHMqITpcwWMm6nJ/7+PBAEcAe9Pj0rb/o/+rHZbmtlK4NEU01E6+y1WIZY4hJ75yjStoQa
 /TA5hdmjKe4D3cbotsmiGgd7NyLxJc/0P5xlSiBhA33ABzMBxgW+ym+
X-Developer-Key: i=cyeteam@proton.me; a=ed25519;
 pk=uUJG+WREb5BxI+5gcvuWh+gdI+boUQNjJ4NhBkL1ptI=
X-Endpoint-Received: by B4 Relay for cyeteam@proton.me/proton with auth_id=1847
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The threaded IRQ handler masks the queue's UL done interrupt and queues
t7xx_dpmaif_tx_done(). That work releases the finished DRBs and then
unmasks the interrupt, but only after t7xx_pci_sleep_disable_complete()
reports that the device has taken the sleep lock. If that wait times out
(20 ms), the work just returns. The interrupt stays masked and nothing
queues the work again, so TX completions stop for good.

Queue the work again in that case, while the queue is started and the
device is powered on. While the lock keeps timing out, the work requeues
itself roughly every 20 ms (the lock wait timeout). Teardown stops it by
clearing que_started before cancel_work_sync().

I found this by reading the code with an AI assistant, Claude. I don't
know if it has triggered in real use. Since the modem was installed here
on 2026-11-23 the wait has timed out once, and the log doesn't say which
caller it was. I validated the fix with fault injection in an
out-of-tree debug build, where a module parameter made one wait in
t7xx_dpmaif_tx_done() report a timeout. With the fix, ping through the
modem kept 0% loss and 8000 flood pings afterwards went through without
a TX timeout. I didn't run the injection without the fix.

Claude Opus 5.5, running in Claude Code, wrote this patch and this
message.

Tested on an ASUS VivoBook S14 M433IA (Ryzen 5 4500U) with a Fibocom
FM350-GL (14c3:4d75, subsystem 1cf8:3502, firmware 29.23.30) that is the
5G uplink of a home router. The same change has run there out of tree
since 2026-12-02. That build also holds the sleep lock for 100 ms after
each push, which this series doesn't do. This exact patch was only
build-tested on net, and no kernel selftests cover this driver.

Fixes: de49ea38ba11 ("net: wwan: t7xx: Device deep sleep lock/unlock")
Cc: stable@vger.kernel.org
Signed-off-by: Maksim Kukuruza <cyeteam@proton.me>
---
 drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c b/drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c
index 1e595282519c..4dfb41dd9e6f 100644
--- a/drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c
+++ b/drivers/net/wwan/t7xx/t7xx_hif_dpmaif_tx.c
@@ -183,6 +183,11 @@ static void t7xx_dpmaif_tx_done(struct work_struct *work)
 			t7xx_dpmaif_clr_ip_busy_sts(hw_info);
 			t7xx_dpmaif_unmask_ulq_intr(hw_info, txq->index);
 		}
+	} else if (txq->que_started && dpmaif_ctrl->state == DPMAIF_STATE_PWRON) {
+		/* UL done of this queue stays masked until this work unmasks it,
+		 * so nothing else would release the ring. Try again.
+		 */
+		queue_work(txq->worker, &txq->dpmaif_tx_work);
 	}
 
 	t7xx_pci_enable_sleep(dpmaif_ctrl->t7xx_dev);

-- 
2.56.1

