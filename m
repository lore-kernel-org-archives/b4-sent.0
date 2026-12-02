From: Manuel Janocha <manuel.janocha@amperfied.com>
Date: Wed, 02 Dec 2026 10:29:29 +0000
Subject: [PATCH net v3 3/4] net: ethernet: ti: cpsw_ale: serialize control
 register updates
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-cpsw-ale-lock-v3-3-b40dc361d6b9@amperfied.com>
References: <20261202-cpsw-ale-lock-v3-0-b40dc361d6b9@amperfied.com>
In-Reply-To: <20261202-cpsw-ale-lock-v3-0-b40dc361d6b9@amperfied.com>
To: Siddharth Vadapalli <s-vadapalli@ti.com>, 
 Roger Quadros <rogerq@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Vignesh Raghavendra <vigneshr@ti.com>
Cc: linux-omap@vger.kernel.org, netdev@vger.kernel.org, 
 Kuniyuki Iwashima <kuniyu@google.com>, 
 Manuel Janocha <manuel.janocha@amperfied.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796207368; l=3201;
 i=manuel.janocha@amperfied.com; s=20261127; h=from:subject:message-id;
 bh=bKLSQY+AgtPmXXM4eWrAf5moDzIke6in43vGWjuXfyk=;
 b=lhUdbygAMnkvf5KqoFGxQ42TM6EkpnjXby10sSv794RYz8ebRv4g0zdysoGgKn6Khzc7pDxLT
 p7lMYs/TGz4ATsGpZjGHdUylsjhoYJIECEgD0VTesQyS4Lo3K1DLvFm
X-Developer-Key: i=manuel.janocha@amperfied.com; a=ed25519;
 pk=DEqXiAa78UfHuuvMWJsylc0F41gl8N+i7WtqrDb4xCQ=
X-Endpoint-Received: by B4 Relay for manuel.janocha@amperfied.com/20261127 with auth_id=1666
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

cpsw_ale_control_set() updates a control field with an unlocked
read-modify-write of a register that holds other fields as well. Two
concurrent updates of fields in the same register can lose each other's
change.

ALE_PORTCTL holds several fields of one port in a single word. The
am65-cpsw rx_mode path clears ALE_PORT_MACONLY_CAF and can overwrite an
ALE_PORT_STATE write from phylink mac_link_up()/mac_link_down() or from
STP, or the other way round. In the same way cpsw_ale_timer() sets
ALE_AGEOUT in ALE_CONTROL and can overwrite a concurrent update of the
bypass or flood bits in the same register.

This does not depend on the RTNL change named in the previous patch.
The ageout timer runs in softirq context and phylink mac_link_up() and
mac_link_down() are not called under RTNL either, so these updates were
never serialized against each other. The problem was not observed on
hardware, it was found by review while adding the lock for the table
accesses.

Take the ALE lock around the read-modify-write in
cpsw_ale_control_set(). The lock is only taken with spin_lock_bh() and
does not nest with the table functions, none of which calls
cpsw_ale_control_set() with the lock held. All callers run in process
or softirq context with interrupts enabled. cpsw_ale_control_get() stays
unlocked, as it is a single read. The policer index registers are
separate and left alone.

Testing: compile-tested only (arm64 and arm, W=1). The race was not
reproduced.

Tooling: this patch and its changelog were prepared with an AI coding
assistant (Claude).

Fixes: db82173f23c5 ("netdev: driver: ethernet: add cpsw address lookup engine support")
Cc: stable@vger.kernel.org
Signed-off-by: Manuel Janocha <manuel.janocha@amperfied.com>
---
 drivers/net/ethernet/ti/cpsw_ale.c | 2 ++
 drivers/net/ethernet/ti/cpsw_ale.h | 3 ++-
 2 files changed, 4 insertions(+), 1 deletion(-)

diff --git a/drivers/net/ethernet/ti/cpsw_ale.c b/drivers/net/ethernet/ti/cpsw_ale.c
index dc550142ed82..69861d451ce4 100644
--- a/drivers/net/ethernet/ti/cpsw_ale.c
+++ b/drivers/net/ethernet/ti/cpsw_ale.c
@@ -1205,9 +1205,11 @@ int cpsw_ale_control_set(struct cpsw_ale *ale, int port, int control,
 	offset = info->offset + (port * info->port_offset);
 	shift  = info->shift  + (port * info->port_shift);
 
+	spin_lock_bh(&ale->lock);
 	tmp = readl_relaxed(ale->params.ale_regs + offset);
 	tmp = (tmp & ~(mask << shift)) | (value << shift);
 	writel_relaxed(tmp, ale->params.ale_regs + offset);
+	spin_unlock_bh(&ale->lock);
 
 	return 0;
 }
diff --git a/drivers/net/ethernet/ti/cpsw_ale.h b/drivers/net/ethernet/ti/cpsw_ale.h
index f72db771bfa9..8510f1783dc6 100644
--- a/drivers/net/ethernet/ti/cpsw_ale.h
+++ b/drivers/net/ethernet/ti/cpsw_ale.h
@@ -97,7 +97,8 @@ struct cpsw_ale {
 	unsigned long		*p0_untag_vid_mask;
 	const struct ale_entry_fld *vlan_entry_tbl;
 	/* serializes access to the ALE table (index and data registers),
-	 * the VLAN mask mux registers and p0_untag_vid_mask
+	 * the VLAN mask mux registers, p0_untag_vid_mask and the control
+	 * registers written by cpsw_ale_control_set()
 	 */
 	spinlock_t		lock;
 };

-- 
2.34.1

